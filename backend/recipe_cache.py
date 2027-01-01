from __future__ import annotations

import hashlib
import json
import os
import re
import threading
import time
import unicodedata
from collections import OrderedDict
from pathlib import Path
from typing import Any, Callable, Iterable

from schemas import AdaptResponse, RecipeSchema

DEFAULT_CACHE_PATH = Path(__file__).resolve().parent / "cache" / "generated_recipes.json"
DEFAULT_ADAPT_CACHE_PATH = (
    Path(__file__).resolve().parent / "cache" / "adapted_recipes.json"
)

# 7 días de TTL y tope de entradas con evicción LRU para acotar disco y memoria.
DEFAULT_CACHE_TTL_SECONDS: float = float(
    os.getenv("RECIPE_CACHE_TTL_SECONDS", str(7 * 24 * 60 * 60))
)
DEFAULT_CACHE_MAX_ENTRIES: int = max(
    1, int(os.getenv("RECIPE_CACHE_MAX_ENTRIES", "256"))
)


def normalize_cache_query(query: str) -> str:
    """Normalizes a Spanish/English query (lowercase, no accents, single spaces)."""
    cleaned = query.strip().lower()
    if not cleaned:
        return ""
    decomposed = unicodedata.normalize("NFKD", cleaned)
    without_accents = "".join(
        ch for ch in decomposed if not unicodedata.combining(ch)
    )
    without_punct = re.sub(r"[^a-z0-9\s]", " ", without_accents)
    return re.sub(r"\s+", " ", without_punct).strip()


def hash_pantry_ingredients(pantry_ingredients: Iterable[str] | None) -> str:
    """Returns a deterministic SHA-256 digest of normalized, deduplicated, sorted pantry items."""
    if not pantry_ingredients:
        return hashlib.sha256(b"").hexdigest()
    normalized = sorted(
        {
            item
            for raw in pantry_ingredients
            if isinstance(raw, str)
            and (item := normalize_cache_query(raw))
        }
    )
    canonical = "|".join(normalized)
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def _normalize_value(value: Any) -> Any:
    if isinstance(value, str):
        return re.sub(r"\s+", " ", value.strip())
    if isinstance(value, list):
        return [_normalize_value(item) for item in value]
    if isinstance(value, dict):
        return {str(k): _normalize_value(v) for k, v in sorted(value.items())}
    return value


def hash_recipe_payload(recipe: RecipeSchema | dict[str, Any]) -> str:
    """Computes a canonical SHA-256 digest of the full normalized recipe payload."""
    raw_dict = (
        recipe.model_dump(mode="json")
        if isinstance(recipe, RecipeSchema)
        else dict(recipe)
    )
    normalized = _normalize_value(raw_dict)
    canonical = json.dumps(
        normalized,
        sort_keys=True,
        ensure_ascii=False,
        separators=(",", ":"),
    )
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


class _BoundedJsonLruCache:
    """Thread-safe persistent JSON cache with TTL expiration and LRU entry cap."""

    def __init__(
        self,
        *,
        cache_path: Path,
        ttl_seconds: float = DEFAULT_CACHE_TTL_SECONDS,
        max_entries: int = DEFAULT_CACHE_MAX_ENTRIES,
        time_fn: Callable[[], float] = time.time,
    ) -> None:
        self._path = cache_path
        self._ttl_seconds = max(1.0, float(ttl_seconds))
        self._max_entries = max(1, int(max_entries))
        self._time_fn = time_fn
        self._lock = threading.Lock()
        self._store: OrderedDict[str, dict[str, Any]] = OrderedDict()
        self._load_from_disk()

    def _is_expired(self, entry: dict[str, Any], now: float) -> bool:
        cached_at = entry.get("cached_at")
        if not isinstance(cached_at, (int, float)):
            return True
        return (now - float(cached_at)) > self._ttl_seconds

    def _prune_expired_locked(self, now: float) -> bool:
        expired_keys = [
            key
            for key, entry in self._store.items()
            if self._is_expired(entry, now)
        ]
        for key in expired_keys:
            self._store.pop(key, None)
        return bool(expired_keys)

    def _evict_overflow_locked(self) -> bool:
        evicted = False
        while len(self._store) > self._max_entries:
            self._store.popitem(last=False)
            evicted = True
        return evicted

    def _load_from_disk(self) -> None:
        if not self._path.exists():
            return
        try:
            raw = json.loads(self._path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            self._store = OrderedDict()
            return

        if not isinstance(raw, dict):
            self._store = OrderedDict()
            return

        now = self._time_fn()
        try:
            fallback_ts = float(self._path.stat().st_mtime)
        except OSError:
            fallback_ts = now

        loaded: OrderedDict[str, dict[str, Any]] = OrderedDict()
        for k, v in raw.items():
            if not isinstance(v, dict):
                continue
            if (
                "cached_at" in v
                and "data" in v
                and isinstance(v["cached_at"], (int, float))
                and isinstance(v["data"], dict)
            ):
                entry = {"cached_at": float(v["cached_at"]), "data": v["data"]}
            else:
                # Retrocompatibilidad con entradas heredadas sin envoltura TTL.
                entry = {"cached_at": fallback_ts, "data": v}
            if not self._is_expired(entry, now):
                loaded[str(k)] = entry

        while len(loaded) > self._max_entries:
            loaded.popitem(last=False)

        self._store = loaded

    def _save_to_disk_locked(self) -> None:
        try:
            self._path.parent.mkdir(parents=True, exist_ok=True)
            tmp_path = self._path.with_suffix(".json.tmp")
            tmp_path.write_text(
                json.dumps(self._store, ensure_ascii=False, indent=2),
                encoding="utf-8",
            )
            tmp_path.replace(self._path)
        except OSError:
            # En entornos efímeros o de solo lectura mantenemos el caché en memoria.
            pass

    def _get_raw(self, key: str) -> dict[str, Any] | None:
        if not key:
            return None
        now = self._time_fn()
        with self._lock:
            entry = self._store.get(key)
            if entry is None:
                return None
            if self._is_expired(entry, now):
                self._store.pop(key, None)
                self._save_to_disk_locked()
                return None
            # Actualiza recencia LRU.
            self._store.move_to_end(key)
            payload = entry.get("data")
            return payload if isinstance(payload, dict) else None

    def _delete_key(self, key: str) -> None:
        with self._lock:
            if key in self._store:
                self._store.pop(key, None)
                self._save_to_disk_locked()

    def _put_raw(self, key: str, data: dict[str, Any]) -> None:
        if not key:
            return
        now = self._time_fn()
        with self._lock:
            self._prune_expired_locked(now)
            self._store[key] = {"cached_at": now, "data": data}
            self._store.move_to_end(key)
            self._evict_overflow_locked()
            self._save_to_disk_locked()

    def __len__(self) -> int:
        with self._lock:
            return len(self._store)


class GeneratedRecipeCache(_BoundedJsonLruCache):
    """Bounded TTL + LRU persistent JSON cache for `POST /generate` responses."""

    def __init__(
        self,
        cache_path: Path = DEFAULT_CACHE_PATH,
        *,
        ttl_seconds: float = DEFAULT_CACHE_TTL_SECONDS,
        max_entries: int = DEFAULT_CACHE_MAX_ENTRIES,
        time_fn: Callable[[], float] = time.time,
    ) -> None:
        super().__init__(
            cache_path=cache_path,
            ttl_seconds=ttl_seconds,
            max_entries=max_entries,
            time_fn=time_fn,
        )

    @staticmethod
    def build_key(
        raw_query: str,
        *,
        pantry_ingredients: Iterable[str] | None = None,
        lang: str = "es",
    ) -> str:
        base = normalize_cache_query(raw_query)
        if not base:
            return ""
        normalized_lang = (lang or "es").strip().lower()
        lang_suffix = "en" if normalized_lang.startswith("en") else "es"
        pantry_digest = hash_pantry_ingredients(pantry_ingredients)
        return f"{base}__{lang_suffix}__{pantry_digest}"

    @classmethod
    def _build_key(
        cls,
        raw_query: str,
        lang: str = "es",
        pantry_ingredients: Iterable[str] | None = None,
    ) -> str:
        return cls.build_key(
            raw_query,
            pantry_ingredients=pantry_ingredients,
            lang=lang,
        )

    def get(
        self,
        raw_query: str,
        *,
        pantry_ingredients: Iterable[str] | None = None,
        lang: str = "es",
    ) -> RecipeSchema | None:
        key = self.build_key(
            raw_query,
            pantry_ingredients=pantry_ingredients,
            lang=lang,
        )
        cached = self._get_raw(key)
        if cached is None:
            return None
        try:
            return RecipeSchema.model_validate(cached)
        except Exception:  # noqa: BLE001
            self._delete_key(key)
            return None

    def put(
        self,
        raw_query: str,
        recipe: RecipeSchema,
        *,
        pantry_ingredients: Iterable[str] | None = None,
        lang: str = "es",
    ) -> None:
        key = self.build_key(
            raw_query,
            pantry_ingredients=pantry_ingredients,
            lang=lang,
        )
        self._put_raw(key, recipe.model_dump(mode="json"))


class AdaptedRecipeCache(_BoundedJsonLruCache):
    """Bounded TTL + LRU persistent JSON cache for `POST /adapt` keyed by full recipe SHA-256."""

    def __init__(
        self,
        cache_path: Path = DEFAULT_ADAPT_CACHE_PATH,
        *,
        ttl_seconds: float = DEFAULT_CACHE_TTL_SECONDS,
        max_entries: int = DEFAULT_CACHE_MAX_ENTRIES,
        time_fn: Callable[[], float] = time.time,
    ) -> None:
        super().__init__(
            cache_path=cache_path,
            ttl_seconds=ttl_seconds,
            max_entries=max_entries,
            time_fn=time_fn,
        )

    @staticmethod
    def build_key(
        recipe: RecipeSchema | dict[str, Any],
        target_diet: str,
        *,
        lang: str = "es",
    ) -> str:
        recipe_digest = hash_recipe_payload(recipe)
        diet_key = normalize_cache_query(target_diet)
        if not diet_key:
            return ""
        normalized_lang = (lang or "es").strip().lower()
        lang_suffix = "en" if normalized_lang.startswith("en") else "es"
        return f"{recipe_digest}__{diet_key}__{lang_suffix}"

    def get(
        self,
        *,
        recipe: RecipeSchema,
        target_diet: str,
        lang: str = "es",
    ) -> AdaptResponse | None:
        key = self.build_key(recipe, target_diet, lang=lang)
        cached = self._get_raw(key)
        if cached is None:
            return None
        try:
            return AdaptResponse.model_validate(cached)
        except Exception:  # noqa: BLE001
            self._delete_key(key)
            return None

    def put(
        self,
        *,
        recipe: RecipeSchema,
        target_diet: str,
        response: AdaptResponse,
        lang: str = "es",
    ) -> None:
        key = self.build_key(recipe, target_diet, lang=lang)
        self._put_raw(key, response.model_dump(mode="json"))

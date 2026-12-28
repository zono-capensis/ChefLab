from __future__ import annotations

import hashlib
import json
import re
import threading
import unicodedata
from pathlib import Path
from typing import Any, Iterable

from schemas import AdaptResponse, RecipeSchema

DEFAULT_CACHE_PATH = Path(__file__).resolve().parent / "cache" / "generated_recipes.json"
DEFAULT_ADAPT_CACHE_PATH = (
    Path(__file__).resolve().parent / "cache" / "adapted_recipes.json"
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


class GeneratedRecipeCache:
    """Lightweight persistent JSON cache for `POST /generate` responses keyed by query, pantry hash, and lang."""

    def __init__(self, cache_path: Path = DEFAULT_CACHE_PATH) -> None:
        self._path = cache_path
        self._lock = threading.Lock()
        self._store: dict[str, dict] = {}
        self._load_from_disk()

    def _load_from_disk(self) -> None:
        if not self._path.exists():
            return
        try:
            raw = json.loads(self._path.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                self._store = {
                    str(k): v for k, v in raw.items() if isinstance(v, dict)
                }
        except (OSError, json.JSONDecodeError):
            self._store = {}

    def _save_to_disk(self) -> None:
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
        if not key:
            return None
        with self._lock:
            cached = self._store.get(key)
            if cached is None:
                return None
            try:
                return RecipeSchema.model_validate(cached)
            except Exception:  # noqa: BLE001
                self._store.pop(key, None)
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
        if not key:
            return
        with self._lock:
            self._store[key] = recipe.model_dump(mode="json")
            self._save_to_disk()


class AdaptedRecipeCache:
    """Persistent JSON cache for `POST /adapt` keyed by full recipe SHA-256 hash + diet + lang."""

    def __init__(self, cache_path: Path = DEFAULT_ADAPT_CACHE_PATH) -> None:
        self._path = cache_path
        self._lock = threading.Lock()
        self._store: dict[str, dict] = {}
        self._load_from_disk()

    def _load_from_disk(self) -> None:
        if not self._path.exists():
            return
        try:
            raw = json.loads(self._path.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                self._store = {
                    str(k): v for k, v in raw.items() if isinstance(v, dict)
                }
        except (OSError, json.JSONDecodeError):
            self._store = {}

    def _save_to_disk(self) -> None:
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
        if not key:
            return None
        with self._lock:
            cached = self._store.get(key)
            if cached is None:
                return None
            try:
                return AdaptResponse.model_validate(cached)
            except Exception:  # noqa: BLE001
                self._store.pop(key, None)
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
        if not key:
            return
        with self._lock:
            self._store[key] = response.model_dump(mode="json")
            self._save_to_disk()

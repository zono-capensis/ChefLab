from __future__ import annotations

import html
import ipaddress
import json
import re
import socket
import unicodedata
import uuid
from dataclasses import dataclass
from typing import Any
from urllib.parse import urljoin, urlparse

import httpx
import yt_dlp

from schemas import (
    IngredientSchema,
    NutritionInfoSchema,
    RecipeSchema,
    SourcePlatform,
)

_SUPPORTED_DOMAINS: dict[SourcePlatform, tuple[str, ...]] = {
    SourcePlatform.youtube: ("youtube.com", "youtu.be"),
    SourcePlatform.instagram: ("instagram.com", "instagr.am"),
    SourcePlatform.tiktok: ("tiktok.com",),
    SourcePlatform.facebook: ("facebook.com", "fb.watch"),
}

_PREFERRED_LANG_PREFIXES: tuple[str, ...] = (
    "es-419",
    "es-es",
    "es-mx",
    "es",
    "en-us",
    "en-gb",
    "en",
)

_PREFERRED_SUB_FORMATS: tuple[str, ...] = ("json3", "vtt", "srv3", "srv1", "ttml")
_MAX_SUBTITLE_BYTES = 512_000
_MAX_HTML_BYTES = 1_000_000
_MAX_REDIRECTS = 5
_REDIRECT_STATUS_CODES: frozenset[int] = frozenset({301, 302, 303, 307, 308})
_MAX_TRANSCRIPT_CHARS = 12_000
_MAX_DESCRIPTION_CHARS = 6_000

_JSONLD_SCRIPT_RE = re.compile(
    r"""<script[^>]+type\s*=\s*["']application/ld\+json["'][^>]*>(.*?)</script>""",
    re.IGNORECASE | re.DOTALL,
)
_NOISE_TAG_RE = re.compile(
    r"<(script|style|noscript|svg|nav|header|footer|aside|iframe|form)\b[^>]*>.*?</\1>",
    re.IGNORECASE | re.DOTALL,
)
_TITLE_TAG_RE = re.compile(r"<title[^>]*>(.*?)</title>", re.IGNORECASE | re.DOTALL)
_OG_IMAGE_RE = re.compile(
    r"""<meta[^>]+property\s*=\s*["']og:image["'][^>]+content\s*=\s*["']([^"']+)["']""",
    re.IGNORECASE,
)
_ISO_DURATION_RE = re.compile(
    r"^P(?:(?P<days>\d+)D)?(?:T(?:(?P<hours>\d+)H)?(?:(?P<minutes>\d+)M)?(?:(?P<seconds>\d+)S)?)?$",
    re.IGNORECASE,
)
_LEADING_NUMBER_RE = re.compile(
    r"^\s*(?:(?P<whole>\d+)\s+(?P<num>\d+)\s*/\s*(?P<den>\d+)|(?P<fnum>\d+)\s*/\s*(?P<fden>\d+)|(?P<dec>\d+(?:[.,]\d+)?))\s*(?P<rest>.*)$"
)
_KNOWN_UNITS: dict[str, tuple[str, float, str]] = {
    "g": ("g", 1.0, "g"),
    "gr": ("g", 1.0, "g"),
    "gramo": ("g", 1.0, "g"),
    "gramos": ("g", 1.0, "g"),
    "gram": ("g", 1.0, "g"),
    "grams": ("g", 1.0, "g"),
    "kg": ("kg", 1000.0, "g"),
    "kilo": ("kg", 1000.0, "g"),
    "kilos": ("kg", 1000.0, "g"),
    "mg": ("mg", 0.001, "g"),
    "oz": ("oz", 28.35, "g"),
    "ounce": ("oz", 28.35, "g"),
    "ounces": ("oz", 28.35, "g"),
    "lb": ("lb", 453.6, "g"),
    "lbs": ("lb", 453.6, "g"),
    "pound": ("lb", 453.6, "g"),
    "pounds": ("lb", 453.6, "g"),
    "ml": ("ml", 1.0, "ml"),
    "l": ("l", 1000.0, "ml"),
    "litro": ("l", 1000.0, "ml"),
    "litros": ("l", 1000.0, "ml"),
    "liter": ("l", 1000.0, "ml"),
    "liters": ("l", 1000.0, "ml"),
    "cup": ("cup", 240.0, "ml"),
    "cups": ("cups", 240.0, "ml"),
    "taza": ("taza", 240.0, "ml"),
    "tazas": ("tazas", 240.0, "ml"),
    "tbsp": ("tbsp", 15.0, "ml"),
    "tablespoon": ("tbsp", 15.0, "ml"),
    "tablespoons": ("tbsp", 15.0, "ml"),
    "cda": ("cda", 15.0, "ml"),
    "cdas": ("cdas", 15.0, "ml"),
    "cucharada": ("cda", 15.0, "ml"),
    "cucharadas": ("cdas", 15.0, "ml"),
    "tsp": ("tsp", 5.0, "ml"),
    "teaspoon": ("tsp", 5.0, "ml"),
    "teaspoons": ("tsp", 5.0, "ml"),
    "cdta": ("cdta", 5.0, "ml"),
    "cdtas": ("cdtas", 5.0, "ml"),
    "cucharadita": ("cdta", 5.0, "ml"),
    "cucharaditas": ("cdtas", 5.0, "ml"),
    "clove": ("clove", 5.0, "g"),
    "cloves": ("cloves", 5.0, "g"),
    "diente": ("diente", 5.0, "g"),
    "dientes": ("dientes", 5.0, "g"),
    "pinch": ("pinch", 2.0, "g"),
    "pizca": ("pizca", 2.0, "g"),
    "slice": ("slice", 25.0, "g"),
    "slices": ("slices", 25.0, "g"),
    "can": ("can", 400.0, "g"),
    "lata": ("lata", 400.0, "g"),
}


class UnsupportedPlatformError(Exception):
    """Raised when the provided URL is invalid or not from a supported platform."""


class VideoExtractionError(Exception):
    """Raised when yt-dlp cannot access or extract metadata from the video URL."""


@dataclass(frozen=True)
class ExtractedVideoMetadata:
    url: str
    platform: SourcePlatform
    video_id: str
    title: str
    description: str
    thumbnail_url: str
    duration_seconds: int | None
    uploader: str
    transcript: str
    transcript_language: str | None

    @property
    def has_meaningful_text(self) -> bool:
        combined_len = len(self.title.strip()) + len(self.description.strip()) + len(
            self.transcript.strip()
        )
        return combined_len >= 15


def _is_public_ip(ip: ipaddress.IPv4Address | ipaddress.IPv6Address) -> bool:
    """Returns True only for globally routable unicast public IP addresses."""
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped
    if (
        ip.is_private
        or ip.is_loopback
        or ip.is_link_local
        or ip.is_multicast
        or ip.is_reserved
        or ip.is_unspecified
    ):
        return False
    return ip.is_global


def _parse_ip_literal(
    host: str,
) -> ipaddress.IPv4Address | ipaddress.IPv6Address | None:
    """Parses strict IPv4/IPv6 literals as well as shorthand IPv4 forms like `127.1`."""
    try:
        return ipaddress.ip_address(host)
    except ValueError:
        pass
    try:
        packed = socket.inet_aton(host)
    except OSError:
        return None
    return ipaddress.IPv4Address(packed)


def _validate_url_syntax(raw_url: str) -> tuple[str, str, int] | None:
    """Validates HTTP(S) scheme, absence of URL credentials, and non-private literal hosts."""
    cleaned = raw_url.strip()
    if not cleaned:
        return None
    try:
        parsed = urlparse(cleaned)
    except ValueError:
        return None

    scheme = parsed.scheme.lower()
    if scheme not in ("http", "https"):
        return None
    if parsed.username is not None or parsed.password is not None or "@" in parsed.netloc:
        return None

    host = (parsed.hostname or "").strip().lower().rstrip(".")
    if (
        not host
        or host == "localhost"
        or host.endswith(".localhost")
        or host.endswith(".local")
        or host.endswith(".internal")
    ):
        return None

    try:
        port = parsed.port or (443 if scheme == "https" else 80)
    except ValueError:
        return None

    literal_ip = _parse_ip_literal(host)
    if literal_ip is not None and not _is_public_ip(literal_ip):
        return None

    return cleaned, host, port


def _resolve_and_validate_host(host: str, port: int) -> list[str]:
    """Resolves DNS via `socket.getaddrinfo` and rejects any non-public IP address."""
    try:
        addrinfos = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    except OSError as exc:
        raise UnsupportedPlatformError(
            "No pudimos resolver el dominio del enlace o no está permitido por seguridad."
        ) from exc

    if not addrinfos:
        raise UnsupportedPlatformError(
            "No se encontró una dirección IP válida para el enlace proporcionado."
        )

    resolved_ips: list[str] = []
    for entry in addrinfos:
        sockaddr = entry[4]
        if not sockaddr:
            continue
        raw_ip = str(sockaddr[0]).split("%", 1)[0]
        try:
            ip = ipaddress.ip_address(raw_ip)
        except ValueError as exc:
            raise UnsupportedPlatformError(
                "El dominio devolvió una dirección IP inválida."
            ) from exc
        if not _is_public_ip(ip):
            raise UnsupportedPlatformError(
                "La URL apunta a una dirección IP privada, local o reservada y fue bloqueada por seguridad."
            )
        resolved_ips.append(raw_ip)

    if not resolved_ips:
        raise UnsupportedPlatformError(
            "No se encontró una dirección IP pública válida para el enlace proporcionado."
        )
    return resolved_ips


def validate_safe_request_url(raw_url: str) -> str:
    """Validates an HTTP(S) URL syntax, credentials, and resolved DNS IPs before any request."""
    validated = _validate_url_syntax(raw_url)
    if validated is None:
        raise UnsupportedPlatformError(
            "La URL no es válida o no está permitida por seguridad."
        )
    cleaned, host, port = validated
    _resolve_and_validate_host(host, port)
    return cleaned


def _is_safe_public_http_url(raw_url: str, *, resolve_dns: bool = False) -> bool:
    """Validates an HTTP(S) URL without userinfo credentials or private/loopback IPs."""
    validated = _validate_url_syntax(raw_url)
    if validated is None:
        return False
    if not resolve_dns:
        return True
    _, host, port = validated
    try:
        _resolve_and_validate_host(host, port)
    except UnsupportedPlatformError:
        return False
    return True


def detect_platform(raw_url: str) -> SourcePlatform | None:
    """Validates an HTTP(S) URL safely (preventing SSRF userinfo bypass) and returns its platform."""
    cleaned = raw_url.strip()
    if not cleaned:
        return None
    try:
        parsed = urlparse(cleaned)
    except ValueError:
        return None

    if parsed.scheme.lower() not in ("http", "https"):
        return None
    if parsed.username is not None or parsed.password is not None or "@" in parsed.netloc:
        return None

    host = (parsed.hostname or "").strip().lower().rstrip(".")
    if not host:
        return None

    if host.startswith("www."):
        host = host[4:]

    for platform, domains in _SUPPORTED_DOMAINS.items():
        for domain in domains:
            if host == domain or host.endswith(f".{domain}"):
                return platform

    return None


def extract_video_content(raw_url: str) -> ExtractedVideoMetadata:
    """Extracts metadata, caption/description, and subtitles via yt-dlp without downloading video."""
    url = raw_url.strip()
    platform = detect_platform(url)
    if platform is None:
        raise UnsupportedPlatformError(
            "La URL no es válida o no pertenece a una plataforma compatible "
            "(YouTube, Instagram, TikTok o Facebook)."
        )
    validate_safe_request_url(url)

    ydl_opts: dict[str, Any] = {
        "skip_download": True,
        "quiet": True,
        "no_warnings": True,
        "noplaylist": True,
        "writesubtitles": True,
        "writeautomaticsub": True,
        "subtitleslangs": ["es", "es-419", "es-ES", "es-MX", "en", "en-US", "en-GB"],
        "socket_timeout": 15,
        "extract_flat": False,
    }

    try:
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(url, download=False)
    except yt_dlp.utils.DownloadError as exc:
        raise VideoExtractionError(_friendly_ytdlp_error(str(exc))) from exc
    except Exception as exc:  # noqa: BLE001
        raise VideoExtractionError(
            "No pudimos acceder a la información de este enlace. Verifica que el video sea público e inténtalo de nuevo."
        ) from exc

    if not isinstance(info, dict):
        raise VideoExtractionError(
            "No se encontraron metadatos legibles en el enlace proporcionado."
        )

    # Handle playlist/carousel wrappers returned by some social posts.
    if info.get("_type") == "playlist" and isinstance(info.get("entries"), list):
        entries = [entry for entry in info["entries"] if isinstance(entry, dict)]
        if entries:
            info = entries[0]

    video_id = str(info.get("id") or "").strip()
    title = str(info.get("title") or "").strip()
    description = str(info.get("description") or "").strip()[:_MAX_DESCRIPTION_CHARS]
    uploader = str(info.get("uploader") or info.get("channel") or "").strip()
    thumbnail_url = _select_best_thumbnail(info)

    raw_duration = info.get("duration")
    duration_seconds = int(raw_duration) if isinstance(raw_duration, (int, float)) else None

    transcript, transcript_language = _extract_subtitles(info)

    return ExtractedVideoMetadata(
        url=str(info.get("webpage_url") or url).strip(),
        platform=platform,
        video_id=video_id,
        title=title,
        description=description,
        thumbnail_url=thumbnail_url,
        duration_seconds=duration_seconds,
        uploader=uploader,
        transcript=transcript,
        transcript_language=transcript_language,
    )


def _select_best_thumbnail(info: dict[str, Any]) -> str:
    direct = info.get("thumbnail")
    if isinstance(direct, str) and direct.strip():
        return direct.strip()

    thumbnails = info.get("thumbnails")
    if isinstance(thumbnails, list):
        for item in reversed(thumbnails):
            if isinstance(item, dict):
                candidate = item.get("url")
                if isinstance(candidate, str) and candidate.strip():
                    return candidate.strip()
    return ""


def _extract_subtitles(info: dict[str, Any]) -> tuple[str, str | None]:
    """Fetches manual subtitles first, then automatic captions, prioritizing Spanish and English."""
    sources = (
        info.get("subtitles"),
        info.get("automatic_captions"),
    )

    for source in sources:
        if not isinstance(source, dict) or not source:
            continue

        selected = _pick_subtitle_track(source)
        if selected is None:
            continue

        lang_code, track_url, track_ext = selected
        text = _download_and_clean_subtitle(track_url, track_ext)
        if text:
            return text[:_MAX_TRANSCRIPT_CHARS], lang_code

    return "", None


def _pick_subtitle_track(
    tracks_by_lang: dict[str, Any],
) -> tuple[str, str, str] | None:
    normalized_keys = {k.lower(): k for k in tracks_by_lang}

    ordered_langs: list[str] = []
    for prefix in _PREFERRED_LANG_PREFIXES:
        if prefix in normalized_keys:
            ordered_langs.append(normalized_keys[prefix])
        else:
            for lower_key, original_key in normalized_keys.items():
                if lower_key.startswith(f"{prefix}-") and original_key not in ordered_langs:
                    ordered_langs.append(original_key)

    # Append any remaining available language as last resort.
    for original_key in tracks_by_lang:
        if original_key not in ordered_langs:
            ordered_langs.append(original_key)

    for lang in ordered_langs:
        entries = tracks_by_lang.get(lang)
        if not isinstance(entries, list):
            continue

        for preferred_ext in _PREFERRED_SUB_FORMATS:
            for entry in entries:
                if (
                    isinstance(entry, dict)
                    and str(entry.get("ext", "")).lower() == preferred_ext
                    and isinstance(entry.get("url"), str)
                    and entry["url"].strip()
                ):
                    return lang, entry["url"].strip(), preferred_ext

        # Fallback to first entry with a valid URL.
        for entry in entries:
            if (
                isinstance(entry, dict)
                and isinstance(entry.get("url"), str)
                and entry["url"].strip()
            ):
                ext = str(entry.get("ext", "")).lower()
                return lang, entry["url"].strip(), ext

    return None


def _fetch_public_bytes(
    raw_url: str,
    *,
    headers: dict[str, str],
    timeout: float,
    max_bytes: int,
    max_redirects: int = _MAX_REDIRECTS,
    client: httpx.Client | None = None,
) -> tuple[bytes, str, str]:
    """Fetches an external HTTP(S) URL with `follow_redirects=False` and per-hop DNS/IP SSRF checks."""
    current_url = raw_url.strip()
    owns_client = client is None
    active_client = (
        client
        if client is not None
        else httpx.Client(follow_redirects=False, timeout=timeout)
    )

    try:
        for hop in range(max_redirects + 1):
            safe_url = validate_safe_request_url(current_url)
            try:
                with active_client.stream(
                    "GET",
                    safe_url,
                    headers=headers,
                    follow_redirects=False,
                ) as response:
                    if response.status_code in _REDIRECT_STATUS_CODES:
                        location = (response.headers.get("location") or "").strip()
                        if not location:
                            raise VideoExtractionError(
                                "La página devolvió una redirección sin destino válido."
                            )
                        if hop >= max_redirects:
                            raise VideoExtractionError(
                                "Demasiadas redirecciones al intentar acceder a la página web."
                            )
                        current_url = urljoin(safe_url, location)
                        continue

                    if response.status_code >= 400:
                        raise VideoExtractionError(
                            "No pudimos acceder a la página web. Verifica que el enlace sea público e inténtalo de nuevo."
                        )

                    chunks = bytearray()
                    for chunk in response.iter_bytes():
                        if not chunk:
                            continue
                        remaining = max_bytes - len(chunks)
                        if remaining <= 0:
                            break
                        chunks.extend(chunk[:remaining])
                        if len(chunks) >= max_bytes:
                            break

                    charset = response.encoding or "utf-8"
                    return bytes(chunks), charset, safe_url
            except UnsupportedPlatformError:
                raise
            except VideoExtractionError:
                raise
            except (httpx.HTTPError, TimeoutError, OSError) as exc:
                raise VideoExtractionError(
                    "No pudimos acceder a la página web. Verifica que el enlace sea público e inténtalo de nuevo."
                ) from exc

        raise VideoExtractionError(
            "Demasiadas redirecciones al intentar acceder a la página web."
        )
    finally:
        if owns_client:
            active_client.close()


def _download_and_clean_subtitle(
    url: str,
    ext: str,
    *,
    client: httpx.Client | None = None,
) -> str:
    try:
        raw_bytes, _, _ = _fetch_public_bytes(
            url,
            headers={"User-Agent": "Mozilla/5.0 (compatible; ChefLab/2.0)"},
            timeout=8.0,
            max_bytes=_MAX_SUBTITLE_BYTES,
            client=client,
        )
    except (UnsupportedPlatformError, VideoExtractionError):
        return ""

    raw_text = raw_bytes.decode("utf-8", errors="ignore").strip()
    if not raw_text:
        return ""

    if ext == "json3":
        return _clean_json3_subtitles(raw_text)
    if ext == "vtt":
        return _clean_vtt_subtitles(raw_text)
    return _clean_xml_or_plain_subtitles(raw_text)


def _clean_json3_subtitles(raw_text: str) -> str:
    try:
        payload = json.loads(raw_text)
    except json.JSONDecodeError:
        return ""

    events = payload.get("events")
    if not isinstance(events, list):
        return ""

    lines: list[str] = []
    for event in events:
        if not isinstance(event, dict):
            continue
        segs = event.get("segs")
        if not isinstance(segs, list):
            continue
        chunk = "".join(
            str(seg.get("utf8", "")) for seg in segs if isinstance(seg, dict)
        ).strip()
        chunk = re.sub(r"\s+", " ", chunk)
        if chunk and (not lines or lines[-1] != chunk):
            lines.append(chunk)

    return " ".join(lines).strip()


def _clean_vtt_subtitles(raw_text: str) -> str:
    lines: list[str] = []
    for raw_line in raw_text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith(("WEBVTT", "Kind:", "Language:", "NOTE")):
            continue
        if "-->" in line or line.isdigit():
            continue
        line = re.sub(r"<[^>]+>", "", line)
        line = html.unescape(line)
        line = re.sub(r"\s+", " ", line).strip()
        if line and (not lines or lines[-1] != line):
            lines.append(line)

    return " ".join(lines).strip()


def _clean_xml_or_plain_subtitles(raw_text: str) -> str:
    without_tags = re.sub(r"<[^>]+>", " ", raw_text)
    unescaped = html.unescape(without_tags)
    return re.sub(r"\s+", " ", unescaped).strip()


def _friendly_ytdlp_error(raw_error: str) -> str:
    lower = raw_error.lower()
    if "private" in lower or "login required" in lower or "sign in" in lower:
        return (
            "Este video es privado o requiere iniciar sesión. "
            "Prueba con un enlace público."
        )
    if "unavailable" in lower or "not available" in lower or "404" in lower:
        return "El video no está disponible o fue eliminado."
    return (
        "No pudimos extraer los datos de este enlace. "
        "Asegúrate de que sea un video público de YouTube, Instagram, TikTok o Facebook."
    )


def validate_web_recipe_url(
    raw_url: str,
    *,
    resolve_dns: bool = False,
) -> str | None:
    """Validates a public HTTP(S) web/blog URL using SSRF-safe hostname, credential, and optional DNS checks."""
    validated = _validate_url_syntax(raw_url)
    if validated is None:
        return None
    cleaned, host, port = validated
    if "." not in host:
        return None
    if resolve_dns:
        try:
            _resolve_and_validate_host(host, port)
        except UnsupportedPlatformError:
            return None
    return cleaned


def fetch_web_page_html(
    raw_url: str,
    *,
    timeout: float = 10.0,
    max_bytes: int = _MAX_HTML_BYTES,
    max_redirects: int = _MAX_REDIRECTS,
    client: httpx.Client | None = None,
) -> str:
    """Downloads HTML from a validated public web URL using httpx without auto-redirects and with per-hop DNS/IP checks."""
    safe_url = validate_web_recipe_url(raw_url)
    if safe_url is None:
        raise UnsupportedPlatformError(
            "La URL no es válida o no está permitida por seguridad."
        )

    raw_bytes, charset, _ = _fetch_public_bytes(
        safe_url,
        headers={
            "User-Agent": (
                "Mozilla/5.0 (compatible; ChefLabBot/2.0; +https://github.com/zono-capensis/ChefLab)"
            ),
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "es-CO,es;q=0.9,en;q=0.8",
        },
        timeout=timeout,
        max_bytes=max_bytes,
        max_redirects=max_redirects,
        client=client,
    )

    try:
        return raw_bytes.decode(charset, errors="ignore")
    except LookupError:
        return raw_bytes.decode("utf-8", errors="ignore")


def _parse_iso_duration_minutes(raw: Any) -> int:
    if isinstance(raw, (int, float)):
        return max(0, min(int(raw), 1440))
    if not isinstance(raw, str):
        return 0
    match = _ISO_DURATION_RE.match(raw.strip())
    if not match:
        nums = re.findall(r"\d+", raw)
        return max(0, min(int(nums[0]), 1440)) if nums else 0
    days = int(match.group("days") or 0)
    hours = int(match.group("hours") or 0)
    minutes = int(match.group("minutes") or 0)
    seconds = int(match.group("seconds") or 0)
    total = (days * 1440) + (hours * 60) + minutes + (1 if seconds >= 30 else 0)
    return max(0, min(total, 1440))


def _parse_servings(raw: Any) -> int:
    if isinstance(raw, list) and raw:
        raw = raw[0]
    if isinstance(raw, (int, float)):
        return max(1, min(int(round(raw)), 24))
    if isinstance(raw, str):
        match = re.search(r"\d+", raw)
        if match:
            return max(1, min(int(match.group(0)), 24))
    return 2


def _extract_image_url(raw: Any) -> str:
    if isinstance(raw, str):
        return raw.strip() if _is_safe_public_http_url(raw) else ""
    if isinstance(raw, list):
        for item in raw:
            resolved = _extract_image_url(item)
            if resolved:
                return resolved
        return ""
    if isinstance(raw, dict):
        for key in ("url", "contentUrl"):
            candidate = raw.get(key)
            if isinstance(candidate, str) and _is_safe_public_http_url(candidate):
                return candidate.strip()
    return ""


def _map_jsonld_category(raw_category: Any) -> str:
    if isinstance(raw_category, list):
        raw_category = " ".join(str(x) for x in raw_category)
    text = str(raw_category or "").strip().lower()
    if any(k in text for k in ("breakfast", "desayuno", "brunch")):
        return "Desayunos"
    if any(k in text for k in ("dessert", "postre", "dulce", "sweet", "cake", "cookie")):
        return "Dulce"
    if any(k in text for k in ("dinner", "cena", "supper")):
        return "Cenas"
    if any(k in text for k in ("salad", "ensalada", "healthy", "saludable")):
        return "Saludable"
    return "Almuerzos"


def _normalize_ingredient_key(text: str) -> str:
    decomposed = unicodedata.normalize("NFKD", text.strip().lower())
    without_accents = "".join(ch for ch in decomposed if not unicodedata.combining(ch))
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9\s]", " ", without_accents)).strip()


def _parse_ingredient_line(raw_line: str) -> IngredientSchema | None:
    cleaned = html.unescape(re.sub(r"\s+", " ", raw_line)).strip(" •-*\t\r\n")
    if not cleaned:
        return None

    optional = "opcional" in cleaned.lower() or "optional" in cleaned.lower()
    amount = 1.0
    unit = "unidad"
    metric_amount = 0.0
    metric_unit: str = "g"
    name = cleaned

    match = _LEADING_NUMBER_RE.match(cleaned)
    if match:
        if match.group("whole") is not None:
            den = int(match.group("den")) or 1
            amount = int(match.group("whole")) + (int(match.group("num")) / den)
        elif match.group("fnum") is not None:
            den = int(match.group("fden")) or 1
            amount = int(match.group("fnum")) / den
        elif match.group("dec") is not None:
            amount = float(match.group("dec").replace(",", "."))

        rest = (match.group("rest") or "").strip()
        tokens = rest.split(None, 1)
        if tokens:
            first_token = tokens[0].strip(".,()").lower()
            if first_token in _KNOWN_UNITS:
                canon_unit, factor, m_unit = _KNOWN_UNITS[first_token]
                unit = canon_unit
                metric_amount = round(max(0.0, amount * factor), 1)
                metric_unit = m_unit
                name = tokens[1].strip() if len(tokens) > 1 else cleaned
            else:
                name = rest or cleaned

    # Strip leading Spanish/English connector "de " / "of "
    name = re.sub(r"^(?:de|of)\s+", "", name, flags=re.IGNORECASE).strip()
    if not name:
        name = cleaned

    return IngredientSchema(
        name=name[:150],
        amount=min(round(amount, 2) if amount > 0 else 1.0, 10_000.0),
        unit=unit[:50],
        metricAmount=min(max(0.0, metric_amount), 100_000.0),
        metricUnit="ml" if metric_unit == "ml" else "g",
        optional=optional,
    )


def _extract_jsonld_instructions(raw: Any) -> list[str]:
    steps: list[str] = []

    def _walk(node: Any) -> None:
        if isinstance(node, str):
            for part in node.splitlines():
                cleaned = html.unescape(re.sub(r"<[^>]+>", " ", part))
                cleaned = re.sub(r"\s+", " ", cleaned).strip()
                cleaned = re.sub(r"^(?:paso\s*)?\d+[.):\-]\s*", "", cleaned, flags=re.IGNORECASE).strip()
                if cleaned:
                    steps.append(cleaned)
            return
        if isinstance(node, list):
            for item in node:
                _walk(item)
            return
        if isinstance(node, dict):
            if isinstance(node.get("text"), str):
                _walk(node["text"])
            elif isinstance(node.get("name"), str) and not node.get("itemListElement"):
                _walk(node["name"])
            if "itemListElement" in node:
                _walk(node["itemListElement"])

    _walk(raw)
    # Deduplicate consecutive identical steps
    deduped: list[str] = []
    for step in steps:
        if not deduped or deduped[-1].lower() != step.lower():
            deduped.append(step)
    return deduped


def _parse_nutrition_number(raw: Any) -> float:
    if isinstance(raw, (int, float)):
        return max(0.0, float(raw))
    if isinstance(raw, str):
        match = re.search(r"\d+(?:[.,]\d+)?", raw)
        if match:
            return max(0.0, float(match.group(0).replace(",", ".")))
    return 0.0


def _parse_jsonld_nutrition(raw: Any) -> NutritionInfoSchema:
    if not isinstance(raw, dict):
        return NutritionInfoSchema(
            calories=0,
            proteinG=0.0,
            carbsG=0.0,
            fatG=0.0,
            fiberG=0.0,
            sugarG=0.0,
            sodiumMg=0,
        )
    return NutritionInfoSchema(
        calories=min(int(round(_parse_nutrition_number(raw.get("calories")))), 10_000),
        proteinG=min(round(_parse_nutrition_number(raw.get("proteinContent")), 1), 500.0),
        carbsG=min(round(_parse_nutrition_number(raw.get("carbohydrateContent")), 1), 1000.0),
        fatG=min(round(_parse_nutrition_number(raw.get("fatContent")), 1), 500.0),
        fiberG=min(round(_parse_nutrition_number(raw.get("fiberContent")), 1), 250.0),
        sugarG=min(round(_parse_nutrition_number(raw.get("sugarContent")), 1), 500.0),
        sodiumMg=min(int(round(_parse_nutrition_number(raw.get("sodiumContent")))), 25_000),
    )


def _find_recipe_jsonld_node(node: Any) -> dict[str, Any] | None:
    if isinstance(node, list):
        for item in node:
            found = _find_recipe_jsonld_node(item)
            if found is not None:
                return found
        return None
    if isinstance(node, dict):
        raw_type = node.get("@type")
        types = raw_type if isinstance(raw_type, list) else [raw_type]
        for t in types:
            if isinstance(t, str) and t.strip().lower() in ("recipe", "https://schema.org/recipe", "http://schema.org/recipe"):
                return node
        if "@graph" in node:
            found = _find_recipe_jsonld_node(node["@graph"])
            if found is not None:
                return found
        for val in node.values():
            if isinstance(val, (dict, list)):
                found = _find_recipe_jsonld_node(val)
                if found is not None:
                    return found
    return None


def parse_jsonld_recipe_from_html(
    html_text: str,
    *,
    source_url: str = "",
) -> RecipeSchema | None:
    """Extracts a Recipe directly from `<script type="application/ld+json">` without calling Gemini."""
    if not html_text:
        return None

    recipe_node: dict[str, Any] | None = None
    for match in _JSONLD_SCRIPT_RE.finditer(html_text):
        raw_json = html.unescape(match.group(1)).strip()
        if not raw_json:
            continue
        try:
            decoded = json.loads(raw_json)
        except json.JSONDecodeError:
            continue
        recipe_node = _find_recipe_jsonld_node(decoded)
        if recipe_node is not None:
            break

    if recipe_node is None:
        return None

    title = html.unescape(str(recipe_node.get("name") or "")).strip()
    if not title:
        return None

    raw_ingredients = recipe_node.get("recipeIngredient") or recipe_node.get("ingredients") or []
    if isinstance(raw_ingredients, str):
        raw_ingredients = raw_ingredients.splitlines()

    ingredients: list[IngredientSchema] = []
    seen_ing_keys: set[str] = set()
    if isinstance(raw_ingredients, list):
        for raw_line in raw_ingredients:
            parsed = _parse_ingredient_line(str(raw_line))
            if parsed is None:
                continue
            dedup_key = f"{_normalize_ingredient_key(parsed.name)}|{parsed.amount}|{parsed.unit.lower()}"
            if dedup_key in seen_ing_keys:
                continue
            seen_ing_keys.add(dedup_key)
            ingredients.append(parsed)

    instructions = _extract_jsonld_instructions(recipe_node.get("recipeInstructions"))
    if not ingredients or not instructions:
        return None

    description = html.unescape(
        re.sub(r"<[^>]+>", " ", str(recipe_node.get("description") or ""))
    )
    description = re.sub(r"\s+", " ", description).strip()
    if not description:
        description = f"Receta importada desde {urlparse(source_url).hostname or 'la web'}."

    prep_min = min(_parse_iso_duration_minutes(recipe_node.get("prepTime")), 600)
    cook_min = _parse_iso_duration_minutes(recipe_node.get("cookTime"))
    if prep_min == 0 and cook_min == 0:
        total_min = _parse_iso_duration_minutes(recipe_node.get("totalTime"))
        cook_min = total_min

    servings = _parse_servings(recipe_node.get("recipeYield"))
    category = _map_jsonld_category(recipe_node.get("recipeCategory"))
    image_url = _extract_image_url(recipe_node.get("image"))[:2048]
    nutrition = _parse_jsonld_nutrition(recipe_node.get("nutrition"))

    raw_cuisine = recipe_node.get("recipeCuisine")
    if isinstance(raw_cuisine, list) and raw_cuisine:
        raw_cuisine = raw_cuisine[0]
    region = (
        str(raw_cuisine).strip()[:80]
        if isinstance(raw_cuisine, str) and raw_cuisine.strip()
        else None
    )

    slug = re.sub(r"[^a-z0-9]+", "_", title.lower()).strip("_")[:24] or "web"
    recipe_id = f"web_{slug}_{uuid.uuid4().hex[:6]}"

    return RecipeSchema(
        id=recipe_id,
        title=title[:160],
        description=description[:1000],
        imageUrl=image_url,
        sourceUrl=source_url.strip()[:2048],
        sourcePlatform=SourcePlatform.web,
        servings=servings,
        prepTimeMinutes=prep_min,
        cookTimeMinutes=cook_min,
        category=category,
        region=region,
        ingredients=ingredients[:80],
        instructions=[step[:1000] for step in instructions[:60]],
        nutrition=nutrition,
        nutritionEstimatedByAi=False,
    )


def extract_clean_web_text(
    html_text: str,
    *,
    max_chars: int = _MAX_TRANSCRIPT_CHARS,
) -> tuple[str, str, str]:
    """Strips scripts/styles/nav/footer and returns `(page_title, clean_text, og_image)`."""
    title_match = _TITLE_TAG_RE.search(html_text)
    page_title = (
        html.unescape(re.sub(r"\s+", " ", title_match.group(1))).strip()
        if title_match
        else ""
    )

    og_match = _OG_IMAGE_RE.search(html_text)
    og_image = og_match.group(1).strip() if og_match else ""
    if og_image and not _is_safe_public_http_url(og_image):
        og_image = ""

    without_noise = _NOISE_TAG_RE.sub(" ", html_text)
    without_tags = re.sub(r"<[^>]+>", " ", without_noise)
    unescaped = html.unescape(without_tags)
    clean_text = re.sub(r"\s+", " ", unescaped).strip()[:max_chars]
    return page_title, clean_text, og_image


def extract_web_page_metadata(
    raw_url: str,
    html_text: str,
) -> ExtractedVideoMetadata:
    """Wraps cleaned web page text into ExtractedVideoMetadata for the BYOK Gemini fallback."""
    page_title, clean_text, og_image = extract_clean_web_text(html_text)
    parsed = urlparse(raw_url.strip())
    host = (parsed.hostname or "web").lower()
    return ExtractedVideoMetadata(
        url=raw_url.strip(),
        platform=SourcePlatform.web,
        video_id=uuid.uuid4().hex[:10],
        title=page_title or host,
        description=clean_text[:_MAX_DESCRIPTION_CHARS],
        thumbnail_url=og_image,
        duration_seconds=None,
        uploader=host,
        transcript=clean_text[_MAX_DESCRIPTION_CHARS:_MAX_TRANSCRIPT_CHARS],
        transcript_language=None,
    )

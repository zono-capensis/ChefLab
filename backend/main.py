from __future__ import annotations

import asyncio
import os
import re
from pathlib import Path

from dotenv import load_dotenv
from fastapi import Depends, FastAPI, Header, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware

# Carga backend/.env únicamente si existe en desarrollo local, sin sobrescribir
# variables de entorno inyectadas por la plataforma (por ejemplo, Render).
_ENV_FILE = Path(__file__).resolve().parent / ".env"
if _ENV_FILE.is_file():
    load_dotenv(dotenv_path=_ENV_FILE, override=False)

from ai_parser import (  # noqa: E402
    AIParserError,
    AIServiceBusyError,
    InvalidApiKeyError,
    MISSING_USER_API_KEY_MESSAGE,
    MissingApiKeyError,
    NotARecipeError,
    adapt_recipe_with_gemini,
    generate_recipe_with_gemini,
    parse_recipe_with_gemini,
    suggest_recipes_with_gemini,
    translate_recipe_with_gemini,
    validate_gemini_api_key,
)
from extractor import (  # noqa: E402
    UnsupportedPlatformError,
    VideoExtractionError,
    detect_platform,
    extract_video_content,
    extract_web_page_metadata,
    fetch_web_page_html,
    parse_jsonld_recipe_from_html,
    validate_web_recipe_url,
)
from rate_limiter import (  # noqa: E402
    InMemoryRateLimiter,
    make_rate_limit_dependency,
)
from recipe_cache import AdaptedRecipeCache, GeneratedRecipeCache  # noqa: E402
from schemas import (  # noqa: E402
    AdaptRequest,
    AdaptResponse,
    ExtractRequest,
    GenerateRequest,
    HealthResponse,
    RecipeSchema,
    SuggestRequest,
    SuggestResponse,
)

# Variables de entorno del servidor (Unsplash). La API key de Gemini es estrictamente BYOK por usuario.
UNSPLASH_ACCESS_KEY: str = os.getenv("UNSPLASH_ACCESS_KEY", "").strip()

generated_recipe_cache = GeneratedRecipeCache()
adapted_recipe_cache = AdaptedRecipeCache()

# Rate limiters ligeros en memoria por IP para proteger endpoints de IA y scraping.
_AI_RATE_LIMIT_MAX = int(os.getenv("RATE_LIMIT_AI_MAX", "30"))
_EXTRACT_RATE_LIMIT_MAX = int(os.getenv("RATE_LIMIT_EXTRACT_MAX", "15"))
_RATE_LIMIT_WINDOW_SEC = float(os.getenv("RATE_LIMIT_WINDOW_SECONDS", "60"))

ai_rate_limiter = InMemoryRateLimiter(
    max_requests=_AI_RATE_LIMIT_MAX,
    window_seconds=_RATE_LIMIT_WINDOW_SEC,
)
extract_rate_limiter = InMemoryRateLimiter(
    max_requests=_EXTRACT_RATE_LIMIT_MAX,
    window_seconds=_RATE_LIMIT_WINDOW_SEC,
)

_limit_ai = make_rate_limit_dependency(ai_rate_limiter, bucket_name="ai")
_limit_extract = make_rate_limit_dependency(
    extract_rate_limiter,
    bucket_name="extract",
)

# Formato básico de una clave de API de Gemini (sin espacios ni caracteres de control).
_GEMINI_API_KEY_PATTERN = re.compile(r"^[A-Za-z0-9_\-\.]{20,256}$")
INVALID_API_KEY_FORMAT_MESSAGE = (
    "El formato de tu API key de Gemini no es válido. "
    "Copia la clave completa desde Google AI Studio (ej. AIza...) e inténtalo nuevamente."
)


def _require_gemini_api_key(x_gemini_api_key: str | None) -> str:
    """Exige y valida el formato básico de X-Gemini-Api-Key antes de responder (incluso con hit de caché)."""
    cleaned = (x_gemini_api_key or "").strip()
    if not cleaned:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=MISSING_USER_API_KEY_MESSAGE,
        )
    if not _GEMINI_API_KEY_PATTERN.fullmatch(cleaned):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=INVALID_API_KEY_FORMAT_MESSAGE,
        )
    return cleaned

app = FastAPI(
    title="ChefLab API",
    description="Microservicio de ChefLab dedicado principalmente a la extracción de recetas desde URLs (YouTube, Instagram, TikTok, Facebook y blogs web con JSON-LD). A partir de v2.2.0, las operaciones de IA (generación, sugerencias, adaptación y traducción) se ejecutan directamente en el cliente Flutter con GeminiClient (BYOK).",
    version="2.2.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health", response_model=HealthResponse, tags=["Sistema"])
async def health() -> HealthResponse:
    """Verifica que el servidor esté activo."""
    return HealthResponse(status="ok")


@app.post(
    "/validate-key",
    tags=["Sistema"],
    summary="Validar una API key personal de Gemini (sin almacenarla)",
    dependencies=[Depends(_limit_ai)],
)
async def validate_key(
    x_gemini_api_key: str | None = Header(default=None, alias="X-Gemini-Api-Key"),
) -> dict[str, object]:
    """Comprueba la validez del header `X-Gemini-Api-Key` directamente contra Gemini."""
    user_api_key = _require_gemini_api_key(x_gemini_api_key)

    try:
        await asyncio.to_thread(validate_gemini_api_key, user_api_key)
    except (MissingApiKeyError, InvalidApiKeyError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
    except AIServiceBusyError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except AIParserError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    return {
        "valid": True,
        "message": "API key de Gemini verificada correctamente.",
    }


@app.post(
    "/extract",
    response_model=RecipeSchema,
    tags=["Recetas"],
    summary="Extraer receta estructurada desde un video o página web/blog (JSON-LD + fallback BYOK)",
    dependencies=[Depends(_limit_extract)],
)
async def extract_recipe(
    payload: ExtractRequest,
    x_gemini_api_key: str | None = Header(default=None, alias="X-Gemini-Api-Key"),
) -> RecipeSchema:
    """Extrae una receta desde YouTube/Instagram/TikTok/Facebook o cualquier blog web (usando JSON-LD sin gastar cuota de Gemini cuando está disponible)."""
    video_platform = detect_platform(payload.url)
    if video_platform is None:
        safe_web_url = validate_web_recipe_url(payload.url)
        if safe_web_url is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    "URL no soportada o no permitida. Ingresa un enlace público "
                    "http(s) de YouTube, Instagram, TikTok, Facebook o un blog de recetas."
                ),
            )

        try:
            html_text = await asyncio.to_thread(fetch_web_page_html, safe_web_url)
        except UnsupportedPlatformError as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=str(exc),
            ) from exc
        except VideoExtractionError as exc:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=str(exc),
            ) from exc

        # 1) Fast path: structured schema.org JSON-LD Recipe -> zero Gemini quota spent!
        jsonld_recipe = parse_jsonld_recipe_from_html(
            html_text,
            source_url=safe_web_url,
        )
        if jsonld_recipe is not None:
            return jsonld_recipe

        # 2) Fallback: clean main page text + BYOK Gemini structuring.
        user_api_key = _require_gemini_api_key(x_gemini_api_key)
        web_metadata = extract_web_page_metadata(safe_web_url, html_text)
        if not web_metadata.has_meaningful_text:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=(
                    "No pudimos extraer suficiente texto de esta página web "
                    "para identificar una receta."
                ),
            )
        try:
            return await asyncio.to_thread(
                parse_recipe_with_gemini,
                web_metadata,
                api_key=user_api_key,
            )
        except NotARecipeError as exc:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=str(exc),
            ) from exc
        except (MissingApiKeyError, InvalidApiKeyError) as exc:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail=str(exc),
            ) from exc
        except AIServiceBusyError as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=str(exc),
            ) from exc
        except AIParserError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=str(exc),
            ) from exc

    # Video platform flow (YouTube, Instagram, TikTok, Facebook).
    user_api_key = _require_gemini_api_key(x_gemini_api_key)

    try:
        metadata = await asyncio.to_thread(extract_video_content, payload.url)
    except UnsupportedPlatformError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc
    except VideoExtractionError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc

    if not metadata.has_meaningful_text:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=(
                "No pudimos extraer suficiente texto (descripción o subtítulos) "
                "de este video para identificar una receta."
            ),
        )

    try:
        return await asyncio.to_thread(
            parse_recipe_with_gemini,
            metadata,
            api_key=user_api_key,
        )
    except NotARecipeError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    except (MissingApiKeyError, InvalidApiKeyError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
    except AIServiceBusyError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except AIParserError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc


@app.post(
    "/translate",
    response_model=RecipeSchema,
    tags=["Recetas (Legacy)"],
    summary="[Deprecated] Traducir receta — migrado al cliente Flutter (GeminiClient BYOK en v2.2+)",
    deprecated=True,
    dependencies=[Depends(_limit_ai)],
)
async def translate_recipe(
    recipe: RecipeSchema,
    x_gemini_api_key: str | None = Header(default=None, alias="X-Gemini-Api-Key"),
) -> RecipeSchema:
    """Endpoint heredado para compatibilidad con APKs < v2.2.0; en v2.2+ se ejecuta en el cliente con GeminiClient."""
    user_api_key = _require_gemini_api_key(x_gemini_api_key)

    try:
        return await asyncio.to_thread(
            translate_recipe_with_gemini,
            recipe,
            api_key=user_api_key,
        )
    except (MissingApiKeyError, InvalidApiKeyError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
    except AIServiceBusyError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except AIParserError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc


@app.post(
    "/generate",
    response_model=RecipeSchema,
    tags=["Recetas (Legacy)"],
    summary="[Deprecated] Generar receta — migrado al cliente Flutter (GeminiClient BYOK en v2.2+)",
    deprecated=True,
    dependencies=[Depends(_limit_ai)],
)
async def generate_recipe(
    payload: GenerateRequest,
    x_gemini_api_key: str | None = Header(default=None, alias="X-Gemini-Api-Key"),
) -> RecipeSchema:
    """Endpoint heredado para compatibilidad con APKs < v2.2.0; en v2.2+ se ejecuta en el cliente con GeminiClient."""
    user_api_key = _require_gemini_api_key(x_gemini_api_key)

    cached = generated_recipe_cache.get(
        payload.query,
        pantry_ingredients=payload.pantryIngredients,
        lang=payload.lang,
    )
    if cached is not None:
        return cached

    try:
        generated = await asyncio.to_thread(
            generate_recipe_with_gemini,
            payload.query,
            payload.pantryIngredients,
            lang=payload.lang,
            api_key=user_api_key,
        )
    except NotARecipeError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    except (MissingApiKeyError, InvalidApiKeyError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
    except AIServiceBusyError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except AIParserError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    generated_recipe_cache.put(
        payload.query,
        generated,
        pantry_ingredients=payload.pantryIngredients,
        lang=payload.lang,
    )
    return generated


@app.post(
    "/suggest",
    response_model=SuggestResponse,
    tags=["Recetas (Legacy)"],
    summary="[Deprecated] Sugerir 5 recetas — migrado al cliente Flutter (GeminiClient BYOK en v2.2+)",
    deprecated=True,
    dependencies=[Depends(_limit_ai)],
)
async def suggest_recipes(
    payload: SuggestRequest,
    x_gemini_api_key: str | None = Header(default=None, alias="X-Gemini-Api-Key"),
) -> SuggestResponse:
    """Endpoint heredado para compatibilidad con APKs < v2.2.0; en v2.2+ se ejecuta en el cliente con GeminiClient."""
    user_api_key = _require_gemini_api_key(x_gemini_api_key)

    try:
        recipes = await asyncio.to_thread(
            suggest_recipes_with_gemini,
            query=payload.query,
            category=payload.category,
            diet_tags=payload.dietTags,
            pantry_ingredients=payload.pantryIngredients,
            exclude_titles=payload.excludeTitles,
            count=payload.count,
            lang=payload.lang,
            api_key=user_api_key,
        )
    except (MissingApiKeyError, InvalidApiKeyError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
    except AIServiceBusyError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except AIParserError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    return SuggestResponse(recipes=recipes)


@app.post(
    "/adapt",
    response_model=AdaptResponse,
    tags=["Recetas (Legacy)"],
    summary="[Deprecated] Adaptar receta por dieta — migrado al cliente Flutter (GeminiClient BYOK en v2.2+)",
    deprecated=True,
    dependencies=[Depends(_limit_ai)],
)
async def adapt_recipe(
    payload: AdaptRequest,
    x_gemini_api_key: str | None = Header(default=None, alias="X-Gemini-Api-Key"),
) -> AdaptResponse:
    """Endpoint heredado para compatibilidad con APKs < v2.2.0; en v2.2+ se ejecuta en el cliente con GeminiClient."""
    user_api_key = _require_gemini_api_key(x_gemini_api_key)

    cached = adapted_recipe_cache.get(
        recipe=payload.recipe,
        target_diet=payload.targetDiet,
        lang=payload.lang,
    )
    if cached is not None:
        return cached

    try:
        result = await asyncio.to_thread(
            adapt_recipe_with_gemini,
            payload.recipe,
            payload.targetDiet,
            lang=payload.lang,
            api_key=user_api_key,
        )
    except (MissingApiKeyError, InvalidApiKeyError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
    except AIServiceBusyError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except AIParserError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    adapted_recipe_cache.put(
        recipe=payload.recipe,
        target_diet=payload.targetDiet,
        response=result,
        lang=payload.lang,
    )
    return result

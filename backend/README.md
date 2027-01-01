# ChefLab Backend API

Microservicio en **FastAPI** desplegado en **Render** encargado de la **importación de recetas desde URLs (`POST /extract`)**: extrae metadatos y subtítulos de videos públicos de **YouTube, Instagram, TikTok y Facebook** usando `yt-dlp` (sin descargar el archivo de video) y analiza páginas web/blogs con **JSON-LD** (`@type: "Recipe"` sin cuota de Gemini) o fallback BYOK.

> **Arquitectura desde `v2.2.0`:** Todas las funciones puramente de IA (**generar/sugerir 5 recetas**, **adaptar por dieta**, **sustituir ingredientes**, **traducir recetas**, **OCR de fotos**, **asistente en Modo Cocina** y **planificador semanal IA**) ahora se ejecutan **100% en el cliente Flutter mediante `GeminiClient` (BYOK)** sin tocar Render. El backend en Render **solo es necesario para la importación desde URLs (`/extract`)** (y mantiene los endpoints antiguos marcados como `deprecated=True` para compatibilidad con APKs anteriores a `v2.2.0`).

## Modelo 100% BYOK (`X-Gemini-Api-Key`)

Este backend **no almacena ni requiere ninguna API key global de Gemini en el servidor**:

- Las peticiones a `/extract` (para videos o blogs sin JSON-LD), `/validate-key` y los endpoints legacy (`deprecated=True`) deben incluir la clave personal del usuario en el header HTTP **`X-Gemini-Api-Key`**.
- El servidor valida el formato básico del header **antes de responder (incluso cuando hay hit de caché)**, nunca registra ni persiste la clave, y aplica límites de tasa en memoria por IP (`429 Too Many Requests`).
- La única variable de entorno opcional en el servidor es **`UNSPLASH_ACCESS_KEY`** para adjuntar fotografías de Unsplash con atribución.

## Requisitos previos

- Python 3.10 o superior
- *(Opcional)* Una clave gratuita de Unsplash (`UNSPLASH_ACCESS_KEY`) para fotografías automáticas de recetas

## Instalación rápida en local

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate   # En Windows: .venv\Scripts\activate
pip install -r requirements.txt
```

Configura tus variables de entorno copiando `.env.example`:

```bash
cp .env.example .env
```

Edita `backend/.env` si deseas añadir `UNSPLASH_ACCESS_KEY`. (El archivo `.env` está ignorado en `.gitignore`.)

## Ejecutar el servidor

```bash
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

- Documentación interactiva Swagger UI: `http://localhost:8000/docs`
- Healthcheck: `http://localhost:8000/health`

> Si pruebas desde un emulador Android, apunta la app Flutter a `http://10.0.2.2:8000`. Desde un dispositivo físico en la misma red Wi-Fi, usa la IP local de tu PC (`http://<TU_IP>:8000`).

## Seguridad y caché

- **Protección SSRF real por DNS/IP y redirecciones (`extractor.py`):**
  - Valida esquema `http`/`https`, rechaza URLs con credenciales (`username`/`password` o `@` en `netloc`, ej. `http://youtube.com:80@example.org/x`) y resuelve el hostname con `socket.getaddrinfo` antes de cada petición HTTP externa, rechazando IPs privadas, loopback, link-local, multicast, no especificadas o reservadas (bloqueando casos como `127.0.0.1.nip.io` y `127.1`).
  - Usa `httpx` con `follow_redirects=False` y valida manualmente cada salto de redirección (máximo 5 saltos) con las mismas reglas de esquema, credenciales y DNS/IP antes de seguirlo.
- **Rate limiting resistente a spoofing (`rate_limiter.py`):** Limita solicitudes por IP de cliente en todos los endpoints de IA y scraping (excluyendo `/health`). `extract_client_ip` no confía ciegamente en el primer valor de `X-Forwarded-For`: si la conexión directa proviene de una IP pública usa el socket peer; detrás del proxy inverso de Render (socket privado/loopback) toma el último salto público confiable desde la derecha (configurable con `TRUSTED_PROXY_HOPS`).
- **CORS endurecido (`main.py`):** `CORSMiddleware` no habilita `allow_credentials=True` con orígenes comodín (`*`), ya que la autenticación BYOK usa únicamente el header `X-Gemini-Api-Key`.
- **Caché acotado con TTL y evicción LRU (`recipe_cache.py`):** Tanto `GeneratedRecipeCache` (aislado por búsqueda + idioma + SHA-256 de despensa) como `AdaptedRecipeCache` (SHA-256 de la receta completa + dieta + idioma) aplican un TTL de **7 días** (`RECIPE_CACHE_TTL_SECONDS`) y tope máximo de entradas con evicción **LRU** (`RECIPE_CACHE_MAX_ENTRIES`, por defecto `256`).
- **Validación estricta de esquemas (`schemas.py`):** Aplica límites máximos razonables en tiempos de preparación (`<= 600` min), cocción (`<= 1440` min), porciones (`1–24`), cantidades, macros y longitudes de texto/listas.

## Endpoints

### `GET /health`

Verifica que el servicio esté activo (sin autenticación ni rate limit):

```bash
curl http://localhost:8000/health
# {"status":"ok"}
```

### `POST /validate-key`

Valida el header `X-Gemini-Api-Key` contra Gemini sin almacenarlo:

```bash
curl -X POST http://localhost:8000/validate-key \
  -H "X-Gemini-Api-Key: <TU_CLAVE_DE_GOOGLE_AI_STUDIO>"
```

### `POST /extract`

Extrae una receta estructurada desde un video público de YouTube, Instagram, TikTok o Facebook:

```bash
curl -X POST http://localhost:8000/extract \
  -H "Content-Type: application/json" \
  -H "X-Gemini-Api-Key: <TU_CLAVE_DE_GOOGLE_AI_STUDIO>" \
  -d '{"url": "https://www.youtube.com/watch?v=..."}'
```

Respuestas esperadas:
- `200 OK`: JSON compatible con `Recipe.fromJson` en Flutter.
- `400 Bad Request`: URL inválida, con credenciales o de una plataforma no soportada.
- `401 Unauthorized`: Falta `X-Gemini-Api-Key` o el formato/clave no es válido.
- `422 Unprocessable Entity`: Video privado/no disponible o el contenido no corresponde a una receta clara.
- `429 Too Many Requests`: Límite temporal de solicitudes excedido.

### `POST /translate` *(Deprecated en `v2.2.0` — ejecutado en cliente Flutter)*

Mantenido únicamente por compatibilidad con APKs anteriores a `v2.2.0`. En `v2.2+`, la traducción ES ↔ EN corre directamente en `GeminiClient.translateRecipe` (BYOK, sin pasar por Render).

### `POST /generate` *(Deprecated en `v2.2.0` — ejecutado en cliente Flutter)*

Mantenido únicamente por compatibilidad con APKs anteriores a `v2.2.0`. En `v2.2+`, la generación corre directamente en `GeminiClient.generateRecipe` (BYOK, sin pasar por Render).

### `POST /suggest` *(Deprecated en `v2.2.0` — ejecutado en cliente Flutter)*

Mantenido únicamente por compatibilidad con APKs anteriores a `v2.2.0`. En `v2.2+`, las 5 variaciones por búsqueda y Pantry Rescue corren directamente en `GeminiClient.suggestRecipes` (BYOK, sin pasar por Render).

### `POST /adapt` *(Deprecated en `v2.2.0` — ejecutado en cliente Flutter)*

Mantenido únicamente por compatibilidad con APKs anteriores a `v2.2.0`. En `v2.2+`, la adaptación por dieta y la sustitución de ingredientes corren directamente en el cliente Flutter (BYOK, sin pasar por Render).

### Imágenes de Unsplash

Configura `UNSPLASH_ACCESS_KEY` en `backend/.env` para que `/generate` y `/suggest` adjunten fotos reales (`urls.regular`, ping a `download_location` y atribución con UTM) con caché local en `backend/cache/unsplash_cache.json`.

## Pruebas unitarias del backend

```bash
pytest backend/tests -v
```

## Despliegue en Render

El repositorio incluye `backend/Procfile` y `render.yaml` en la raíz del proyecto listos para **Render**.

- **Root Directory**: `backend`
- **Build Command**: `pip install -r requirements.txt`
- **Start Command**: `uvicorn main:app --host 0.0.0.0 --port $PORT`
- **Health Check Path**: `/health`
- **Environment Variables**: `UNSPLASH_ACCESS_KEY` (opcional, para fotos automáticas). **No** se configura `GEMINI_API_KEY` en Render porque el sistema es 100% BYOK.

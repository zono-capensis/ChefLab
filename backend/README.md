# ChefLab Backend API

Microservicio en **FastAPI** que extrae metadatos y subtítulos de videos públicos de **YouTube, Instagram, TikTok y Facebook** usando `yt-dlp` (sin descargar el archivo de video) y estructura, genera, sugiere, adapta o traduce recetas con **Google Gemini** compatible 1:1 con el modelo `Recipe` de la app Flutter **ChefLab**.

## Modelo 100% BYOK (`X-Gemini-Api-Key`)

Este backend **no almacena ni requiere ninguna API key global de Gemini en el servidor**:

- Cada petición a un endpoint de IA (`/extract`, `/translate`, `/generate`, `/suggest`, `/adapt`, `/validate-key`) debe incluir la clave personal del usuario en el header HTTP **`X-Gemini-Api-Key`**.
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

- **Protección SSRF en URLs (`extractor.py`):** Valida `urlparse(url).hostname` en minúsculas, exige esquema `http`/`https` y rechaza cualquier URL con credenciales (`username`/`password` o `@` en `netloc`, ej. `http://youtube.com:80@example.org/x`).
- **Aislamiento de caché en `/generate`:** La llave de caché incluye la consulta normalizada, el idioma y un hash SHA-256 de los `pantryIngredients` normalizados y ordenados para evitar mezclar recetas de distintos usuarios.
- **Protección contra envenenamiento de caché en `/adapt`:** La llave de caché incluye un hash SHA-256 de la receta completa normalizada junto con la dieta objetivo y el idioma.
- **Rate limiting en memoria (`rate_limiter.py`):** Limita solicitudes por IP de cliente en todos los endpoints de IA y scraping (excluyendo `/health`).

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

### `POST /translate`

Traduce una receta `Recipe` en JSON al español manteniendo números, unidades y macros:

```bash
curl -X POST http://localhost:8000/translate \
  -H "Content-Type: application/json" \
  -H "X-Gemini-Api-Key: <TU_CLAVE_DE_GOOGLE_AI_STUDIO>" \
  -d @receta.json
```

### `POST /generate`

Genera una receta estructurada en español o inglés con caché aislado por búsqueda + despensa + idioma:

```bash
curl -X POST http://localhost:8000/generate \
  -H "Content-Type: application/json" \
  -H "X-Gemini-Api-Key: <TU_CLAVE_DE_GOOGLE_AI_STUDIO>" \
  -d '{"query": "ajiaco", "pantryIngredients": ["pollo", "papa"], "lang": "es"}'
```

### `POST /suggest`

Genera hasta 5 variaciones distintas de la búsqueda activa (`query`) en una sola llamada a Gemini, evitando títulos ya mostrados (`excludeTitles`):

```bash
curl -X POST http://localhost:8000/suggest \
  -H "Content-Type: application/json" \
  -H "X-Gemini-Api-Key: <TU_CLAVE_DE_GOOGLE_AI_STUDIO>" \
  -d '{"query": "ceviche de chicharrón", "count": 5, "excludeTitles": [], "lang": "es"}'
```

### `POST /adapt`

Evalúa si una receta puede adaptarse culinariamente a una dieta (`keto`, `sin_azucar`, `vegetariana`, `vegana`, `alta_proteina`) con caché indexado por SHA-256 de la receta completa normalizada.

### Imágenes de Unsplash

Configura `UNSPLASH_ACCESS_KEY` en `backend/.env` para que `/generate` y `/suggest` adjunten fotos reales (`urls.regular`, ping a `download_location` y atribución con UTM) con caché local en `backend/cache/unsplash_cache.json`.

## Pruebas unitarias del backend

```bash
python3 -m unittest discover -s backend/tests -v
```

## Despliegue en Render

El repositorio incluye `backend/Procfile` y `render.yaml` en la raíz del proyecto listos para **Render**.

- **Root Directory**: `backend`
- **Build Command**: `pip install -r requirements.txt`
- **Start Command**: `uvicorn main:app --host 0.0.0.0 --port $PORT`
- **Health Check Path**: `/health`
- **Environment Variables**: `UNSPLASH_ACCESS_KEY` (opcional, para fotos automáticas). **No** se configura `GEMINI_API_KEY` en Render porque el sistema es 100% BYOK.

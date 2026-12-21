# ChefLab `v1.1.0`

A mobile recipe management and meal planning app built with **Flutter**, focused on Colombian, Latin American, and everyday cooking, backed by a lightweight **FastAPI** service powered by the **Gemini API** and **Unsplash API**.

---

## Overview & Key Features

- **Hybrid Recipe Catalog & Search:** Combines an offline-ready seed catalog of Colombian and Latin American recipes (JSON), live web search, and recipes imported from YouTube, Instagram, TikTok, and Facebook videos (including Android Share Intent support).
- **Combinable Meal & Diet Filters:** Search and combine filters in **Explore** by meal type (**`Breakfast`**, **`Lunch`**, **`Dinner`**, **`Sweet`**) and diet tags (**`Keto`**, **`Sugar-free`**, **`Vegetarian`**, **`Vegan`**, **`High protein`**).
- **AI Recipe Generation & Adaptation (Gemini):**
  - **Generate with ChefLab (`POST /generate`):** Always available while searching (both when there are zero matches and at the bottom of existing search results), returning recipes in the app's active language (`es` or `en`).
  - **Hybrid "Adapt recipe" (`POST /adapt`):** Evaluates culinary feasibility before modifying a recipe for a target diet. If feasible, it returns the adapted recipe with recalculated nutrition and a short note of changes; if not, it recommends browsing native recipes for that diet.
- **Scalable Nutrition Table (`Per serving` | `Per 100 g`):** Built into `RecipeDetailScreen` to recalculate calories and macronutrients in real time according to selected servings or per 100 g, alongside live **Cups/tbsp ↔ g/ml** unit conversion.
- **Real Food Photography via Unsplash API:** Uses direct hotlinks (`urls.regular`), triggers the required download endpoint (`download_location`), displays clickable attribution to the photographer and Unsplash in the app, and gracefully falls back to a warm gradient + category emoji placeholder when no photo is available.
- **EN / ES Localization (`flutter_localizations`):** Full English and Spanish UI with an in-app real-time language switcher (**System | Español | English**) in **Settings** (persisted in `SharedPreferences`; defaults to device locale and falls back to Spanish for non-`en`/`es` locales).
- **Offline Cooking Engine:** Dedicated **My Pantry** tab with categorized ingredients and emojis (powering *"With your ingredients"* vs *"More recipes to discover"* sections in Explore), step-by-step **Cooking Mode**, **Shopping List**, Spanish translation (`POST /translate`), and plain-text recipe sharing.

---

## Bring Your Own Key (BYOK) & Offline-First Behavior

**ChefLab does not ship with a shared Gemini API key on the backend.** AI-powered features (generating recipes, adapting diets, translating recipes, and importing from social videos) require your own free personal key from **Google AI Studio** ([aistudio.google.com/apikey](https://aistudio.google.com/apikey)):

- **Guided In-App Onboarding (No Raw `401` Errors):** Before issuing any AI request, ChefLab detects if a Gemini API key is missing and opens a friendly setup dialog explaining why it is needed (full privacy & zero cost), with a direct **Open Google AI Studio** button and an inline field to paste and save the key. Once saved, the requested action continues automatically. You can also manage, test, or delete your key at any time in **Settings → Gemini API Key**.
- **Device-Only Secure Storage:** Your API key is stored locally on your device using `flutter_secure_storage` (Android Keystore / iOS Keychain).
- **Per-Request Header, Never Stored Server-Side:** The app attaches your key via the `X-Gemini-Api-Key` HTTP header on every AI request. The backend requires this header on all Gemini endpoints and never writes it to files, caches, or logs.
- **Full Degraded / No-Key Mode:** ChefLab remains fully usable **without an API key** and **even when the Render backend is sleeping or offline**. You can browse the bundled Latam/Colombian catalog and local recipes, save/manage recipes in **My Recipes**, use **My Pantry**, **Cooking Mode**, **Shopping List**, nutrition/unit scaling, log meals to **MacroLab**, and receive incoming **`cheflab://recipes`** deep links from **FormLab** with zero backend dependency.

---

## Production Backend (FastAPI + Render)

The backend lives in [`backend/`](backend/) and is deployed on **Render**:

- **Public URL:** `https://chefia-iodb.onrender.com`
- **Health Check:** `GET https://chefia-iodb.onrender.com/health` → `{"status": "ok"}`

### Main Endpoints

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/health` | Verifies the service is running (`{"status": "ok"}`). |
| `POST` | `/extract` | Extracts video metadata/subtitles with `yt-dlp` and structures the recipe via Gemini. |
| `POST` | `/generate` | Generates a full recipe (`lang`: `"es"` or `"en"`) with an Unsplash photo and local caching. |
| `POST` | `/adapt` | Evaluates culinary feasibility and adapts a recipe to a target diet (`lang`: `"es"` or `"en"`) with caching. |
| `POST` | `/translate` | Translates English recipes into natural Spanish while preserving quantities, units, and macros. |
| `POST` | `/validate-key` | Validates a user-supplied `X-Gemini-Api-Key` directly against Gemini without storing it. |

### Production Notes & Environment Variables

- **Free-Tier Cold Start & Resilience:** On Render's free tier, the first request after an idle period may take **~30–50 seconds** while the service wakes up. The Flutter client uses 60–90 s HTTP timeouts, displays a reassuring *"AI service is waking up"* notice if a request takes more than a few seconds, and maps timeouts, connection failures, and HTTP `502/503/504` responses to a clear retryable status message while keeping all local/offline features accessible.
- **Automatic Production URL:** In release builds (and when upgrading from older local configurations), ChefLab automatically replaces any saved private/local IP with `https://chefia-iodb.onrender.com`. You can still override the URL in **Settings** for local debugging or tap **Reset** to return to production.
- **Required Render Environment Variables:**
  - `UNSPLASH_ACCESS_KEY` *(required for automatic recipe photos)* — Unsplash Developers Access Key.
  - `GEMINI_API_KEY` is **not** configured on the server; every client supplies its own key via `X-Gemini-Api-Key`.

---

## MacroLab Integration (Deep Link)

From the **Nutrition information** card in `RecipeDetailScreen`, tapping **"Log in MacroLab"** sends the currently displayed values (respecting scaled servings and the `Per serving` / `Per 100 g` toggle) directly to **MacroLab** using the URI scheme:

```text
macrolab://add-food?name=<title>&calories=<cal>&protein=<prot>&carbs=<carbs>&fat=<fat>&serving=<label>&weight=<weight>
```

Inside MacroLab, meals sent from ChefLab are pre-assigned to the **`"Comidas completas"`** category. If MacroLab is not installed on the device, ChefLab shows a brief snackbar notice.

---

## FormLab Integration (Incoming Deep Links)

ChefLab accepts incoming Deep Links from **FormLab** via the `cheflab://recipes` custom URI scheme (handled by `app_links` on both cold start and warm launch with `singleTop`):

```text
cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350
```

> **Note:** The incoming deep link scheme is **`cheflab://recipes`** (aligned with the `com.zonocapensis.cheflab` Android application ID alongside `com.zonocapensis.formlab` and `com.zonocapensis.macrolab`).

- `filter=high_protein`: navigates directly to **Explore** with the **High protein** diet filter active.
- `post_workout=true` & `kcal_burned=<n>`: displays a dismissible post-workout context banner (e.g., *"Post-workout: ~350 kcal burned"*).

### Testing with `adb`

With the app installed on a connected Android emulator or device:

```bash
adb shell am start -W -a android.intent.action.VIEW \
  -d "cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350" \
  com.zonocapensis.cheflab
```

---

## Local Development & Deployment

### 1. Local Backend (FastAPI)

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env        # Set UNSPLASH_ACCESS_KEY
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

See [`backend/README.md`](backend/README.md) for additional backend setup details.

### 2. Flutter App

```bash
flutter pub get
flutter gen-l10n
flutter run
```

By default, the app points to `https://chefia-iodb.onrender.com`. To target a local backend without changing Settings:

```bash
flutter run --dart-define=IMPORT_API_BASE_URL=http://10.0.2.2:8000
```

### 3. Android Release Signing & Build

ChefLab reads Android release signing credentials from `android/key.properties` (ignored by Git along with `*.jks` and `*.keystore`). If `android/key.properties` is not present locally, Gradle automatically falls back to `debug` signing so local builds keep working.

1. **Generate an upload keystore** (store it outside the repository and keep a secure backup):

   ```bash
   keytool -genkey -v -keystore ~/cheflab-upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. **Create `android/key.properties`** from [`android/key.properties.example`](android/key.properties.example):

   ```bash
   cp android/key.properties.example android/key.properties
   ```

   Then fill in `storePassword`, `keyPassword`, `keyAlias` (e.g. `upload`), and `storeFile` (e.g. `/home/<user>/cheflab-upload-keystore.jks`).

3. **Build signed release artifacts:**

   ```bash
   # Android App Bundle (Google Play)
   flutter build appbundle --release

   # Universal APK (direct installation/distribution)
   flutter build apk --release
   ```

### 4. Automatic Deployment on Render

The repository includes [`render.yaml`](render.yaml) and [`backend/Procfile`](backend/Procfile). Every push to **`main`** automatically triggers a fresh backend deployment on **Render**.

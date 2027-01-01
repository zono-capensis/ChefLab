<p align="center">
  <img src="assets/icon/app_icon.png" alt="ChefLab App Icon" width="112" height="112" />
</p>

<h1 align="center">ChefLab</h1>

<p align="center">
  <strong>Privacy-first, offline-resilient recipe manager, meal planner, and BYOK AI cooking assistant for Flutter &amp; Android.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/AI-BYOK%20Gemini-4285F4?style=flat-square&logo=googlegemini&logoColor=white" alt="BYOK Gemini" />
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Platform: Android" />
  <img src="https://img.shields.io/badge/Release-v2.2.0-C85A28?style=flat-square" alt="Release v2.2.0" />
  <img src="https://img.shields.io/github/actions/workflow/status/zono-capensis/ChefLab/ci.yml?branch=main&style=flat-square&label=CI" alt="GitHub Actions CI" />
  <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="License: MIT" />
</p>

<p align="center">
  <a href="https://github.com/zono-capensis/ChefLab/wiki">📚 Project Wiki</a> ·
  <a href="docs/wiki/Quick-Start-Tutorial.md">🚀 Quick-Start Tutorial</a> ·
  <a href="docs/wiki/Troubleshooting.md">🛠️ Troubleshooting</a>
</p>

---

## Overview

**ChefLab** (`v2.2.0`) is an open-source mobile recipe management, smart meal planning, and culinary assistant built with **Flutter**, focused on Colombian, Latin American, and everyday home cooking. It combines a fast offline-first local library with **100% client-side BYOK Google Gemini AI** (`GeminiClient`) and a lightweight **FastAPI** backend dedicated solely to URL recipe extraction (`yt-dlp` videos & web/blog JSON-LD).

Designed around two core principles:

- **Privacy-first BYOK (Bring Your Own Key):** ChefLab ships with **zero shared or hardcoded Gemini API keys**. You use your own free personal key from Google AI Studio, stored encrypted exclusively on your device (`flutter_secure_storage`) and never exported in JSON backups or persisted server-side.
- **Offline tolerance & graceful degradation:** Core kitchen workflows—browsing the bundled catalog, managing saved recipes, Cook Mode, dynamic portion scaling & unit conversion, weekly meal planning, consolidated shopping lists, local JSON backup/restore, Markdown sharing, and receiving ecosystem deep links—work completely offline with no API key and even if Render is asleep.

ChefLab is part of the **Lab** Android personal health suite alongside **FormLab** (`com.zonocapensis.formlab`) and **MacroLab** (`com.zonocapensis.macrolab`).

---

## Key Features (`v2.2.0`)

- **100% Client-Side BYOK AI via `GeminiClient` (`v2.2.0`)**
  - All AI recipe workflows—**5-variation search suggestions** (`suggestRecipes` / `generateRecipes`), **single-dish generation** (`generateRecipe`), **Pantry Rescue AI**, **diet adaptation** (`adaptRecipe`), **ingredient swap adaptation**, **ES ↔ EN recipe translation** (`translateRecipe`), **Photo/Screenshot OCR**, **Cook Mode Assistant**, and **AI Weekly Meal Planner**—now call Google's Gemini REST API **directly from the Flutter client** via the unified `GeminiClient` (`gemini-3.5-flash-lite`, configurable via `--dart-define=GEMINI_MODEL=...`).
  - Eliminates Render cold-start latency and server load for every AI action; all responses pass through `RecipeValidator.sanitize`, with automatic exponential-backoff retries on transient `429`/`5xx`/timeouts and guided onboarding to **Settings → Gemini API Key** when no key is configured.
  - The Render FastAPI backend is now **only needed for URL recipe imports (`POST /extract`)**; legacy AI routes (`/generate`, `/suggest`, `/adapt`, `/translate`) remain marked `deprecated=True` for backward compatibility with older APKs (`< v2.2.0`).
- **Ingredient Swap Adaptation & Save as New Version (`v2.1.0`)**
  - Inside **Recipe Detail → Adapt recipe**, switch to the new **"Swap ingredients" / "Sustituir ingredientes"** tab alongside existing diet adaptations.
  - Pick one or more ingredients from the current recipe (e.g. *beef*, *mushrooms*) and enter desired replacements (e.g. *pork*, *chicken*, *eggplant*).
  - Calls Google's Gemini API directly from Flutter via the unified **`GeminiClient` (100% BYOK, zero Render load)** to coherently update ingredient quantities, affected cooking steps, prep/cook times & food-safety doneness cues, differentiated title, and AI-estimated nutrition (clearly badged as **AI estimate**).
  - Opens an editable preview validated with **`RecipeValidator.sanitize`** offering two explicit actions: **Save as new version** (keeps the original recipe completely intact) or **Replace current recipe**.
- **Aisle-Grouped Shopping List (`v2.1.0`)**
  - The consolidated **Shopping List** automatically groups pending items by grocery store aisle (*Produce*, *Meat & Protein*, *Dairy & Eggs*, *Pantry & Grains*, *Condiments & Oils*, and *Other*) using a pure, deterministic offline ES/EN keyword classifier (`classifyShoppingAisle`).
  - Toggle anytime between **By aisle** and **Simple list** views while preserving check-off boxes, removal actions, and **My Pantry** cross-checking.
- **Security Hardening, Reliable Backup Restore & Unified Gemini Client (`v2.0.1`)**
  - **Real DNS/IP SSRF & Redirect Protection**: The FastAPI extractor resolves hostnames with `socket.getaddrinfo` before every outbound HTTP request (blocking private, loopback, link-local, multicast, and reserved IPs, including `127.0.0.1.nip.io` and `127.1`) and fetches via `httpx` with `follow_redirects=False`, validating each redirect hop (up to 5 hops).
  - **Backend Hardening**: Anti-spoofing client IP extraction for rate limiting behind Render's reverse proxy, CORS without `allow_credentials=True` on wildcard origins, 7-day TTL + LRU max-entries eviction on recipe caches, strict Pydantic upper bounds, and bounded dependency versions.
  - **Catalog Edit Backup Persistence**: `RecipesNotifier.restoreFromBackup` now persists user-edited overrides of bundled catalog recipes across both Merge and Replace restores and full app restarts.
  - **Unified Flutter `GeminiClient`**: Consolidates Photo OCR, Cook Mode Assistant, and AI Weekly Meal Planner onto a single `GeminiClient` defaulting to `gemini-3.5-flash-lite` (overridable via `--dart-define=GEMINI_MODEL=...`) with automatic transient retries and consistent error mapping.
- **Smart Pantry Rescue & AI Weekly Meal Planner (`v2.0.0`)**
  - **"Cook with my pantry" / "¿Qué puedo cocinar con esto?"** (in **My Pantry**, **Explore**, and **Meal Planner**): First ranks your saved and catalog recipes by the **highest percentage of ingredients already at home** (clearly displaying missing counts), and offers a 1-tap BYOK button to generate **5 pantry-focused AI recipes** minimizing extra shopping.
  - **AI Weekly Meal Planner**: Tap **"AI Weekly Plan" / "Generar semana con IA"** inside **Meal Planner** to choose optional diet filters, days, meal slots (`Breakfast`, `Lunch`, `Dinner`, `Snack`), pantry prioritization, and mixing with your saved recipes. Makes a **single client-side BYOK Gemini call**, validates every new recipe with `RecipeValidator.sanitize`, and opens an interactive **Preview** before merging or replacing your week.
- **GitHub Actions CI (`v2.0.0`)**
  - Automated workflow in [`.github/workflows/ci.yml`](.github/workflows/ci.yml) running `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, `flutter test`, Python syntax verification, and `pytest backend/tests` on every push and pull request to `main`.
- **Web & Blog Recipe Import — JSON-LD + BYOK Fallback (`v1.9.0`)**
  - Paste any public **recipe blog or website URL** (in addition to YouTube, Instagram, TikTok, and Facebook) in the **Import** tab—protected by strict SSRF hostname/credential validation.
  - **Zero-Quota Fast Path**: Fetches HTML with a short timeout and parses standard `<script type="application/ld+json">` (`@type: "Recipe"`) directly **without spending Gemini quota**.
  - **BYOK Fallback**: When a page lacks JSON-LD, strips scripts/styles/navigation to extract clean main text and structures the recipe using the user's personal `X-Gemini-Api-Key`, opening straight into the editable preview.
- **Strict AI Recipe Validation (`v1.9.0`)**
  - Every AI-generated or scraped recipe passes through a pure sanitizer (`RecipeValidator.sanitize`) enforcing `servings > 0`, bounded non-negative prep/cook times, non-empty deduplicated ingredients, non-empty steps, and non-negative nutrition—displaying a discreet **AI estimate** badge when nutritional values were estimated by AI.
- **Contextual Cook Mode Assistant (`v1.9.0`)**
  - Discreet **"Ask assistant" / "Preguntar al asistente"** modal sheet inside **Cook Mode** with 4 one-tap quick chips (*ingredient substitution*, *step technique*, *doneness check*, *texture fix*) and custom question input.
  - Calls Google's Gemini REST API **directly from the Flutter client (100% BYOK, zero Render load)** sending only the active recipe, its ingredients, and the current step—or showing a direct link to **Settings → Gemini API Key** when no key is configured.
- **Multi-Timer Notifications (`v1.8.0`)**
  - Run **multiple simultaneous labeled kitchen timers** in **Cook Mode** (both auto-detected step timers and custom timers like *"Rice"* + *"Sauce"* at the same time).
  - Anchored to real wall-clock **`endTime`** timestamps (`DateTime.now().add(duration)`) with lifecycle resync on app resume so countdowns stay accurate even after backgrounding or screen lock.
  - Schedules local alerts via **`flutter_local_notifications`** & **`timezone`** (`POST_NOTIFICATIONS` + safe Android alarm fallback) and automatically cancels notifications when a timer is paused, reset, or dismissed.
- **Cooking History & Personal Notes (`v1.8.0`)**
  - Tap **"I cooked this" / "Ya la cociné"** in recipe detail to log dates locally and track total cook count plus last-cooked date.
  - Add local **1–5 star ratings** and **personal kitchen notes** (e.g. *"use less salt"*, *"bake 5 min less"*) without mutating the original recipe.
- **Custom Recipe Collections (`v1.8.0`)**
  - Create custom local cookbooks (e.g. *"Favorites"*, *"Quick Lunches"*, *"Meal Prep"*) with emoji icons, assign or remove recipes from **Recipe Detail** or **My Recipes**, and filter **My Recipes** by collection.
  - Cooking history, personal notes/ratings, and custom collections are all included in **ChefLab JSON Backup/Restore** (`ExportService`).
- **Saved Recipe CRUD & Backend Security Hardening (`v1.7.2`)**
  - **Full Edit & Delete for Saved/Imported Recipes**: Edit any saved or imported recipe's title, description, category, servings, prep/cook times, ingredients, and steps—or delete it with a confirmation dialog—directly from **My Recipes** or **Recipe Detail**, persisted 100% locally.
  - **SSRF-Safe URL Validation**: Video URL checks validate lowercase `urlparse(url).hostname`, require `http`/`https`, and explicitly reject credentialed URLs (`username`/`password` or `@` in `netloc`).
  - **SHA-256 Cache Isolation & Rate Limiting**: `/adapt` hashes the full normalized recipe payload to prevent cache poisoning, `/generate` hashes sorted pantry ingredients to isolate user pantries, `X-Gemini-Api-Key` format is validated even on cache hits, and in-memory per-IP rate limiting protects all AI/scraping endpoints.
- **Pull-to-Refresh & Search-Focused 5 Rotating AI Recipes (`v1.7.1`)**
  - Pull down to refresh (`RefreshIndicator` with `AlwaysScrollableScrollPhysics`) on both **Explore** and **My Recipes**, even when few or no recipes are currently shown.
  - **Strict Search-Query Focus (No Off-Topic Random Suggestions)**: Hidden when the search bar is empty so Explore stays clean and saves Gemini free-tier quota. Whenever you search for a specific dish (e.g. `"ceviche de chicharrón"`), tapping **"Generate 5 AI recipes for '{query}'"** (empty state or footer card), **"Generate 5" / "Refresh 5"**, or pulling to refresh sends your exact `query` as a **mandatory constraint** to `POST /suggest` alongside active meal, diet, pantry, and language (`ES` / `EN`) filters—returning **5 distinct variations of that exact dish** in a single batch call.
  - **Per-Query Session Title Deduplication**: Tracks previously shown titles (`excludeTitles`, rolling window of up to 20 titles per active query) so every **"Refresh 5" / "Nuevas 5"** tap or pull-to-refresh returns 5 brand-new variations without repeats, and resets cleanly when you switch or clear your search.
  - **100% BYOK**: Powered by your personal `X-Gemini-Api-Key`, with guided onboarding and a compact **Settings → Gemini API Key** card when no key is configured.
- **Cook Mode (`v1.2.0`)**
  - Hands-busy, distraction-free step-by-step view with large typography, live `Step X of Y` progress, and oversized **Previous / Next** controls.
  - Automatic screen wake lock via **`wakelock_plus`** (`enable()` on enter, `disable()` on exit, plus an inline toggle).
  - Quick **Checkable Ingredients** sheet with scaled quantities and checkboxes synced back to recipe detail.
  - **Auto-Detected Step Timers**: Parses durations in Spanish (`minutos`, `min`, `segundos`, `seg`, `horas`, `h`) and English (`minutes`, `mins`, `seconds`, `secs`, `hours`, `hr`)—including ranges and compound times—into 1-tap countdowns with pause, reset, and visual/audio/haptic completion alerts.
- **Dynamic Portion Scaling & Unit Conversion (`v1.3.0`)**
  - Compact multiplier chips (**`0.5x`**, **`1x`**, **`2x`**, **`3x`**) alongside custom **`-` / `+`** serving controls recalculate ingredient quantities in real time with readable fraction formatting (`1/4`, `1/2`, `3/4`, `1 1/2`).
  - Instant **Cups ↔ Metric (`g`, `ml`, `°C`) ↔ Imperial (`oz`/`lb`, `cups`/`fl oz`, `°F`)** toggle in recipe detail (plus default preference in **Settings**), converting inline oven/cooking temperatures in preparation steps (e.g. `180°C` ↔ `350°F`).
  - Active scale and unit preferences automatically propagate into **Cook Mode**, **Shopping List**, **Markdown sharing**, **Meal Planner**, and **MacroLab** deep links.
- **Client-Side Photo / Screenshot OCR (`v1.4.0` — Gemini Vision BYOK)**
  - Scan cookbook pages, handwritten notes, or screenshots via **Camera** or **Gallery** (`image_picker`) directly from the **Import** tab.
  - **100% client-side BYOK:** Base64 `inline_data` is sent directly from the Flutter app to Google's **Gemini Vision REST API** with your personal key—**never uploaded through Render**, saving server RAM and bandwidth.
  - Respects the app's active language (`es` or `en`) and opens straight into the editable recipe preview.
- **Weekly Meal Planner & Consolidated Shopping List (`v1.5.0`)**
  - Organize **Monday–Sunday** across **Breakfast, Lunch, Dinner, and Snack** slots 100% locally/offline (`SharedPreferences`), with reusable saved weekly plan templates, move/rescale/remove actions, and an **Add to meal plan** button in recipe detail.
  - **Consolidated Shopping List**: Sums duplicate ingredients across the selected week or day range—normalizing compatible units (e.g. `200 g` + `300 g` chicken = `500 g`, `120 ml` + `240 ml` = `360 ml` / `1 1/2 cups`)—and automatically cross-checks **My Pantry** to badge or filter items you already have at home.
- **JSON Backup/Restore & Markdown Recipe Sharing (`v1.6.0`)**
  - **Settings → Data & Backup**: Export all saved recipes, weekly meal plans, saved plan templates, and **My Pantry** items into a versioned `.json` backup (`schemaVersion: 1`, `app: "ChefLab"`, `exportedAt`) via `share_plus`—excluding API keys.
  - Restore any exported `.json` backup via `file_picker` with strict schema validation and a confirmation dialog to **Merge** (deduplicating by ID) or **Replace**.
  - **Share as Markdown**: Tap **Share** on any recipe detail screen to export clean, portable **Markdown** (for Obsidian, Notion, WhatsApp, or notes) reflecting your active portion multiplier, Metric/Imperial units, converted temperatures, and scaled macros.
- **Hybrid Recipe Catalog, Video Import & BYOK AI**
  - Bundled Colombian/Latam seed catalog (`assets/recipes/latam_recipes.json`), combinable meal & diet filters (`Keto`, `Sugar-free`, `Vegetarian`, `Vegan`, `High protein`), and **My Pantry** ranking.
  - Video recipe extraction from **YouTube, Instagram, TikTok, and Facebook** (`POST /extract` + Android Share Intent), AI generation (`POST /generate`), hybrid culinary-feasibility diet adaptation (`POST /adapt`), Spanish translation (`POST /translate`), Unsplash photography with attribution, and guided in-app BYOK onboarding (no raw `401` errors).
- **Offline Fallback & EN / ES Localization**
  - Full **System | Español | English** real-time switcher (`flutter_localizations`) and Render free-tier cold-start resilience (60–90 s timeouts, waking-up status notice, retryable error states).

---

## Ecosystem Integration (Lab Suite Contract)

ChefLab interoperates directly with **FormLab** and **MacroLab** on Android via custom URI deep links—working **100% offline** and **without a Gemini API key**:

| Direction | Counterpart App | Package ID | Deep Link URI Contract | Behavior & Data Mapping |
| --- | --- | --- | --- | --- |
| **Incoming → ChefLab** | **FormLab** | `com.zonocapensis.formlab` | `cheflab://recipes?filter=<diet>&post_workout=<bool>&kcal_burned=<int>` | Opens ChefLab (`com.zonocapensis.cheflab`) on **Explore** (`singleTop` cold & warm launch), activates the matching diet filter (`high_protein`, `keto`, `sugar_free`, `vegetarian`, `vegan`), and displays a dismissible post-workout recovery banner (e.g. *"Post-workout: ~350 kcal burned"*). |
| **Outgoing ← ChefLab** | **MacroLab** | `com.zonocapensis.macrolab` | `macrolab://add-food?name=<title>&calories=<int>&protein=<num>&carbs=<num>&fat=<num>&serving=<label>&weight=<int>` | Triggered from **Nutrition information → Log in MacroLab**. Sends the exact displayed macros and gram weight—respecting active portion scaling (`0.5x`/`1x`/`2x`/`3x` or custom) and the `Per serving` / `Per 100 g` toggle—pre-categorized under **`"Comidas completas"`**. Shows a friendly notice if MacroLab is not installed. |

### Testing Ecosystem Deep Links (`adb`)

With ChefLab installed on a connected Android emulator or device:

```bash
adb shell am start -W -a android.intent.action.VIEW \
  -d "cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350" \
  com.zonocapensis.cheflab
```

---

## Getting Started

### Prerequisites

- **Flutter SDK** (`Dart ^3.14.3`) and **Android SDK** (`minSdk 26`).
- **Python 3.10+** *(optional, only needed if running the FastAPI backend locally)*.

### 1. Run the Flutter App

```bash
git clone https://github.com/zono-capensis/ChefLab.git
cd ChefLab
flutter pub get
flutter gen-l10n
flutter run
```

By default, the client points to the production Render backend (`https://chefia-iodb.onrender.com`). To target a local backend without modifying Settings:

```bash
flutter run --dart-define=IMPORT_API_BASE_URL=http://10.0.2.2:8000
```

### 2. Run the FastAPI Backend Locally *(Optional)*

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env        # Set UNSPLASH_ACCESS_KEY (optional for photos)
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

See [`backend/README.md`](backend/README.md) for backend details. Every push to `main` automatically deploys the backend on **Render** using [`render.yaml`](render.yaml) and [`backend/Procfile`](backend/Procfile).

#### Backend Endpoints

> **Note (`v2.2.0`):** Render is now **only required for URL recipe imports (`POST /extract`)**. All pure AI recipe operations run directly from the Flutter client via `GeminiClient` (100% BYOK).

| Method | Endpoint | Status | Purpose |
| --- | --- | --- | --- |
| `GET` | `/health` | Active | Service health check (`{"status": "ok"}`). |
| `POST` | `/extract` | Active | Extracts a recipe from YouTube/Instagram/TikTok/Facebook (`yt-dlp`) or any public web/blog URL (zero-quota JSON-LD `@type: "Recipe"` first, BYOK Gemini fallback). |
| `POST` | `/validate-key` | Active | Validates a user-supplied `X-Gemini-Api-Key` header without storing it. |
| `POST` | `/generate` | Deprecated | Legacy fallback for APKs `< v2.2.0`; runs client-side in `GeminiClient.generateRecipe`. |
| `POST` | `/suggest` | Deprecated | Legacy fallback for APKs `< v2.2.0`; runs client-side in `GeminiClient.suggestRecipes`. |
| `POST` | `/adapt` | Deprecated | Legacy fallback for APKs `< v2.2.0`; runs client-side in `GeminiClient.adaptRecipe`. |
| `POST` | `/translate` | Deprecated | Legacy fallback for APKs `< v2.2.0`; runs client-side in `GeminiClient.translateRecipe`. |

---

## Test Suite

Automated tests run on every push and pull request via [GitHub Actions CI](.github/workflows/ci.yml):

| Suite | Test Files | Tests Passing | Command | Coverage Highlights |
| --- | :---: | :---: | --- | --- |
| **Flutter (Unit & Widget)** | 24 | 128 | `flutter test` | `GeminiClient` BYOK workflows & retries, Ingredient Swap + Save as New Version, Aisle-Grouped Shopping List (ES/EN), Cook Mode & multi-timers, portion scaling & unit conversion, JSON backup/restore round-trip, `RecipeValidator`, Pantry Rescue, AI Weekly Planner, FormLab/MacroLab deep links, ES/EN localization. |
| **Backend (FastAPI / Python)** | 2 | 24 | `pytest backend/tests` | DNS/IP SSRF blocking (`127.0.0.1.nip.io`, `127.1`, private/reserved/multicast), `httpx` manual redirect validation, anti-spoofing rate-limit IP extraction, CORS hardening, TTL + LRU cache eviction, Pydantic bounds, JSON-LD parsing, deprecated route verification. |
| **Total** | **26** | **152** | `flutter analyze` · `flutter test` · `pytest` | Zero analyzer warnings (`flutter analyze`) and 100% passing suite. |

---

## Screenshots

Release screenshots will be published in [`docs/screenshots/`](docs/screenshots/) (Explore & Pantry Rescue, Ingredient Swap Preview, Cook Mode Multi-Timers, and Aisle-Grouped Shopping List) once captured from a production build.

---

## BYOK Setup

AI features require your own free **Google AI Studio** API key—no secrets are hardcoded in the repository or stored on the backend server.

1. Visit **[aistudio.google.com/apikey](https://aistudio.google.com/apikey)** and create a free Gemini API key.
2. Open **ChefLab** and either:
   - Trigger any AI action (**Video Import**, **Photo OCR**, **Generate**, **Adapt**, or **Translate**) to open the guided **BYOK Onboarding Dialog**, paste your key, and tap **Save & continue**; or
   - Navigate to **Settings → Gemini API Key**, paste your key (`AIza...`), tap **Save**, and optionally tap **Test**.
3. Your key is encrypted locally via `flutter_secure_storage` (Android Keystore / iOS Keychain) and is never written to JSON backups or backend storage.

---

## Release Signing

Android release signing reads credentials from `android/key.properties` (excluded from Git alongside `*.jks` and `*.keystore`). When `android/key.properties` is absent, Gradle automatically falls back to `debug` signing so local builds keep working without secrets.

1. **Generate an upload keystore** (store it outside this repository and keep a secure backup):

   ```bash
   keytool -genkey -v -keystore ~/cheflab-upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. **Create `android/key.properties`** from [`android/key.properties.example`](android/key.properties.example):

   ```bash
   cp android/key.properties.example android/key.properties
   ```

   Fill in `storePassword`, `keyPassword`, `keyAlias` (e.g. `upload`), and `storeFile` (e.g. `/home/<user>/cheflab-upload-keystore.jks`).

3. **Build release artifacts:**

   ```bash
   # Android App Bundle (Google Play)
   flutter build appbundle --release

   # Universal APK (direct distribution)
   flutter build apk --release
   ```

---

## Documentation & Wiki

For step-by-step walkthroughs, ecosystem guides, and backend/BYOK troubleshooting, visit the **[ChefLab GitHub Wiki](https://github.com/zono-capensis/ChefLab/wiki)**:

- **[Home](docs/wiki/Home.md)** — Purpose of ChefLab and Lab ecosystem architecture.
- **[Quick-Start Tutorial](docs/wiki/Quick-Start-Tutorial.md)** — Offline recipes, BYOK Gemini key setup, and testing `cheflab://recipes`.
- **[Troubleshooting](docs/wiki/Troubleshooting.md)** — Render cold starts, missing/invalid API keys, and deep link checks.

---

## License

ChefLab is open-source software licensed under the **[MIT License](LICENSE)**.

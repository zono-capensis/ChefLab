<p align="center">
  <img src="assets/icon/app_icon.png" alt="ChefLab App Icon" width="112" height="112" />
</p>

<h1 align="center">ChefLab</h1>

<p align="center">
  <strong>Privacy-first, offline-resilient recipe manager and AI cooking assistant for Flutter &amp; Android.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/AI-BYOK%20Gemini-4285F4?style=flat-square&logo=googlegemini&logoColor=white" alt="BYOK Gemini" />
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Platform: Android" />
  <img src="https://img.shields.io/badge/Release-v1.5.0-C85A28?style=flat-square" alt="Release v1.5.0" />
</p>

<p align="center">
  <a href="https://github.com/zono-capensis/ChefLab/wiki">📚 Project Wiki</a> ·
  <a href="docs/wiki/Quick-Start-Tutorial.md">🚀 Quick-Start Tutorial</a> ·
  <a href="docs/wiki/Troubleshooting.md">🛠️ Troubleshooting</a>
</p>

---

## Overview

**ChefLab** is an open-source mobile recipe management and culinary assistant built with **Flutter**, focused on Colombian, Latin American, and everyday home cooking. It combines a fast offline-first local recipe library with optional AI capabilities powered by a lightweight **FastAPI** backend, **Google Gemini**, and **Unsplash**.

Designed around two core principles:

- **Privacy-first BYOK (Bring Your Own Key):** ChefLab ships with **zero shared or hardcoded Gemini API keys**. You use your own free personal key from Google AI Studio, stored encrypted exclusively on your device and sent per request over HTTPS without ever being persisted server-side.
- **Offline tolerance & graceful degradation:** Core cooking workflows—browsing the bundled recipe catalog, managing saved recipes, tracking your pantry, scaling servings and macros, running Cooking Mode, and receiving ecosystem deep links—work completely offline, even with no API key configured or while the Render backend is asleep.

ChefLab is part of the **Lab** personal health ecosystem alongside **FormLab** (`com.zonocapensis.formlab`) and **MacroLab** (`com.zonocapensis.macrolab`).

---

## Key Features

- **Weekly Meal Planner & Consolidated Shopping List (`v1.5.0`)**
  - Plan **Monday–Sunday** meals across **Breakfast, Lunch, Dinner, and Snack** slots 100% locally/offline (`SharedPreferences`), including reusable saved weekly plan templates.
  - Add recipes from **My Recipes** or directly from any recipe detail screen (**Add to meal plan**), preserving custom portion scaling (`0.5x`, `1x`, `2x`, `3x`), with quick move, rescale, and remove actions.
  - **Consolidated Shopping List**: Automatically groups and sums duplicate ingredients across the selected week or day range—normalizing compatible units (e.g. `200 g` + `300 g` chicken = `500 g`, `120 ml` + `240 ml` = `360 ml` / `1 1/2 cups`)—and cross-checks against **My Pantry** so items you already have at home can be highlighted or filtered out.
- **Photo / Screenshot Recipe OCR (`v1.4.0` — Client-Side Gemini Vision via BYOK)**
  - Capture a cookbook page, handwritten note, or recipe screenshot using **Camera** or **Gallery** (`image_picker`) right from the **Import** tab.
  - **100% client-side BYOK:** Images are base64-encoded (`inline_data`) and sent directly from the Flutter app to the **Gemini Vision REST API** using your personal Google AI Studio key—**never uploaded through Render**, saving server RAM, latency, and bandwidth.
  - Respects the app's active language (`es` or `en`) and opens directly into the editable recipe preview so you can tweak ingredients, servings, and nutrition before saving locally.
- **Dynamic Portion Scaling & Unit Conversion (`v1.3.0`)**
  - Compact multiplier chips (**`0.5x`**, **`1x`**, **`2x`**, **`3x`**) alongside custom **`-` / `+`** serving controls recalculate ingredient quantities in real time with readable fraction formatting (`1/4`, `1/2`, `3/4`, `1 1/2`).
  - Instant **Cups ↔ Metric (`g`, `ml`, `°C`) ↔ Imperial (`oz`/`lb`, `cups`/`fl oz`, `°F`)** toggle in recipe detail (plus default preference in **Settings**), including automatic oven/cooking temperature conversion inside preparation steps (e.g. `180°C` ↔ `350°F`).
  - Scaled portions, converted units, and scaled nutrition automatically propagate into **Cook Mode**, **Shopping List**, plain-text sharing, and **MacroLab** deep links.
- **Cook Mode (`v1.2.0`)**
  - Hands-busy, distraction-free step-by-step view with large typography, live `Step X of Y` progress, and oversized **Previous / Next** controls.
  - Keeps the screen awake automatically via **`wakelock_plus`** (`WakelockPlus.enable()` on enter, `WakelockPlus.disable()` on exit, plus an inline keep-screen-on toggle).
  - Quick **Checkable Ingredients** sheet with scaled quantities and checkboxes to cross off ingredients as you cook (synced with recipe detail).
  - **Auto-Detected Step Timers**: Automatically parses durations in Spanish (`minutos`, `min`, `segundos`, `seg`, `horas`, `h`) and English (`minutes`, `mins`, `seconds`, `secs`, `hours`, `hr`)—including ranges and compound times—and surfaces 1-tap countdown buttons with pause, reset, and visual/audio/haptic completion alerts.
- **Local Recipe Management**
  - Bundled offline-ready Colombian and Latin American seed catalog (`assets/recipes/latam_recipes.json`) plus persistent local saved recipes (**My Recipes**).
  - Combinable **Explore** filters by meal type (`Breakfast`, `Lunch`, `Dinner`, `Sweet`) and diet tags (`Keto`, `Sugar-free`, `Vegetarian`, `Vegan`, `High protein`).
  - **My Pantry** ingredient tracker (ranking *"With your ingredients"* ahead of *"More recipes to discover"*), **Shopping List**, real-time **Per serving / Per 100 g** nutrition table, live **Cups/tbsp ↔ g/ml** unit conversion, and plain-text recipe sharing.
- **Multimodal Recipe Import**
  - Extract structured recipes from **YouTube, Instagram, TikTok, and Facebook** links—or directly from Android's **Share Intent**—through the FastAPI + `yt-dlp` backend (`POST /extract`).
  - Editable recipe preview before saving and real food photography via the **Unsplash API** with clickable photographer attribution and warm category emoji fallbacks.
- **BYOK Gemini Integration**
  - **Generate with ChefLab (`POST /generate`)**: Create tailored recipes on demand in the app's active language (`es` or `en`).
  - **Hybrid Diet Adaptation (`POST /adapt`)**: Evaluates culinary feasibility before adapting a recipe to a target diet, recalculating macros and explaining changes—or recommending native recipes when adaptation would ruin the dish.
  - **Recipe Translation (`POST /translate`)**: Translates English recipes into natural Spanish while preserving quantities, units, and nutrition values.
  - Guided in-app onboarding dialog explains privacy and zero cost before issuing any AI request, avoiding raw `401 Unauthorized` errors.
- **Offline Fallback & Graceful Degradation**
  - All local and offline features stay accessible with **no Gemini API key** and **no backend connectivity**.
  - Tuned for Render's free-tier cold starts (~30–50 s) with 60–90 s HTTP timeouts, a reassuring *"AI service is waking up"* notice during slow responses, and clean retryable status messages for timeouts, network drops, and HTTP `502`/`503`/`504` responses.
- **Ecosystem Deep Link (`cheflab://recipes`)**
  - Accepts incoming deep links from **FormLab** on both cold start and warm launch (`singleTop`), e.g. `cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350`, opening **Explore** with the matching diet filter and a dismissible post-workout recovery banner.
  - Sends scaled nutrition data directly to **MacroLab** via `macrolab://add-food?...` under the `"Comidas completas"` category.
- **EN / ES Localization**
  - Full English and Spanish UI powered by `flutter_localizations`, with a real-time **System | Español | English** switcher in **Settings** (persisted in `SharedPreferences`; defaults to device locale and falls back to Spanish for other locales).

---

## Screenshots

| Explore & Local Recipes | Video Recipe Importer | BYOK Gemini Onboarding |
| :---: | :---: | :---: |
| ![Explore & Local Recipes](docs/screenshots/recipes.png) | ![Video Recipe Importer](docs/screenshots/import.png) | ![BYOK Gemini Onboarding](docs/screenshots/byok.png) |

---

## Getting Started

### Prerequisites

- **Flutter SDK** (`Dart ^3.14.3`) and **Android SDK** (Android `minSdk 26`).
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

| Method | Endpoint | Purpose |
| --- | --- | --- |
| `GET` | `/health` | Service health check (`{"status": "ok"}`). |
| `POST` | `/extract` | Extracts video metadata/subtitles (`yt-dlp`) and structures a recipe via Gemini. |
| `POST` | `/generate` | Generates a complete recipe (`lang`: `"es"` / `"en"`) with Unsplash photo and cache. |
| `POST` | `/adapt` | Checks culinary feasibility and adapts a recipe to a target diet. |
| `POST` | `/translate` | Translates English recipes into Spanish while preserving macros and units. |
| `POST` | `/validate-key` | Validates a user-supplied `X-Gemini-Api-Key` header without storing it. |

---

## BYOK Setup

AI features require your own free **Google AI Studio** API key—no secrets are hardcoded in the repository or stored on the backend server.

1. Visit **[aistudio.google.com/apikey](https://aistudio.google.com/apikey)** and create a free Gemini API key.
2. Open **ChefLab** and either:
   - Trigger any AI action (**Import**, **Generate**, **Adapt**, or **Translate**) to open the guided **BYOK Onboarding Dialog**, tap **Open Google AI Studio** if needed, paste your key, and tap **Save & continue**; or
   - Navigate to **Settings → Gemini API Key**, paste your key (`AIza...`), tap **Save**, and optionally tap **Test** to verify it.
3. Your key is encrypted locally via `flutter_secure_storage` (Android Keystore / iOS Keychain) and sent only in the `X-Gemini-Api-Key` header during AI requests.

> **No key yet?** You can still use local recipes, **My Recipes**, **My Pantry**, **Shopping List**, **Cooking Mode**, MacroLab logging, and `cheflab://recipes` deep links without configuring a key.

---

## Release Signing

Android release signing reads credentials from `android/key.properties` (excluded from Git alongside `*.jks` and `*.keystore`). When `android/key.properties` is absent, Gradle automatically falls back to `debug` signing so local builds continue to work without secrets.

1. **Generate an upload keystore** (store it outside this repository and keep an encrypted backup):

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

## Ecosystem Integration

ChefLab integrates seamlessly with the **Lab** Android health suite using custom URI deep links—working even offline and without a Gemini API key:

### MacroLab (`macrolab://add-food`)

From the **Nutrition information** card in any recipe detail view, tapping **Log in MacroLab** sends the currently displayed macros (respecting active `0.5x`/`1x`/`2x`/`3x` or custom serving scale and the `Per serving` / `Per 100 g` toggle) directly to **MacroLab** (`com.zonocapensis.macrolab`):

```text
macrolab://add-food?name=<title>&calories=<cal>&protein=<prot>&carbs=<carbs>&fat=<fat>&serving=<label>&weight=<weight>
```

Meals sent from ChefLab are pre-assigned to the **`"Comidas completas"`** category in MacroLab. If MacroLab is not installed on the device, ChefLab shows a brief snackbar notice.

### FormLab (`cheflab://recipes`)

ChefLab listens for incoming deep links from **FormLab** (`com.zonocapensis.formlab`) on both cold start and warm launch (`singleTop`) via `app_links`:

```text
cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350
```

- `filter=high_protein` *(also supports `keto`, `sugar_free`, `vegetarian`, `vegan`)*: navigates directly to **Explore** with the matching diet filter active.
- `post_workout=true` & `kcal_burned=<n>`: displays a dismissible post-workout recovery banner (e.g. *"Post-workout: ~350 kcal burned"*).

#### Testing Deep Links with `adb`

With ChefLab installed on a connected Android emulator or device:

```bash
adb shell am start -W -a android.intent.action.VIEW \
  -d "cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350" \
  com.zonocapensis.cheflab
```

---

## Documentation & Wiki

For step-by-step walkthroughs, ecosystem guides, and backend/BYOK troubleshooting, visit the **[ChefLab GitHub Wiki](https://github.com/zono-capensis/ChefLab/wiki)**:

- **[Home](docs/wiki/Home.md)** — Purpose of ChefLab and Lab ecosystem architecture.
- **[Quick-Start Tutorial](docs/wiki/Quick-Start-Tutorial.md)** — Offline recipes, BYOK Gemini key setup, and testing `cheflab://recipes`.
- **[Troubleshooting](docs/wiki/Troubleshooting.md)** — Render cold starts, missing/invalid API keys, and deep link checks.

# Quick-Start Tutorial

This guide walks you through three essential workflows in **ChefLab**:

1. Managing and cooking recipes completely **offline** (no API key needed).
2. Setting up your free **Google AI Studio** key (BYOK) for AI features.
3. Testing the **`cheflab://recipes`** ecosystem deep link from FormLab or `adb`.

---

## 1. Manage Local Recipes Offline

ChefLab works out of the box without an internet connection or a Gemini API key:

1. **Explore the bundled catalog:** Open the **Explore** tab to browse Colombian, Latin American, and everyday recipes. Combine meal-type chips (`Breakfast`, `Lunch`, `Dinner`, `Sweet`) with diet filters (`Keto`, `Sugar-free`, `Vegetarian`, `Vegan`, `High protein`).
2. **Save favorites locally:** Tap the bookmark icon on any recipe card or detail screen to store it in **My Recipes**. Saved recipes persist locally on your device.
3. **Match what you have at home:** Open **My Pantry**, select the ingredients in your kitchen (or add custom ones), and return to **Explore**—ChefLab automatically separates matching dishes into **"With your ingredients"** sorted by match count.
4. **Scale, shop, and cook:**
   - Inside any recipe, adjust **Servings**, switch between **Cups/tbsp** and **g/ml**, and toggle the nutrition card between **Per serving** and **Per 100 g**.
   - Tap **Add to shopping list** to queue only the ingredients missing from **My Pantry**.
   - Tap **Cooking Mode** for a full-screen, step-by-step view that keeps your screen awake while cooking.

---

## 2. Configure Your Google AI Studio API Key (BYOK)

AI features (**Video Import**, **Generate with ChefLab**, **Adapt recipe**, and **Translate to Spanish**) use your personal Gemini key so your usage stays private and free of shared rate limits.

### Step A — Create a Free Key

1. Open **[aistudio.google.com/apikey](https://aistudio.google.com/apikey)** in your browser and sign in with your Google account.
2. Click **Create API key**, select or create a Google Cloud project if prompted, and copy the generated key (starts with `AIza...`).

### Step B — Save It Securely in ChefLab

You have two ways to configure the key:

- **Option 1 — Guided Onboarding Dialog (recommended):**
  1. Tap any AI feature (for example, paste a video link in **Import** and tap **Import recipe**, or tap **Generate recipe with ChefLab** in **Explore**).
  2. ChefLab detects that no key is saved yet and displays the **Set up your free Gemini key** dialog (no raw `401` error).
  3. Paste your key into the field (or tap the clipboard paste icon) and press **Save & continue**.
  4. Your key is stored encrypted on your device (`flutter_secure_storage`), and your requested AI action continues automatically.
- **Option 2 — Settings Screen:**
  1. Open **Settings → Gemini API Key**.
  2. Paste your key into the **Google AI Studio key** field and tap **Save**.
  3. Tap **Test** to validate the key against the backend (`/validate-key`).

> **Privacy note:** ChefLab never commits keys to Git and never writes your key to backend files, caches, or logs. You can remove your key at any time from **Settings → Delete**.

---

## 3. Test the `cheflab://recipes` Deep Link

ChefLab listens for incoming deep links from **FormLab** using the `cheflab://recipes` custom URI scheme—even when **offline** or **without a Gemini API key**.

### Supported Query Parameters

| Parameter | Example | Effect in ChefLab |
| --- | --- | --- |
| `filter` | `high_protein`, `keto`, `sugar_free`, `vegetarian`, `vegan` | Activates the corresponding diet filter in **Explore**. |
| `post_workout` | `true` or `1` | Displays a dismissible post-workout recovery banner at the top of **Explore**. |
| `kcal_burned` | `350` | Displays estimated calories burned inside the recovery banner (e.g. *"Post-workout: ~350 kcal burned"*). |

### Test via `adb`

With ChefLab installed on a connected Android emulator or physical device, run:

```bash
adb shell am start -W -a android.intent.action.VIEW \
  -d "cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350" \
  com.zonocapensis.cheflab
```

**Expected result:**

- ChefLab opens directly on the **Explore** tab (both on cold start and warm launch).
- The **💪 High protein** filter chip is automatically selected.
- The dismissible banner **"Post-workout: ~350 kcal burned"** appears above the filtered local/catalog recipes.

### Bonus: Test Outgoing MacroLab Logging

Open any recipe detail screen, scroll to **Nutrition information**, choose **Per serving** or **Per 100 g**, and tap **Log in MacroLab**. ChefLab sends the displayed macros to MacroLab via `macrolab://add-food?...` (or shows a friendly snackbar if MacroLab is not installed).

---

Next: [Troubleshooting](Troubleshooting) · Back to [Home](Home)

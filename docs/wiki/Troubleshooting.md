# Troubleshooting

This page covers the most common issues when using **ChefLab**'s Render backend, BYOK Gemini API keys, and ecosystem deep links.

---

## 1. "The AI service is unavailable or waking up" (Render Cold Start)

### Why this happens

ChefLab's public FastAPI backend (`https://chefia-iodb.onrender.com`) runs on **Render's free tier**, which spins down after a period of inactivity. The first AI request after an idle period typically takes **30–50 seconds** while the container boots up. During warm-up, Render may also briefly return `502`, `503`, or `504` responses.

### What to do

1. **Wait a few seconds and tap Retry:** While a request is taking longer than ~6 seconds, ChefLab displays a reassuring status hint (*"The AI service is waking up..."*) and keeps a 60–90 second timeout so most cold starts succeed on the first try.
2. **Verify backend health manually:**
   - Open **Settings → Import server → Test**, or visit [`https://chefia-iodb.onrender.com/health`](https://chefia-iodb.onrender.com/health) in a browser. A healthy backend returns `{"status": "ok"}`.
3. **Keep using ChefLab offline:** Even if Render is waking up or completely unreachable, you can continue browsing the bundled recipe catalog, managing **My Recipes**, using **My Pantry**, **Cooking Mode**, **Shopping List**, and receiving `cheflab://recipes` deep links without interruption.

---

## 2. No Gemini API Key Configured

### Symptoms

- Trying to **Import** a social video, **Generate** a recipe with AI, **Adapt** a diet, or **Translate** a recipe opens the **Set up your free Gemini key** dialog (or shows a non-blocking banner in **Import**).

### What to do

1. Tap **Open Google AI Studio** inside the onboarding dialog (or visit [aistudio.google.com/apikey](https://aistudio.google.com/apikey)) and create a free personal key.
2. Paste the key in the dialog and tap **Save & continue**—your pending AI action resumes immediately.
3. If you prefer not to configure a key right now, tap **Not now**. All local/offline features remain fully functional without a key.

---

## 3. Invalid, Expired, or Rate-Limited API Key

### Symptoms

- ChefLab asks you to update your Gemini key (*"Your Gemini API key is invalid or expired"*) or reports a temporary request limit.

### What to do

1. Check that you copied the full key (usually starts with `AIza...`) without extra text or missing characters.
2. Open **[aistudio.google.com/apikey](https://aistudio.google.com/apikey)** to confirm the key is active and has not been revoked or restricted.
3. In ChefLab, open **Settings → Gemini API Key**, paste the fresh key, tap **Save**, and tap **Test** to verify it.
4. If you hit Google AI Studio's free-tier rate limit, wait 30–60 seconds and try again.

---

## 4. Custom Local Backend URL Is Unreachable

### Symptoms

- AI requests fail immediately after testing against a local development server (e.g. `http://192.168.x.x:8000` or `http://10.0.2.2:8000`).

### What to do

1. Open **Settings → Import server** and tap **Reset** to restore the production URL (`https://chefia-iodb.onrender.com`).
2. If you intentionally want to use a local backend:
   - Ensure FastAPI is running with `--host 0.0.0.0 --port 8000`.
   - Use `http://10.0.2.2:8000` on an Android Emulator, or your computer's LAN IP (`http://192.168.x.x:8000`) on a physical phone connected to the same Wi-Fi network.
   - Tap **Test** in **Settings** to confirm `/health` responds with `{"status": "ok"}`.

---

## 5. `cheflab://recipes` Deep Link Does Not Open ChefLab

### What to check

1. Confirm ChefLab is installed under the `com.zonocapensis.cheflab` package ID:
   ```bash
   adb shell pm list packages | grep cheflab
   ```
2. Verify the exact scheme and host (`cheflab://recipes`, not `chefia://recipes`):
   ```bash
   adb shell am start -W -a android.intent.action.VIEW \
     -d "cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350" \
     com.zonocapensis.cheflab
   ```
3. If you previously installed an older `chef_ia` build, uninstall it so Android resolves the `cheflab://` intent cleanly to the current `ChefLab` package.

---

Back to [Home](Home) · See also [Quick-Start Tutorial](Quick-Start-Tutorial)

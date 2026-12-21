# Welcome to the ChefLab Wiki

**ChefLab** is an offline-resilient mobile recipe manager and privacy-first AI cooking assistant built with **Flutter** and backed by a lightweight **FastAPI** service. It focuses on Colombian, Latin American, and everyday cooking—giving you full control over your local recipe library while keeping AI optional and private via **Bring Your Own Key (BYOK)**.

---

## Purpose of ChefLab

- **Own your kitchen workflow offline:** Browse a bundled Colombian and Latin American recipe catalog, organize **My Recipes**, track ingredients in **My Pantry**, generate a **Shopping List**, scale servings/units/macros (`Per serving` | `Per 100 g`), and cook hands-free in **Cooking Mode**—with zero network or API key required.
- **Privacy-first AI on your terms:** When you want to import recipes from social videos, generate custom dishes, adapt recipes to a specific diet, or translate English recipes, ChefLab connects to **Google Gemini** using your own free personal key from Google AI Studio. Your key stays encrypted on your device and is never stored on the server.

---

## The Lab Ecosystem

ChefLab is designed to work standalone or seamlessly alongside its companion Android apps using custom URI deep links:

| App | Android Package ID | Role in the Ecosystem | Deep Link Integration |
| --- | --- | --- | --- |
| **ChefLab** | `com.zonocapensis.cheflab` | Recipe discovery, pantry matching, cooking mode, and BYOK AI cooking tools. | Receives `cheflab://recipes?...` from FormLab; sends meals to MacroLab. |
| **FormLab** | `com.zonocapensis.formlab` | Workout and training tracker. | Launches ChefLab post-workout recovery recipes via `cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=<n>`. |
| **MacroLab** | `com.zonocapensis.macrolab` | Nutrition and macronutrient logger. | Receives scaled recipe nutrition from ChefLab via `macrolab://add-food?...` under `"Comidas completas"`. |

---

## Wiki Pages

- **[Quick-Start Tutorial](Quick-Start-Tutorial)** — Step-by-step guide to managing local recipes offline, setting up your free Google AI Studio API key, and testing the `cheflab://recipes` deep link.
- **[Troubleshooting](Troubleshooting)** — Solutions for Render free-tier cold starts, missing or invalid Gemini API keys, and deep link testing issues.

---

## Quick Links

- [Main Repository (`zono-capensis/ChefLab`)](https://github.com/zono-capensis/ChefLab)
- [Google AI Studio (Create Free Gemini Key)](https://aistudio.google.com/apikey)
- [Production Backend Health Check](https://chefia-iodb.onrender.com/health)

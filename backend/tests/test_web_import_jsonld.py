from __future__ import annotations

import sys
import unittest
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from extractor import (  # noqa: E402
    extract_clean_web_text,
    parse_jsonld_recipe_from_html,
    validate_web_recipe_url,
)
from schemas import SourcePlatform  # noqa: E402


_SAMPLE_BLOG_JSONLD_HTML = """
<!doctype html>
<html>
<head>
  <title>Ajiaco Santafereño Casero - Mi Blog de Cocina</title>
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebPage",
        "name": "Ajiaco Santafereño"
      },
      {
        "@type": ["Recipe"],
        "name": "Ajiaco Santafereño Tradicional",
        "description": "Sopa colombiana clásica con tres papas, pollo y guascas.",
        "image": {
          "@type": "ImageObject",
          "url": "https://cdn.example.com/images/ajiaco.jpg"
        },
        "recipeYield": "4 porciones",
        "prepTime": "PT20M",
        "cookTime": "PT1H15M",
        "recipeCategory": "Almuerzo",
        "recipeCuisine": "Colombia",
        "recipeIngredient": [
          "500 g pechuga de pollo",
          "2 tazas de papa criolla",
          "1/2 taza de crema de leche (opcional)",
          "500 g pechuga de pollo"
        ],
        "recipeInstructions": [
          {
            "@type": "HowToSection",
            "name": "Cocción",
            "itemListElement": [
              {"@type": "HowToStep", "text": "1. Hierve el pollo con agua, cebolla larga y ajo durante 25 minutos."},
              {"@type": "HowToStep", "text": "Agrega las tres clases de papa y cocina hasta espesar."},
              {"@type": "HowToStep", "text": "Añade las guascas al final y sirve con alcaparras y crema."}
            ]
          }
        ],
        "nutrition": {
          "@type": "NutritionInformation",
          "calories": "480 kcal",
          "proteinContent": "36 g",
          "carbohydrateContent": "48 g",
          "fatContent": "14 g",
          "fiberContent": "6 g",
          "sugarContent": "3 g",
          "sodiumContent": "540 mg"
        }
      }
    ]
  }
  </script>
</head>
<body>
  <nav>Menu Home About</nav>
  <main><p>Contenido del blog</p></main>
  <footer>Copyright 2026</footer>
</body>
</html>
"""

_PLAIN_HTML_NO_JSONLD = """
<html>
<head>
  <title>Empanadas Vallunas Fáciles</title>
  <meta property="og:image" content="https://cdn.example.com/empanadas.jpg" />
  <style>.hidden { display: none; }</style>
</head>
<body>
  <header>Navegación principal</header>
  <script>console.log("ignore me");</script>
  <article>
    <h1>Empanadas Vallunas</h1>
    <p>Ingredientes: 2 tazas de masa de maíz, 300 g de carne desmechada y papa criolla.</p>
    <p>Preparación: Arma las empanadas y fríelas hasta dorar.</p>
  </article>
  <footer>Política de privacidad</footer>
</body>
</html>
"""


class WebImportJsonLdTests(unittest.TestCase):
    def test_parses_schema_org_jsonld_recipe_with_graph_and_sections(self) -> None:
        recipe = parse_jsonld_recipe_from_html(
            _SAMPLE_BLOG_JSONLD_HTML,
            source_url="https://miblogcocina.com/recetas/ajiaco",
        )

        self.assertIsNotNone(recipe)
        assert recipe is not None
        self.assertEqual(recipe.sourcePlatform, SourcePlatform.web)
        self.assertEqual(recipe.title, "Ajiaco Santafereño Tradicional")
        self.assertEqual(recipe.servings, 4)
        self.assertEqual(recipe.prepTimeMinutes, 20)
        self.assertEqual(recipe.cookTimeMinutes, 75)
        self.assertEqual(recipe.region, "Colombia")
        self.assertEqual(recipe.imageUrl, "https://cdn.example.com/images/ajiaco.jpg")
        self.assertFalse(recipe.nutritionEstimatedByAi)

        # Duplicate "500 g pechuga de pollo" was deduplicated -> 3 unique ingredients.
        self.assertEqual(len(recipe.ingredients), 3)
        self.assertEqual(recipe.ingredients[0].name, "pechuga de pollo")
        self.assertEqual(recipe.ingredients[0].metricAmount, 500.0)
        self.assertEqual(recipe.ingredients[0].metricUnit, "g")
        self.assertTrue(recipe.ingredients[2].optional)

        # Instructions extracted cleanly without leading "1. ".
        self.assertEqual(len(recipe.instructions), 3)
        self.assertTrue(recipe.instructions[0].startswith("Hierve el pollo"))

        # Structured nutrition parsed without negatives.
        self.assertEqual(recipe.nutrition.calories, 480)
        self.assertEqual(recipe.nutrition.proteinG, 36.0)
        self.assertEqual(recipe.nutrition.sodiumMg, 540)

    def test_returns_none_without_jsonld_and_extracts_clean_main_text(self) -> None:
        self.assertIsNone(
            parse_jsonld_recipe_from_html(
                _PLAIN_HTML_NO_JSONLD,
                source_url="https://blog.example.com/empanadas",
            )
        )

        title, clean_text, og_image = extract_clean_web_text(_PLAIN_HTML_NO_JSONLD)
        self.assertEqual(title, "Empanadas Vallunas Fáciles")
        self.assertEqual(og_image, "https://cdn.example.com/empanadas.jpg")
        self.assertIn("Empanadas Vallunas", clean_text)
        self.assertIn("carne desmechada", clean_text)
        self.assertNotIn("console.log", clean_text)
        self.assertNotIn("display: none", clean_text)
        self.assertNotIn("Navegación principal", clean_text)
        self.assertNotIn("Política de privacidad", clean_text)

    def test_validate_web_recipe_url_enforces_ssrf_protections(self) -> None:
        self.assertEqual(
            validate_web_recipe_url("https://myrecipeblog.com/tacos-al-pastor"),
            "https://myrecipeblog.com/tacos-al-pastor",
        )
        # SSRF bypasses & disallowed schemes must be rejected.
        self.assertIsNone(validate_web_recipe_url("http://youtube.com:80@example.org/x"))
        self.assertIsNone(validate_web_recipe_url("https://user:pass@myrecipeblog.com/r"))
        self.assertIsNone(validate_web_recipe_url("http://127.0.0.1:8000/secret"))
        self.assertIsNone(validate_web_recipe_url("http://169.254.169.254/latest/meta-data/"))
        self.assertIsNone(validate_web_recipe_url("http://localhost/recipe"))
        self.assertIsNone(validate_web_recipe_url("file:///etc/passwd"))
        self.assertIsNone(validate_web_recipe_url("ftp://recipes.example.com/a.html"))


if __name__ == "__main__":
    unittest.main()

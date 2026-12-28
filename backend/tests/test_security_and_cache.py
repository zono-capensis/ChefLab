from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from extractor import _is_safe_public_http_url, detect_platform  # noqa: E402
from rate_limiter import InMemoryRateLimiter  # noqa: E402
from recipe_cache import (  # noqa: E402
    AdaptedRecipeCache,
    GeneratedRecipeCache,
    hash_pantry_ingredients,
    hash_recipe_payload,
)
from schemas import (  # noqa: E402
    AdaptResponse,
    IngredientSchema,
    NutritionInfoSchema,
    RecipeSchema,
    SourcePlatform,
)


def _sample_recipe(
    *,
    recipe_id: str = "rec_001",
    title: str = "Arroz con Pollo",
    ingredient_name: str = "Pechuga de pollo",
    calories: int = 450,
) -> RecipeSchema:
    return RecipeSchema(
        id=recipe_id,
        title=title,
        description="Receta tradicional casera.",
        imageUrl="",
        sourceUrl="",
        sourcePlatform=SourcePlatform.manual,
        servings=2,
        prepTimeMinutes=15,
        cookTimeMinutes=25,
        category="Almuerzos",
        ingredients=[
            IngredientSchema(
                name=ingredient_name,
                amount=1.0,
                unit="taza",
                metricAmount=200.0,
                metricUnit="g",
            )
        ],
        instructions=["Cocina el pollo con el arroz a fuego lento 20 minutos."],
        nutrition=NutritionInfoSchema(
            calories=calories,
            proteinG=32.0,
            carbsG=45.0,
            fatG=12.0,
            fiberG=3.0,
            sugarG=2.0,
            sodiumMg=480.0,
        ),
    )


class DetectPlatformSecurityTests(unittest.TestCase):
    def test_accepts_valid_supported_platform_urls(self) -> None:
        self.assertEqual(
            detect_platform("https://www.youtube.com/watch?v=dQw4w9WgXcQ"),
            SourcePlatform.youtube,
        )
        self.assertEqual(
            detect_platform("https://m.youtube.com/shorts/abc123"),
            SourcePlatform.youtube,
        )
        self.assertEqual(
            detect_platform("https://youtu.be/abc123"),
            SourcePlatform.youtube,
        )
        self.assertEqual(
            detect_platform("https://www.instagram.com/reel/xyz/"),
            SourcePlatform.instagram,
        )
        self.assertEqual(
            detect_platform("https://vm.tiktok.com/ZM8abc/"),
            SourcePlatform.tiktok,
        )
        self.assertEqual(
            detect_platform("https://fb.watch/abc123/"),
            SourcePlatform.facebook,
        )

    def test_rejects_ssrf_userinfo_credential_bypass(self) -> None:
        # Critical SSRF bypass case: netloc.split(":")[0] would mistakenly read "youtube.com".
        self.assertIsNone(detect_platform("http://youtube.com:80@example.org/x"))
        self.assertIsNone(detect_platform("https://youtube.com@127.0.0.1/admin"))
        self.assertIsNone(detect_platform("https://user:pass@www.youtube.com/watch?v=1"))
        self.assertIsNone(detect_platform("https://user@instagram.com/reel/123"))

    def test_rejects_non_http_schemes_and_lookalike_hosts(self) -> None:
        self.assertIsNone(detect_platform("file:///etc/passwd"))
        self.assertIsNone(detect_platform("ftp://youtube.com/watch?v=1"))
        self.assertIsNone(detect_platform("gopher://127.0.0.1:6379/_INFO"))
        self.assertIsNone(detect_platform("javascript:alert(1)"))
        self.assertIsNone(detect_platform("https://evil-youtube.com/watch?v=1"))
        self.assertIsNone(detect_platform("https://youtube.com.evil.org/watch?v=1"))
        self.assertIsNone(detect_platform(""))

    def test_subtitle_url_guard_blocks_private_hosts_and_credentials(self) -> None:
        self.assertTrue(_is_safe_public_http_url("https://www.youtube.com/api/timedtext"))
        self.assertFalse(_is_safe_public_http_url("http://127.0.0.1:8000/secret"))
        self.assertFalse(_is_safe_public_http_url("http://169.254.169.254/latest/meta-data/"))
        self.assertFalse(_is_safe_public_http_url("http://localhost/internal"))
        self.assertFalse(_is_safe_public_http_url("http://youtube.com:80@example.org/x"))


class CacheKeyHardeningTests(unittest.TestCase):
    def test_generate_cache_key_isolates_pantry_and_is_order_invariant(self) -> None:
        key_empty = GeneratedRecipeCache.build_key("Ajiaco", pantry_ingredients=[], lang="es")
        key_user_a = GeneratedRecipeCache.build_key(
            "Ajiaco",
            pantry_ingredients=["Pollo", "Papa criolla"],
            lang="es",
        )
        key_user_a_reordered = GeneratedRecipeCache.build_key(
            "ajiaco",
            pantry_ingredients=["papa criolla", "POLLO", "pollo"],
            lang="es",
        )
        key_user_b = GeneratedRecipeCache.build_key(
            "Ajiaco",
            pantry_ingredients=["Tofu", "Espinaca"],
            lang="es",
        )
        key_en = GeneratedRecipeCache.build_key(
            "Ajiaco",
            pantry_ingredients=["Pollo", "Papa criolla"],
            lang="en",
        )

        self.assertEqual(key_user_a, key_user_a_reordered)
        self.assertNotEqual(key_empty, key_user_a)
        self.assertNotEqual(key_user_a, key_user_b)
        self.assertNotEqual(key_user_a, key_en)
        self.assertEqual(
            hash_pantry_ingredients(["Limón", "Aguacate"]),
            hash_pantry_ingredients(["aguacate", "limon"]),
        )

    def test_generate_cache_roundtrip_does_not_leak_across_pantries(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            cache = GeneratedRecipeCache(cache_path=Path(tmpdir) / "gen.json")
            recipe_a = _sample_recipe(recipe_id="gen_a", title="Ajiaco con Pollo")
            cache.put("ajiaco", recipe_a, pantry_ingredients=["pollo", "papa"], lang="es")

            hit = cache.get("Ajiaco", pantry_ingredients=["Papa", "Pollo"], lang="es")
            miss_other_pantry = cache.get("Ajiaco", pantry_ingredients=["tofu"], lang="es")
            miss_empty_pantry = cache.get("Ajiaco", pantry_ingredients=[], lang="es")

            self.assertIsNotNone(hit)
            assert hit is not None
            self.assertEqual(hit.id, "gen_a")
            self.assertIsNone(miss_other_pantry)
            self.assertIsNone(miss_empty_pantry)

    def test_adapt_cache_key_hashes_full_recipe_to_prevent_poisoning(self) -> None:
        recipe_original = _sample_recipe(
            recipe_id="same_id",
            title="Arroz con Pollo",
            ingredient_name="Pechuga de pollo",
            calories=450,
        )
        recipe_tampered = _sample_recipe(
            recipe_id="same_id",
            title="Arroz con Pollo",
            ingredient_name="Chicharrón y azúcar",
            calories=980,
        )
        recipe_whitespace_variant = _sample_recipe(
            recipe_id="same_id",
            title="  Arroz   con Pollo ",
            ingredient_name="Pechuga de pollo",
            calories=450,
        )

        key_orig = AdaptedRecipeCache.build_key(recipe_original, "keto", lang="es")
        key_tampered = AdaptedRecipeCache.build_key(recipe_tampered, "keto", lang="es")
        key_ws = AdaptedRecipeCache.build_key(recipe_whitespace_variant, "keto", lang="es")

        self.assertEqual(key_orig, key_ws)
        self.assertNotEqual(key_orig, key_tampered)
        self.assertEqual(len(hash_recipe_payload(recipe_original)), 64)

        with tempfile.TemporaryDirectory() as tmpdir:
            cache = AdaptedRecipeCache(cache_path=Path(tmpdir) / "adapt.json")
            resp = AdaptResponse(feasible=False, message="No viable.")
            cache.put(recipe=recipe_original, target_diet="keto", response=resp, lang="es")

            self.assertIsNotNone(
                cache.get(recipe=recipe_original, target_diet="keto", lang="es")
            )
            self.assertIsNone(
                cache.get(recipe=recipe_tampered, target_diet="keto", lang="es")
            )


class RateLimiterAndAuthValidationTests(unittest.TestCase):
    def test_in_memory_rate_limiter_enforces_quota_and_resets_after_window(self) -> None:
        limiter = InMemoryRateLimiter(max_requests=2, window_seconds=60.0)

        allowed1, retry1 = limiter.check("ai:10.0.0.1", now=100.0)
        allowed2, retry2 = limiter.check("ai:10.0.0.1", now=105.0)
        allowed3, retry3 = limiter.check("ai:10.0.0.1", now=110.0)
        # Different IP remains unaffected.
        allowed_other, _ = limiter.check("ai:10.0.0.2", now=110.0)
        # After 60s window expires from first hit (100.0 -> 161.0), request is allowed again.
        allowed_after, _ = limiter.check("ai:10.0.0.1", now=161.0)

        self.assertTrue(allowed1)
        self.assertEqual(retry1, 0)
        self.assertTrue(allowed2)
        self.assertEqual(retry2, 0)
        self.assertFalse(allowed3)
        self.assertGreaterEqual(retry3, 50)
        self.assertTrue(allowed_other)
        self.assertTrue(allowed_after)

    def test_api_key_format_validator_rejects_malformed_keys(self) -> None:
        from fastapi import HTTPException
        from main import _require_gemini_api_key

        valid_key = "AIzaSyDemoValidKey1234567890abcdef"
        self.assertEqual(_require_gemini_api_key(f"  {valid_key}  "), valid_key)

        for bad_key in [None, "", "   ", "short", "AIzaSy has spaces 1234567890", "AIzaSy\nheader_inject_1234567890"]:
            with self.assertRaises(HTTPException) as ctx:
                _require_gemini_api_key(bad_key)
            self.assertEqual(ctx.exception.status_code, 401)

    def test_rate_limit_dependency_raises_429_with_retry_after(self) -> None:
        from fastapi import HTTPException
        from rate_limiter import make_rate_limit_dependency

        limiter = InMemoryRateLimiter(max_requests=1, window_seconds=30.0)
        dep = make_rate_limit_dependency(limiter, bucket_name="extract")
        fake_request = SimpleNamespace(
            headers={"x-forwarded-for": "203.0.113.5, 10.0.0.1"},
            client=SimpleNamespace(host="127.0.0.1"),
        )

        dep(fake_request)  # First call succeeds
        with self.assertRaises(HTTPException) as ctx:
            dep(fake_request)
        self.assertEqual(ctx.exception.status_code, 429)
        self.assertIn("Retry-After", ctx.exception.headers or {})


if __name__ == "__main__":
    unittest.main()

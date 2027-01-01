from __future__ import annotations

import json
import socket
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

import httpx
from pydantic import ValidationError

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from extractor import (  # noqa: E402
    UnsupportedPlatformError,
    VideoExtractionError,
    _is_safe_public_http_url,
    detect_platform,
    fetch_web_page_html,
    validate_safe_request_url,
    validate_web_recipe_url,
)
from rate_limiter import InMemoryRateLimiter, extract_client_ip  # noqa: E402
from recipe_cache import (  # noqa: E402
    AdaptedRecipeCache,
    GeneratedRecipeCache,
    hash_pantry_ingredients,
    hash_recipe_payload,
)
from schemas import (  # noqa: E402
    AdaptResponse,
    ExtractRequest,
    IngredientSchema,
    NutritionInfoSchema,
    RecipeSchema,
    SourcePlatform,
)


def _fake_addrinfo(ip: str, port: int = 80) -> list[tuple]:
    family = socket.AF_INET6 if ":" in ip else socket.AF_INET
    sockaddr = (ip, port, 0, 0) if family == socket.AF_INET6 else (ip, port)
    return [(family, socket.SOCK_STREAM, 6, "", sockaddr)]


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
            sodiumMg=480,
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
        self.assertFalse(_is_safe_public_http_url("http://127.1/secret"))
        self.assertFalse(_is_safe_public_http_url("http://169.254.169.254/latest/meta-data/"))
        self.assertFalse(_is_safe_public_http_url("http://localhost/internal"))
        self.assertFalse(_is_safe_public_http_url("http://youtube.com:80@example.org/x"))


class RealSsrfDnsAndRedirectTests(unittest.TestCase):
    def test_blocks_nip_io_loopback_dns_resolution(self) -> None:
        def fake_getaddrinfo(host: str, port: int, *args, **kwargs):
            if host == "127.0.0.1.nip.io":
                return _fake_addrinfo("127.0.0.1", port)
            return _fake_addrinfo("93.184.216.34", port)

        with patch("extractor.socket.getaddrinfo", side_effect=fake_getaddrinfo):
            self.assertFalse(
                _is_safe_public_http_url("http://127.0.0.1.nip.io/recipe", resolve_dns=True)
            )
            self.assertIsNone(
                validate_web_recipe_url("http://127.0.0.1.nip.io/recipe", resolve_dns=True)
            )
            with self.assertRaises(UnsupportedPlatformError):
                validate_safe_request_url("http://127.0.0.1.nip.io/recipe")

            called_urls: list[str] = []

            def handler(request: httpx.Request) -> httpx.Response:
                called_urls.append(str(request.url))
                return httpx.Response(200, text="<html>secret</html>")

            with httpx.Client(transport=httpx.MockTransport(handler), follow_redirects=False) as client:
                with self.assertRaises(UnsupportedPlatformError):
                    fetch_web_page_html("http://127.0.0.1.nip.io/recipe", client=client)

            # Request must be blocked BEFORE any outbound HTTP call is made.
            self.assertEqual(called_urls, [])

    def test_blocks_shorthand_loopback_127_1_and_non_public_ips(self) -> None:
        blocked_urls = [
            "http://127.1/admin",
            "http://127.1:8080/internal",
            "http://10.0.0.1/secret",
            "http://172.16.0.1/secret",
            "http://192.168.1.1/secret",
            "http://169.254.169.254/latest/meta-data/",
            "http://224.0.0.1/multicast",
            "http://240.0.0.1/reserved",
            "http://[::1]/secret",
            "http://[::ffff:127.0.0.1]/secret",
            "http://0.0.0.0/secret",
        ]
        for url in blocked_urls:
            self.assertIsNone(validate_web_recipe_url(url), msg=f"Should reject {url}")
            with self.assertRaises(UnsupportedPlatformError, msg=f"Should reject {url}"):
                validate_safe_request_url(url)

    def test_blocks_dns_resolving_to_private_link_local_multicast_or_reserved(self) -> None:
        for ip in ("10.0.0.5", "172.16.10.2", "192.168.0.10", "169.254.169.254", "224.0.0.2", "240.0.0.5", "::1", "fe80::1"):
            with patch("extractor.socket.getaddrinfo", return_value=_fake_addrinfo(ip, 443)):
                with self.assertRaises(UnsupportedPlatformError, msg=f"Should block DNS -> {ip}"):
                    validate_safe_request_url("https://rebind.example.org/recipe")

    def test_blocks_redirects_to_private_ip_or_nip_io_before_following(self) -> None:
        dns_map = {
            "public-blog.example.com": "93.184.216.34",
            "127.0.0.1.nip.io": "127.0.0.1",
            "internal.example.org": "10.0.0.12",
        }

        def fake_getaddrinfo(host: str, port: int, *args, **kwargs):
            ip = dns_map.get(host, host)
            return _fake_addrinfo(ip, port)

        redirect_targets = [
            "http://127.0.0.1/admin",
            "http://127.1/admin",
            "http://169.254.169.254/latest/meta-data/",
            "http://127.0.0.1.nip.io/secret",
            "http://internal.example.org/internal",
            "https://user:pass@public-blog.example.com/ok",
            "file:///etc/passwd",
        ]

        for target in redirect_targets:
            visited: list[str] = []

            def handler(request: httpx.Request, redirect_to: str = target) -> httpx.Response:
                visited.append(str(request.url))
                return httpx.Response(302, headers={"Location": redirect_to})

            with patch("extractor.socket.getaddrinfo", side_effect=fake_getaddrinfo):
                with httpx.Client(transport=httpx.MockTransport(handler), follow_redirects=False) as client:
                    with self.assertRaises(UnsupportedPlatformError, msg=f"Redirect to {target} should be blocked"):
                        fetch_web_page_html("https://public-blog.example.com/start", client=client)

            self.assertEqual(visited, ["https://public-blog.example.com/start"])

    def test_follows_safe_public_redirects_and_enforces_hop_limit(self) -> None:
        def fake_getaddrinfo(host: str, port: int, *args, **kwargs):
            return _fake_addrinfo("93.184.216.34", port)

        visited: list[str] = []

        def ok_handler(request: httpx.Request) -> httpx.Response:
            visited.append(str(request.url))
            if request.url.path == "/old":
                return httpx.Response(301, headers={"Location": "/recipes/ajiaco"})
            return httpx.Response(200, text="<html><title>Ajiaco</title></html>")

        with patch("extractor.socket.getaddrinfo", side_effect=fake_getaddrinfo):
            with httpx.Client(transport=httpx.MockTransport(ok_handler), follow_redirects=False) as client:
                html_text = fetch_web_page_html("https://public-blog.example.com/old", client=client)

        self.assertIn("Ajiaco", html_text)
        self.assertEqual(
            visited,
            [
                "https://public-blog.example.com/old",
                "https://public-blog.example.com/recipes/ajiaco",
            ],
        )

        # Exceeding max_redirects must fail with VideoExtractionError.
        def loop_handler(request: httpx.Request) -> httpx.Response:
            return httpx.Response(302, headers={"Location": "https://public-blog.example.com/loop"})

        with patch("extractor.socket.getaddrinfo", side_effect=fake_getaddrinfo):
            with httpx.Client(transport=httpx.MockTransport(loop_handler), follow_redirects=False) as client:
                with self.assertRaises(VideoExtractionError):
                    fetch_web_page_html(
                        "https://public-blog.example.com/loop",
                        max_redirects=3,
                        client=client,
                    )


class CacheKeyAndEvictionTests(unittest.TestCase):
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

    def test_cache_enforces_ttl_and_lru_max_entries(self) -> None:
        now = [1_000.0]
        with tempfile.TemporaryDirectory() as tmpdir:
            cache_file = Path(tmpdir) / "gen_lru.json"
            cache = GeneratedRecipeCache(
                cache_path=cache_file,
                ttl_seconds=60.0,
                max_entries=2,
                time_fn=lambda: now[0],
            )
            cache.put("ajiaco", _sample_recipe(recipe_id="r1", title="Ajiaco"))
            cache.put("sancocho", _sample_recipe(recipe_id="r2", title="Sancocho"))

            # Touch "ajiaco" so "sancocho" becomes least-recently-used.
            self.assertIsNotNone(cache.get("ajiaco"))

            # Adding a 3rd entry evicts "sancocho", keeping "ajiaco" and "arepa".
            cache.put("arepa", _sample_recipe(recipe_id="r3", title="Arepa"))
            self.assertEqual(len(cache), 2)
            self.assertIsNone(cache.get("sancocho"))
            self.assertIsNotNone(cache.get("ajiaco"))
            self.assertIsNotNone(cache.get("arepa"))

            # Advance clock past TTL -> entries expire cleanly.
            now[0] += 61.0
            self.assertIsNone(cache.get("ajiaco"))
            self.assertIsNone(cache.get("arepa"))

    def test_cache_loads_legacy_unwrapped_json_entries(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            cache_file = Path(tmpdir) / "legacy.json"
            recipe = _sample_recipe(recipe_id="legacy_1", title="Ajiaco Legacy")
            key = GeneratedRecipeCache.build_key("ajiaco", lang="es")
            cache_file.write_text(
                json.dumps({key: recipe.model_dump(mode="json")}),
                encoding="utf-8",
            )
            cache = GeneratedRecipeCache(cache_path=cache_file, ttl_seconds=3600.0)
            loaded = cache.get("ajiaco", lang="es")
            self.assertIsNotNone(loaded)
            assert loaded is not None
            self.assertEqual(loaded.id, "legacy_1")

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


class RateLimiterCorsAndSchemaTests(unittest.TestCase):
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

    def test_extract_client_ip_blocks_spoofed_leftmost_x_forwarded_for(self) -> None:
        # Behind Render's private proxy: attacker spoofs leftmost XFF "1.2.3.4"; Render appends real client "203.0.113.5".
        behind_render = SimpleNamespace(
            headers={"x-forwarded-for": "1.2.3.4, 203.0.113.5"},
            client=SimpleNamespace(host="10.0.0.5"),
        )
        self.assertEqual(extract_client_ip(behind_render), "203.0.113.5")

        # Behind Render + internal proxy hop: skips trailing private hop "10.0.0.1" and picks rightmost public IP.
        behind_render_multi = SimpleNamespace(
            headers={"x-forwarded-for": "1.2.3.4, 203.0.113.5, 10.0.0.1"},
            client=SimpleNamespace(host="127.0.0.1"),
        )
        self.assertEqual(extract_client_ip(behind_render_multi), "203.0.113.5")

        # Direct public client (no reverse proxy): must ignore X-Forwarded-For completely.
        direct_public = SimpleNamespace(
            headers={"x-forwarded-for": "1.2.3.4"},
            client=SimpleNamespace(host="198.51.100.10"),
        )
        self.assertEqual(extract_client_ip(direct_public), "198.51.100.10")

        # Explicitly disabling proxy header trust uses the socket peer directly.
        self.assertEqual(
            extract_client_ip(behind_render, trusted_proxy_hops=0),
            "10.0.0.5",
        )

    def test_cors_middleware_disables_allow_credentials_with_wildcard_origin(self) -> None:
        from fastapi.middleware.cors import CORSMiddleware
        from main import app

        cors_middlewares = [m for m in app.user_middleware if m.cls is CORSMiddleware]
        self.assertEqual(len(cors_middlewares), 1)
        kwargs = cors_middlewares[0].kwargs
        self.assertFalse(kwargs.get("allow_credentials", False))

    def test_legacy_ai_endpoints_marked_deprecated_while_extract_stays_active(self) -> None:
        from fastapi.routing import APIRoute
        from main import app

        routes_by_path = {
            route.path: route
            for route in app.routes
            if isinstance(route, APIRoute)
        }
        for deprecated_path in ("/translate", "/generate", "/suggest", "/adapt"):
            self.assertIn(deprecated_path, routes_by_path)
            self.assertTrue(
                routes_by_path[deprecated_path].deprecated,
                msg=f"{deprecated_path} should be marked deprecated=True",
            )
        for active_path in ("/health", "/extract"):
            self.assertIn(active_path, routes_by_path)
            self.assertFalse(
                bool(routes_by_path[active_path].deprecated),
                msg=f"{active_path} must remain active (not deprecated)",
            )

    def test_schema_enforces_reasonable_upper_bounds(self) -> None:
        base = _sample_recipe().model_dump()

        with self.assertRaises(ValidationError):
            RecipeSchema.model_validate({**base, "prepTimeMinutes": 601})

        with self.assertRaises(ValidationError):
            RecipeSchema.model_validate({**base, "cookTimeMinutes": 1441})

        with self.assertRaises(ValidationError):
            RecipeSchema.model_validate({**base, "title": "A" * 161})

        with self.assertRaises(ValidationError):
            RecipeSchema.model_validate({**base, "description": "D" * 1001})

        with self.assertRaises(ValidationError):
            IngredientSchema(
                name="Harina",
                amount=50_000,
                unit="taza",
                metricAmount=200,
                metricUnit="g",
            )

        with self.assertRaises(ValidationError):
            ExtractRequest(url="https://example.com/" + "a" * 2100)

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

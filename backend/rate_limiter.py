from __future__ import annotations

import math
import threading
import time
from collections import deque

from fastapi import HTTPException, Request, status


class InMemoryRateLimiter:
    """Thread-safe sliding-window in-memory rate limiter keyed by client IP and bucket."""

    def __init__(
        self,
        *,
        max_requests: int = 30,
        window_seconds: float = 60.0,
    ) -> None:
        self.max_requests = max(1, int(max_requests))
        self.window_seconds = max(1.0, float(window_seconds))
        self._lock = threading.Lock()
        self._buckets: dict[str, deque[float]] = {}

    def check(self, key: str, *, now: float | None = None) -> tuple[bool, int]:
        """Records a hit if within quota; returns `(allowed, retry_after_seconds)`."""
        ts = time.monotonic() if now is None else now
        cutoff = ts - self.window_seconds

        with self._lock:
            hits = self._buckets.get(key)
            if hits is None:
                hits = deque()
                self._buckets[key] = hits

            while hits and hits[0] <= cutoff:
                hits.popleft()

            if len(hits) >= self.max_requests:
                retry_after = max(1, math.ceil(hits[0] + self.window_seconds - ts))
                return False, retry_after

            hits.append(ts)
            # Prune idle keys occasionally to keep memory bounded.
            if len(self._buckets) > 2048:
                stale_keys = [
                    bucket_key
                    for bucket_key, entries in self._buckets.items()
                    if not entries or entries[-1] <= cutoff
                ]
                for bucket_key in stale_keys:
                    self._buckets.pop(bucket_key, None)
            return True, 0

    def reset(self) -> None:
        with self._lock:
            self._buckets.clear()


def extract_client_ip(request: Request) -> str:
    """Extracts the caller IP safely, supporting Render's X-Forwarded-For header."""
    forwarded = request.headers.get("x-forwarded-for", "").strip()
    if forwarded:
        first_hop = forwarded.split(",")[0].strip()
        if first_hop:
            return first_hop
    if request.client and request.client.host:
        return request.client.host.strip()
    return "unknown"


def make_rate_limit_dependency(
    limiter: InMemoryRateLimiter,
    *,
    bucket_name: str,
):
    """Creates a FastAPI dependency that enforces [limiter] per client IP."""

    def _enforce(request: Request) -> None:
        client_ip = extract_client_ip(request)
        allowed, retry_after = limiter.check(f"{bucket_name}:{client_ip}")
        if not allowed:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=(
                    "Has excedido el límite temporal de solicitudes. "
                    f"Intenta nuevamente en {retry_after} segundos."
                ),
                headers={"Retry-After": str(retry_after)},
            )

    return _enforce

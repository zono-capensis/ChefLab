from __future__ import annotations

import ipaddress
import math
import os
import threading
import time
from collections import deque

from fastapi import HTTPException, Request, status

# Render sits behind its edge/internal reverse proxy (socket peer is a private/loopback IP).
# Set TRUSTED_PROXY_HOPS=0 when running directly exposed without a reverse proxy, or >=1
# to pick the exact Nth hop from the right of X-Forwarded-For. When unset (None), we trust
# X-Forwarded-For ONLY when the direct socket peer is a private/loopback proxy and take the
# rightmost non-private hop (resistant to client-spoofed leftmost X-Forwarded-For values).
_ENV_TRUSTED_PROXY_HOPS_RAW = os.getenv("TRUSTED_PROXY_HOPS", "").strip()
DEFAULT_TRUSTED_PROXY_HOPS: int | None = (
    int(_ENV_TRUSTED_PROXY_HOPS_RAW)
    if _ENV_TRUSTED_PROXY_HOPS_RAW.isdigit()
    else None
)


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


def _parse_ip(raw: str) -> ipaddress.IPv4Address | ipaddress.IPv6Address | None:
    cleaned = raw.strip()
    if not cleaned:
        return None
    try:
        return ipaddress.ip_address(cleaned)
    except ValueError:
        return None


_INTERNAL_PROXY_NETWORKS: tuple[
    ipaddress.IPv4Network | ipaddress.IPv6Network, ...
] = (
    ipaddress.IPv4Network("10.0.0.0/8"),
    ipaddress.IPv4Network("172.16.0.0/12"),
    ipaddress.IPv4Network("192.168.0.0/16"),
    ipaddress.IPv4Network("127.0.0.0/8"),
    ipaddress.IPv4Network("169.254.0.0/16"),
    ipaddress.IPv4Network("100.64.0.0/10"),
    ipaddress.IPv6Network("::1/128"),
    ipaddress.IPv6Network("fc00::/7"),
    ipaddress.IPv6Network("fe80::/10"),
)


def _is_internal_proxy_ip(
    ip: ipaddress.IPv4Address | ipaddress.IPv6Address,
) -> bool:
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped
    return any(ip in net for net in _INTERNAL_PROXY_NETWORKS)


def extract_client_ip(
    request: Request,
    *,
    trusted_proxy_hops: int | None = DEFAULT_TRUSTED_PROXY_HOPS,
) -> str:
    """Extracts the caller IP safely without trusting client-spoofed leftmost X-Forwarded-For entries.

    Deployment assumption (Render):
    - In production on Render, incoming traffic arrives through Render's managed reverse proxy,
      so `request.client.host` is an internal private/loopback address and Render appends the
      real client IP to the right end of `X-Forwarded-For`.
    - Clients can forge arbitrary leftmost entries in `X-Forwarded-For` to try to bypass rate
      limits. Therefore:
      1. If `trusted_proxy_hops == 0`, or if the direct socket peer (`request.client.host`) is
         already a public IP (no trusted reverse proxy in front), we ignore `X-Forwarded-For`
         entirely and return the socket peer IP.
      2. When behind a trusted internal proxy, if `trusted_proxy_hops` is explicitly configured
         (`>= 1`), we pick the Nth valid IP from the right (`hops[-trusted_proxy_hops]`).
      3. Otherwise (Render default), we walk `X-Forwarded-For` from right to left, skipping
         internal/private proxy hops, and return the rightmost public IP (the last trusted hop).
    """
    socket_host = (
        request.client.host.strip()
        if request.client and request.client.host
        else ""
    )
    socket_ip = _parse_ip(socket_host)

    # Never trust X-Forwarded-For when proxy trust is disabled or direct peer is public.
    if trusted_proxy_hops == 0:
        return socket_host or "unknown"
    if socket_ip is not None and not _is_internal_proxy_ip(socket_ip):
        return str(socket_ip)

    forwarded = request.headers.get("x-forwarded-for", "").strip()
    if forwarded:
        parsed_hops = [
            parsed
            for part in forwarded.split(",")
            if (parsed := _parse_ip(part)) is not None
        ]
        if parsed_hops:
            if trusted_proxy_hops is not None and trusted_proxy_hops >= 1:
                idx = max(0, len(parsed_hops) - trusted_proxy_hops)
                return str(parsed_hops[idx])

            for hop_ip in reversed(parsed_hops):
                if not _is_internal_proxy_ip(hop_ip):
                    return str(hop_ip)

            return str(parsed_hops[-1])

    return socket_host or "unknown"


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

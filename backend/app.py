from __future__ import annotations

import asyncio
import os
import time
from collections import deque
from dataclasses import dataclass, field
from typing import Callable, Deque

import paramiko
from fastapi import Depends, FastAPI, Header, HTTPException, Request, status
from pydantic import BaseModel, Field


class ShutdownPayload(BaseModel):
    host: str = Field(min_length=1)
    port: int = Field(default=22, ge=1, le=65535)
    username: str = Field(min_length=1)
    password: str = Field(min_length=1)


@dataclass
class SlidingWindowLimiter:
    max_attempts: int = 5
    window_seconds: int = 300
    attempts: dict[str, Deque[float]] = field(default_factory=dict)

    def check(self, key: str) -> None:
        now = time.time()
        bucket = self.attempts.setdefault(key, deque())

        while bucket and now - bucket[0] > self.window_seconds:
            bucket.popleft()

        if len(bucket) >= self.max_attempts:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many SSH fallback attempts. Try again later.",
            )

        bucket.append(now)


class SSHRunner:
    def __init__(
        self,
        known_hosts_path: str | None = None,
        client_factory: Callable[[], paramiko.SSHClient] = paramiko.SSHClient,
    ) -> None:
        self.known_hosts_path = known_hosts_path
        self.client_factory = client_factory

    async def shutdown(self, payload: ShutdownPayload) -> None:
        await asyncio.to_thread(self._shutdown_blocking, payload)

    def _shutdown_blocking(self, payload: ShutdownPayload) -> None:
        client = self.client_factory()
        client.load_system_host_keys()
        if self.known_hosts_path:
            client.load_host_keys(self.known_hosts_path)
        client.set_missing_host_key_policy(paramiko.RejectPolicy())

        try:
            client.connect(
                hostname=payload.host,
                port=payload.port,
                username=payload.username,
                password=payload.password,
                timeout=15,
                look_for_keys=False,
                allow_agent=False,
            )
            stdin, stdout, stderr = client.exec_command("sudo -S shutdown -h now", get_pty=True, timeout=15)
            stdin.write(payload.password + "\n")
            stdin.flush()
            exit_status = stdout.channel.recv_exit_status()
            if exit_status != 0:
                detail = stderr.read().decode("utf-8").strip() or "SSH shutdown command failed."
                raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=detail)
        except HTTPException:
            raise
        except (paramiko.AuthenticationException, paramiko.BadHostKeyException) as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"SSH fallback authentication or host verification failed: {exc}",
            ) from exc
        except (paramiko.SSHException, OSError) as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"SSH fallback connection failed: {exc}",
            ) from exc
        finally:
            client.close()


def create_app() -> FastAPI:
    app = FastAPI(title="SynoDown SSH Gateway", version="1.0.0")
    app.state.api_key = os.environ.get("SYNODOWN_GATEWAY_API_KEY")
    app.state.known_hosts_path = os.environ.get("SYNODOWN_GATEWAY_KNOWN_HOSTS")
    app.state.rate_limiter = SlidingWindowLimiter(
        max_attempts=int(os.environ.get("SYNODOWN_GATEWAY_MAX_ATTEMPTS", "5")),
        window_seconds=int(os.environ.get("SYNODOWN_GATEWAY_WINDOW_SECONDS", "300")),
    )
    app.state.ssh_runner = SSHRunner(known_hosts_path=app.state.known_hosts_path)

    async def require_api_key(x_api_key: str = Header(default="")) -> None:
        if not app.state.api_key or app.state.api_key == "change-me":
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="SSH gateway API key is not configured.",
            )
        if x_api_key != app.state.api_key:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid API key.")

    async def enforce_rate_limit(request: Request) -> None:
        client_host = request.client.host if request.client else "unknown"
        app.state.rate_limiter.check(client_host)

    @app.get("/health")
    async def health() -> dict[str, str]:
        return {"status": "ok"}

    @app.post("/api/v1/ssh/shutdown")
    async def ssh_shutdown(
        payload: ShutdownPayload,
        _: None = Depends(require_api_key),
        __: None = Depends(enforce_rate_limit),
    ) -> dict[str, bool]:
        await app.state.ssh_runner.shutdown(payload)
        return {"ok": True}

    return app


app = create_app()

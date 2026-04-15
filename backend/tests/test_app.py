import asyncio

import paramiko
from fastapi.testclient import TestClient

from backend.app import SSHRunner, ShutdownPayload, SlidingWindowLimiter, create_app


class FakeRunner:
    def __init__(self) -> None:
        self.calls = 0

    async def shutdown(self, payload: ShutdownPayload) -> None:
        self.calls += 1


def build_client() -> tuple[TestClient, FakeRunner]:
    app = create_app()
    runner = FakeRunner()
    app.state.api_key = "test-key"
    app.state.ssh_runner = runner
    return TestClient(app), runner


class FakeChannel:
    def recv_exit_status(self) -> int:
        return 0


class FakeStream:
    def __init__(self) -> None:
        self.channel = FakeChannel()
        self.writes: list[str] = []

    def write(self, value: str) -> None:
        self.writes.append(value)

    def flush(self) -> None:
        return None

    def read(self) -> bytes:
        return b""


class FakeSSHClient:
    def __init__(self) -> None:
        self.loaded_system_host_keys = False
        self.loaded_host_keys_path: str | None = None
        self.policy: object | None = None
        self.connected_with: dict[str, object] | None = None
        self.stdin = FakeStream()
        self.stdout = FakeStream()
        self.stderr = FakeStream()
        self.closed = False

    def load_system_host_keys(self) -> None:
        self.loaded_system_host_keys = True

    def load_host_keys(self, path: str) -> None:
        self.loaded_host_keys_path = path

    def set_missing_host_key_policy(self, policy: object) -> None:
        self.policy = policy

    def connect(self, **kwargs: object) -> None:
        self.connected_with = kwargs

    def exec_command(self, command: str, get_pty: bool, timeout: int) -> tuple[FakeStream, FakeStream, FakeStream]:
        assert command == "sudo -S shutdown -h now"
        assert get_pty is True
        assert timeout == 15
        return self.stdin, self.stdout, self.stderr

    def close(self) -> None:
        self.closed = True


def test_health_endpoint() -> None:
    client, _ = build_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_shutdown_requires_api_key() -> None:
    client, _ = build_client()
    response = client.post(
        "/api/v1/ssh/shutdown",
        json={"host": "nas.local", "port": 22, "username": "admin", "password": "secret"},
    )
    assert response.status_code == 401


def test_shutdown_requires_gateway_configuration() -> None:
    app = create_app()
    app.state.api_key = None
    client = TestClient(app)

    response = client.post(
        "/api/v1/ssh/shutdown",
        headers={"X-API-Key": "test-key"},
        json={"host": "nas.local", "port": 22, "username": "admin", "password": "secret"},
    )

    assert response.status_code == 503
    assert response.json()["detail"] == "SSH gateway API key is not configured."


def test_shutdown_calls_runner() -> None:
    client, runner = build_client()
    response = client.post(
        "/api/v1/ssh/shutdown",
        headers={"X-API-Key": "test-key"},
        json={"host": "nas.local", "port": 22, "username": "admin", "password": "secret"},
    )
    assert response.status_code == 200
    assert response.json() == {"ok": True}
    assert runner.calls == 1


def test_shutdown_rate_limit_is_enforced() -> None:
    client, _ = build_client()
    client.app.state.rate_limiter = SlidingWindowLimiter(max_attempts=1, window_seconds=300)

    first = client.post(
        "/api/v1/ssh/shutdown",
        headers={"X-API-Key": "test-key"},
        json={"host": "nas.local", "port": 22, "username": "admin", "password": "secret"},
    )
    second = client.post(
        "/api/v1/ssh/shutdown",
        headers={"X-API-Key": "test-key"},
        json={"host": "nas.local", "port": 22, "username": "admin", "password": "secret"},
    )

    assert first.status_code == 200
    assert second.status_code == 429
    assert second.json()["detail"] == "Too many SSH fallback attempts. Try again later."


def test_ssh_runner_requires_known_host_verification() -> None:
    client = FakeSSHClient()
    runner = SSHRunner(
        known_hosts_path="/tmp/synodown-known-hosts",
        client_factory=lambda: client,
    )

    asyncio.run(
        runner.shutdown(
            ShutdownPayload(host="nas.local", port=22, username="admin", password="secret")
        )
    )

    assert client.loaded_system_host_keys is True
    assert client.loaded_host_keys_path == "/tmp/synodown-known-hosts"
    assert isinstance(client.policy, paramiko.RejectPolicy)
    assert client.connected_with == {
        "hostname": "nas.local",
        "port": 22,
        "username": "admin",
        "password": "secret",
        "timeout": 15,
        "look_for_keys": False,
        "allow_agent": False,
    }
    assert client.stdin.writes == ["secret\n"]
    assert client.closed is True

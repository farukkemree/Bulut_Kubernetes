from fastapi.testclient import TestClient

from app.main import app, count_primes

client = TestClient(app)


def test_count_primes():
    assert count_primes(1) == 0
    assert count_primes(10) == 4
    assert count_primes(100) == 25
    assert count_primes(1_000_000) == 78498


def test_healthz():
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_work():
    r = client.get("/work", params={"n": 1000})
    assert r.status_code == 200
    body = r.json()
    assert body["primes"] == 168
    assert "pod" in body and "elapsed_ms" in body


def test_work_rejects_huge_n():
    assert client.get("/work", params={"n": 10_000_000}).status_code == 422

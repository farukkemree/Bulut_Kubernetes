"""Otomatik ölçekleme deneyi için örnek REST API.

/work uç noktası CPU yoğun bir iş (asal sayı hesabı) yapar; böylece yük
arttığında pod'ların CPU kullanımı yükselir ve HPA devreye girer.
"""
import math
import os
import socket
import time

from fastapi import FastAPI, Query

app = FastAPI(title="autoscale-demo", version=os.getenv("APP_VERSION", "1.0.0"))
POD_NAME = os.getenv("POD_NAME", socket.gethostname())
NODE_NAME = os.getenv("NODE_NAME", "local")
STARTED_AT = time.time()


def count_primes(limit: int) -> int:
    """limit'e kadar olan asal sayıları sayar.

    Bilerek saf Python döngüsüyle yazıldı: amaç hızlı olmak değil, her istekte
    ölçülebilir miktarda CPU harcayıp HPA'yı tetiklemek.
    """
    if limit < 2:
        return 0
    sieve = [True] * (limit + 1)
    sieve[0] = sieve[1] = False
    for i in range(2, math.isqrt(limit) + 1):
        if sieve[i]:
            for j in range(i * i, limit + 1, i):
                sieve[j] = False
    count = 0
    for flag in sieve:
        if flag:
            count += 1
    return count


@app.get("/")
def root():
    return {"service": "autoscale-demo", "pod": POD_NAME, "node": NODE_NAME}


@app.get("/healthz")
def healthz():
    return {"status": "ok", "uptime_s": round(time.time() - STARTED_AT, 1)}


@app.get("/work")
def work(n: int = Query(1_000_000, ge=1, le=5_000_000)):
    t0 = time.perf_counter()
    primes = count_primes(n)
    elapsed_ms = (time.perf_counter() - t0) * 1000
    return {
        "n": n,
        "primes": primes,
        "elapsed_ms": round(elapsed_ms, 2),
        "pod": POD_NAME,
        "node": NODE_NAME,
    }

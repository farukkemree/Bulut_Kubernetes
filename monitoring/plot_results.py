"""Yük testi sonuçlarını grafiğe döker ve maliyet analizini çıkarır.

Kullanım:
  python monitoring/plot_results.py --cluster results/cluster.csv --k6 results/k6.csv \
      --node-price 0.045 --max-nodes 3 --out results/
Girdi:
  cluster.csv : monitoring/collect-metrics.sh çıktısı
  k6.csv      : k6 run --out csv=... çıktısı
Çıktı:
  autoscaling.png (pod, düğüm, CPU, yanıt süresi), summary.md (sayısal özet + maliyet)
"""
import argparse
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402


def load_cluster(path):
    df = pd.read_csv(path, parse_dates=["timestamp"])
    df["timestamp"] = df["timestamp"].dt.tz_convert("UTC") if df["timestamp"].dt.tz is not None else df["timestamp"].dt.tz_localize("UTC")
    return df.sort_values("timestamp")


def load_k6(path, bucket="10s"):
    df = pd.read_csv(path, usecols=["metric_name", "timestamp", "metric_value"], low_memory=False)
    df["timestamp"] = pd.to_datetime(df["timestamp"], unit="s", utc=True)
    dur = df[df.metric_name == "http_req_duration"].set_index("timestamp")["metric_value"]
    failed = df[df.metric_name == "http_req_failed"].set_index("timestamp")["metric_value"]
    sec = pd.Timedelta(bucket).total_seconds()
    agg = pd.DataFrame({
        "p50_ms": dur.resample(bucket).median(),
        "p95_ms": dur.resample(bucket).quantile(0.95),
        "rps": dur.resample(bucket).count() / sec,
        "error_rate": failed.resample(bucket).mean(),
    }).dropna(how="all")
    return agg, dur, failed


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cluster", required=True)
    ap.add_argument("--k6")
    ap.add_argument("--node-price", type=float, default=0.045, help="Düğüm başına saatlik USD (Azure Standard_B2s_v2 ~0.045)")
    ap.add_argument("--max-nodes", type=int, default=3, help="Ölçekleme olmasaydı sürekli açık tutulacak düğüm sayısı")
    ap.add_argument("--out", default="results")
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)

    c = load_cluster(a.cluster)
    t0 = c["timestamp"].iloc[0]
    c["min"] = (c["timestamp"] - t0).dt.total_seconds() / 60

    k = None
    if a.k6:
        k, dur, failed = load_k6(a.k6)
        k["min"] = (k.index - t0).total_seconds() / 60

    rows = 4 if k is not None else 3
    fig, ax = plt.subplots(rows, 1, figsize=(11, 3 * rows), sharex=True)
    ax[0].plot(c["min"], c["ready_pods"], label="Hazır pod", color="#1f77b4")
    ax[0].plot(c["min"], c["hpa_desired"], "--", label="HPA hedefi", color="#ff7f0e")
    ax[0].fill_between(c["min"], 0, c["pending_pods"], alpha=0.3, color="#d62728", label="Bekleyen (Pending) pod")
    ax[0].set_ylabel("Pod"); ax[0].legend(loc="upper left"); ax[0].grid(alpha=0.3)
    ax[0].set_title("Yük testi sırasında otomatik ölçekleme")

    ax[1].step(c["min"], c["nodes_ready"], where="post", color="#2ca02c")
    ax[1].set_ylabel("Düğüm (VM)"); ax[1].grid(alpha=0.3)
    ax[1].set_ylim(0, max(c["nodes_ready"].max() + 1, 2))

    ax[2].plot(c["min"], c["hpa_cpu_pct"], color="#9467bd")
    ax[2].axhline(50, ls=":", color="gray", label="HPA eşiği %50")
    ax[2].set_ylabel("Ort. CPU %"); ax[2].legend(loc="upper left"); ax[2].grid(alpha=0.3)

    if k is not None:
        ax[3].plot(k["min"], k["p50_ms"], label="p50")
        ax[3].plot(k["min"], k["p95_ms"], label="p95")
        ax[3].set_ylabel("Yanıt süresi (ms)"); ax[3].grid(alpha=0.3)
        ax3b = ax[3].twinx()
        ax3b.plot(k["min"], k["rps"], color="gray", alpha=0.5, label="İstek/sn")
        ax3b.set_ylabel("İstek/sn")
        h1, l1 = ax[3].get_legend_handles_labels(); h2, l2 = ax3b.get_legend_handles_labels()
        ax[3].legend(h1 + h2, l1 + l2, loc="upper left")
    ax[-1].set_xlabel("Testin başından itibaren dakika")
    fig.tight_layout()
    fig.savefig(out / "autoscaling.png", dpi=130)

    # Maliyet: düğüm-saat = adım fonksiyonunun integrali
    dt_h = c["timestamp"].diff().dt.total_seconds().fillna(0).shift(-1).fillna(0) / 3600
    node_hours = float((c["nodes_ready"] * dt_h).sum())
    duration_h = float(dt_h.sum())
    auto_cost = node_hours * a.node_price
    fixed_cost = a.max_nodes * duration_h * a.node_price
    min_nodes = int(c["nodes_ready"].min())

    def first_time(mask):
        s = c.loc[mask, "min"]
        return f"{s.iloc[0]:.1f}. dk" if len(s) else "-"

    lines = [
        "# Deney özeti", "",
        f"- Süre: {duration_h * 60:.1f} dakika",
        f"- Pod sayısı: min {int(c['ready_pods'].min())}, max {int(c['ready_pods'].max())}",
        f"- Düğüm sayısı: min {min_nodes}, max {int(c['nodes_ready'].max())}",
        f"- İlk pod artışı: {first_time(c['hpa_desired'] > c['hpa_desired'].iloc[0])}",
        f"- İlk Pending pod: {first_time(c['pending_pods'] > 0)}",
        f"- İlk yeni düğüm: {first_time(c['nodes_ready'] > c['nodes_ready'].iloc[0])}",
        "",
        "## Maliyet (yalnızca düğüm/VM ücreti)", "",
        f"- Düğüm saatlik fiyatı: {a.node_price} USD",
        f"- Otomatik ölçekleme ile kullanılan düğüm-saat: {node_hours:.2f} → **{auto_cost:.3f} USD**",
        f"- Sürekli {a.max_nodes} düğüm açık olsaydı: {a.max_nodes * duration_h:.2f} düğüm-saat → **{fixed_cost:.3f} USD**",
        f"- Tasarruf: {(1 - auto_cost / fixed_cost) * 100 if fixed_cost else 0:.1f}%",
        f"- Aylık (730 saat) karşılaştırma, boşta {min_nodes} düğüm vs sabit {a.max_nodes} düğüm: "
        f"{min_nodes * 730 * a.node_price:.2f} USD vs {a.max_nodes * 730 * a.node_price:.2f} USD",
    ]
    if k is not None:
        lines += [
            "", "## Yanıt süresi (k6)", "",
            f"- Toplam istek: {len(dur)}",
            f"- p50: {dur.median():.0f} ms, p95: {dur.quantile(0.95):.0f} ms, p99: {dur.quantile(0.99):.0f} ms",
            f"- Hata oranı: {failed.mean() * 100:.2f}%",
            f"- En yüksek p95 (10 sn'lik dilim): {k['p95_ms'].max():.0f} ms",
        ]
    (out / "summary.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    print(f"\nGrafik: {out / 'autoscaling.png'}")


if __name__ == "__main__":
    main()

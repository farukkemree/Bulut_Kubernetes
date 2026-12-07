#!/usr/bin/env bash
# Yük testi sırasında her 5 sn'de pod/düğüm/HPA durumunu CSV'ye yazar.
# Kullanım: ./monitoring/collect-metrics.sh results/cluster.csv   (Ctrl+C ile durdur)
set -uo pipefail
OUT="${1:-results/cluster.csv}"
NS=autoscale-demo
INTERVAL="${INTERVAL:-5}"
mkdir -p "$(dirname "$OUT")"
echo "timestamp,ready_pods,total_pods,pending_pods,hpa_desired,hpa_cpu_pct,nodes_ready" > "$OUT"
while true; do
  TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  PODS=$(kubectl -n $NS get pods -l app=autoscale-demo --no-headers 2>/dev/null)
  TOTAL=$(echo "$PODS" | grep -c . || true)
  READY=$(echo "$PODS" | awk '{split($2,a,"/"); if(a[1]==a[2] && $3=="Running") c++} END{print c+0}')
  PENDING=$(echo "$PODS" | awk '$3=="Pending"{c++} END{print c+0}')
  DESIRED=$(kubectl -n $NS get hpa autoscale-demo -o jsonpath='{.status.desiredReplicas}' 2>/dev/null)
  CPU=$(kubectl -n $NS get hpa autoscale-demo -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' 2>/dev/null)
  NODES=$(kubectl get nodes --no-headers 2>/dev/null | awk '$2=="Ready"{c++} END{print c+0}')
  echo "$TS,$READY,$TOTAL,$PENDING,${DESIRED:-0},${CPU:-0},$NODES" | tee -a "$OUT"
  sleep "$INTERVAL"
done

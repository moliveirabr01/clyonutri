#!/usr/bin/env bash
# Baseline de latência (somente GET em rotas públicas, sem autenticação nem dados clínicos).
# Uso: scripts/infra/baseline_latency.sh https://host [requisicoes=25] [rota ...]
set -euo pipefail
BASE="${1:?Informe a URL base, ex.: https://staging.exemplo.com}"
N="${2:-25}"
shift $(( $# >= 2 ? 2 : $# ))
ROUTES=("$@")
[[ ${#ROUTES[@]} -gt 0 ]] || ROUTES=("/" "/login")

for route in "${ROUTES[@]}"; do
  tmp="$(mktemp)"
  for _ in $(seq "$N"); do
    curl -sS -o /dev/null -w '%{time_total}\n' --max-time 30 "${BASE%/}${route}" >> "$tmp"
  done
  sort -n "$tmp" | awk -v r="$route" '{a[NR]=$1; s+=$1}
    END {printf "%s n=%d media=%.3fs p50=%.3fs p95=%.3fs max=%.3fs\n", r, NR, s/NR, a[int((NR+1)/2)], a[int(NR*0.95+0.5)], a[NR]}'
  rm -f "$tmp"
done

#!/usr/bin/env bash
# Experimental: real TLS 1.3 handshake TIME under simulated network conditions.
# Compares fully-CLASSICAL (X25519 + ECDSA cert) vs fully-PQC (X25519MLKEM768 +
# ML-DSA-65 certificate chain) across link profiles via `tc netem`. Reports the
# DELTA (PQC - classical), which cancels the constant client process overhead,
# isolating the real network cost of the extra PQC handshake bytes.
set -euo pipefail
PROV="-provider oqsprovider -provider default"
OUT="$(pwd)/results"; mkdir -p "$OUT"
WORK="$(mktemp -d)"; cd "$WORK"
command -v tc >/dev/null || { echo "ERROR: tc (iproute2) not found"; exit 2; }
if ! tc qdisc add dev lo root netem delay 1ms 2>/dev/null; then
  echo "ERROR: netem not available in this kernel (sch_netem missing). Abort."; exit 3
fi
tc qdisc del dev lo root 2>/dev/null || true
echo "# OpenSSL $(openssl version)"

# classical cert
openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -keyout ec.key -out ec.crt -nodes -subj "/CN=localhost" -days 365 $PROV 2>/dev/null
# PQC chain: root -> intermediate -> leaf (ML-DSA-65)
openssl req -x509 -new -newkey mldsa65 -keyout r.key -out r.crt -nodes -subj "/CN=root" -days 3650 -addext "basicConstraints=critical,CA:TRUE" $PROV 2>/dev/null
openssl req -new -newkey mldsa65 -keyout i.key -out i.csr -nodes -subj "/CN=int" $PROV 2>/dev/null
openssl x509 -req -in i.csr -CA r.crt -CAkey r.key -out i.crt -days 1825 -CAcreateserial -extfile <(printf "basicConstraints=critical,CA:TRUE\n") $PROV 2>/dev/null
openssl req -new -newkey mldsa65 -keyout l.key -out l.csr -nodes -subj "/CN=localhost" $PROV 2>/dev/null
openssl x509 -req -in l.csr -CA i.crt -CAkey i.key -out l.crt -days 365 -CAcreateserial $PROV 2>/dev/null

N=60
time_hs(){ # cert key chain group
  local cert=$1 key=$2 chain=$3 grp=$4
  local extra=""; [ -n "$chain" ] && extra="-cert_chain $chain"
  openssl s_server -accept 4433 -cert "$cert" -key "$key" $extra -tls1_3 -groups "$grp" $PROV -quiet -naccept $N >/dev/null 2>&1 &
  local srv=$!; sleep 1
  local t0 t1 ok=0; t0=$(date +%s.%N)
  for i in $(seq 1 $N); do echo Q | openssl s_client -connect localhost:4433 -groups "$grp" -tls1_3 $PROV >/dev/null 2>&1 && ok=$((ok+1)); done
  t1=$(date +%s.%N)
  kill "$srv" 2>/dev/null || true; wait 2>/dev/null || true
  awk -v a="$t0" -v b="$t1" -v n="$ok" 'BEGIN{printf "%.2f",(b-a)*1000/n}'
}

CSV="$OUT/tls_netem.csv"
echo "profile,classical_ms,pqc_ms,delta_ms" > "$CSV"
run_profile(){ # label netem-args ("" = none)
  local label=$1 nem=$2
  tc qdisc del dev lo root 2>/dev/null || true
  [ -n "$nem" ] && tc qdisc add dev lo root netem $nem
  local c p d
  c=$(time_hs ec.crt ec.key "" X25519)
  p=$(time_hs l.crt l.key i.crt X25519MLKEM768)
  tc qdisc del dev lo root 2>/dev/null || true
  d=$(awk -v p="$p" -v c="$c" 'BEGIN{printf "%.2f",p-c}')
  echo "$label,$c,$p,$d" >> "$CSV"
  echo "  $label -> classical=${c}ms  PQC=${p}ms  delta=+${d}ms"
}
# netem 'delay' is one-way on lo; effective RTT ~= 2x delay.
run_profile "baseline_localhost"       ""
run_profile "broadband_100mbit_20msRTT" "delay 10ms rate 100mbit"
run_profile "mobile_10mbit_60msRTT"     "delay 30ms rate 10mbit"
run_profile "poor_1mbit_100msRTT"       "delay 50ms rate 1mbit"
echo "=== result ==="; cat "$CSV"
echo ">>> Done. results/tls_netem.csv"

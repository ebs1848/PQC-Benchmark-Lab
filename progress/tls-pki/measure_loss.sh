#!/usr/bin/env bash
# Experimental (v2): TLS 1.3 handshake time vs packet LOSS, robust stats.
# Per-handshake timing -> median (robust baseline) + mean + p90 (capture RTO tail).
# Larger PQC handshake spans more packets, so loss hits it more often -> the
# mean/p90 (not the median) should grow faster for PQC. Fixed link 10 Mbit, 40ms RTT.
set -euo pipefail
PROV="-provider oqsprovider -provider default"
OUT="$(pwd)/results"; mkdir -p "$OUT"; WORK="$(mktemp -d)"; cd "$WORK"
command -v tc >/dev/null || { echo "ERROR: tc missing"; exit 2; }
tc qdisc add dev lo root netem loss 0.1% 2>/dev/null || { echo "ERROR: netem unavailable"; exit 3; }
tc qdisc del dev lo root 2>/dev/null || true
echo "# OpenSSL $(openssl version)"
openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -keyout ec.key -out ec.crt -nodes -subj "/CN=localhost" -days 365 $PROV 2>/dev/null
openssl req -x509 -new -newkey mldsa65 -keyout pq.key -out pq.crt -nodes -subj "/CN=localhost" -days 365 $PROV 2>/dev/null
N=150

stats(){ # reads numbers on stdin -> "median mean p90"
  sort -n | awk '{a[NR]=$1; s+=$1} END{
    n=NR; if(n==0){print "0 0 0"; exit}
    med=(n%2)? a[int(n/2)+1] : (a[n/2]+a[n/2+1])/2;
    p90=a[int(0.90*n+0.5)]; if(p90=="")p90=a[n];
    printf "%.1f %.1f %.1f", med, s/n, p90 }'
}
run(){ # cert key group -> "median mean p90"
  local cert=$1 key=$2 grp=$3 tf; tf=$(mktemp)
  openssl s_server -accept 4433 -cert "$cert" -key "$key" -tls1_3 -groups "$grp" $PROV -quiet -naccept $N >/dev/null 2>&1 &
  local s=$!; sleep 1
  for i in $(seq 1 $N); do
    local a b; a=$(date +%s.%N); echo Q|openssl s_client -connect localhost:4433 -groups "$grp" -tls1_3 $PROV >/dev/null 2>&1 || true; b=$(date +%s.%N)
    awk -v a=$a -v b=$b 'BEGIN{printf "%.3f\n",(b-a)*1000}' >> "$tf"
  done
  kill "$s" 2>/dev/null||true; wait 2>/dev/null||true
  stats < "$tf"; rm -f "$tf"
}
CSV="$OUT/tls_loss.csv"
echo "loss_pct,cl_median,cl_mean,cl_p90,pq_median,pq_mean,pq_p90" > "$CSV"
prof(){ local loss=$1
  tc qdisc del dev lo root 2>/dev/null||true
  tc qdisc add dev lo root netem delay 20ms rate 10mbit loss ${loss}%
  local c p; c=$(run ec.crt ec.key X25519); p=$(run pq.crt pq.key X25519MLKEM768)
  tc qdisc del dev lo root 2>/dev/null||true
  echo "$loss,${c// /,},${p// /,}" >> "$CSV"
  echo "  loss=${loss}%  classical[med/mean/p90]=${c}   PQC[med/mean/p90]=${p}"
}
echo "# base link 10 Mbit, ~40ms RTT; N=$N per cell"
prof 0; prof 1; prof 3; prof 5
echo "=== result (ms) ==="; cat "$CSV"; echo ">>> Done. results/tls_loss.csv"

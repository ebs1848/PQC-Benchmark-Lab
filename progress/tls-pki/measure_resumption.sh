#!/usr/bin/env bash
# Experimental: full vs resumed TLS 1.3 handshake bytes (session tickets / PSK).
# On resumption the server sends no certificate, so the PQC certificate cost
# disappears. Classical vs PQC, deterministic bytes. Needs OpenSSL>=3.2 + oqs.
set -euo pipefail
PROV="-provider oqsprovider -provider default"
OUT="$(pwd)/results"; mkdir -p "$OUT"; WORK="$(mktemp -d)"; cd "$WORK"
echo "# OpenSSL $(openssl version)"
openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -keyout ec.key -out ec.crt -nodes -subj "/CN=localhost" -days 365 $PROV 2>/dev/null
openssl req -x509 -new -newkey mldsa65 -keyout pq.key -out pq.crt -nodes -subj "/CN=localhost" -days 365 $PROV 2>/dev/null
CSV="$OUT/tls_resumption.csv"; echo "config,mode,read_bytes,written_bytes,total_bytes" > "$CSV"
run(){
  local label=$1 cert=$2 key=$3 grp=$4
  openssl s_server -accept 4433 -cert "$cert" -key "$key" -tls1_3 -groups "$grp" $PROV -quiet -naccept 6 >/dev/null 2>&1 &
  local srv=$!; sleep 1; rm -f sess.pem
  local of orr
  of=$( (sleep 0.6; echo Q) | openssl s_client -connect localhost:4433 -groups "$grp" -tls1_3 $PROV -sess_out sess.pem 2>&1 || true )
  orr=$( (sleep 0.3; echo Q) | openssl s_client -connect localhost:4433 -groups "$grp" -tls1_3 $PROV -sess_in sess.pem 2>&1 || true )
  kill "$srv" 2>/dev/null||true; wait 2>/dev/null||true
  parse(){ local o=$1 m=$2 l r w; l=$(echo "$o"|grep -i 'handshake has read'||true); r=$(echo "$l"|sed -E 's/.*read ([0-9]+) bytes.*/\1/'); [[ "$r" =~ ^[0-9]+$ ]]||r=0; w=$(echo "$l"|sed -E 's/.*written ([0-9]+) bytes.*/\1/'); [[ "$w" =~ ^[0-9]+$ ]]||w=0; echo "$label,$m,$r,$w,$((r+w))">>"$CSV"; echo "  $label $m -> read=$r written=$w total=$((r+w))"; }
  parse "$of" full; parse "$orr" resumed
}
run "classical(X25519+ECDSA)" ec.crt ec.key X25519
run "pqc(MLKEM768+ML-DSA-65)" pq.crt pq.key X25519MLKEM768
echo "=== result ==="; cat "$CSV"; echo ">>> Done. results/tls_resumption.csv"

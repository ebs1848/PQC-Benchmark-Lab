#!/usr/bin/env bash
# Experimental: mutual TLS (mTLS) — the CLIENT also presents a certificate, so a
# PQC client cert inflates the handshake in the WRITTEN (client->server) direction.
# Fixed server cert (ECDSA) + KEX group; only the client cert signature varies.
set -euo pipefail
PROV="-provider oqsprovider -provider default"
OUT="$(pwd)/results"; mkdir -p "$OUT"; WORK="$(mktemp -d)"; cd "$WORK"
echo "# OpenSSL $(openssl version)"
GRP=X25519MLKEM768
openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -keyout s.key  -out s.crt  -nodes -subj "/CN=server" -days 365 $PROV 2>/dev/null
openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -keyout ce.key -out ce.crt -nodes -subj "/CN=client" -days 365 $PROV 2>/dev/null
openssl req -x509 -new -newkey mldsa65 -keyout cp.key -out cp.crt -nodes -subj "/CN=client" -days 365 $PROV 2>/dev/null
CSV="$OUT/tls_mtls.csv"; echo "client_cert,read_bytes,written_bytes,total_bytes" > "$CSV"
hs(){ local label=$1 srv=$2 cli=$3
  openssl s_server -accept 4433 -cert s.crt -key s.key -tls1_3 -groups "$GRP" $PROV $srv -quiet -naccept 1 >/dev/null 2>&1 &
  local p=$!; sleep 1
  local o; o=$(echo Q | openssl s_client -connect localhost:4433 -groups "$GRP" -tls1_3 $PROV $cli 2>&1 || true)
  kill "$p" 2>/dev/null||true; wait 2>/dev/null||true
  local l r w; l=$(echo "$o"|grep -i 'handshake has read'||true)
  r=$(echo "$l"|sed -E 's/.*read ([0-9]+) bytes.*/\1/'); [[ "$r" =~ ^[0-9]+$ ]]||r=0
  w=$(echo "$l"|sed -E 's/.*written ([0-9]+) bytes.*/\1/'); [[ "$w" =~ ^[0-9]+$ ]]||w=0
  echo "$label,$r,$w,$((r+w))">>"$CSV"; echo "  $label -> read=$r written=$w total=$((r+w))"; }
hs "none (server-auth only)" "" ""
hs "ECDSA client cert"       "-Verify 1 -CAfile ce.crt" "-cert ce.crt -key ce.key"
hs "ML-DSA-65 client cert"   "-Verify 1 -CAfile cp.crt" "-cert cp.crt -key cp.key"
echo "=== result ==="; cat "$CSV"; echo ">>> Done. results/tls_mtls.csv"

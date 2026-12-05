#!/usr/bin/env bash
# TLS/PKI measurement — with oqs-provider.
# Writes certificate sizes (DER) and TLS 1.3 handshake bytes to CSV.
# Designed to run inside the container (OPENSSL_MODULES + LD_LIBRARY_PATH are set in the image).
set -euo pipefail
PROV="-provider oqsprovider -provider default"
OUT="$(pwd)/results/tls-pki"
mkdir -p "$OUT"
WORK="$(mktemp -d)"; cd "$WORK"

# ---------- PKI: X.509 certificate sizes ----------
CS="$OUT/cert_sizes.csv"
echo "algorithm,cert_der_bytes" > "$CS"
gen_cert() {
  local L=$1; shift
  openssl req -x509 -new "$@" -keyout "$L.key" -out "$L.crt" -nodes -subj "/CN=$L" -days 3650 $PROV 2>/dev/null
  echo "$L,$(openssl x509 -in "$L.crt" -outform DER 2>/dev/null | wc -c)" >> "$CS"
}
gen_cert ecdsa_p256 -newkey ec -pkeyopt ec_paramgen_curve:P-256
gen_cert rsa2048    -newkey rsa:2048
gen_cert falcon512  -newkey falcon512
gen_cert falcon1024 -newkey falcon1024
gen_cert mldsa44    -newkey mldsa44
gen_cert mldsa65    -newkey mldsa65
gen_cert mldsa87    -newkey mldsa87

# ---------- TLS 1.3: handshake bytes (group comparison) ----------
# Note: a PQC-signed server certificate requires OpenSSL 3.2+, so the server certificate
# is kept classical (ECDSA); only the key-exchange group is varied.
TS="$OUT/tls_handshake.csv"
echo "group,read_bytes,written_bytes,total_bytes" > "$TS"
openssl s_server -accept 4433 -cert ecdsa_p256.crt -key ecdsa_p256.key -tls1_3 \
  -groups "X25519:mlkem512:mlkem768:mlkem1024:X25519MLKEM768" $PROV -quiet -naccept 50 >/dev/null 2>&1 &
SRV=$!; sleep 1.5
for G in X25519 mlkem512 mlkem768 mlkem1024 X25519MLKEM768; do
  O=$(echo Q | openssl s_client -connect localhost:4433 -groups "$G" -tls1_3 $PROV 2>&1)
  LINE=$(echo "$O" | grep -i 'handshake has read' || true)
  R=$(echo "$LINE" | sed -E 's/.*read ([0-9]+) bytes.*/\1/'); [[ "$R" =~ ^[0-9]+$ ]] || R=0
  W=$(echo "$LINE" | sed -E 's/.*written ([0-9]+) bytes.*/\1/'); [[ "$W" =~ ^[0-9]+$ ]] || W=0
  echo "$G,$R,$W,$((R+W))" >> "$TS"
done
kill "$SRV" 2>/dev/null || true; wait 2>/dev/null || true

echo "=== PKI certificate sizes ==="; cat "$CS"
echo "=== TLS handshake bytes ==="; cat "$TS"
echo ">>> Results: results/tls-pki/ (cert_sizes.csv, tls_handshake.csv)"

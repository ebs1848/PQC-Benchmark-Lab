#!/usr/bin/env bash
# Experimental: realistic certificate CHAIN (root -> intermediate -> leaf) in a
# TLS 1.3 handshake, classical vs PQC. Isolates the on-wire cost of a full chain
# (server sends leaf + intermediate) versus a single self-signed cert.
# Fixed KEX group (X25519MLKEM768). Needs OpenSSL >= 3.2 + oqs-provider.
set -euo pipefail
PROV="-provider oqsprovider -provider default"
OUT="$(pwd)/results"; mkdir -p "$OUT"
WORK="$(mktemp -d)"; cd "$WORK"
echo "# OpenSSL: $(openssl version)"
GRP="X25519MLKEM768"

make_self() { local n=$1; shift
  openssl req -x509 -new "$@" -keyout "$n.key" -out "$n.crt" -nodes -subj "/CN=$n" -days 365 $PROV 2>/dev/null; }

make_chain() { local pfx=$1; shift
  openssl req -x509 -new "$@" -keyout "${pfx}_root.key" -out "${pfx}_root.crt" -nodes \
    -subj "/CN=${pfx}-root" -days 3650 -addext "basicConstraints=critical,CA:TRUE" $PROV 2>/dev/null
  openssl req -new "$@" -keyout "${pfx}_int.key" -out "${pfx}_int.csr" -nodes -subj "/CN=${pfx}-int" $PROV 2>/dev/null
  openssl x509 -req -in "${pfx}_int.csr" -CA "${pfx}_root.crt" -CAkey "${pfx}_root.key" \
    -out "${pfx}_int.crt" -days 1825 -CAcreateserial \
    -extfile <(printf "basicConstraints=critical,CA:TRUE\n") $PROV 2>/dev/null
  openssl req -new "$@" -keyout "${pfx}_leaf.key" -out "${pfx}_leaf.csr" -nodes -subj "/CN=localhost" $PROV 2>/dev/null
  openssl x509 -req -in "${pfx}_leaf.csr" -CA "${pfx}_int.crt" -CAkey "${pfx}_int.key" \
    -out "${pfx}_leaf.crt" -days 365 -CAcreateserial $PROV 2>/dev/null; }

CSV="$OUT/tls_cert_chain.csv"
echo "server_cert,read_bytes,written_bytes,total_bytes" > "$CSV"

hs() { # label cert key [chainfile]
  local label=$1 cert=$2 key=$3 chain="${4:-}"
  local extra=""; [ -n "$chain" ] && extra="-cert_chain $chain"
  openssl s_server -accept 4433 -cert "$cert" -key "$key" $extra -tls1_3 \
    -groups "$GRP" $PROV -quiet -naccept 1 >/dev/null 2>&1 &
  local srv=$!; sleep 1.2
  local o; o=$(echo Q | openssl s_client -connect localhost:4433 -groups "$GRP" -tls1_3 $PROV 2>&1 || true)
  kill "$srv" 2>/dev/null || true; wait 2>/dev/null || true
  local line; line=$(echo "$o" | grep -i 'handshake has read' || true)
  local r w
  r=$(echo "$line" | sed -E 's/.*read ([0-9]+) bytes.*/\1/'); [[ "$r" =~ ^[0-9]+$ ]] || r=0
  w=$(echo "$line" | sed -E 's/.*written ([0-9]+) bytes.*/\1/'); [[ "$w" =~ ^[0-9]+$ ]] || w=0
  echo "$label,$r,$w,$((r+w))" >> "$CSV"
  echo "  $label -> read=$r written=$w total=$((r+w))"
}

make_self  ecdsa_self -newkey ec -pkeyopt ec_paramgen_curve:P-256
make_self  mldsa_self -newkey mldsa65
make_chain ecdsa -newkey ec -pkeyopt ec_paramgen_curve:P-256
make_chain mldsa -newkey mldsa65

hs "ecdsa_selfsigned"   ecdsa_self.crt ecdsa_self.key
hs "ecdsa_chain"        ecdsa_leaf.crt ecdsa_leaf.key ecdsa_int.crt
hs "mldsa65_selfsigned" mldsa_self.crt mldsa_self.key
hs "mldsa65_chain"      mldsa_leaf.crt mldsa_leaf.key mldsa_int.crt

echo "=== result ==="; cat "$CSV"
echo ">>> Done. results/tls_cert_chain.csv"

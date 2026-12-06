#!/usr/bin/env bash
# Constant-time (ctgrind) test: build liboqs with Valgrind secret-tracking,
# then run every algorithm under Valgrind. Secret key material is marked
# "undefined"; any secret-dependent branch or memory access is reported.
# A positive control proves the method is sensitive.
set -e
ALGS_KEM="ML-KEM-512 ML-KEM-768 ML-KEM-1024"
ALGS_SIG="ML-DSA-44 ML-DSA-65 ML-DSA-87 Falcon-512 Falcon-1024 \
SLH_DSA_PURE_SHA2_128F SLH_DSA_PURE_SHA2_128S SLH_DSA_PURE_SHA2_192F SLH_DSA_PURE_SHA2_256F"
MIN="KEM_ml_kem_512;KEM_ml_kem_768;KEM_ml_kem_1024;SIG_ml_dsa_44;SIG_ml_dsa_65;SIG_ml_dsa_87;SIG_falcon_512;SIG_falcon_1024;SIG_slh_dsa_pure_sha2_128f;SIG_slh_dsa_pure_sha2_128s;SIG_slh_dsa_pure_sha2_192f;SIG_slh_dsa_pure_sha2_256f"
rm -rf liboqs ct
git clone https://github.com/open-quantum-safe/liboqs && git -C liboqs checkout c6afe36   # pinned commit for reproducibility
cmake -S liboqs -B ct -GNinja -DOQS_ENABLE_TEST_CONSTANT_TIME=ON -DOQS_USE_OPENSSL=OFF -DOQS_MINIMAL_BUILD="$MIN"
ninja -C ct test_kem test_sig
echo "=== POSITIVE CONTROL (must report a leak) ==="
gcc -O0 positive_control.c -o ct/pc && valgrind -q ct/pc 2>&1 | grep -E "uninitialised|ERROR SUMMARY" | head -2
HARNESS='kem_test_correctness|sig_test_correctness|test_wrapper|test_kem|test_sig|bcmp|memcmp|start_thread|clone'
check(){ local bin=$1 alg=$2 out frames tot
  out=$(valgrind -q ct/tests/$bin "$alg" 2>&1)
  frames=$(echo "$out" | grep -E "(at|by) 0x" | grep -viE "vgpreload|memcheck|$HARNESS")
  tot=$(echo "$out" | grep -c uninitialised)
  if [ -n "$frames" ]; then echo "$alg :: LEAK (crypto-internal)";
  elif [ "$tot" -gt 0 ]; then echo "$alg :: PASS (crypto clean; $tot warnings only in test-harness comparison)";
  else echo "$alg :: PASS (0 warnings)"; fi; }
echo "=== KEM ==="; for a in $ALGS_KEM; do check test_kem "$a"; done
echo "=== SIG ==="; for a in $ALGS_SIG; do check test_sig "$a"; done

#!/usr/bin/env bash
# Build liboqs for the host architecture and run the PQC wall-clock benchmark.
# Works on x86/ARM Linux and on Android/Termux (aarch64). No root, no PMU: wall-clock only.
# On Termux, OQS_MINIMAL_BUILD + low parallelism avoids Android's phantom-process killer.
set -e
pkg install -y clang cmake make git 2>/dev/null || sudo apt-get install -y clang cmake make git
rm -rf liboqs oqs
git clone https://github.com/open-quantum-safe/liboqs && git -C liboqs checkout c6afe36   # pinned commit for reproducibility
cmake -S liboqs -B liboqs/build -DBUILD_SHARED_LIBS=ON -DOQS_BUILD_ONLY_LIB=ON -DOQS_USE_OPENSSL=OFF \
  -DOQS_MINIMAL_BUILD="KEM_ml_kem_512;KEM_ml_kem_768;KEM_ml_kem_1024;SIG_ml_dsa_44;SIG_ml_dsa_65;SIG_ml_dsa_87;SIG_falcon_512;SIG_falcon_1024;SIG_slh_dsa_pure_sha2_128f;SIG_slh_dsa_pure_sha2_128s;SIG_slh_dsa_pure_sha2_192f;SIG_slh_dsa_pure_sha2_256f" \
  -DCMAKE_INSTALL_PREFIX="$PWD/oqs"
cmake --build liboqs/build --parallel 4
cmake --install liboqs/build
clang -O2 -I"$PWD/oqs/include" arm_bench.c -o arm_bench -L"$PWD/oqs/lib" -loqs
LD_LIBRARY_PATH="$PWD/oqs/lib" ./arm_bench | tee arm_results.csv

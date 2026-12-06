# PQC Benchmark Lab

A hands-on lab that benchmarks the NIST post-quantum cryptography standards — ML-KEM (FIPS 203), ML-DSA (FIPS 204), SLH-DSA (FIPS 205) and Falcon/FN-DSA — against the classical algorithms they replace (RSA, ECDSA), using the Open Quantum Safe project (`liboqs`, `oqs-provider`). It measures performance, size, and real-deployment cost with reproducible scripts and Docker.

## What it measures

- **Core** — key and signature sizes, and `keygen` / `sign` / `verify` / `encaps` / `decaps` timings. (`bench_core.py`)
- **Memory footprint** — derived key-material + output-buffer size per algorithm (public key + secret key + signature). (`plot_mem.py`)
- **Resource-constrained** — the core benchmark re-run under Docker CPU/RAM limits, from 4 cores down to 0.5 core, plus a classical-vs-PQC keygen comparison. (`run_constrained.sh`, `run_constrained_classical.sh`)
- **TLS 1.3** — handshake byte overhead per key-exchange group, per server-certificate signature, and full certificate chain; plus real handshake *time* under simulated network conditions (`tc netem`). (`tls-pki/`)
- **PKI** — X.509 certificate size per signature algorithm. (`tls-pki/`)
- **Load** — throughput scaling under concurrency (1 to 32 workers). (`run_load.sh`)
- **Cross-architecture** — the core timing re-run on a real mobile ARM SoC (Xiaomi 17 / MediaTek MT6899, arm64) via Termux, versus x86. No root, wall-clock only. (`progress/arm/`)
- **Constant-time (side-channel)** — every algorithm run under Valgrind with secret key material marked undefined (ctgrind); any secret-dependent branch/memory access is flagged. Plus a **dudect** timing-leakage test (Welch t-test on key-dependent `sign` time). Both include a positive control proving the tests catch real leaks. (`progress/constant_time/`)

## Run

```bash
cd progress
pip install liboqs-python cryptography
python bench_core.py --iters 100 && python plot_results.py   # core benchmark + charts
python plot_mem.py                                            # derived memory-footprint chart
bash run_constrained.sh                                       # Docker CPU/RAM limits
bash run_load.sh                                              # concurrency scaling
cd tls-pki && bash run_tls_pki.sh && cd ..                    # TLS handshake bytes + cert sizes
python plot_lab.py                                            # lab scenario charts
```

Requires Linux or WSL2, Docker, and Python 3.10+.

## Key results (x86: Intel Core i9-13950HX · mobile ARM: MediaTek MT6899)

- **Key exchange** — ML-KEM is thousands of times faster than RSA at key generation (`~0.01 ms` vs `~104 ms`).
- **CPU cycles (rdtsc)** — two expensive corners: Falcon key generation (`7.8-26M` cycles) and SLH-DSA signing (`36-784M` cycles, the `128S` variant ~`784M`); ML-KEM/ML-DSA stay in the tens-to-hundreds of thousands.
- **Mobile ARM vs x86** (both liboqs 0.18, same harness, median of 3 runs) — the slowdown is sharply family-dependent: hash-based SLH-DSA is a flat `~1.6x` across all operations (pure hashing), lattice ML-KEM/ML-DSA `~4-7x` (still sub-millisecond on mobile), while **Falcon signing is `~35-38x` slower** — its floating-point Gaussian sampling bottlenecks the mobile FPU (Falcon *verify*, no float, is only `~2.5x`). SLH-DSA-128S signing reaches `~530 ms` on mobile. Validated at N=10 (per-op 95% CI <~3% on both platforms). (`figures/arm_vs_x86.png`, `progress/results/n10_stability.md`)
- **Constant-time** — all four NIST families (ML-KEM, ML-DSA, Falcon, SLH-DSA) pass the ctgrind test on x86: no secret-dependent branch or memory access in the liboqs reference code (ML-KEM's only flags are the test harness's own shared-secret compare). A positive control confirms the method is sensitive. Falcon's floating-point *instruction* timing — which ctgrind cannot see — was additionally probed with **dudect**: no key-dependent timing leak up to N=1e6 (positive control |t|=244 validates it), though Falcon's rejection sampling limits the test's power so this is empirical, not a formal proof.
- **Signatures** — no single winner: `ML-DSA` is balanced, `Falcon` has the smallest signature but slow key generation, `SLH-DSA` is the most conservative but slowest and largest.
- **Memory footprint** — signature footprint spans `162 B` (ECDSA) to `~50 KB` (SLH-DSA-256F); `Falcon` is the lightest PQC option (`~2.9 KB`), `ML-DSA` mid-range.
- **Working memory (measured, massif)** — nearly inverse to signature size: `SLH-DSA` uses `~6 KB` stack despite huge signatures, while `ML-DSA-87`/`Falcon-1024` use `85-113 KB` (NTT/FFT). Storage-heavy vs compute-heavy are opposite axes.
- **Resource-constrained** — lightweight algorithms (ML-KEM, ML-DSA, ECDSA) stay fast even at 0.5 CPU; SLH-DSA signing and Falcon keygen degrade below one core, and RSA keygen (already slow) balloons to `~290 ms` for RSA-3072.
- **TLS 1.3** — PQC key exchange inflates the handshake by `~2.5-4x` versus classical X25519.
- **PQC certificates (TLS)** — a PQC-signed server certificate inflates the handshake further: ML-DSA-65 `~3.4x` and Falcon-512 `~1.6x` vs a classical ECDSA cert (same KEX group). With a full chain, a fully-PQC handshake (`17.4 KB`) is `~4.5x` a fully-classical one.
- **Network latency** — that byte overhead becomes real latency only on constrained links: negligible (`~5 ms`) on broadband/mobile, but `+130 ms` (`~1.35x`) on a 1 Mbit link.
- **Mutual TLS (mTLS)** — a PQC client certificate makes the cost bidirectional: an ML-DSA-65 client cert pushes the written direction to `10.5 KB` (`~6.3x`), total handshake `~3.6x` vs server-auth.
- **Session resumption** — a resumed handshake sends no certificate, so PQC's cert cost (`~8.6 KB`) disappears: resumed PQC handshake `3.3 KB` vs full `11.9 KB`.
- **Packet-loss fragility** — spanning more packets, PQC's tail latency degrades more under loss: at 5% loss, p90 is `1166 ms` vs classical `529 ms` (`~2.2x`), while the median stays flat.
- **PKI** — PQC certificates are `5-20x` larger than classical (ML-DSA-87 `7.5 KB` vs ECDSA `0.4 KB`).
- **Load** — scales to `~5x` throughput at 32 workers, with diminishing returns past ~8; pinning to physical cores confirms the plateau is architectural (hybrid P/E cores), not hyperthreading.

Charts in `figures/`.

## Credits

Open Quantum Safe (`liboqs`, `liboqs-python`, `oqs-provider`); python `cryptography` for the classical reference.

## License

MIT — see `LICENSE`.

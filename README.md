# PQC Benchmark Lab

A hands-on lab that benchmarks the NIST post-quantum cryptography standards — ML-KEM (FIPS 203), ML-DSA (FIPS 204), SLH-DSA (FIPS 205) and Falcon/FN-DSA — against the classical algorithms they replace (RSA, ECDSA), using the Open Quantum Safe project (`liboqs`, `oqs-provider`). It measures performance, size, and real-deployment cost with reproducible scripts and Docker.

## What it measures

- **Core** — key and signature sizes, and `keygen` / `sign` / `verify` / `encaps` / `decaps` timings. (`bench_core.py`)
- **Resource-constrained** — the core benchmark re-run under Docker CPU/RAM limits, from 4 cores down to 0.5 core. (`run_constrained.sh`)
- **TLS 1.3** — handshake byte overhead per key-exchange group: classical, PQC, and hybrid. (`tls-pki/`)
- **PKI** — X.509 certificate size per signature algorithm. (`tls-pki/`)
- **Load** — throughput scaling under concurrency (1 to 32 workers). (`run_load.sh`)

## Run

```bash
cd progress
pip install liboqs-python cryptography
python bench_core.py --iters 100 && python plot_results.py   # core benchmark + charts
bash run_constrained.sh                                       # Docker CPU/RAM limits
bash run_load.sh                                              # concurrency scaling
cd tls-pki && bash run_tls_pki.sh && cd ..                    # TLS handshake bytes + cert sizes
python plot_lab.py                                            # lab scenario charts
```

Requires Linux or WSL2, Docker, and Python 3.10+.

## Key results (Intel Core i9-13950HX)

- **Key exchange** — ML-KEM is thousands of times faster than RSA at key generation (`~0.01 ms` vs `~104 ms`).
- **Signatures** — no single winner: `ML-DSA` is balanced, `Falcon` has the smallest signature but slow key generation, `SLH-DSA` is the most conservative but slowest and largest.
- **Resource-constrained** — lightweight algorithms (ML-KEM, ML-DSA) stay fast even at 0.5 CPU; SLH-DSA signing and Falcon key generation degrade sharply below one full core.
- **TLS 1.3** — PQC key exchange inflates the handshake by `~2.5-4x` versus classical X25519.
- **PKI** — PQC certificates are `5-20x` larger than classical (ML-DSA-87 `7.5 KB` vs ECDSA `0.4 KB`).
- **Load** — scales to `~5x` throughput at 32 workers, with diminishing returns past ~8.

Charts in `figures/`.

## Credits

Open Quantum Safe (`liboqs`, `liboqs-python`, `oqs-provider`); python `cryptography` for the classical reference.

## License

MIT — see `LICENSE`.

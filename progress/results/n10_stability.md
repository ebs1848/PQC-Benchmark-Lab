# N=10 Stability (cross-architecture core timing)

Both cross-architecture baselines were re-run N=10 to validate statistical stability:
x86 = Intel i9-13950HX (Docker, liboqs 0.18-dev, commit c6afe36); ARM = Xiaomi 17 /
MediaTek MT6899 (Termux). Each value below is the median across the 10 runs; the 95%
confidence interval is the Student-t interval (n=10) over the 10 run-medians.

| op | ARM median | ARM 95% CI | x86 median | x86 95% CI |
|---|---|---|---|---|
| ML-KEM-768 encaps | 0.047 ms | ±1.6% | 0.0077 ms | ±2.0% |
| ML-DSA-65 sign | 0.382 ms | ±2.7% | 0.065 ms | ±3.2% |
| Falcon-512 keygen | 13.88 ms | ±2.5% | 3.46 ms | ±1.6% |
| Falcon-512 sign | 4.42 ms | ±1.8% | 0.124 ms | ±1.7% |
| SLH-DSA-128S sign | 531.2 ms | ±0.2% | 333.1 ms | ±2.0% |

CIs are tight (<~3%) on both platforms, so the reported medians are statistically stable.
(The x86 N=10 was taken with adequate cooling so that machine-specific thermal throttling
does not bias the result.)

Reproduce: wrap `run_arm.sh` (one pass) in a loop, e.g. `for i in $(seq 1 10); do ...; done`.

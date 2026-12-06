# N=10 Stability & Thermal Characterization (cross-architecture core timing)

Both cross-architecture baselines were re-run N=10 to validate statistical stability:
x86 = Intel i9-13950HX (Docker, liboqs 0.18-dev, commit c6afe36); ARM = Xiaomi 17 /
MediaTek MT6899 (Termux). x86 run under two cooling conditions (default, fans-max).

## Per-operation 95% confidence interval (t, n=10) — headline ops
| op | ARM median | ARM 95% CI | x86 (fans) median | x86 95% CI |
|---|---|---|---|---|
| ML-KEM-768 encaps | 0.047 ms | ±1.6% | 0.0077 ms | ±2.0% |
| ML-DSA-65 sign | 0.382 ms | ±2.7% | 0.065 ms | ±3.2% |
| Falcon-512 keygen | 13.88 ms | ±2.5% | 3.46 ms | ±1.6% |
| Falcon-512 sign | 4.42 ms | ±1.8% | 0.124 ms | ±1.7% |
| SLH-DSA-128S sign | 531.2 ms | ±0.2% | 333.1 ms | ±2.0% |

CIs are tight on both platforms → the reported medians are statistically stable.

## Thermal (sustained load, run1 → run10 drift)
- **Mobile ARM (phone):** stable, no upward drift (run 1 only slightly "cold"); the SoC
  sustains the back-to-back load without throttling.
- **x86 i9, default cooling:** throttles ~15–30% on the heaviest ops by run 10
  (SLH-128S sign 1.15×, Falcon-512 keygen 1.18×, SLH-128F sign 1.30×).
- **x86 i9, active cooling (fans max):** drift drops to ~4–7% (1.04–1.07×).

Medians are nearly identical across all three conditions, so the reported medians are
robust to this drift; the fan-cooled run is used as the clean x86 steady-state baseline.

Reproduce: wrap `run_arm.sh` (one pass) in a loop, e.g. `for i in $(seq 1 10); do ...; done`.

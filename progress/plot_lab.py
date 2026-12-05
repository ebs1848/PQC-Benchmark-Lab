#!/usr/bin/env python3
"""Generate charts from the lab scenarios (resource-constrained, TLS, PKI, load)."""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.patches import Patch

OUT = "../figures"
import os; os.makedirs(OUT, exist_ok=True)

C = {"MLKEM": "#4C72B0", "MLDSA": "#55A868", "FALCON": "#C44E52",
     "SLHDSA": "#8172B3", "RSA": "#CCB974", "ECDSA": "#64B5CD",
     "CLASSIC": "#64B5CD", "PQC": "#4C72B0", "HYBRID": "#8172B3"}

# ---------- 1) Resource-constrained: median time vs CPU limit ----------
cpu = ["4 CPU", "2 CPU", "1 CPU", "0.5 CPU"]
data = {
    "ML-KEM-768 keygen": ([0.0095, 0.0098, 0.0095, 0.0096], C["MLKEM"]),
    "ML-DSA-65 sign":    ([0.063, 0.072, 0.068, 0.061], C["MLDSA"]),
    "Falcon-512 keygen": ([3.55, 3.63, 3.58, 4.77], C["FALCON"]),
    "SLH-DSA-128F sign": ([14.97, 15.11, 15.64, 67.28], C["SLHDSA"]),
}
fig, ax = plt.subplots(figsize=(9, 5.5))
x = np.arange(len(cpu))
for name, (vals, col) in data.items():
    ax.plot(x, vals, "o-", color=col, label=name, linewidth=2, markersize=7)
ax.set_yscale("log")
ax.set_xticks(x); ax.set_xticklabels(cpu)
ax.set_ylabel("Median time (ms, log scale)")
ax.set_xlabel("CPU limit (strongest to weakest)")
ax.set_title("Performance Under Resource Constraints")
ax.grid(axis="y", which="both", alpha=0.25)
ax.legend(fontsize=9)
ax.annotate("heavy algorithms\ndegrade at 0.5 core", xy=(3, 67.28), xytext=(1.4, 30),
            fontsize=8, arrowprops=dict(arrowstyle="->", color="gray"))
fig.tight_layout(); fig.savefig(f"{OUT}/constrained_times.png", dpi=150); plt.close(fig)

# ---------- 2) TLS handshake bytes ----------
groups = ["X25519\n(classical)", "mlkem512", "mlkem768", "mlkem1024", "X25519\nMLKEM768\n(hybrid)"]
read = [757, 1510, 1828, 2310, 1862]
written = [287, 1047, 1431, 1815, 1463]
cols = [C["CLASSIC"], C["PQC"], C["PQC"], C["PQC"], C["HYBRID"]]
fig, ax = plt.subplots(figsize=(9, 5.5))
total = [r + w for r, w in zip(read, written)]
bars = ax.bar(groups, total, color=cols)
for b, t in zip(bars, total):
    ax.text(b.get_x() + b.get_width()/2, t, f"{t:,} B", ha="center", va="bottom", fontsize=9)
ax.set_ylabel("Handshake bytes (read + written)")
ax.set_title("TLS 1.3 Handshake Size — by Key-Exchange Group")
ax.legend(handles=[Patch(facecolor=C["CLASSIC"], label="Classical"),
                   Patch(facecolor=C["PQC"], label="PQC (ML-KEM)"),
                   Patch(facecolor=C["HYBRID"], label="Hybrid")], fontsize=9)
fig.tight_layout(); fig.savefig(f"{OUT}/tls_handshake_bytes.png", dpi=150); plt.close(fig)

# ---------- 3) PKI certificate sizes ----------
certs = [("ECDSA-P256", 386, C["ECDSA"]), ("RSA-2048", 777, C["RSA"]),
         ("Falcon-512", 1792, C["FALCON"]), ("Falcon-1024", 3304, C["FALCON"]),
         ("ML-DSA-44", 3977, C["MLDSA"]), ("ML-DSA-65", 5506, C["MLDSA"]),
         ("ML-DSA-87", 7464, C["MLDSA"])]
labels = [c[0] for c in certs]; vals = [c[1] for c in certs]; cols = [c[2] for c in certs]
fig, ax = plt.subplots(figsize=(9, 5.5))
bars = ax.bar(labels, vals, color=cols)
ax.set_yscale("log")
for b, v in zip(bars, vals):
    ax.text(b.get_x() + b.get_width()/2, v, f"{v:,}", ha="center", va="bottom", fontsize=9)
ax.set_ylabel("Certificate size (DER, bytes, log scale)")
ax.set_title("X.509 Certificate Size — by Signature Algorithm")
ax.set_xticklabels(labels, rotation=20, ha="right")
ax.legend(handles=[Patch(facecolor=C["ECDSA"], label="Classical"),
                   Patch(facecolor=C["FALCON"], label="Falcon"),
                   Patch(facecolor=C["MLDSA"], label="ML-DSA")], fontsize=9)
fig.tight_layout(); fig.savefig(f"{OUT}/pki_cert_sizes.png", dpi=150); plt.close(fig)

# ---------- 4) Load scaling (speedup) ----------
workers = [1, 2, 4, 8, 16, 32]
mldsa = [1.00, 1.77, 2.80, 3.89, 4.48, 4.99]
mlkem = [1.00, 1.84, 2.92, 4.06, 4.77, 5.56]
fig, ax = plt.subplots(figsize=(9, 5.5))
ax.plot(workers, workers, "--", color="gray", alpha=0.6, label="Ideal (linear)")
ax.plot(workers, mldsa, "o-", color=C["MLDSA"], linewidth=2, markersize=7, label="ML-DSA-65 sign")
ax.plot(workers, mlkem, "s-", color=C["MLKEM"], linewidth=2, markersize=7, label="ML-KEM-768 decaps")
ax.set_xscale("log", base=2); ax.set_xticks(workers); ax.set_xticklabels(workers)
ax.set_xlabel("Parallel workers"); ax.set_ylabel("Speedup (vs 1 worker)")
ax.set_title("Scaling Under Concurrency (i9-13950HX, 32 logical cores)")
ax.grid(alpha=0.25); ax.legend(fontsize=9)
fig.tight_layout(); fig.savefig(f"{OUT}/load_scaling.png", dpi=150); plt.close(fig)

print("OK:", os.listdir(OUT))

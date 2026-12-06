#!/usr/bin/env python3
"""Aggregate the final_verify.sh repeats into mean +/- std tables."""
import csv, glob, os, statistics, sys

vroot = sys.argv[1] if len(sys.argv) > 1 else "results/verify"
R = int(sys.argv[2]) if len(sys.argv) > 2 else 3
OUT = os.path.join(vroot, "aggregated"); os.makedirs(OUT, exist_ok=True)

def latest(pattern):
    hits = sorted(glob.glob(pattern))
    return hits[-1] if hits else None

def ms(x):
    m = statistics.mean(x); s = statistics.pstdev(x) if len(x) > 1 else 0.0
    return m, s

# ---------- core timings: median_ms per (alg, op) across runs ----------
core = {}   # (alg,op) -> [median per run]
for i in range(1, R+1):
    f = latest(os.path.join(vroot, f"core/run{i}", "timings-*.csv"))
    if not f: continue
    for r in csv.DictReader(open(f)):
        core.setdefault((r["algorithm"], r["operation"]), []).append(float(r["median_ms"]))
with open(os.path.join(OUT, "core_timings.csv"), "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(["algorithm","operation","median_ms_mean","median_ms_std","runs"])
    print("\n== CORE timings (median ms, mean +/- std) ==")
    for (alg, op), vals in sorted(core.items()):
        m, s = ms(vals); w.writerow([alg, op, f"{m:.4f}", f"{s:.4f}", len(vals)])
    for alg in ["ML-KEM-768","ML-DSA-65","Falcon-512","RSA-2048"]:
        for op in ["keygen","sign","decaps"]:
            if (alg,op) in core:
                m,s = ms(core[(alg,op)]); print(f"  {alg:<12} {op:<7} {m:8.4f} +/- {s:.4f} ms")

# ---------- load: ops/sec per worker across runs ----------
print("\n== LOAD throughput (ops/sec, mean +/- std) ==")
with open(os.path.join(OUT, "load.csv"), "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(["alg","op","workers","ops_mean","ops_std","runs"])
    for tag in ["ML-DSA-65-sign","ML-KEM-768-decaps"]:
        byw = {}
        for i in range(1, R+1):
            f = latest(os.path.join(vroot, f"load/run{i}", f"load-{tag}-*.csv"))
            if not f: continue
            for r in csv.DictReader(open(f)):
                byw.setdefault(int(r["workers"]), []).append(float(r["ops_per_sec"]))
        print(f"  {tag}:")
        for wk in sorted(byw):
            m, s = ms(byw[wk]); w.writerow([tag, "", wk, f"{m:.1f}", f"{s:.1f}", len(byw[wk])])
            print(f"    workers={wk:>2}  {m:11.1f} +/- {s:8.1f}")

# ---------- tls/pki: determinism check (bytes should be constant) ----------
def agg_bytes(subfile, keycol, valcol, title):
    byk = {}
    for i in range(1, R+1):
        f = os.path.join(vroot, f"tlspki/run{i}", subfile)
        if not os.path.exists(f): continue
        for r in csv.DictReader(open(f)):
            byk.setdefault(r[keycol], []).append(int(r[valcol]))
    print(f"\n== {title} (mean +/- std over runs; std~0 => deterministic) ==")
    for k, vals in byk.items():
        m, s = ms(vals); print(f"  {k:<28} {m:9.1f} +/- {s:.1f}")
    return byk

agg_bytes("cert_sizes.csv", "algorithm", "cert_der_bytes", "PKI cert sizes (DER bytes)")
agg_bytes("tls_handshake.csv", "group", "total_bytes", "TLS handshake bytes by KEX group")
agg_bytes("tls_handshake_pqccert.csv", "server_cert_sig", "total_bytes", "TLS handshake bytes by server cert sig")
# ---------- resumption (deterministic) ----------
rf = os.path.join(vroot, "resumption", "tls_resumption.csv")
if os.path.exists(rf):
    print("\n== Session resumption (handshake total bytes) ==")
    for r in csv.DictReader(open(rf)):
        print(f"  {r['config']:<28} {r['mode']:<8} {r['total_bytes']:>7} B")

# ---------- working memory (deterministic) ----------
mf = os.path.join(vroot, "mem", "mem_work.csv")
if os.path.exists(mf):
    print("\n== Working memory (peak stack / heap, KB; deterministic) ==")
    for r in csv.DictReader(open(mf)):
        print(f"  {r['algorithm']:<26} stack={int(r['stack_peak_B'])/1024:6.1f} KB   heap={int(r['heap_peak_B'])/1024:6.1f} KB")

print(f"\n>>> aggregated CSVs in {OUT}/")

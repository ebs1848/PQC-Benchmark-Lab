#!/usr/bin/env python3
"""
Derived memory-footprint chart — key material + output buffer per algorithm.
Footprint = public key + secret key + signature, computed from the size CSV
(deterministic; no separate runtime measurement needed). This is the memory an
implementation must hold for a keygen/sign/verify cycle, and it discriminates
the families far better than coarse process-RSS sampling.
Usage:
  python plot_mem.py --sizes "sizes-*.csv" --out-dir ../figures
"""
import argparse
import csv
import glob
import os

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

FAMILY_COLORS = {
    "ML-KEM": "#4C72B0", "ML-DSA": "#55A868", "Falcon": "#C44E52",
    "SLH-DSA": "#8172B3", "RSA": "#CCB974", "ECDSA": "#64B5CD", "other": "#999999",
}
LABELS = {
    "en": {"title": "Memory Footprint per Signature Algorithm\n(public key + secret key + signature)",
           "y": "Footprint (bytes, log scale)"},
    "tr": {"title": "İmza Algoritması Başına Bellek Ayak İzi\n(public key + secret key + imza)",
           "y": "Ayak izi (byte, log ölçek)"},
}


def pretty(n):
    return n.replace("SLH_DSA_PURE_SHA2_", "SLH-DSA-")


def family(a):
    for k in ("ML-KEM", "ML-DSA", "Falcon", "RSA", "ECDSA"):
        if a.startswith(k):
            return k
    return "SLH-DSA" if "SLH" in a else "other"


def ival(x):
    try:
        return int(x)
    except (TypeError, ValueError):
        return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sizes", default="sizes-*.csv")
    ap.add_argument("--out-dir", default="../figures")
    ap.add_argument("--lang", default="en", choices=["en", "tr"])
    a = ap.parse_args()

    path = sorted(glob.glob(a.sizes))[-1]
    rows = list(csv.DictReader(open(path)))
    items = []
    for r in rows:
        if r.get("signature"):
            fp = ival(r["public_key"]) + ival(r["secret_key"]) + ival(r["signature"])
            items.append((pretty(r["algorithm"]), fp, family(r["algorithm"])))
    items.sort(key=lambda t: t[1])
    labels = [i[0] for i in items]
    vals = [i[1] for i in items]
    cols = [FAMILY_COLORS[i[2]] for i in items]

    os.makedirs(a.out_dir, exist_ok=True)
    fig, ax = plt.subplots(figsize=(12, 5.5))
    bars = ax.bar(labels, vals, color=cols)
    ax.set_yscale("log")
    for b, v in zip(bars, vals):
        ax.text(b.get_x() + b.get_width() / 2, v, f"{v:,}", ha="center", va="bottom", fontsize=8)
    t = LABELS[a.lang]
    ax.set_ylabel(t["y"])
    ax.set_title(t["title"])
    ax.set_xticks(range(len(labels)))
    ax.set_xticklabels(labels, rotation=45, ha="right")
    fams = list(dict.fromkeys(i[2] for i in items))
    ax.legend(handles=[Patch(facecolor=FAMILY_COLORS[f], label=f) for f in fams], fontsize=8)
    fig.tight_layout()
    fig.savefig(os.path.join(a.out_dir, "mem_footprint.png"), dpi=150)
    plt.close(fig)
    print("wrote", os.path.join(a.out_dir, "mem_footprint.png"))


if __name__ == "__main__":
    main()

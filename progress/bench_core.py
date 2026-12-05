#!/usr/bin/env python3
"""
Core benchmark script — Post-Quantum Cryptography
=================================================
Performance and size comparison of PQC algorithms (liboqs) against
classical algorithms (RSA/ECDSA, cryptography).

Measured:
  KEM  : keygen / encaps / decaps times + key and ciphertext sizes
  SIG  : keygen / sign / verify times + key and signature sizes
  Classical: RSA (OAEP + PSS), ECDSA — for comparison

Output: timings.csv and sizes.csv under results/ + console summary.

Usage:
  python bench_core.py --iters 100
  python bench_core.py --iters 50 --kems ML-KEM-768 --sigs ML-DSA-65,Falcon-512
"""
import argparse
import csv
import os
import platform
import statistics
import time
from datetime import datetime, timezone

import oqs
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, padding, rsa

# --- Default algorithm sets -------------------------------------------------
DEFAULT_KEMS = ["ML-KEM-512", "ML-KEM-768", "ML-KEM-1024"]
DEFAULT_SIGS = [
    "ML-DSA-44", "ML-DSA-65", "ML-DSA-87",
    "Falcon-512", "Falcon-1024",
    # SLH-DSA = NIST standard name for SPHINCS+ (liboqs 0.16). 'F'=fast/large, 'S'=slow/small.
    "SLH_DSA_PURE_SHA2_128F", "SLH_DSA_PURE_SHA2_128S",
    "SLH_DSA_PURE_SHA2_192F", "SLH_DSA_PURE_SHA2_256F",
]
# Classical: (label, "rsa"/"ecdsa", parameter)
DEFAULT_CLASSICAL = [
    ("RSA-2048", "rsa", 2048),
    ("RSA-3072", "rsa", 3072),
    ("ECDSA-P256", "ecdsa", ec.SECP256R1),
    ("ECDSA-P384", "ecdsa", ec.SECP384R1),
]


def timeit(fn, iters):
    """Run fn iters times; return each call's duration in ms."""
    samples = []
    for _ in range(iters):
        t0 = time.perf_counter()
        fn()
        samples.append((time.perf_counter() - t0) * 1000.0)
    return samples


def summarize(samples):
    return {
        "mean_ms": statistics.mean(samples),
        "median_ms": statistics.median(samples),
        "stdev_ms": statistics.pstdev(samples) if len(samples) > 1 else 0.0,
        "min_ms": min(samples),
        "max_ms": max(samples),
        "iters": len(samples),
    }


# --- PQC KEM -----------------------------------------------------------------
def bench_kem(alg, iters):
    with oqs.KeyEncapsulation(alg) as kem:
        d = kem.details
        kg = timeit(kem.generate_keypair, iters)
        pk = kem.generate_keypair()
        enc = timeit(lambda: kem.encap_secret(pk), iters)
        ct, _ = kem.encap_secret(pk)
        dec = timeit(lambda: kem.decap_secret(ct), iters)
    sizes = {
        "public_key": d["length_public_key"],
        "secret_key": d["length_secret_key"],
        "ciphertext": d["length_ciphertext"],
        "signature": "",
        "nist_level": d.get("claimed_nist_level", ""),
    }
    ops = {"keygen": kg, "encaps": enc, "decaps": dec}
    return ops, sizes


# --- PQC Signature -----------------------------------------------------------
def bench_sig(alg, iters, message):
    with oqs.Signature(alg) as sig:
        d = sig.details
        kg = timeit(sig.generate_keypair, iters)
        pk = sig.generate_keypair()
        sg = timeit(lambda: sig.sign(message), iters)
        signature = sig.sign(message)
        vf = timeit(lambda: sig.verify(message, signature, pk), iters)
    sizes = {
        "public_key": d["length_public_key"],
        "secret_key": d["length_secret_key"],
        "ciphertext": "",
        "signature": d["length_signature"],
        "nist_level": d.get("claimed_nist_level", ""),
    }
    ops = {"keygen": kg, "sign": sg, "verify": vf}
    return ops, sizes


# --- Classical ---------------------------------------------------------------
def bench_rsa(bits, iters, message):
    kg = timeit(lambda: rsa.generate_private_key(public_exponent=65537, key_size=bits), iters)
    key = rsa.generate_private_key(public_exponent=65537, key_size=bits)
    pub = key.public_key()
    # OAEP encryption (KEM-like comparison)
    oaep = padding.OAEP(mgf=padding.MGF1(hashes.SHA256()), algorithm=hashes.SHA256(), label=None)
    enc = timeit(lambda: pub.encrypt(b"0" * 32, oaep), iters)
    ct = pub.encrypt(b"0" * 32, oaep)
    dec = timeit(lambda: key.decrypt(ct, oaep), iters)
    # PSS signature
    pss = padding.PSS(mgf=padding.MGF1(hashes.SHA256()), salt_length=padding.PSS.MAX_LENGTH)
    sg = timeit(lambda: key.sign(message, pss, hashes.SHA256()), iters)
    signature = key.sign(message, pss, hashes.SHA256())
    vf = timeit(lambda: pub.verify(signature, message, pss, hashes.SHA256()), iters)
    pub_der = pub.public_bytes(serialization.Encoding.DER,
                               serialization.PublicFormat.SubjectPublicKeyInfo)
    sizes = {
        "public_key": len(pub_der),
        "secret_key": len(key.private_bytes(serialization.Encoding.DER,
                                            serialization.PrivateFormat.PKCS8,
                                            serialization.NoEncryption())),
        "ciphertext": len(ct),
        "signature": len(signature),
        "nist_level": "",
    }
    ops = {"keygen": kg, "encaps": enc, "decaps": dec, "sign": sg, "verify": vf}
    return ops, sizes


def bench_ecdsa(curve_cls, iters, message):
    kg = timeit(lambda: ec.generate_private_key(curve_cls()), iters)
    key = ec.generate_private_key(curve_cls())
    pub = key.public_key()
    algo = ec.ECDSA(hashes.SHA256())
    sg = timeit(lambda: key.sign(message, algo), iters)
    signature = key.sign(message, algo)
    vf = timeit(lambda: pub.verify(signature, message, algo), iters)
    pub_der = pub.public_bytes(serialization.Encoding.DER,
                               serialization.PublicFormat.SubjectPublicKeyInfo)
    sizes = {
        "public_key": len(pub_der),
        "secret_key": len(key.private_bytes(serialization.Encoding.DER,
                                            serialization.PrivateFormat.PKCS8,
                                            serialization.NoEncryption())),
        "ciphertext": "",
        "signature": len(signature),  # DER-encoded, variable length
        "nist_level": "",
    }
    ops = {"keygen": kg, "sign": sg, "verify": vf}
    return ops, sizes


# --- Run ---------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser(description="PQC core benchmark")
    ap.add_argument("--iters", type=int, default=100, help="repetitions per operation")
    ap.add_argument("--kems", default="", help="comma-separated KEM list ('none' = skip)")
    ap.add_argument("--sigs", default="", help="comma-separated signature list ('none' = skip)")
    ap.add_argument("--msg-size", type=int, default=1024, help="message size to sign (bytes)")
    ap.add_argument("--no-classical", action="store_true", help="skip classical algorithms")
    ap.add_argument("--out-dir", default="results", help="output folder")
    args = ap.parse_args()

    message = os.urandom(args.msg_size)
    os.makedirs(args.out_dir, exist_ok=True)

    enabled_kems = set(oqs.get_enabled_kem_mechanisms())
    enabled_sigs = set(oqs.get_enabled_sig_mechanisms())

    kems = DEFAULT_KEMS if args.kems == "" else ([] if args.kems == "none" else args.kems.split(","))
    sigs = DEFAULT_SIGS if args.sigs == "" else ([] if args.sigs == "none" else args.sigs.split(","))

    timing_rows, size_rows = [], []

    def record(category, alg, ops, sizes):
        for op, samples in ops.items():
            s = summarize(samples)
            timing_rows.append({"category": category, "algorithm": alg, "operation": op,
                                "nist_level": sizes["nist_level"], **s})
        size_rows.append({"category": category, "algorithm": alg, **sizes})

    print(f"# Environment: {platform.platform()} | Python {platform.python_version()} | "
          f"liboqs {oqs.oqs_version()} | iters={args.iters}")

    for alg in kems:
        if alg not in enabled_kems:
            print(f"  [SKIP] KEM not found: {alg}")
            continue
        print(f"  KEM  {alg} ...", flush=True)
        ops, sizes = bench_kem(alg, args.iters)
        record("KEM", alg, ops, sizes)

    for alg in sigs:
        if alg not in enabled_sigs:
            print(f"  [SKIP] Signature not found: {alg}")
            continue
        print(f"  SIG  {alg} ...", flush=True)
        ops, sizes = bench_sig(alg, args.iters, message)
        record("SIG", alg, ops, sizes)

    if not args.no_classical:
        for label, kind, param in DEFAULT_CLASSICAL:
            print(f"  CLASSICAL {label} ...", flush=True)
            if kind == "rsa":
                ops, sizes = bench_rsa(param, args.iters, message)
            else:
                ops, sizes = bench_ecdsa(param, args.iters, message)
            record("CLASSICAL", label, ops, sizes)

    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S")
    tpath = os.path.join(args.out_dir, f"timings-{stamp}.csv")
    spath = os.path.join(args.out_dir, f"sizes-{stamp}.csv")

    with open(tpath, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["category", "algorithm", "operation", "nist_level",
                                          "mean_ms", "median_ms", "stdev_ms",
                                          "min_ms", "max_ms", "iters"])
        w.writeheader()
        w.writerows(timing_rows)

    with open(spath, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["category", "algorithm", "public_key", "secret_key",
                                          "ciphertext", "signature", "nist_level"])
        w.writeheader()
        w.writerows(size_rows)

    print(f"\n# Written:\n#   {tpath}\n#   {spath}")
    print("\n# Size summary (bytes):")
    print(f"{'algorithm':<28}{'pk':>8}{'sk':>9}{'ct':>8}{'sig':>8}")
    for r in size_rows:
        print(f"{r['algorithm']:<28}{str(r['public_key']):>8}{str(r['secret_key']):>9}"
              f"{str(r['ciphertext']):>8}{str(r['signature']):>8}")


if __name__ == "__main__":
    main()

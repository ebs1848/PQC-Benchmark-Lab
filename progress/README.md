# PQC Lab — Experimental Evaluation of Post-Quantum Cryptography

Benchmarks the performance and sizes of NIST post-quantum algorithms
(ML-KEM, ML-DSA, Falcon, SLH-DSA) and the classical algorithms they replace
(RSA, ECDSA).

---

## 1. Environment (tested)

- **OS:** WSL2 + Ubuntu on Windows
- **Python:** 3.13+ (system python)
- **Crypto library:** liboqs 0.16.0 + liboqs-python 0.16.0.2 (Open Quantum Safe)
- **Classical reference:** `cryptography`

### Setup (from scratch)

```bash
# build tools
sudo apt update
sudo apt install -y build-essential cmake ninja-build libssl-dev python3-venv python3-pip git

# project + isolated python environment
mkdir -p ~/pqc-lab && cd ~/pqc-lab
python3 -m venv .venv
source .venv/bin/activate
pip install -U pip wheel
pip install liboqs-python cryptography   # the first 'import oqs' compiles liboqs (a few min)

# verify
python -c "import oqs; print('liboqs:', oqs.oqs_version())"
```

> Note: liboqs 0.16 exposes SPHINCS+ under its NIST standard name **SLH-DSA**
> (e.g. `SLH_DSA_PURE_SHA2_128F`). 'F' = fast/large signature, 'S' = slow/small signature.

---

## 2. Run

```bash
cd ~/pqc-lab
source .venv/bin/activate
python bench_core.py --iters 100
```

Options:
- `--iters N`      : repetitions per operation (default 100; 1000 recommended for the report)
- `--kems a,b`     : only specific KEMs ('none' = skip)
- `--sigs a,b`     : only specific signatures ('none' = skip)
- `--no-classical` : skip classical algorithms
- `--msg-size N`   : message size to sign (bytes, default 1024)
- `--out-dir DIR`  : output folder (default `results/`)

---

## 3. Output

Two timestamped CSVs under `results/`:
- `timings-*.csv` : mean, median, std-dev, min, max per algorithm/operation (ms)
- `sizes-*.csv`   : public key, secret key, ciphertext, signature sizes (bytes)

---

## 4. Measured algorithms (default)

| Type      | Algorithms |
|-----------|------------|
| KEM       | ML-KEM-512 / 768 / 1024 |
| Signature | ML-DSA-44 / 65 / 87 · Falcon-512 / 1024 · SLH-DSA-SHA2 (128F/128S/192F/256F) |
| Classical | RSA-2048 / 3072 (OAEP + PSS) · ECDSA P-256 / P-384 |

---

## 5. Environment note (for the report)

Measurements were taken in the following environment:

```bash
# record environment info
{ echo "Date: $(date -u)"; echo "CPU: $(lscpu | grep 'Model name' | sed 's/Model name:[ ]*//')"; \
  echo "Cores: $(nproc)"; grep Mem /proc/meminfo | head -1; \
  echo "Kernel: $(uname -r)"; python --version; \
  python -c "import oqs; print('liboqs:', oqs.oqs_version())"; } | tee results/environment.txt
```

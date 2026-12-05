# Resource-constrained lab environment — runs bench_core.py under limited CPU/RAM.
FROM ubuntu:24.04

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake ninja-build libssl-dev \
        python3-venv python3-pip git ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /lab
RUN python3 -m venv /venv
ENV PATH=/venv/bin:$PATH
RUN pip install -U pip wheel && pip install liboqs-python cryptography

# Compile the liboqs C library once at image build time (so runtime is fast)
RUN python -c "import oqs; print('liboqs', oqs.oqs_version())"

COPY bench_core.py /lab/bench_core.py
ENTRYPOINT ["python", "/lab/bench_core.py"]

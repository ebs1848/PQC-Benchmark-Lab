# oqs-provider environment: liboqs + oqs-provider, on top of OpenSSL 3.4 (ubuntu:25.04).
# The newer OpenSSL (>=3.2) is required so TLS accepts PQC-signed server certificates.
# Reproduces the TLS/PKI measurements (certificate size + TLS 1.3 handshake bytes).
FROM ubuntu:25.04

RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential cmake ninja-build git libssl-dev openssl pkg-config ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build
# liboqs (shared library)
RUN git clone --depth 1 https://github.com/open-quantum-safe/liboqs \
 && cmake -S liboqs -B liboqs/build -DBUILD_SHARED_LIBS=ON -DOQS_BUILD_ONLY_LIB=ON -GNinja -DCMAKE_INSTALL_PREFIX=/usr/local \
 && ninja -C liboqs/build && ninja -C liboqs/build install && ldconfig

# oqs-provider (the OpenSSL 3 provider)
RUN git clone --depth 1 https://github.com/open-quantum-safe/oqs-provider \
 && cmake -S oqs-provider -B oqs-provider/build -DOPENSSL_ROOT_DIR=/usr -Dliboqs_DIR=/usr/local/lib/cmake/liboqs -GNinja \
 && ninja -C oqs-provider/build

ENV OPENSSL_MODULES=/build/oqs-provider/build/lib
ENV LD_LIBRARY_PATH=/usr/local/lib

WORKDIR /work
COPY measure_tls_pki.sh /measure_tls_pki.sh
RUN chmod +x /measure_tls_pki.sh
ENTRYPOINT ["/measure_tls_pki.sh"]

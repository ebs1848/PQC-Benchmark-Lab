/* arm_bench.c — PQC wall-clock timing harness (liboqs), architecture-agnostic.
 * Measures median per-operation time (clock_gettime CLOCK_MONOTONIC) for the
 * same algorithm set used in the x86 lab, so ARM and x86 results are comparable.
 * No root, no PMU: wall-clock only. Prints CSV to stdout.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#include <oqs/oqs.h>

static double now_ms(void){
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000.0 + ts.tv_nsec / 1e6;
}
static int dcmp(const void *a, const void *b){
    double x = *(const double*)a, y = *(const double*)b;
    return (x > y) - (x < y);
}
#define MAXS 4000
static double S[MAXS];
static double med(int n){
    if (n <= 0) return 0.0;
    qsort(S, n, sizeof(double), dcmp);
    return (n % 2) ? S[n/2] : (S[n/2-1] + S[n/2]) / 2.0;
}

static int BUDGET_MS = 1500;
static int MIN_SAMPLES = 5;

#define RUN(OPNAME, CAT, ALG, STMT) do { \
    int n = 0; double t0 = now_ms(); \
    STMT; /* warmup */ \
    while (1) { \
        double a = now_ms(); STMT; double b = now_ms(); \
        if (n < MAXS) S[n++] = b - a; \
        if (n >= MIN_SAMPLES && (now_ms() - t0) > BUDGET_MS) break; \
        if (n >= MAXS) break; \
    } \
    printf("%s,%s,%s,%.6f,%d\n", CAT, ALG, OPNAME, med(n), n); \
    fflush(stdout); \
} while (0)

static const char* pick_sig(const char **cands, int n){
    for (int i = 0; i < n; i++) if (OQS_SIG_alg_is_enabled(cands[i])) return cands[i];
    return cands[0];
}

static void do_kem(const char *alg){
    OQS_KEM *k = OQS_KEM_new(alg);
    if (!k){ fprintf(stderr, "# skip KEM (not enabled): %s\n", alg); return; }
    uint8_t *pk = malloc(k->length_public_key);
    uint8_t *sk = malloc(k->length_secret_key);
    uint8_t *ct = malloc(k->length_ciphertext);
    uint8_t *ss = malloc(k->length_shared_secret);
    uint8_t *ss2 = malloc(k->length_shared_secret);
    RUN("keygen", "KEM", alg, OQS_KEM_keypair(k, pk, sk));
    OQS_KEM_keypair(k, pk, sk);
    RUN("encaps", "KEM", alg, OQS_KEM_encaps(k, ct, ss, pk));
    OQS_KEM_encaps(k, ct, ss, pk);
    RUN("decaps", "KEM", alg, OQS_KEM_decaps(k, ss2, ct, sk));
    free(pk); free(sk); free(ct); free(ss); free(ss2);
    OQS_KEM_free(k);
}

static void do_sig(const char *alg){
    OQS_SIG *s = OQS_SIG_new(alg);
    if (!s){ fprintf(stderr, "# skip SIG (not enabled): %s\n", alg); return; }
    uint8_t *pk = malloc(s->length_public_key);
    uint8_t *sk = malloc(s->length_secret_key);
    uint8_t *sig = malloc(s->length_signature);
    size_t siglen = 0;
    uint8_t msg[1024]; memset(msg, 0x61, sizeof msg);
    RUN("keygen", "SIG", alg, OQS_SIG_keypair(s, pk, sk));
    OQS_SIG_keypair(s, pk, sk);
    RUN("sign", "SIG", alg, { siglen = s->length_signature;
                              OQS_SIG_sign(s, sig, &siglen, msg, sizeof msg, sk); });
    OQS_SIG_sign(s, sig, &siglen, msg, sizeof msg, sk);
    RUN("verify", "SIG", alg, OQS_SIG_verify(s, msg, sizeof msg, sig, siglen, pk));
    free(pk); free(sk); free(sig);
    OQS_SIG_free(s);
}

int main(void){
    OQS_init();
    if (getenv("BENCH_BUDGET_MS")) BUDGET_MS = atoi(getenv("BENCH_BUDGET_MS"));
    if (getenv("BENCH_MIN")) MIN_SAMPLES = atoi(getenv("BENCH_MIN"));

    printf("category,algorithm,operation,median_ms,samples\n");

    const char *kems[] = {"ML-KEM-512", "ML-KEM-768", "ML-KEM-1024"};
    for (size_t i = 0; i < sizeof kems / sizeof *kems; i++) do_kem(kems[i]);

    do_sig("ML-DSA-44");
    do_sig("ML-DSA-65");
    do_sig("ML-DSA-87");
    do_sig("Falcon-512");
    do_sig("Falcon-1024");

    const char *c128f[] = {"SLH_DSA_PURE_SHA2_128F","SLH-DSA-SHA2-128f","SPHINCS+-SHA2-128f-simple"};
    const char *c128s[] = {"SLH_DSA_PURE_SHA2_128S","SLH-DSA-SHA2-128s","SPHINCS+-SHA2-128s-simple"};
    const char *c192f[] = {"SLH_DSA_PURE_SHA2_192F","SLH-DSA-SHA2-192f","SPHINCS+-SHA2-192f-simple"};
    const char *c256f[] = {"SLH_DSA_PURE_SHA2_256F","SLH-DSA-SHA2-256f","SPHINCS+-SHA2-256f-simple"};
    do_sig(pick_sig(c128f, 3));
    do_sig(pick_sig(c128s, 3));
    do_sig(pick_sig(c192f, 3));
    do_sig(pick_sig(c256f, 3));

    return 0;
}

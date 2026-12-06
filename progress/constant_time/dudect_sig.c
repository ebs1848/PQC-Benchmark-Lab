/* dudect_sig.c — timing-leakage test for PQC signature signing (liboqs).
 *
 * dudect method (Reparaz, Balasch, Verbauwhede, 2016): measure sign() execution
 * time under two secret-key classes, randomly interleaved, then Welch's t-test
 * between the two timing distributions. |t| > ~4.5 => signing time depends on the
 * secret key (timing side-channel); |t| bounded => no key-dependent timing found.
 *
 * Classes: class 0 = fixed key A, class 1 = fixed key B (same message). Only the
 * secret key differs, so any systematic timing gap is key-dependent. dudect-style
 * upper-percentile cropping removes OS-scheduling outliers.
 *
 * Positive control (--pc): replaces signing with a deliberately key-dependent
 * busy-loop, which MUST trip the test -> proves the harness is sensitive.
 *
 * Build: cc -O2 -I<oqs>/include dudect_sig.c -o dudect_sig -L<oqs>/lib -loqs -lm
 * Usage: dudect_sig <ALG> <N> [--pc]
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#include <oqs/oqs.h>

static inline uint64_t rdtscp_now(void) {
    unsigned a, d, c;
    __asm__ volatile("rdtscp" : "=a"(a), "=d"(d), "=c"(c));
    return ((uint64_t)d << 32) | a;
}
typedef struct { double n, mean, M2; } Acc;
static void acc_push(Acc *s, double x){ s->n+=1; double d=x-s->mean; s->mean+=d/s->n; s->M2+=d*(x-s->mean); }
static double acc_var(const Acc *s){ return s->n>1 ? s->M2/(s->n-1) : 0.0; }
static int dcmp(const void *a,const void *b){ double x=*(const double*)a,y=*(const double*)b; return (x>y)-(x<y); }

static double welch_t_cropped(const double *t0,int n0,const double *t1,int n1,double thr){
    Acc a0={0},a1={0};
    for(int i=0;i<n0;i++) if(t0[i]<=thr) acc_push(&a0,t0[i]);
    for(int i=0;i<n1;i++) if(t1[i]<=thr) acc_push(&a1,t1[i]);
    if(a0.n<2||a1.n<2) return 0.0;
    double den=sqrt(acc_var(&a0)/a0.n+acc_var(&a1)/a1.n);
    return den==0.0?0.0:fabs(a1.mean-a0.mean)/den;
}
int main(int argc,char**argv){
    if(argc<3){ fprintf(stderr,"usage: %s <ALG> <N> [--pc]\n",argv[0]); return 2; }
    const char*alg=argv[1]; long N=atol(argv[2]);
    int pc=(argc>3&&strcmp(argv[3],"--pc")==0);
    OQS_init();
    OQS_SIG*sig=OQS_SIG_new(alg);
    if(!sig){ fprintf(stderr,"alg not enabled: %s\n",alg); return 2; }
    uint8_t*pk0=malloc(sig->length_public_key),*sk0=malloc(sig->length_secret_key);
    uint8_t*pk1=malloc(sig->length_public_key),*sk1=malloc(sig->length_secret_key);
    uint8_t*sigbuf=malloc(sig->length_signature);
    OQS_SIG_keypair(sig,pk0,sk0); OQS_SIG_keypair(sig,pk1,sk1);
    uint8_t msg[32]; memset(msg,0x5a,sizeof msg); size_t siglen;
    double*t0=malloc(sizeof(double)*N),*t1=malloc(sizeof(double)*N); int n0=0,n1=0;
    unsigned seed=12345;
    for(int i=0;i<100;i++){ siglen=sig->length_signature; OQS_SIG_sign(sig,sigbuf,&siglen,msg,sizeof msg,sk0); }
    volatile uint64_t sink=0;
    for(long i=0;i<N;i++){
        seed=seed*1103515245u+12345u; int c=(seed>>16)&1; uint8_t*sk=c?sk1:sk0; uint64_t a,b;
        if(pc){ long it=3000+(c?3000:0); a=rdtscp_now(); for(long k=0;k<it;k++) sink+=k*(sk[0]+1); b=rdtscp_now(); }
        else { siglen=sig->length_signature; a=rdtscp_now(); OQS_SIG_sign(sig,sigbuf,&siglen,msg,sizeof msg,sk); b=rdtscp_now(); }
        double dt=(double)(b-a); if(c) t1[n1++]=dt; else t0[n0++]=dt;
    }
    long M=n0+n1; double*all=malloc(sizeof(double)*M);
    memcpy(all,t0,sizeof(double)*n0); memcpy(all+n0,t1,sizeof(double)*n1);
    qsort(all,M,sizeof(double),dcmp);
    double crops[]={1.0,0.999,0.99,0.95,0.90,0.80,0.70,0.60,0.50}, maxt=0.0;
    for(unsigned ci=0;ci<sizeof crops/sizeof*crops;ci++){
        long idx=(long)(crops[ci]*(M-1)); double t=welch_t_cropped(t0,n0,t1,n1,all[idx]); if(t>maxt) maxt=t;
    }
    printf("%-26s N=%ld  class0=%d class1=%d  max|t|=%.2f  %s%s\n",alg,N,n0,n1,maxt,
           maxt>4.5?"LEAK (|t|>4.5)":"no leak (|t|<=4.5)", pc?"  [POSITIVE CONTROL]":"");
    (void)sink; free(pk0);free(sk0);free(pk1);free(sk1);free(sigbuf);free(t0);free(t1);free(all); OQS_SIG_free(sig); return 0;
}

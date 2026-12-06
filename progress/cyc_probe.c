/* CPU cycles per op via rdtscp (TSC) - no perf/PMU/privileges needed; the
 * standard crypto-benchmark metric (cf. eBACS/SUPERCOP). Hardware-dependent.
 * Build: gcc cyc_probe.c -O2 -I/usr/local/include -L/usr/local/lib -loqs -o cyc */
#include <oqs/oqs.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
static inline uint64_t rd(){ unsigned a,d,c; __asm__ volatile("rdtscp":"=a"(a),"=d"(d),"=c"(c)); return ((uint64_t)d<<32)|a; }
static int cmp(const void*x,const void*y){ uint64_t a=*(const uint64_t*)x,b=*(const uint64_t*)y; return (a>b)-(a<b); }
int main(int argc,char**argv){
  if(argc<4){fprintf(stderr,"usage: kind alg op [iters]\n");return 2;}
  const char*kind=argv[1],*alg=argv[2],*op=argv[3]; int N=argc>4?atoi(argv[4]):50; if(N<1)N=1;
  uint64_t*s=malloc(sizeof(uint64_t)*N);
  if(!strcmp(kind,"kem")){
    OQS_KEM*k=OQS_KEM_new(alg); if(!k){fprintf(stderr,"null %s\n",alg);return 3;}
    uint8_t*pk=malloc(k->length_public_key),*sk=malloc(k->length_secret_key),*ct=malloc(k->length_ciphertext),*ss=malloc(k->length_shared_secret);
    OQS_KEM_keypair(k,pk,sk); OQS_KEM_encaps(k,ct,ss,pk);
    for(int i=0;i<N;i++){ uint64_t t0;
      if(!strcmp(op,"keygen")){t0=rd(); OQS_KEM_keypair(k,pk,sk);}
      else if(!strcmp(op,"decaps")){t0=rd(); OQS_KEM_decaps(k,ss,ct,sk);}
      else {t0=rd(); OQS_KEM_encaps(k,ct,ss,pk);}
      s[i]=rd()-t0; }
  } else {
    OQS_SIG*g=OQS_SIG_new(alg); if(!g){fprintf(stderr,"null %s\n",alg);return 3;}
    uint8_t*pk=malloc(g->length_public_key),*sk=malloc(g->length_secret_key),*sig=malloc(g->length_signature); size_t sl; uint8_t m[1024]; memset(m,0x61,1024);
    OQS_SIG_keypair(g,pk,sk); OQS_SIG_sign(g,sig,&sl,m,1024,sk);
    for(int i=0;i<N;i++){ uint64_t t0;
      if(!strcmp(op,"keygen")){t0=rd(); OQS_SIG_keypair(g,pk,sk);}
      else if(!strcmp(op,"verify")){t0=rd(); OQS_SIG_verify(g,m,1024,sig,sl,pk);}
      else {t0=rd(); OQS_SIG_sign(g,sig,&sl,m,1024,sk);}
      s[i]=rd()-t0; }
  }
  qsort(s,N,sizeof(uint64_t),cmp);
  printf("%s,%s,%s,%llu\n",alg,kind,op,(unsigned long long)s[N/2]);
  return 0;
}

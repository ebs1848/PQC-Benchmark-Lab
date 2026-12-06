/* Minimal C harness: runs one liboqs KEM/SIG op cycle so valgrind massif can
 * measure the real peak heap + stack (working memory) with no Python overhead.
 * Build: gcc mem_probe.c -I/usr/local/include -L/usr/local/lib -loqs -o mem_probe
 * Run : LD_LIBRARY_PATH=/usr/local/lib valgrind --tool=massif --stacks=yes ./mem_probe sig ML-DSA-65 */
#include <oqs/oqs.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
int main(int argc, char** argv){
  if(argc<3){fprintf(stderr,"usage: mem_probe kem|sig ALG\n");return 2;}
  const char* kind=argv[1]; const char* alg=argv[2];
  if(!strcmp(kind,"kem")){
    OQS_KEM* k=OQS_KEM_new(alg); if(!k){fprintf(stderr,"KEM null: %s\n",alg);return 3;}
    uint8_t *pk=malloc(k->length_public_key),*sk=malloc(k->length_secret_key),
            *ct=malloc(k->length_ciphertext),*ss=malloc(k->length_shared_secret);
    OQS_KEM_keypair(k,pk,sk); OQS_KEM_encaps(k,ct,ss,pk); OQS_KEM_decaps(k,ss,ct,sk);
    free(pk);free(sk);free(ct);free(ss);OQS_KEM_free(k);
  } else {
    OQS_SIG* s=OQS_SIG_new(alg); if(!s){fprintf(stderr,"SIG null: %s\n",alg);return 3;}
    uint8_t *pk=malloc(s->length_public_key),*sk=malloc(s->length_secret_key),
            *sig=malloc(s->length_signature); size_t sl; uint8_t msg[1024]; memset(msg,0x61,1024);
    OQS_SIG_keypair(s,pk,sk); OQS_SIG_sign(s,sig,&sl,msg,1024,sk); OQS_SIG_verify(s,msg,1024,sig,sl,pk);
    free(pk);free(sk);free(sig);OQS_SIG_free(s);
  }
  return 0;
}

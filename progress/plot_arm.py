import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np, csv, os
from matplotlib.patches import Patch
OUT="../figures"; os.makedirs(OUT, exist_ok=True)
C={"MLKEM":"#4C72B0","MLDSA":"#55A868","FALCON":"#C44E52","SLHDSA":"#8172B3"}
def load(p,col):
    d={}
    for r in csv.DictReader(open(p)):
        if r['category']=='CLASSICAL': continue
        d[(r['algorithm'],r['operation'])]=float(r[col])
    return d
arm=load('results/arm_results.csv','median_ms')
x86=load('results/x86_0.18_results.csv','median_ms')
# (display, raw, op, family)
rows=[("ML-KEM-512","ML-KEM-512","encaps","MLKEM"),
      ("ML-KEM-768","ML-KEM-768","encaps","MLKEM"),
      ("ML-KEM-1024","ML-KEM-1024","encaps","MLKEM"),
      ("ML-DSA-44","ML-DSA-44","sign","MLDSA"),
      ("ML-DSA-65","ML-DSA-65","sign","MLDSA"),
      ("ML-DSA-87","ML-DSA-87","sign","MLDSA"),
      ("Falcon-512","Falcon-512","sign","FALCON"),
      ("Falcon-1024","Falcon-1024","sign","FALCON"),
      ("SLH-DSA-128F","SLH_DSA_PURE_SHA2_128F","sign","SLHDSA"),
      ("SLH-DSA-128S","SLH_DSA_PURE_SHA2_128S","sign","SLHDSA"),
      ("SLH-DSA-192F","SLH_DSA_PURE_SHA2_192F","sign","SLHDSA"),
      ("SLH-DSA-256F","SLH_DSA_PURE_SHA2_256F","sign","SLHDSA")]
disp=[r[0] for r in rows]
cols=[C[r[3]] for r in rows]
ratio=[arm[(r[1],r[2])]/x86[(r[1],r[2])] for r in rows]
aabs=[arm[(r[1],r[2])] for r in rows]

def make(lang):
    tr = lang=="tr"
    title = ("Mobil ARM vs Masaüstü x86 — Son-İşlem Mimari Farkı" if tr
             else "Mobile ARM vs Desktop x86 — Per-Primitive Architecture Gap")
    sub = ("MediaTek MT6899 (Xiaomi 17, arm64) / Intel i9-13950HX (x86) · KEM: encaps, İmza: sign · liboqs 0.18 · 3 koşum medyanı"
           if tr else
           "MediaTek MT6899 (Xiaomi 17, arm64) / Intel i9-13950HX (x86) · KEM: encaps, SIG: sign · liboqs 0.18 · median of 3 runs")
    yl1 = "Yavaşlama katsayısı (ARM ÷ x86)" if tr else "Slowdown factor (ARM ÷ x86)"
    yl2 = "ARM medyan süre (ms, log)" if tr else "ARM median time (ms, log)"
    t1  = "Yavaşlama: aileye göre çok farklı" if tr else "Slowdown: highly family-dependent"
    t2  = "Mutlak mobil maliyet (pratik mi?)" if tr else "Absolute mobile cost (practical?)"
    ann_f = ("Falcon imza: kayan-nokta\ncezası (~35–38×)" if tr else "Falcon sign: floating-point\npenalty (~35–38×)")
    ann_s = ("SLH-DSA: ~1,6× düz\n(saf hash, öngörülebilir)" if tr else "SLH-DSA: flat ~1.6x\n(pure hashing, predictable)")
    ann_l = ("ML-KEM/ML-DSA: ~4–6×" if tr else "ML-KEM/ML-DSA: ~4–6×")
    leg = ["ML-KEM (kafes KEM)","ML-DSA (kafes imza)","Falcon (NTRU/float)","SLH-DSA (hash)"] if tr else \
          ["ML-KEM (lattice KEM)","ML-DSA (lattice sig)","Falcon (NTRU/float)","SLH-DSA (hash)"]
    fig,(ax1,ax2)=plt.subplots(1,2,figsize=(14,6))
    x=np.arange(len(disp))
    # panel 1: slowdown
    b1=ax1.bar(x,ratio,color=cols,edgecolor="white",linewidth=0.6)
    ax1.axhline(1,color="gray",ls="--",lw=1)
    ax1.text(len(disp)-0.4,1.3,"x86 baz" if tr else "x86 baseline",color="gray",fontsize=8,ha="right")
    for xi,v in zip(x,ratio):
        ax1.text(xi,v+0.8,f"{v:.0f}×" if v>=10 else f"{v:.1f}×",ha="center",fontsize=8)
    ax1.set_ylabel(yl1); ax1.set_title(t1,fontsize=11)
    ax1.set_xticks(x); ax1.set_xticklabels(disp,rotation=45,ha="right",fontsize=8)
    ax1.grid(axis="y",alpha=0.25)
    ax1.annotate(ann_f,xy=(6.5,50),xytext=(2.4,40),fontsize=8,
                 arrowprops=dict(arrowstyle="->",color="gray"))
    ax1.annotate(ann_s,xy=(9,2),xytext=(8.0,20),fontsize=8,
                 arrowprops=dict(arrowstyle="->",color="gray"))
    ax1.text(1,8.5,ann_l,fontsize=8,color="#333")
    # panel 2: absolute ARM log
    ax2.bar(x,aabs,color=cols,edgecolor="white",linewidth=0.6)
    ax2.set_yscale("log"); ax2.set_ylabel(yl2); ax2.set_title(t2,fontsize=11)
    ax2.set_xticks(x); ax2.set_xticklabels(disp,rotation=45,ha="right",fontsize=8)
    ax2.grid(axis="y",which="both",alpha=0.25)
    ax2.axhline(1,color="#2a7",ls=":",lw=1.2); ax2.text(0,1.15,"1 ms",color="#2a7",fontsize=8)
    for xi,v in zip(x,aabs):
        lab=f"{v:.2f}" if v<10 else f"{v:.0f}"
        ax2.text(xi,v*1.15,lab,ha="center",fontsize=7.5)
    handles=[Patch(facecolor=C[k],label=l) for k,l in zip(["MLKEM","MLDSA","FALCON","SLHDSA"],leg)]
    fig.legend(handles=handles,loc="upper center",ncol=4,fontsize=9,frameon=False,bbox_to_anchor=(0.5,0.045))
    fig.suptitle(title,fontsize=13,y=0.99)
    ax1.text(0.5,1.04,sub,transform=fig.transFigure,ha="center",fontsize=8.5,color="#555")
    fig.tight_layout(rect=[0,0.07,1,0.95])
    name=f"{OUT}/arm_vs_x86{'_tr' if tr else ''}.png"
    fig.savefig(name,dpi=150,bbox_inches="tight"); plt.close(fig); print("wrote",name)
make("en"); make("tr")

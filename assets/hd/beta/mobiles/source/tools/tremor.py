"""Saltos de peca entre quadros seguidos que o desenho original nao tem."""
import pickle
from bake import *
k=sys.argv[1]; M=Mobile(k); res=smooth(M,pickle.load(open(W+f'out/{k}_relax.pkl','rb')),None); out=[]
for p,v in M.m['poses'].items():
    for a,b in zip(v,v[1:]):
        if a==b or a not in res or b not in res or res[a][0]!=res[b][0]: continue
        na,nb=M.native(a),M.native(b); dn=float(np.abs(na-nb).mean()*1000)
        for n in res[a][2]:
            if n not in res[b][2]: continue
            (va,pa),(vb,pb)=res[a][2][n],res[b][2][n]; d=float(np.hypot(*(pa[:2]-pb[:2]))); m=LOBE if n in('front','rear') else 360; r=float(abs((pb[2]-pa[2]+m/2)%m-m/2))
            out.append((d+r/8,round(d,1),round(r,1),round(dn,1),p,a,b,n,va!=vb))
seen=set(); top=[]
for x in sorted(out,reverse=True):
    if (x[5],x[7]) in seen: continue
    seen.add((x[5],x[7])); top.append(x[1:])
print(k,'pares',len(out),'mediana px',round(float(np.median([x[1] for x in out])),2),'p95',round(float(np.percentile([x[1] for x in out],95)),2),'graus p95',round(float(np.percentile([x[2] for x in out],95)),1))
for t in top[:16]: print('  px %s graus %s difOriginal %s %s %s>%s %s troca=%s'%t)
v=M.m['poses']['hurt']; print(k,'hurt',v)
hd=cv2.cvtColor(cv2.imread(f'out/{k}_CharacterSpritesheet.png',-1),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255; A=[];B=[]
for i in list(dict.fromkeys(v))[:9]:
    n=cv2.resize(M.native(i),None,fx=3,fy=3,interpolation=cv2.INTER_NEAREST); c=hd[i//20*M.h*3:(i//20+1)*M.h*3,i%20*M.w*3:(i%20+1)*M.w*3].copy(); c[...,:3]*=c[...,3:]
    for x,l in ((n,A),(c,B)):
        q=(x[...,:3]+.8*(1-x[...,3:])).astype(np.float32).copy(); cv2.putText(q,str(i),(3,14),0,.45,(0,0,0),1); l.append(q)
cv2.imwrite(f'out/{k}_hurt.png',cv2.cvtColor((np.vstack([np.hstack(A),np.hstack(B)])*255).clip(0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))

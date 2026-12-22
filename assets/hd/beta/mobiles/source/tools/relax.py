"""Refino temporal: quadros vizinhos quase iguais no original devem ficar quase iguais no HD."""
from fit import *
def near(M,a,b): return float(np.abs(M.native(a)-M.native(b)).mean()*1000)
def job(a):
    k,seq,res=a; M,fa,fb=G[k]; out={}; cur=dict(res)
    for j,i in enumerate(seq):
        s,c0,st=cur[i]
        if s=='B': continue
        F=M.fc if s=='C' else fa; T=M.target(i); ok=allowed(M,i) if 'leg' in F.names else None
        nb=[(cur[b],np.exp(-near(M,i,b)/22)) for b in (seq[j-1] if j else None,seq[j+1] if j+1<len(seq) else None) if b is not None and b!=i and cur[b][0]==s]
        base=F.pen
        def pen(x):
            t=base(x)
            for (_,_,y),w in nb:
                for n in F.names:
                    (v,p),(u,q)=x[n],y[n]; d=p-q; ang=0 if n in('front','rear') else (d[2]+180)%360-180
                    t+=w*(3*min(d[0]**2+d[1]**2+(ang/7)**2,40)+10*abs(d[5])+(60 if v!=u else 0))
            return t
        F.pen=pen; C=[]
        for start in [st]+[y for (_,_,y),w in nb if w>.05]:
            x={n:(v,p.copy()) for n,(v,p) in start.items()}
            if ok and x['head'][0] not in ok: x['head']=st['head'] if st['head'][0] in ok else (ok[0],x['head'][1])
            for n in ('chassis','eye'):
                if n in x: x[n]=(st[n][0],x[n][1])
            C.append(F.descend(T,x,[(.5,3,.04),(.25,1,.02)],group=False))
        F.pen=base; c,x=min(C,key=lambda t:t[0]); cur[i]=out[i]=(s,c,x)
    return out
def spin(M,fa,res):
    """rodas: giro constante do ciclo original (3 gomos em 25 quadros); fora dele, angulo parado por pose"""
    for pose,v in M.m['poses'].items():
        v=[i for i in dict.fromkeys(v) if i in res and res[i][0]=='A']
        for n in ('front','rear'):
            if not v: continue
            step=-3*LOBE/len(v) if pose in('moving','moving_low') else 0
            if not step and pose not in('idle','idle_low','charging_0','charging_1','charging_2','unable','using_item'): continue
            best=None
            for ph in np.arange(0,LOBE,LOBE/12):
                e=0
                for j,i in list(enumerate(v))[::3]:
                    p=res[i][2][n][1].copy(); p[2]=ph+step*j; l=fa.L(n,0,p); T=M.target(i); e+=float((((l[...,:3]-T[...,:3])*l[...,3:])**2).sum())
                if best is None or e<best[0]: best=(e,ph)
            for j,i in enumerate(v): res[i][2][n][1][2]=best[1]+step*j
            print(pose,n,'fase',round(best[1],1),'passo',round(step,2))
if __name__=='__main__':
    k=sys.argv[1]; t=time.time(); setup(k); M,fa,fb=G[k]; res=pickle.load(open(W+f'out/{k}_fit.pkl','rb')); seen=set(); J=[]
    for p,v in M.m['poses'].items():
        v=[i for i in dict.fromkeys(v) if i in res and i not in seen]; seen|=set(v)
        for a in range(0,len(v),9): J.append((k,v[a:a+9],{i:res[i] for i in v[a:a+9]}))
    with Pool(int(sys.argv[2]),initializer=setup,initargs=(k,)) as p:
        for o in p.imap_unordered(job,J): res.update(o)
    if k=='bigfoot': spin(M,fa,res)
    pickle.dump(res,open(W+f'out/{k}_relax.pkl','wb')); print(k,'relax',len(seen),round(time.time()-t),'s')

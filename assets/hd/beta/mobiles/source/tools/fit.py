import time,pickle,hashlib
from multiprocessing import Pool
from modelos import *
PAD=8
REL=dict(leg2=(-75,60),eye=(-22,22),leg=(-60,40),tail=(-55,32),head=(-75,75),wing=(-80,80))
class Fit:
    def __init__(s,M,S):
        s.M,s.S=M,S; s.rel={}; s.names=list(S['slots']); s.links={}
    def L(s,n,v,p): return cv2.GaussianBlur(s.S['slots'][n][0][v].draw(p,s.M.w,s.M.h,Q,PAD),(0,0),.8)
    def pen(s,st):
        t=0.
        for n in s.names:
            parts,par,wt,_=s.S['slots'][n]; v,p=st[n]; f=parts[v].flex
            for q in (p[3],p[4]):
                lim=f if q<0 or f<.3 else .15
                t+=25*(q/max(lim,.02))**2 *(.3 if f>=.3 else 1)
            t+=(4. if parts[v].bend=='v' else 1.5)*p[5]**2
            if par and n in s.links:
                pv,pp=st[par]
                if n in REL:
                    a=(p[2]-pp[2]-s.rel.get(n,0)+180)%360-180; t+=6*max(0,a-REL[n][1],REL[n][0]-a)**2
                pp=pp; j=s.S['slots'][par][0][pv].point(pp,s.links[n]); d=np.hypot(p[0]-j[0],p[1]-j[1]); t+=wt*min(d*d,60+d)
        return t
    def cost(s,T,lay,st):
        o=over([lay[n] for n in s.S['order']]); d=o-T; d*=d; e=d[...,3]; m=PAD*Q; return float(d[...,:3].sum()+1.4*e.sum()+8*(e.sum()-e[m:-m,m:-m].sum()))/Q/Q*4+s.pen(st)
    def descend(s,T,st,steps,only=None,scale=False,group=True):
        st={k:(v,np.array(p,float)) for k,(v,p) in st.items()}; lay={n:s.L(n,*st[n]) for n in s.names}; best=s.cost(T,lay,st)
        for dt,da,df in steps:
            for it in range(6):
                imp=False
                if group and dt>=.5 and not scale:
                    c=st[s.names[0]][1][:2].copy()
                    for g in ((dt,0,0),(-dt,0,0),(0,dt,0),(0,-dt,0),(0,0,da),(0,0,-da)):
                        ns={}
                        for n in s.names:
                            v,p=st[n]; p=p.copy(); a=np.radians(g[2]); r=p[:2]-c; p[:2]=c+[np.cos(a)*r[0]-np.sin(a)*r[1]+g[0],np.sin(a)*r[0]+np.cos(a)*r[1]+g[1]]; p[2]+=g[2]; ns[n]=(v,p)
                        nl={n:s.L(n,*ns[n]) for n in s.names}; c2=s.cost(T,nl,ns)
                        if c2<best-1e-3: best,st,lay,imp=c2,ns,nl,True; c=st[s.names[0]][1][:2].copy()
                for n in (only or s.names):
                    part=s.S['slots'][n][0][st[n][0]]
                    mv=[(0,dt),(0,-dt),(1,dt),(1,-dt),(2,da),(2,-da)]
                    if scale: mv+=[(9,df),(9,-df)]
                    elif part.flex: mv+=[(3,df),(3,-df),(4,df),(4,-df)]
                    if part.bend: mv+=[(5,df*12),(5,-df*12)]
                    for ax,d in mv:
                        v,p=st[n]; p=p.copy()
                        if ax==9: p[3]+=d; p[4]+=d
                        else: p[ax]+=d
                        ns=dict(st); ns[n]=(v,p); nl=dict(lay); nl[n]=s.L(n,v,p); c2=s.cost(T,nl,ns)
                        if c2<best-1e-3: best,st,lay,imp=c2,ns,nl,True
                if not imp: break
        return best,st
    def calibrate(s,i):
        """quadro de referencia: acha escala de cada peca e as juntas; escala vira constante da peca."""
        T=s.M.target(i); st={n:(0,np.array([*map(float,s.S['slots'][n][3]),0,0,0,0])) for n in s.names}; P=s.pen; s.pen=lambda st:sum(40*(p[3]**2+p[4]**2)*4 for v,p in st.values())
        c,st=s.descend(T,st,[(2,8,.08),(1,4,.04),(.5,2,.03),(.25,1,.015)],scale=True); s.pen=P
        for n in s.names:
            v,p=st[n]; k=np.exp(p[3])
            done=set()
            for q in s.S['slots'][n][0]:
                if id(q) not in done: q.sc/=k; q.mips={}; done.add(id(q))
            p[3]=p[4]=0
        s.ref=st
        for n in s.names:
            par=s.S['slots'][n][1]
            if par:
                pv,pp=st[par]; s.rel[n]=st[n][1][2]-pp[2]; q=s.S['slots'][par][0][pv]; d=st[n][1][:2]-pp[:2]; a=np.radians(-pp[2]); u=np.array([np.cos(a)*d[0]-np.sin(a)*d[1],np.sin(a)*d[0]+np.cos(a)*d[1]]); s.links[n]=u*q.sc+q.piv
        return c
    def frame(s,i,prev=None):
        T=s.M.target(i); C=[]
        if 'chassis' in s.names:
            a=s.M.native(i); green=int((a[...,1]>1.3*np.maximum(a[...,0],a[...,2])).sum()>4 and i in s.M.m['poses']['moving'])
            fix=lambda st:{n:((green,p) if n=='chassis' else (v,p)) for n,(v,p) in st.items()}; prev=fix(prev) if prev else None; s.ref=fix(s.ref)
        ok=allowed(s.M,i) if 'leg' in s.names else None
        if ok:
            fx=lambda st:{n:((v if v in ok else ok[0],p) if n=='head' else (v,p)) for n,(v,p) in st.items()}; prev=fx(prev) if prev else None; s.ref=fx(s.ref)
        for st in ([prev] if prev else [])+[s.ref]:
            c,x=s.descend(T,st,[(2,10,.06),(1,5,.04)]); C.append((c,x))
        C.sort(key=lambda t:t[0]); c,st=C[0]
        for rnd in range(2):
            for n in s.names:
                parts=s.S['slots'][n][0]; alts=[]
                angs=(0,-40,40) if n in('head','launcher','leg','leg2','tail') else ((0,-60,60,120,180,240) if n=='lid' else (0,))
                if rnd and n!='head' or n=='chassis': continue
                for v in (ok if ok and n=='head' else range(len(parts))):
                    for a in angs:
                        if v==st[n][0] and a==0: continue
                        ns=dict(st); p=st[n][1].copy(); p[2]+=a; ns[n]=(v,p); alts.append(s.descend(T,ns,[(1.5,8,.06)],only=[n],group=False))
                alts.sort(key=lambda t:t[0])
                for c2,x in alts[:2]:
                    c2,x=s.descend(T,x,[(1,5,.04)],group=False)
                    if c2<c-4: c,st=c2,x
        return s.descend(T,st,[(.5,2.5,.03),(.25,1,.015)])
def runs(M):
    out=[];cur=[];last=None
    for i in range(M.count):
        a=M.native(i)
        if a[...,3].max()<=0:
            if cur: out.append(cur); cur=[]
            last=None; continue
        if cur and (np.abs(a-last).sum()>900 or len(cur)>=20): out.append(cur); cur=[]
        cur.append(i); last=a
    if cur: out.append(cur)
    return out
G={}
def setup(k):
    M,sets,ref=globals()[k](); fa=Fit(M,sets['A']); ca=fa.calibrate(ref); fb=Fit(M,sets['B']); iB=M.m['poses']['destroyed'][3]
    # o conjunto destruido reaproveita a escala das cabecas/asas ja calibradas
    keep=[(q,q.sc) for n in ('head','wing') if n in sets['B']['slots'] for q in sets['B']['slots'][n][0]]
    cb=fb.calibrate(iB)
    for q,x in keep: q.sc=x; q.mips={}
    if 'C' in sets: # queda: segunda perna atras do tronco, com a calibragem do conjunto normal
        fc=Fit(M,sets['C']); fc.rel=dict(fa.rel,leg2=fa.rel['leg']); fc.links=dict(fa.links); fc.links['leg2']=fa.links['leg']+[35,5]; fc.ref={n:(v,p.copy()) for n,(v,p) in fa.ref.items()}; v,p=fa.ref['leg']; p=p.copy(); p[0]+=2.5; p[2]-=25; fc.ref['leg2']=(v,p); M.fc=fc
    G[k]=(M,fa,fb); return ca,cb
def work(a):
    k,run,setn=a
    M,fa,fb=G[k]; prev=None; out={}
    for i in run:
        F=fb if setn=='B' else (M.fc if setn=='C' else fa); c,st=F.frame(i,prev); prev=st; out[i]=(setn,c,st)
    return out
if __name__=='__main__':
    k=sys.argv[1]; t=time.time(); print('calibra',setup(k),round(time.time()-t,1),flush=True)
    M=G[k][0]; D=set(M.m['poses']['destroyed']); R=runs(M)
    if len(sys.argv)>2: want=set(int(x) for x in sys.argv[2].split(',')); R=[[i] for i in want]
    if len(sys.argv)>3: R=[r for r in runs(M) if want&set(r)]
    J=[(k,r,'B' if r[0] in D else ('C' if k=='dragon' and r[0] in M.m['poses']['falling'] else 'A')) for r in R]; res={}
    if len(sys.argv)>3: res=pickle.load(open(W+f'out/{k}_fit.pkl','rb'))
    with Pool(10,initializer=setup,initargs=(k,)) as p:
        for o in p.imap_unordered(work,J): res.update(o); print(len(res),round(time.time()-t),flush=True) if len(res)%5==0 else None
    pickle.dump(res,open(W+f'out/{k}_fit{"_teste" if len(sys.argv)==3 else ""}.pkl','wb')); c=np.array([v[1] for v in res.values()]); print('quadros',len(res),'custo medio',c.mean(),'p95',np.percentile(c,95),round(time.time()-t),'s')

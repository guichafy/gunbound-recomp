"""Filhotes do SS do Dragon: seis pecas constantes encaixadas em cada quadro nativo."""
from chama import *
def simplex(f,S,maxfev):
    """Nelder-Mead adaptativo"""
    n=S.shape[1]; F=np.array([f(v) for v in S]); k=len(S); b,g,d=1+2/n,.75-.5/n,1-1/n
    while k<maxfev:
        o=np.argsort(F); S,F=S[o],F[o]
        if F[-1]-F[0]<1e-4: break
        c=S[:-1].mean(0); r=c+(c-S[-1]); fr=f(r); k+=1
        if fr<F[0]:
            e=c+b*(r-c); fe=f(e); k+=1; S[-1],F[-1]=(e,fe) if fe<fr else (r,fr)
        elif fr<F[-2]: S[-1],F[-1]=r,fr
        else:
            q=c+g*((r if fr<F[-1] else S[-1])-c); fq=f(q); k+=1
            if fq<min(fr,F[-1]): S[-1],F[-1]=q,fq
            else: S[1:]=S[0]+d*(S[1:]-S[0]); F[1:]=[f(v) for v in S[1:]]; k+=n
    i=int(np.argmin(F)); return F[i],S[i]
D=3
def pecas():
    P=[]
    for rgb,a in recorta('t_d_filho',3,2,'verde'):
        p=np.dstack([rgb*a[...,None],a]).astype(np.float32); y,x=np.where(a>.4); P.append((p[max(0,y.min()-6):y.max()+7,max(0,x.min()-6):x.max()+7]))
    return P
CORPO,FECHA,ASA,LONGE,PERNA,TODO=pecas()
def raiz(p):
    """a raiz da asa se dissolve no corpo, que tem a mesma cor, em vez de terminar em contorno"""
    h,w=p.shape[:2]; y,x=np.mgrid[:h,:w].astype(np.float32); s=lambda v:np.clip(v,0,1)**2*(3-2*np.clip(v,0,1)); t=.35*x/w+.9*y/h
    return p*(1-s((t-.86)/.12))[...,None]
ASA=raiz(ASA)
# pivo de cada peca, em fracao da caixa, e em que ponto do corpo ela prende
PIV={'asa':(.80,.86),'longe':(.25,.95),'perna':(.86,.12)}
def mat(p,piv,ang,s,x,y,sx=1.0):
    h,w=p.shape[:2]; px,py=piv[0]*w,piv[1]*h; c,n=np.cos(ang)*s,np.sin(ang)*s; M=np.array([[c*sx,-n],[n*sx,c]]); t=np.array([x,y])-M@np.array([px,py]); return np.float32(np.column_stack([M,t]))
def over(b,t): return t+b*(1-t[...,3:])
# v: corpo x,y,ang | asa ang,sx,x,y | perna ang,x,y,s | longe ang,s,x,y
S0=35/ (CORPO.shape[1]-12)
def desenha(v,z,olho,W_=49,H_=28,esc=S0):
    bx,by,ba,aa,asx,ax,ay,pa,px,py,ps,la,ls,lx,ly=v; H,Wd=int(H_*z),int(W_*z); fl=cv2.INTER_AREA
    def w(p,piv,ang,s,x,y,sx=1.0):
        q=esc*s*z; f=1
        while q*f<.5 and min(p.shape[:2])>40: p=cv2.resize(p,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA); f*=2; q=q  # reduz antes de girar
        return cv2.warpAffine(p,mat(p,piv,ang,esc*s*z*f,(x+.0)*z,(y+.0)*z,sx),(Wd,H),flags=cv2.INTER_LINEAR,borderValue=0)
    c,n=np.cos(ba),np.sin(ba); at=lambda x,y:(bx+c*x-n*y,by+n*x+c*y)
    o=w(LONGE,PIV['longe'],la+ba,ls,*at(lx,ly)); o=over(o,w(PERNA,PIV['perna'],pa+ba,ps,*at(px,py))); o=over(o,w(FECHA if olho else CORPO,(.5,.5),ba,1.0,bx,by)); return over(o,w(ASA,PIV['asa'],aa+ba,1.0,*at(ax,ay),sx=asx))
V0=np.array([30,18,0, 0,1.0,-8,-1, 0,-13,1,1.0, -.1,.6,-8,-3],float)
PAS=np.array([1,1,.05,.25,.1,1,1,.25,1,1,.1,.25,.1,1,1])
LIM=np.array([3,3,.10,1.3,.35,3,3,1.0,3,3,.25,.08,.15,2.5,5])
def alvo(c): a=lin(np.array(c)); a=np.dstack([a[...,:3]*a[...,3:],a[...,3]]); return a
def custo(v,A,olho,m,ref,peso):
    q=desenha(v,2,olho); q=cv2.resize(q,(49,28),interpolation=cv2.INTER_AREA)*m; d=blur(q,.6)-A; return float((d*d*np.array([1,1,1,1.5])).sum()+peso*(((v-ref)/LIM)**2).sum()+40*(np.clip(np.abs((v-V0)/LIM)-1,0,None)**2).sum())
def ajusta(A,m,ini,ref,peso,olhos=(0,1),it=1400):
    B=blur(A.astype(np.float32),.6); best=None
    for olho in olhos:
        for v in ini:
            sx=np.vstack([v]+[v+np.eye(15)[i]*PAS[i] for i in range(15)]); fv,xv=simplex(lambda u:custo(u,B,olho,m,ref,peso),sx,it)
            if best is None or fv<best[0]: best=(fv,xv,olho)
    return best
def lote(ids,al,r18):
    um=np.ones((28,49,1),np.float32); V=r18[0]; feitos={18:r18}; vistos={al[18].tobytes():18}; ant=18
    for i in ids:
        k=al[i].tobytes()
        if k in vistos: feitos[i]=feitos[vistos[k]]; ant=i; continue
        m=al[i][...,3].max(0); m=np.convolve(np.pad(m,1,'edge'),[.25,.5,.25],'valid')[None,:,None].astype(np.float32); m=um if i>=18 else np.maximum.accumulate(np.clip(m,0,1),1)
        B=blur(al[i].astype(np.float32),.6); mel=min(feitos.values(),key=lambda r:custo(r[0],B,r[1],m,V,0))
        c,v,o=ajusta(al[i],m,[feitos[ant][0],mel[0]],V,.12,(0,1) if i>=18 else (0,),1100); feitos[i]=(v,o,c); vistos[k]=i; ant=i
    return {i:feitos[i] for i in ids}
def roda():
    nat=cells('dragon','SSChild.png'); al=[alvo(c) for c in nat]; um=np.ones((28,49,1),np.float32); res=[None]*41
    V=V0.copy(); rng=np.random.default_rng(3)
    ini=[V0]+[V0+PAS*rng.normal(0,1.2,15) for _ in range(4)]
    c,V,o=ajusta(al[18],um,ini,V0,.0,(0,)); c,V,o=ajusta(al[18],um,[V],V0,0,(0,),2500); print('18',round(c,2),V.round(2)); res[18]=(V,o,c)
    import multiprocessing as mp
    lotes=[range(19,26),range(26,33),range(33,41),range(17,8,-1)]
    with mp.get_context('fork').Pool(4) as pool:
        for d in pool.starmap(lote,[(l,al,res[18]) for l in lotes]):
            for k,v in d.items(): res[k]=v
    print([round(r[2],1) if r else None for r in res],[r[1] if r else None for r in res]); return nat,al,res
if __name__=='__main__':
    nat,al,res=roda(); hd=[]
    for i in range(41):
        base=res[i] or (res[9][0],1 if i<=6 else 0,0); q=cv2.resize(desenha(base[0],12,base[1]),(49*D,28*D),interpolation=cv2.INTER_AREA)
        if i<18:
            m=np.maximum.accumulate(al[i][...,3].max(0)); q=q*cv2.resize(m[None].astype(np.float32),(49*D,1),interpolation=cv2.INTER_LINEAR)[...,None]
        hd.append(np.dstack([np.where(q[...,3:]>1/512,q[...,:3]/np.maximum(q[...,3:],1/512),0),q[...,3]]).clip(0,1))
    pickle.dump(hd,open(W+'out/filho.pkl','wb')); z=4; o=Image.new('RGB',(9*200,5*228),(70,95,130))
    for i in range(41):
        x,y=i%9*200,i//9*228; a=nat[i].resize((49*z,28*z),0); o.paste(a,(x,y),a); b=Image.fromarray((hd[i]*255).astype(np.uint8)).resize((49*z,28*z),Image.LANCZOS); o.paste(b,(x,y+114),b)
    o.save(W+'out/d_filho.png')

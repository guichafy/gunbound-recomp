"""Explosoes HD: as fases do GPT Images seguem, quadro a quadro, silhueta, opacidade e cor de base do original."""
from comum import *
import cv2
cv2.setNumThreads(2)
A=360
def lin(im): return im.astype(np.float32)/255
def recorta(nome,cols,rows,fundo):
    """folha do GPT -> lista de (rgb,alpha) por celula"""
    im=lin(np.array(Image.open(W+'../gen/'+nome+'.png').convert('RGB'))); H,Wd=im.shape[:2]; h,w=H//rows,Wd//cols; o=[]
    for i in range(cols*rows):
        c=im[i//cols*h:(i//cols+1)*h,i%cols*w:(i%cols+1)*w].copy()
        if fundo=='luz': m=c.max(2); a=np.where(m<.02,0,m).clip(0,1); rgb=np.where(a[...,None]>.004,np.clip(c/np.maximum(a[...,None],.004),0,1),0)
        elif fundo=='preto':
            m=c.max(2); a=np.clip((m-.03)/.42,0,1)**.8; a=np.maximum(a,m.clip(0,1)); a[m<.03]=0; rgb=np.where(a[...,None]>.004,np.clip(c/np.maximum(a[...,None],.004),0,1),0)
        elif fundo=='magenta':
            g=np.minimum(c[...,0],c[...,2])-c[...,1]; a=1-np.clip((g-.12)/.38,0,1); rgb=c.copy()
            for q in(0,2): rgb[...,q]=np.where(g>0,np.minimum(c[...,q],c[...,1]+.02+np.maximum(c[...,q]-c[...,2-q],0)),c[...,q])
        else:
            g=c[...,1]-np.maximum(c[...,0],c[...,2]); a=1-np.clip((g-.12)/.38,0,1)
            rgb=c.copy(); lim=np.maximum(c[...,0],c[...,2])*1.0; rgb[...,1]=np.where(g>0,np.minimum(c[...,1],lim+.02),c[...,1])
        # so a parte central; descarta sujeira solta
        n,l,s,_=cv2.connectedComponentsWithStats((a>.15).astype(np.uint8));
        for j in range(1,n):
            if s[j,4]<25 and fundo!='luz': a[l==j]=0
        o.append((rgb,a))
    return o
def centro(a):
    s=a.sum()+1e-6; y,x=np.mgrid[:a.shape[0],:a.shape[1]]; return (x*a).sum()/s,(y*a).sum()/s
def raio(a,c,lim=.22):
    """raio da silhueta por angulo, a partir do centro"""
    lim=lim*min(1,float(np.percentile(a[a>.02],95)) if (a>.02).any() else 1)
    n,l,st,_=cv2.connectedComponentsWithStats((a>lim).astype(np.uint8))
    if n>2: a=a*(l==1+int(np.argmax(st[1:,4])))
    a=a.astype(np.float32); R0=max(a.shape); pol=cv2.warpPolar(a,(R0,A),c,R0,cv2.WARP_POLAR_LINEAR|cv2.INTER_LINEAR|cv2.WARP_FILL_OUTLIERS); m=pol>lim
    r=np.where(m.any(1),R0-1-np.argmax(m[:,::-1],1),0).astype(np.float32); return r
def alisa(r,s):
    return cv2.GaussianBlur(np.concatenate([r,r,r])[:,None],(1,0),sigmaX=1,sigmaY=s)[A:2*A,0]
def blur(x,s): return cv2.GaussianBlur(x,(0,0),s)
DIS=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
def funde(cam):
    """passa de uma fase a outra deformando os volumes, sem dupla exposicao"""
    (p,a),(t,b)=cam; g=[(np.clip(c[...,:3].mean(2)*.7+c[...,3]*.3,0,1)*255).astype(np.uint8) for c in(a,b)]
    ab=blur(DIS.calc(g[0],g[1],None),3); ba=blur(DIS.calc(g[1],g[0],None),3); h,w=g[0].shape; y,x=np.mgrid[:h,:w].astype(np.float32)
    A2=cv2.remap(a,x-t*ab[...,0],y-t*ab[...,1],cv2.INTER_LINEAR); B2=cv2.remap(b,x-p*ba[...,0],y-p*ba[...,1],cv2.INTER_LINEAR)
    k=np.clip((t-.2)/.6,0,1); return A2*(1-k)+B2*k
def monta(k,n,chaves,quadros,D,sil=13,cor=.75,nit=.9,suave=False,casco=False,fecha=()):
    """chaves: lista (rgb,a) HD; quadros: indice nativo de cada chave"""
    nat=cells(k,n) if isinstance(n,str) else n; w,h=nat[0].size; N=len(nat); HW,HH=w*D,h*D
    Nn=[lin(np.array(c)) for c in nat]
    al=[cv2.resize(x[...,3],(HW,HH),interpolation=cv2.INTER_CUBIC).clip(0,1) for x in Nn]
    pm=[cv2.resize(x[...,:3]*x[...,3:],(HW,HH),interpolation=cv2.INTER_CUBIC).clip(0,1) for x in Nn]
    # silhueta relativa ao pico de opacidade do proprio quadro
    rel=[a/max(np.percentile(a[a>.02],95) if (a>.02).any() else 1,.05) for a in al]
    cen=np.array([centro(np.clip(r,0,1)) for r in rel]); rai=np.stack([alisa(raio(np.clip(r,0,1).astype(np.float32),tuple(map(float,c))),sil) for r,c in zip(rel,cen)])
    # suaviza no tempo
    def tempo(x): y=x.copy(); y[1:-1]=.25*x[:-2]+.5*x[1:-1]+.25*x[2:]; return y
    cen=tempo(cen); rai=tempo(rai)
    kc=[centro(a) for _,a in chaves]; kr=[alisa(raio(a.astype(np.float32),tuple(map(float,c)),.3),sil) for (_,a),c in zip(chaves,kc)]
    for i in fecha:  # fase partida em pedacos: mede a nuvem inteira
        q=cv2.convexHull(cv2.findNonZero((chaves[i][1]>.3).astype(np.uint8))); v=cv2.fillConvexPoly(np.zeros(chaves[i][1].shape,np.float32),q,1.0); kc[i]=centro(v); kr[i]=alisa(raio(v,tuple(map(float,kc[i]))),sil)
    if suave:
        # fumaca e faiscas: silhueta medida em versao borrada, que ignora furos e fiapos
        rel=[blur(np.clip(r,0,1).astype(np.float32),2.5*D) for r in rel]; rel=[r/max(r.max(),.02) for r in rel]
        cen=tempo(np.array([centro(r*(r>.12)) for r in rel])); rai=tempo(np.stack([alisa(raio(r,tuple(map(float,c)),.2),sil) for r,c in zip(rel,cen)]))
        kb=[blur(a.astype(np.float32),2.5*D*512/max(HW,HH)) for _,a in chaves]; kb=[r/max(r.max(),.02) for r in kb]
        if casco:  # fiapos soltos contam como uma nuvem so
            for i,r in enumerate(kb):
                m=(r>.2).astype(np.uint8); q=cv2.convexHull(cv2.findNonZero(m)); kb[i]=cv2.fillConvexPoly(np.zeros(r.shape,np.float32),q,1.0)
        kc=[centro(r*(r>.12)) for r in kb]; kr=[alisa(raio(r,tuple(map(float,c)),.2),sil) for r,c in zip(kb,kc)]
    yy,xx=np.mgrid[:HH,:HW].astype(np.float32); out=[]
    for f in range(N):
        dx,dy=xx-cen[f][0],yy-cen[f][1]; rr=np.hypot(dx,dy); th=(np.degrees(np.arctan2(dy,dx))%360)
        q=np.array(quadros,float); j=int(np.clip(np.searchsorted(q,f,side='right')-1,0,len(q)-2)); t=float(np.clip((f-q[j])/(q[j+1]-q[j]),0,1)); t=t*t*(3-2*t)
        cam=[]
        for idx,p in ((j,1-t),(j+1,t)):
            if p<=0: continue
            rgb,a=chaves[idx]; i0=np.floor(th).astype(int)%A; fr=th-np.floor(th); pega=lambda r:r[i0]*(1-fr)+r[(i0+1)%A]*fr
            esc=pega(kr[idx])/np.maximum(pega(rai[f]),1.0)
            # perto do centro usa a escala media, para nao torcer o miolo
            m=kr[idx].mean()/max(rai[f].mean(),1); g=np.clip(rr/np.maximum(pega(rai[f]),1),0,1); esc=m*(1-g)+esc*g
            mx=(kc[idx][0]+dx*esc).astype(np.float32); my=(kc[idx][1]+dy*esc).astype(np.float32); s=float(m)
            pr=np.dstack([rgb*a[...,None],a]).astype(np.float32)
            if s>1.2: pr=blur(pr,.42*s)
            cam.append((p,cv2.remap(pr,mx,my,cv2.INTER_LINEAR,borderValue=0)))
        mix=funde(cam) if len(cam)==2 else cam[0][1]; ha=mix[...,3]; hp=mix[...,:3]
        # opacidade: segue a do original em baixa frequencia
        s=3.2*D; na=blur(al[f],s); oa=blur(ha,s); ga=np.clip(na/np.maximum(oa,.02),0,1.25); a2=np.clip(ha*ga,0,1)
        if suave: sob=np.clip((na-blur(a2,s))/np.maximum(1-a2,.05),0,1)
        # cor de base: segue a do original em baixa frequencia, mantendo o detalhe novo
        s=4.5*D; nc=blur(pm[f],s)/np.maximum(blur(al[f],s),.02)[...,None]; oc=blur(hp,s)/np.maximum(blur(ha,s),.02)[...,None]
        hc=np.where(ha[...,None]>.01,hp/np.maximum(ha[...,None],.01),0); c2=np.clip(hc+cor*(nc-oc)*np.clip(1-np.abs(hc-.5)*0.6,0,1),0,1)
        s=.75*D; c2=np.clip(c2+nit*(c2-blur(c2,s)),0,1)
        if suave:
            t2=a2+sob*(1-a2); c2=(c2*a2[...,None]+np.clip(nc,0,1)*(sob*(1-a2))[...,None])/np.maximum(t2,1e-3)[...,None]; a2=t2
        # nada pode encostar na borda da celula
        bx=np.minimum(np.minimum(xx,HW-1-xx),np.minimum(yy,HH-1-yy)); a2=a2*np.clip(bx/(2*D),0,1)
        out.append(np.dstack([c2,a2]))
    return out,nat
def acerta(mix,na0,np0,D,cor=.75,nit=.9,teto=1.6,sob_=1.0):
    """opacidade e cor de base do quadro nativo, com o detalhe novo"""
    ha,hp=mix[...,3],mix[...,:3]; s=3.2*D; na=blur(na0,s); a2=np.clip(ha*np.clip(na/np.maximum(blur(ha,s),.02),0,teto),0,1); sob=np.clip((na-blur(a2,s))/np.maximum(1-a2,.05),0,1)*sob_
    s=4.5*D; nc=blur(np0,s)/np.maximum(blur(na0,s),.02)[...,None]; oc=blur(hp,s)/np.maximum(blur(ha,s),.02)[...,None]; hc=np.where(ha[...,None]>.004,hp/np.maximum(ha[...,None],.004),0); w=np.clip(ha/.1,0,1)[...,None]; hc=hc*w+np.clip(nc,0,1)*(1-w); br=1-.85*np.clip((hc.min(2)-.8)/.18,0,1)[...,None]
    c2=np.clip(hc+br*cor*(nc-oc)*np.clip(1-np.abs(hc-.5)*.6,0,1),0,1); c2=np.clip(c2+nit*(c2-blur(c2,.75*D)),0,1); t2=a2+sob*(1-a2)
    c2=(c2*a2[...,None]+np.clip(nc,0,1)*(sob*(1-a2))[...,None])/np.maximum(t2,1e-3)[...,None]; H,Wd=t2.shape; y,x=np.mgrid[:H,:Wd]; bx=np.minimum(np.minimum(x,Wd-1-x),np.minimum(y,H-1-y)); return np.dstack([c2,t2*np.clip(bx/(2*D),0,1)])
def direto(nat,chaves,quadros,D,grade,rot=False,mistura=False,esc=(.35,1.5),forca={},soma={},**kw):
    """cada quadro usa a fase desenhada mais parecida, so com escala e giro do original (nada torce).
    grade: maior largura e altura das celulas usadas na referencia"""
    w,h=nat[0].size; HW,HH=w*D,h*D; f=lambda c:(lambda a:np.dstack([a[...,:3]*a[...,3:],a[...,3]]))(lin(np.array(c))); N=[f(c) for c in nat]; lum=[n[...,:3].sum(2)+.5*n[...,3] for n in N]; cen=(w/2-.5,h/2-.5)
    ch,cw=chaves[0][1].shape; z=min(cw*.92/w,ch*.92/h); P=[np.dstack([r*a[...,None],a]).astype(np.float32) for r,a in chaves]; out=[]; info=[]
    def busca(k,i):
        a,b=lum[quadros[k]],lum[i]; best=(-1,1,0)
        if rot: a,b=[np.clip(x-blur(x.astype(np.float32),4),0,None) for x in(a,b)]
        B=(b*b).sum()**.5+1e-6
        for t in (range(-180,180,6) if rot else (0,)):
            for s in np.arange(esc[0],esc[1]+.01,.05):
                q=cv2.warpAffine(a,cv2.getRotationMatrix2D(cen,t,s),(w,h)); v=(q*b).sum()/(((q*q).sum()**.5+1e-6)*B)
                if v>best[0]+1e-4: best=(v,s,t)
        v,s0,t0=best
        for t in (range(t0-5,t0+6) if rot else (0,)):
            for s in np.arange(s0-.04,s0+.05,.02):
                q=cv2.warpAffine(a,cv2.getRotationMatrix2D(cen,t,s),(w,h)); v=(q*b).sum()/(((q*q).sum()**.5+1e-6)*B)
                if v>best[0]: best=(v,s,t)
        return best
    def poem(k,s,t):
        M=cv2.getRotationMatrix2D((cw/2-.5,ch/2-.5),t,s*D/z); M[:,2]+=(HW/2-cw/2,HH/2-ch/2); src=blur(P[k],max(.42*z/(s*D),.01)) if s*D/z<.85 else P[k]; return cv2.warpAffine(src,M,(HW,HH),flags=cv2.INTER_LINEAR)
    for i in range(len(nat)):
        if N[i][...,3].max()<.02: out.append(np.zeros((HH,HW,4))); info.append((i,'-')); continue
        q=np.array(quadros); j=int(np.clip(np.searchsorted(q,i,side='right')-1,0,len(q)-1)); viz=[forca[i]] if i in forca else [k for k in(j,j+1) if k<len(q)]; R={k:busca(k,i) for k in viz}
        k=max(viz,key=lambda k:R[k][0]-.02*(abs(q[k]-i)>1)); mix=poem(k,*R[k][1:])
        if mistura and len(viz)==2 and q[j]<i:
            t=float((i-q[j])/(q[j+1]-q[j])); t=t*t*(3-2*t); mix=funde([(1-t,poem(j,*R[j][1:])),(t,poem(j+1,*R[j+1][1:]))])
        if i in soma: v=poem(soma[i],*busca(soma[i],i)[1:]); mix=mix+v*(1-mix[...,3:])
        info.append((i,k,round(float(R[k][0]),2),round(float(R[k][1]),2),R[k][2])); up=cv2.resize(N[i],(HW,HH),interpolation=cv2.INTER_CUBIC).clip(0,1); out.append(acerta(np.clip(mix,0,1),up[...,3],up[...,:3],D,**kw))
    print('   direto',info); return out
def folha(quadros,cols,rows):
    h,w=quadros[0].shape[:2]; o=np.zeros((rows*h,cols*w,4),np.float32)
    for i,q in enumerate(quadros): o[i//cols*h:(i//cols+1)*h,i%cols*w:(i%cols+1)*w]=q
    o[o[...,3]<1/255]=0; return Image.fromarray((o*255+.5).clip(0,255).astype(np.uint8))
def ver(nat,hd,D,nome,passo=1,fundo=(70,95,130)):
    ids=list(range(0,len(nat),passo)); w,h=hd[0].shape[1],hd[0].shape[0]; cols=min(8,len(ids)); lin_=-(-len(ids)//cols)
    o=Image.new('RGB',(cols*w,lin_*2*h),fundo)
    for p,i in enumerate(ids):
        x,y=p%cols*w,p//cols*2*h; n=nat[i].resize((w,h),0); o.paste(n,(x,y),n); q=Image.fromarray((hd[i]*255).clip(0,255).astype(np.uint8)); o.paste(q,(x,y+h),q)
    o.save(W+'out/'+nome); print(nome,o.size)

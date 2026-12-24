"""Lote 4: tiros e explosoes de Ice, Turtle, Raon e Grub. Uso: lote4.py <mobile>"""
from lote3 import *
import gelo
from refs4 import limpa_antena,topo_corpo
lote2.NOMES.update({'i_gelo':'ice_shard.png','i_floco':'ice_snowflake.png','i_exp1':'ice_blast.png','i_exp2':'ice_blast_frozen.png','u_bolha':'turtle_drop.png','u_estouro':'turtle_drop_burst.png','u_exp1':'turtle_blast.png','u_exp3':'turtle_blast_violet.png','u_ss':'turtle_blast_special.png',
 'r_giro1':'raon_bomb_a.png','r_giro2':'raon_bomb_b.png','r_robo':'raon_robot.png','r_mina':'raon_mine.png','r_bau':'jd_crystal.png','r_exp1':'raon_blast.png','r_exp2':'raon_blast_ring.png','r_exp3':'raon_blast_special.png',
 'g_bola1':'grub_ball_blue.png','g_bola2':'grub_ball_magenta.png','g_arcos':'grub_arcs.png','g_galaxia':'grub_galaxy.png','g_exp1':'grub_blast.png','g_exp3':'grub_blast_special.png','g_ss':'grub_pinwheel.png'})
soma=lambda a,b:a+b*(1-a[...,3:])
pre_=lambda q:np.dstack([q[...,:3]*q[...,3:],q[...,3]]).astype(np.float32)
GOTA=dict(teto=1.15,sob_=0,nit=.5)
def disco(n):
    """gota redonda: elipse medida no quadro e perfil de cor por raio"""
    p=pm(n); a=p[...,3]; H,Wd=a.shape; y,x=np.mgrid[:H,:Wd]; s=a.sum(); cx,cy=(a*x).sum()/s,(a*y).sum()/s; C_=np.array([[(a*(x-cx)**2).sum(),(a*(x-cx)*(y-cy)).sum()],[0,(a*(y-cy)**2).sum()]])/s; C_[1,0]=C_[0,1]; I=np.linalg.inv(C_); rr=lambda X,Y:np.sqrt(I[0,0]*(X-cx)**2+2*I[0,1]*(X-cx)*(Y-cy)+I[1,1]*(Y-cy)**2)/2
    r=rr(x,y).ravel(); g=np.linspace(0,1.7,60); w=np.exp(-((r[None]-g[:,None])/.045)**2)+1e-9; pr=(w@p.reshape(-1,4))/w.sum(1,keepdims=True); Y,X=np.mgrid[:H*Z,:Wd*Z]; R_=rr((X+.5)/Z-.5,(Y+.5)/Z-.5); return sai(baixa(np.stack([np.interp(R_,g,pr[:,j]) for j in range(4)],-1).astype(np.float32)))
def pedra(ch,ids,lim):
    """pedras de gelo opacas: as facetas escuras tambem tapam o fundo"""
    o=list(ch)
    for i,l in zip(ids,lim):
        rgb,a=o[i]; c=rgb*a[...,None]; m=cv2.morphologyEx((c.max(2)>l).astype(np.uint8),cv2.MORPH_CLOSE,np.ones((9,9),np.uint8)); f=blur(m.astype(np.float32),1.2); a2=np.maximum(a,f); o[i]=(np.where(a2[...,None]>.004,c/np.maximum(a2[...,None],.004),0),a2)
    return o
def ice():
    k='ice'; res={}; P=pecas('t_i_gelo',5,4,'magenta'); c=cells(k,'Bullet1.png'); hd=[base(q,n,.6) for q,n in zip(corpo(P,c),c)]; res['Bullet1.png']=(c,hd); res['Bullet1Light.png']=(cells(k,'Bullet1Light.png'),hd)
    c=cells(k,'Bullet2.png'); res['Bullet2.png']=(c,[disco(n) for n in c])
    F=pecas('t_i_floco',4,4,'luz')[:15]; c=cells(k,'Bullet3.png'); hd=[]
    for p,n in zip(F,c): q=pre_(sai(poe(p,n))); u=up3(pm(n)); g=float(np.clip(u.sum()/max(q.sum(),1e-3),.8,1.6)); hd.append(sai(np.clip(q*g,0,1)))
    aberto(c,hd,'floco'); res['Bullet3.png']=(c,hd); d=cells(k,'Bullet3Light.png'); ol=[]
    for i,n in enumerate(d):
        a,b=pm(c[i])[...,3],pm(n)[...,3]; H,Wd=b.shape; h,w=a.shape; v=max((float((a*b[y:y+h,x:x+w]).sum()),x,y) for y in range(H-h+1) for x in range(Wd-w+1)); f=np.zeros((H*D,Wd*D,4),np.float32); f[v[2]*D:(v[2]+h)*D,v[1]*D:(v[1]+w)*D]=pre_(hd[i])
        halo=blur(up3(pm(n)),1.5*D); lo=blur(f,1.5*D); ol.append(sai(np.clip(halo+f-np.minimum(lo,halo)*.9,0,1)))
    print('deslocamento',v); res['Bullet3Light.png']=(d,ol)
    res['Flame1.png']=explode(k,'Flame1.png','t_i_exp1',4,3,(0,1,2,3,4,5,6,7,8,9,10,12),macio=()); c=cells(k,'Flame2.png'); hd=direto(c,pedra(recorta('t_i_exp2',4,3,'luz'),(8,9,10,11),(.42,.1,.1,.08)),(1,2,3,4,6,9,10,11,13,17,22,24),D,None,teto=2.5,forca={5:4}); hd[25]=liso(c[25:26])[0]; aberto(c,hd,'Flame2'); res['Flame2.png']=(c,hd)
    nat,hd=pickle.load(open(W+'out/ice_ss.pkl','rb')); res['SSFlame.png']=(nat,hd); grava(k,res,('i_gelo','i_floco','i_exp1','i_exp2'))
    olha(res,[('Bullet1.png',range(0,20,2)),('Bullet2.png',range(0,12,2)),('Bullet3.png',range(0,15,2)),('Bullet3Light.png',range(0,15,3))],'i_t.png',7); ver(*res['Flame1.png'],D,'i_f1.png'); ver(*res['Flame2.png'],D,'i_f2.png',2)
def clara(ch):
    """gota escura: no original a sombra e translucida e so o reflexo tapa o fundo"""
    o=[]
    for rgb,a in ch: m=np.clip(rgb.max(2)*1.12,.03,1); o.append((np.clip(rgb/m[...,None],0,1),a*m))
    return o
def vidro(q,nat):
    """interior escuro da bola deixa ver o fundo, com a opacidade medida no quadro nativo"""
    n=lin(np.array(nat)); H,Wd=n.shape[:2]; y,x=np.mgrid[:H,:Wd]; r=np.hypot(x-Wd/2+.5,y-H/2+.5)/(Wd/2); e=(r<.72)&(n[...,:3].max(2)<.55); g=float(np.median(n[e][:,3])) if e.sum()>4 else .5
    h,w=q.shape[:2]; y,x=np.mgrid[:h,:w]; r=np.hypot(x-w/2+.5,y-h/2+.5)/(w/2); m=q[...,:3].max(2); k=np.clip((m-.32)/.25,0,1); k=np.maximum(k,np.clip((r-.8)/.1,0,1)); q=q.copy(); q[...,3]*=g+(1-g)*k; return q
def turtle():
    k='turtle'; res={}; P=pecas('t_u_bolha',4,4,'verde')[:15]; c=cells(k,'Bullet1.png'); res['Bullet1.png']=(c,liso(c)); c=cells(k,'Bullet3.png'); n=[base(q,x,.6) for q,x in zip(corpo(P,c[:15]),c)]
    e=direto(c[15:],recorta('t_u_estouro',4,3,'verde')[:10],tuple(range(10)),D,None,esc=(.8,1.2),forca={i:i for i in range(10)},**GOTA); res['Bullet3.png']=(c,n+e); c=cells(k,'SSChild.png'); res['SSChild.png']=(c,[base(q,x,.6) for q,x in zip(corpo(P,c),c)])
    for f,g,q in(('Flame1.png','t_u_exp1',(0,3,6,8,9,10,11,12,13,14,15,16)),('Flame2.png','t_u_exp1',(0,3,6,8,9,10,11,12,13,14,15,16)),('Flame3.png','t_u_exp3',(0,2,5,6,7,8,9,10,11,12,13))):
        c=cells(k,f); ch=recorta(g,4,3,'verde')[:len(q)]; hd=direto(c,clara(ch) if g=='t_u_exp1' else ch,q,D,None,esc=(.6,1.25),**{**GOTA,'teto':1.5 if g=='t_u_exp1' else 1.15}); hd[max(q)+1:]=liso(c[max(q)+1:]); aberto(c,hd,f); res[f]=(c,hd)
    c=cells(k,'SSFlame.png'); hd=direto(c,pedra(recorta('t_u_ss',3,3,'luz'),range(9),[.07]*9),(2,4,6,9,12,15,19,23,26),D,None,teto=1.3); aberto(c,hd,'SSFlame'); res['SSFlame.png']=(c,hd); grava(k,res,('u_bolha','u_estouro','u_exp1','u_exp3','u_ss'))
    w=Image.open(R+'assets/classic/combat/WaterEffect.png').convert('RGBA'); extra(k,'WaterEffect.png','assets/classic/combat/WaterEffect.png',agua(w))
    olha(res,[('Bullet3.png',range(0,15,3)),('Bullet3.png',range(15,25)),('SSChild.png',range(0,15,2))],'u_t.png',4); ver(*res['Flame1.png'],D,'u_f1.png'); ver(*res['Flame3.png'],D,'u_f3.png'); ver(*res['SSFlame.png'],D,'u_ss.png',2)
def agua(w):
    """textura da agua: colunas de 1/8 e faixas de 1/16 ampliadas em separado, com brilho mais nitido"""
    p=pm(w); H,Wd=p.shape[:2]; o=np.zeros((H*3,Wd*3,4),np.float32); cw=Wd//8
    for x in range(0,Wd,cw): q=np.pad(p[:,x:x+cw],((6,6),(6,6),(0,0)),'edge'); o[:,x*3:(x+cw)*3]=selo.nitidez(q,1.5,1.3)[18:-18,18:-18]
    s=sai(o); s[s[...,3]<1/255]=0; return Image.fromarray((s*255+.5).astype(np.uint8))
def antena(nat,H,Wd):
    """haste e bolinha por codigo, na posicao e cor de cada quadro"""
    a=np.array(nat).astype(np.float32)/255; t=topo_corpo(nat); lum=a[...,:3].max(2)*a[...,3]; am=(a[...,3]>.6)&(a[...,0]>.6)&(a[...,2]<.35)&(a[...,1]>.5); f=lambda m:np.where(m.sum(1)>=4)[0]; ya=f((a[...,3]>.6)&(a[...,0]>.55)&(a[...,2]<.45));
    L=np.where((a[...,3]>.6)&(a[...,:3].max(2)>.62)); cx=np.median(np.where(a[...,3]>.6)[1]); base_y=[y for y in range(a.shape[0]) if ((a[y,:,3]>.6)&(a[y,:,:3].max(1)>.62)).sum()>=5][0]
    top=a[:base_y]; g=lum[:base_y].copy(); xs=np.arange(a.shape[1]); ini=[y for y in range(base_y) if (a[y,:,3]>.3).any()][0]; B=g.copy(); B[ini+4:]=0; x_=int(np.median(np.where(a[ini,:,3]>.3)[0])); B[:,:max(x_-2,0)]=0; B[:,x_+3:]=0; B[B<.3*B.max()]=0; yy,xx=np.mgrid[:base_y,:a.shape[1]]; s=B.sum(); bx,by=(B*xx).sum()/s+.5,(B*yy).sum()/s+.5; cor=a[:base_y][B>.75*B.max()][:,:3].mean(0)
    esc=(a[...,3]>.6)&(a[...,:3].max(2)<.18); esc[:int(by)+1]=False; pts=[]
    for y in range(int(by)+1,min(int(by)+8,a.shape[0])):
        x=np.where(esc[y]&(abs(xs-bx)<8)&(xs>cx-1))[0]
        if len(x) and y<=base_y+3: pts.append((x.mean()+.5,y+.5))
    pts=pts or [(bx-1,by+3)]; K=Z; im=np.zeros((H*K,Wd*K,4),np.float32); P=np.array([(bx,by)]+pts[1:3]+[pts[-1]],float); n=np.linspace(0,1,40); T=np.linspace(0,1,len(P)); c=np.stack([np.convolve(np.pad(np.interp(n,T,P[:,j]),6,'edge'),np.ones(13)/13,'valid') for j in(0,1)],1)
    c=np.vstack([c,c[-1]+[0,2.]]); q=(c*K*16).astype(np.int32); m1=np.zeros((H*K,Wd*K),np.uint8); cv2.polylines(m1,[q],False,255,int(2.9*K),cv2.LINE_AA,4); m2=np.zeros_like(m1); cv2.polylines(m2,[((c+[-.45,-.1])*K*16).astype(np.int32)],False,255,int(.7*K),cv2.LINE_AA,4)
    im[...,3]=m1/255.; im[...,:3]=(m2/255.)[...,None]*.33; Y,X=np.mgrid[:H*K,:Wd*K]; X=(X+.5)/K; Y=(Y+.5)/K; r=np.hypot(X-bx,Y-by); r1=2.05; r0=1.5; al=np.clip((r1-r)*K+.5,0,1); mi=np.clip((r0-r)*K+.5,0,1); cor=np.clip(cor*1.05,0,1); sh=np.clip(1.12-.32*np.hypot(X-bx+.5,Y-by+.5)/r0,.55,1.15); br=np.clip(1-np.hypot(X-bx+.55,Y-by+.55)/.62,0,1)[...,None]; col=np.clip(cor*sh[...,None]*(1-br)+br*np.array([1,1,1]),0,1)*mi[...,None]+cor*.12*(1-mi[...,None])
    return im*(1-al[...,None])+np.dstack([col*al[...,None],al]).astype(np.float32),(bx,by),cor
def mina(P,n,cor=False):
    """corpo desenhado + antena por codigo; cor do barril segue o quadro (amarelo, laranja, vermelho)"""
    a=np.array(limpa_antena(n)); W_,H=n.size; x=poe8(P,Image.fromarray(a)); x=pinta(x,n) if cor else x; A,b,c=antena(n,H,W_); o=x+A*(1-x[...,3:]); return o
def poe8(src,nat):
    n=np.asarray(nat).astype(np.float32)/255; H,Wd=n.shape[:2]; x0,y0,x1,y1=bbox(n[...,3]); sx0,sy0,sx1,sy1=bbox(src[...,3]); fx=(x1-x0)*Z/(sx1-sx0); fy=(y1-y0)*Z/(sy1-sy0); return cv2.warpAffine(src,np.float32([[fx,0,x0*Z-sx0*fx],[0,fy,y0*Z-sy0*fy]]),(Wd*Z,H*Z),flags=cv2.INTER_LINEAR).clip(0,1)
baixa=lambda x:cv2.resize(x,(x.shape[1]*D//Z,x.shape[0]*D//Z),interpolation=cv2.INTER_AREA)
def pinta(o,nat):
    """barril: troca o amarelo pela cor do quadro nativo"""
    a=np.array(nat).astype(np.float32)/255; H,Wd=a.shape[:2]; y0,y1=int(H*.45),int(H*.7); r=a[y0:y1,int(Wd*.42):int(Wd*.72)].reshape(-1,4); r=r[(r[:,3]>.8)&(r[:,0]>.6)&(r[:,2]<.35)]; m=np.median(r,0); g=float(m[1]/m[0])
    if g>.66: return o
    q=o.copy(); rgb=q[...,:3]/np.maximum(q[...,3:],1e-3); y=np.clip((rgb[...,1]/np.maximum(rgb[...,0],.02)-.42)/.18,0,1)*np.clip((rgb[...,0]-.25)/.2,0,1)*np.clip((.8-rgb[...,2])/.25,0,1)*np.clip((np.arange(o.shape[0])[:,None]/o.shape[0]*-1+.74)/.03,0,1); n=rgb.copy(); n[...,1]=rgb[...,1]*(g/.8); n[...,0]=rgb[...,0]*(.92 if g<.2 else 1); q[...,:3]=(rgb+(n-rgb)*y[...,None])*q[...,3:]; return q
def bau(P,n,fixo=None):
    a=np.array(n); W_,H=n.size; v=a.astype(int); lig=[]
    t=[y for y in range(H) if ((v[y,:,3]>150)&(v[y,:,0]>70)&(v[y,:,2]<60)&(v[y,:,1]<70)).sum()>=14][0]; t=t if t>3 else 1; t=t if fixo is None else fixo; b=a.copy(); b[:max(t-1,0)]=0; x=poe8(P,Image.fromarray(b)); o=np.zeros_like(x); T=v[:max(t-1,0)]
    if t>3:
        for cor,m in(((.86,.1,.1),(T[...,0]>T[...,2]+40)&(T[...,3]>120)),((.13,.13,.88),(T[...,2]>T[...,0]+40)&(T[...,3]>120))):
            ys,xs=np.where(m)
            if len(xs)>1: lig.append((xs.max()-xs.min()+1,xs.min(),xs.max()+1,ys.min(),cor))
        for w,x0,x1,y0,cor in sorted(lig,key=lambda q:q[0]):
            L=np.zeros(x.shape[:2],np.uint8); I=L.copy(); G=L.copy(); s=lambda f:int(round(f*Z)); cv2.rectangle(L,(s(x0-.7),s(y0-.7)),(s(x1+.7),s(t+2)),255,-1); cv2.rectangle(I,(s(x0+.15),s(y0+.15)),(s(x1-.15),s(t+2)),255,-1); cv2.rectangle(G,(s(x0+.6),s(y0+.6)),(s(x0+max(1.3,(x1-x0)*.4)),s(y0+1.3)),255,-1)
            L,I,G=[blur((q/255.).astype(np.float32),.35*Z*(.5 if q is not L else 1)) for q in(L,I,G)]; L=np.clip((L-.3)/.4,0,1); gr=np.linspace(1.15,.7,o.shape[0])[:,None]; c=np.array(cor); col=I[...,None]*c*(.85+.3*np.clip(1-(np.arange(o.shape[1])[None,:]/Z-x0)/max(x1-x0,1),0,1))[...,None]+G[...,None]*.6
            o=o*(1-L[...,None])+np.dstack([np.clip(col,0,1)*L[...,None],L])
    return x+o*(1-x[...,3:])
def raon():
    k='raon'; res={}; c=cells(k,'Bullet1.png'); res['Bullet1.png']=(c,corpo(pecas('t_r_giro1',5,4,'verde')+pecas('t_r_giro2',5,4,'verde'),c)); B=pecas('t_r_robo',4,3,'magenta')[:10]
    for n in('Bullet2.png','Bullet3.png'): c=cells(k,n); res[n]=(c,corpo(B,c))
    M=pecas('t_r_mina',4,4,'magenta')[:14]
    for n in('Mine.png','MineSS.png'):
        c=cells(k,n); ix=[0]*20+[1]*17+[2+i for i in range(12)]; res[n]=(c,[sai(baixa(mina(M[i],x,j>36))) for j,(i,x) in enumerate(zip(ix,c))])
    c=cells(k,'MineLight.png'); res['MineLight.png']=(c,liso(c)); c=cells(k,'crystal.png'); X=pecas('t_r_bau',2,2,'verde'); v=lambda q:np.asarray(q).astype(int)[7:18,1:9];
    def olho(q): a=v(q); return int(((a[...,1]>150)&(a[...,2]>140)).sum())
    N=[olho(q) for q in c]; print('visor',N); ref=[N[0],N[4],N[5]]; res['crystal.png']=(c,[sai(baixa(bau(X[3] if i>17 else X[int(np.argmin([abs(N[i]-r) for r in ref]))],q,1 if i<18 else None))) for i,q in enumerate(c)])
    P9=recorta('t_r_exp3',3,3,'preto'); res['Flame1.png']=explode(k,'Flame1.png','t_r_exp1',3,3,(1,2,3,4,6,8,10,11,12),macio=(13,14,15,16,17)); res['Flame2.png']=explode(k,'Flame2.png','t_r_exp2',3,3,(1,2,3,5,7,8,9,10,11),macio=(0,12,13,14,15,16),sob_=0); c=cells(k,'Flame3.png'); hd=direto(c,P9,(0,2,4,5,7,10,14,19,24),D,None,mistura=True,teto=1.5); aberto(c,hd,'Flame3'); res['Flame3.png']=(c,hd)
    grava(k,res,('r_giro1','r_giro2','r_robo','r_mina','r_bau','r_exp1','r_exp2','r_exp3'))
    olha(res,[('Bullet1.png',range(0,10)),('Bullet3.png',range(10)),('Bullet2.png',range(10)),('Mine.png',(0,5,20,26,33,37,40,43,46,48)),('MineSS.png',(0,20,37,38,40,42,45,48)),('MineLight.png',range(0,49,6)),('crystal.png',(0,4,5,17,18,20,22,25,28,31))],'r_t.png',6); ver(*res['Flame1.png'],D,'r_f1.png'); ver(*res['Flame2.png'],D,'r_f2.png'); ver(*res['Flame3.png'],D,'r_f3.png',2)
def galaxia(P,nat):
    """a galaxia gira inteira: angulo medido no original, sempre o mesmo desenho"""
    M=[pm(c)[...,:3].mean(2) for c in nat]; h,w=M[0].shape; s=sum(M); y,x=np.mgrid[:h,:w]; t=s*(s>.3*s.max()); c=(float((t*x).sum()/t.sum()),float((t*y).sum()/t.sum())); f=lambda a:(lambda q:q-blur(q,10))(cv2.warpPolar(a.astype(np.float32),(18,1440),c,18,cv2.WARP_POLAR_LINEAR)[:,4:]); T=[f(a) for a in M]; A=[0.]
    for i in range(1,len(M)): C=np.fft.ifft(np.fft.fft(T[i],axis=0)*np.conj(np.fft.fft(T[i-1],axis=0)),axis=0).real.sum(1); q=int(np.argmax(C)); A.append(A[-1]+(q-1440 if q>720 else q)/4)
    print('galaxia centro',c,'giro',np.round(np.diff(A),1)); return c,A
def grub():
    k='grub'; res={}
    for n,g in(('Bullet1.png','t_g_bola1'),('Bullet2.png','t_g_bola2')): c=cells(k,n); res[n]=(c,[vidro(q,x) for q,x in zip(corpo(pecas(g,5,4,'verde'),c),c)])
    L=pecas('t_g_arcos',5,4,'luz')
    for n in('Bullet1Light.png','Bullet2Light.png'): c=cells(k,n); res[n]=(c,luz(L,c,g1=1.8,tag=n))
    c=cells(k,'Bullet3.png'); galaxia(None,c); res['Bullet3.png']=(c,direto(c,recorta('t_g_galaxia',2,2,'luz'),(0,5,10,15),D,None,mistura=True,esc=(.9,1.1),teto=2.5)); aberto(*res['Bullet3.png'],'galaxia')
    F=recorta('t_g_exp1',4,3,'luz'); q=(0,1,2,3,5,7,9,11,13,15,17,19); res['Flame1.png']=explode(k,'Flame1.png','t_g_exp1',4,3,q)
    a,b=[[pm(x)[...,:3].sum(2) for x in cells(k,n)] for n in('Flame1.png','Flame2.png')]; f=lambda x:cv2.resize(x,(60,60),interpolation=cv2.INTER_AREA); a,b=[[f(x)/np.sqrt((f(x)**2).sum()+1e-6) for x in l] for l in(a,b)]; q2=[]
    for z in q: v=[(a[z]*y).sum() if (not q2 or n_>q2[-1]) else -1 for n_,y in enumerate(b)]; q2.append(int(np.argmax(v))) if max(v)>0 else None
    print('Flame2 ~',q2); res['Flame2.png']=explode(k,'Flame2.png','t_g_exp1',4,3,tuple(q2))
    res['Flame3.png']=explode(k,'Flame3.png','t_g_exp3',4,3,(1,2,3,4,5,6,8,10,11,12,13,14),macio=(0,15)); res['SSFlame.png']=explode(k,'SSFlame.png','t_g_ss',3,3,(1,4,7,10,13,16,19,22,25),rot=True)
    grava(k,res,('g_bola1','g_bola2','g_arcos','g_galaxia','g_exp1','g_exp3','g_ss'))
    olha(res,[('Bullet1.png',range(0,20,2)),('Bullet2.png',range(0,20,2)),('Bullet1Light.png',range(0,20,2)),('Bullet3.png',range(0,20,2))],'g_t.png',6); ver(*res['Flame1.png'],D,'g_f1.png',2); ver(*res['Flame2.png'],D,'g_f2.png',2); ver(*res['Flame3.png'],D,'g_f3.png'); ver(*res['SSFlame.png'],D,'g_ss.png',2)
if __name__=='__main__': globals()[sys.argv[1]]()

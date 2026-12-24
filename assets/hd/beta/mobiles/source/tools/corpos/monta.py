"""monta.py <mobile> [quadros]: leva as poses-chave HD a todos os quadros nativos, na mesma grade, densidade 3."""
from ref import *
from chaves import solido,fumaca
from mestre import FUNDO,VER
from multiprocessing import Pool
D3=3; S=6; T=4 # saida, trabalho, medida (pixels por pixel nativo)
def chroma(arq,fu):
    a=cv2.cvtColor(cv2.imread(arq),cv2.COLOR_BGR2RGB).astype(np.float32)/255; r,g,b=a[...,0],a[...,1],a[...,2]
    ex=g-np.maximum(r,b) if fu==VER else np.minimum(r,b)-g; al=1-np.clip((ex-.08)/.62,0,1); al[al<.04]=0; c=a.copy()
    if fu==VER: c[...,1]=np.minimum(g,np.maximum(r,b))
    else: k=np.clip(ex-.02,0,1); c[...,0]=r-k; c[...,2]=b-k
    c=np.minimum(c,al[...,None]).clip(0,1); return np.dstack([c,al]).astype(np.float32)
def difunde(f,w,s):
    """media do fluxo so onde ha corpo; fora dele o movimento do corpo se estende"""
    n=cv2.GaussianBlur(f*w[...,None],(0,0),s); d=cv2.GaussianBlur(w,(0,0),s)[...,None]; g=cv2.GaussianBlur(f*w[...,None],(0,0),s*5); e=cv2.GaussianBlur(w,(0,0),s*5)[...,None]
    k=np.clip(d/.15,0,1); return k*n/np.maximum(d,1e-3)+(1-k)*g/np.maximum(e,1e-3)
RIG=dict(armor=8.); NOME=''
def segue(alvo,chave,s=0,it=2):
    """fluxo alvo->chave em pixels de T, refinado sobre o resultado ja levado"""
    s=s or RIG.get(NOME,3.6); w=np.clip(alvo[...,3]*1.2,0,1)+.02; f=difunde(fluxo(alvo,chave,.8),w,s)
    for _ in range(it-1):
        p=leva(chave,f); df=difunde(fluxo(alvo,p,.8),w,s); f=leva(f,df)+df
    return f
def amp(f,z): h,w=f.shape[:2]; return cv2.resize(f,(w*z//T,h*z//T),interpolation=cv2.INTER_CUBIC)*(z/T)
def ini(k,fl=99):
    global M,W0,H0,C,CS,Q,HD,NK,X0,Y0,X1,Y1,FU
    M,W0,H0,C=celulas(k); FU=FUNDO.get(k,VER); u=unicos(C); a=np.max([C[i][...,3] for i in u],0); ys,xs=np.where(a>8); X0,Y0,X1,Y1=0,0,W0,H0
    global PEN,NOME; NOME=k; Q,R_=pickle.load(open(f'out/{k}_chaves.pkl','rb')); HD=[];NK=[]
    m=chroma(f'../gen/c_{k}_m.png',FU); b=caixa(C[Q[0]]); f=870/max(b[2]-b[0],b[3]-b[1])*m.shape[1]/1024; L=[(m,m.shape[1]/2,m.shape[0]/2,(b[0]+b[2])/2,(b[1]+b[3])/2,f)]
    for s,r in enumerate(R_[:fl]):
        g=chroma(f'../gen/c_{k}_{s}.png',FU); q=g.shape[1]/1536; cw,ch=g.shape[1]//4,g.shape[0]//3
        for j,(i,cx,cy,f) in enumerate(r): x,y=j%4*cw,j//4*ch; L.append((g[y:y+ch,x:x+cw],cw/2,ch/2,cx,cy,f*q))
    Q=Q[:1+12*fl]
    PEN=np.array([9. if j==0 and Q[0] in Q[1:] else 0. for j in range(len(Q))])
    for i,(g,ox,oy,cx,cy,f) in zip(Q,L):
        n=pre(solido(C[i]),T,.9); g=cv2.GaussianBlur(g,(0,0),max(.01,f/S*.35)) if f>S*1.4 else g
        p=cv2.warpAffine(g,np.float32([[S/f,0,cx*S-ox*S/f],[0,S/f,cy*S-oy*S/f]]),(W0*S,H0*S),flags=cv2.INTER_AREA if f>S else cv2.INTER_LINEAR)
        # o GPT pode desenhar a celula inteira um pouco para o lado: alinha pelo centro antes do ajuste fino
        if k not in('armor','trico','ice'):
            for _ in range(2):
                qa=np.argwhere(p[...,3]>.5).mean(0)/S-np.argwhere(cv2.resize(n[...,3],(W0*S,H0*S))>.5).mean(0)/S; ox+=qa[1]*f; oy+=qa[0]*f; p=cv2.warpAffine(g,np.float32([[S/f,0,cx*S-ox*S/f],[0,S/f,cy*S-oy*S/f]]),(W0*S,H0*S),flags=cv2.INTER_AREA if f>S else cv2.INTER_LINEAR)
        pt=cv2.GaussianBlur(cv2.resize(p,(W0*T,H0*T),interpolation=cv2.INTER_AREA),(0,0),1.6); r=segue(n,pt,5.,2); r=np.clip(r,-1.6*T,1.6*T) # registro suave: o desenho segue inteiro
        HD.append(leva(p,amp(r,S))); NK.append(pre(solido(C[i]),T,.9))
def mapa(a,p):
    """erro local por pixel nativo: tolera um pixel de borrao, mas enxerga um olho que fechou"""
    x=np.abs(cv2.GaussianBlur(a,(0,0),2.6)-cv2.GaussianBlur(p,(0,0),2.6)).max(2); x=np.clip((x-.07)/.22,0,1); return cv2.resize(cv2.GaussianBlur(x,(0,0),T*.7),(W0,H0),interpolation=cv2.INTER_AREA)
def nota(m,area): return float(m.sum()/area+.5*m.max())
MINI={}
def custo(a):
    i,ks=a; n=pre(solido(C[i],MINI.get(NOME,6)),T,.9); return i,[(mapa(n,leva(NK[j],segue(n,NK[j])))*255).astype(np.uint8) for j in ks]
QUIETAS=('idle','idle_low','destroyed','using_item','unable','shock','charging_0','charging_1','charging_2','moving','moving_low')
def caminho(us,E):
    """uma chave por quadro; trocar custa mais nas poses quietas, onde um pulo aparece"""
    quieto=set(sum([celulas(NOME)[0]['poses'].get(p,[]) for p in QUIETAS],[])); D=[E[us[0]]]; B=[]
    for a,b in zip(us,us[1:]):
        t=.7 if a in quieto and b in quieto and b-a<8 else .06 if b-a<=2 else 0.
        d=D[-1]; m=d.min()+t; B.append(np.where(d<=m,np.arange(len(d)),d.argmin())); D.append(np.minimum(d,m)+E[b])
    j=int(D[-1].argmin()); J={us[-1]:j}
    for i in range(len(us)-2,-1,-1): j=int(B[i][j]); J[us[i]]=j
    return J
_fum=fumaca
# mobiles sem fumaca no corpo: a borda macia do original nao e efeito
LIMPO=('turtle','boomer','asate','raon','jd','lightning','aduka')
# trechos com brilho dourado, tinta laranja da carga ou destroco escuro
COR=dict(knight=[(248,288)],asate=[(175,185),(330,350)],boomer=[(180,190)],turtle=[(184,189)],
    raon=[(186,191),(320,330)],jd=[(91,111),(171,191),(191,211),(271,281)],lightning=[(175,195)],aduka=[(210,230)])
# esferas translucidas que nenhuma pose do jogo usa: o original ampliado, sem redesenho
ORIG=dict(jd=(423,448),lightning=(420,445))
def quadro(a):
    i,j,ms=a; nat=C[i]; fumaca=(lambda q:0.) if NOME in LIMPO else _fum; n=pre(solido(nat,6),T,.9); ms=ms.astype(np.float32)/255; L=[(j,None)]; r0=ms[j].copy()
    if NOME in ORIG and ORIG[NOME][0]<=i<ORIG[NOME][1]: return i,cv2.resize(pre(nat,S,.75),(W0*D3,H0*D3),interpolation=cv2.INTER_AREA).clip(0,1),(0.,[j])
    # mosaico: onde a chave principal erra, usa a regiao de outra chave ja levada ao mesmo quadro
    for _ in range(3):
        if r0.max()<.30 or fumaca(nat)>.12 or i in SEM.get(NOME,[]): break
        y,x=np.unravel_index(r0.argmax(),r0.shape); Y,X=np.mgrid[:H0,:W0]; g=np.exp(-((X-x)**2+(Y-y)**2)/(2*3.5**2)); ganho=[((r0-m)*g).sum()/g.sum() for m in ms]; q=int(np.argmax(ganho))
        if ganho[q]<.05: break
        z=((r0-ms[q]>.06)&(r0>.12)).astype(np.uint8); z=cv2.morphologyEx(z,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8)); _,l=cv2.connectedComponents(z)
        if l[y,x]==0: break
        z=cv2.dilate((l==l[y,x]).astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5))).astype(np.float32); L.append((q,z)); r0=np.where(z>0,ms[q],r0)
    o=None
    for q,z in L:
        p=leva(HD[q],amp(segue(n,NK[q]),S))
        if z is None: o=p
        else: z=np.clip(cv2.GaussianBlur(cv2.resize(z,(W0*S,H0*S),interpolation=cv2.INTER_LINEAR),(0,0),S*.45),0,1)[...,None]; o=o*(1-z)+p*z
    full=pre(nat,S,.75); lim=cv2.dilate(full[...,3],cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(2.2*S)+1,)*2)); o=o*np.clip((lim-.12)/.3,0,1)[...,None]
    # o que nenhuma chave tem (respingo, fumaca, gota) vem do original ampliado; contorno um pouco mais fino nao conta
    el=lambda q:cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(S*q)|1,)*2)
    b=cv2.GaussianBlur(o[...,3],(0,0),S*.5); fal=cv2.GaussianBlur(full[...,3],(0,0),S*.5); y=(np.clip(fal-b,0,1)>.22).astype(np.uint8); y=cv2.morphologyEx(y,cv2.MORPH_OPEN,el(1.1)); gr=cv2.morphologyEx(y,cv2.MORPH_OPEN,el(2.6)); perto=cv2.dilate((o[...,3]>.4).astype(np.uint8),el(1.6)); nc,l=cv2.connectedComponents(y); z=np.zeros_like(y)
    for c in range(1,nc):
        q=l==c
        if (perto[q]==0).mean()>.7 or gr[q].any(): z[q]=1 # solto do corpo, ou falta grande de verdade
    z=cv2.dilate(z,el(1.6)).astype(np.float32)
    if fumaca(nat)>.12: z=np.maximum(z,cv2.dilate(cv2.resize(((nat[...,3]>4)&(nat[...,3]<150)).astype(np.float32),(W0*S,H0*S),interpolation=cv2.INTER_LINEAR),np.ones((S,S))))
    z=cv2.GaussianBlur(z,(0,0),S*.3)[...,None]; r=o+full*z*(1-o[...,3:])
    if fumaca(nat)>.12 and not any(a<=i<b for a,b in COR.get(NOME,[])):
        t=cv2.GaussianBlur(cv2.resize(((nat[...,3]>8)&(nat[...,3]<150)).astype(np.float32),(W0*S,H0*S),interpolation=cv2.INTER_LINEAR),(0,0),S*.6)[...,None]; r=r*(1-t)+full*t
    if any(a<=i<b for a,b in COR.get(NOME,[])):
        # brilho e cor que mudam aos poucos: a parte suave da luz vem do original
        g=lambda q:cv2.GaussianBlur(q,(0,0),S*1.6); w=np.maximum(g(o[...,3:]),.15); w=w[...,None] if w.ndim==2 else w; d=(g(full[...,:3])-g(r[...,:3]))/w; r=r.copy(); r[...,:3]=np.clip(r[...,:3]+d*r[...,3:],0,r[...,3:])
    return i,cv2.resize(r,(W0*D3,H0*D3),interpolation=cv2.INTER_AREA).clip(0,1),(float(r0.max()),[q for q,_ in L])
# marrom da esteira do Lightning: o GPT o fez avermelhado; volta ao tom medido no original
TOM=dict(lightning=(66/92,43/45,33/26))
def tom(k,b):
    if k not in TOM: return b
    p=b[...,:3].astype(np.float32); w=np.clip((p[...,0]-p[...,2]-10)/14,0,1)*np.clip((p[...,0]-p[...,1]-4)/8,0,1); b=b.copy(); b[...,:3]=(p*(1+w[...,None]*(np.float32(TOM[k])-1))).clip(0,255); return b
def desmul(o): al=o[...,3:]; return (np.dstack([np.where(al>1/512,o[...,:3]/np.maximum(al,1e-6),0),al]).clip(0,1)*255+.5).astype(np.uint8)
# saltos com fumaca: a pose vem de um vizinho limpo
# poses do GPT que divergem do original (olho, arma ou viseira): nao entram em nenhum quadro
VETO=dict(boomer=[2,3,37,38,39],turtle=[22,37,41],trico=[5,13,35],ice=[14,15,16,17,18,33,41],armor=[3,4,20,22,35],aduka=[52,53],jd=[3,9,10,11,12,18,34,35,36,41,42,65,67,69,70,71,72],lightning=[*range(61,73)],raon=[*range(15,30),*range(42,50),73,74])
# pose que so vale em um trecho (boca vermelha do SS) e quadros sem mosaico (respingo que virava mancha)
TRECHO=dict(armor={24:(440,450)})
SEM=dict(boomer=[240,241],armor=[423])
# quadros que so aceitam certas poses: no piscar, o olho semicerrado nao pode virar careta
SO=dict(turtle={i:(0,2,28) for i in (*range(0,20),*range(209,229),*range(269,289))})
FIXA=dict(armor={i:370 for i in range(366,370)})
def mapas(k,p,us,ks,tag):
    """erros de cada quadro contra cada chave, guardados entre execucoes"""
    cf=f'out/{k}_mapas.pkl'; G=pickle.load(open(cf,'rb')) if os.path.exists(cf) else {}
    if G.get('tag')!=tag: G={'tag':tag,'m':{i:np.zeros((0,H0,W0),np.uint8) for i in us}}
    t=len(G['m'][us[0]]); novo=[j for j in ks if j>=t]
    if novo:
        for i,m in p.imap_unordered(custo,[(i,novo) for i in us],chunksize=3): G['m'][i]=np.concatenate([G['m'][i],np.stack(m)])
        pickle.dump(G,open(cf,'wb'))
    return G['m']
if __name__=='__main__':
    k=sys.argv[1]; ini(k); u=unicos(C); us=sorted(set(u.values()))
    with Pool(int(os.environ.get('NP','11')),initializer=ini,initargs=(k,)) as p:
        Mp=mapas(k,p,us,list(range(len(NK))),'v3')
        for i in us: Mp[i][VETO.get(k,[])+[j for j,(a,b) in TRECHO.get(k,{}).items() if not a<=i<b]]=255
        for i,b in SO.get(k,{}).items():
            if i in Mp: Mp[i][[j for j in range(len(NK)) if j not in b]]=255
        ar={i:max((C[i][...,3]>150).sum(),1) for i in us}
        E={i:np.array([nota(m/255.,ar[i]) for m in Mp[i]])+PEN for i in us}; J=caminho(us,E); J.update({i:J[b] for i,b in FIXA.get(k,{}).items() if i in J}); R={}; e=[]
        for i,o,x in p.imap_unordered(quadro,[(i,J[i],Mp[i]) for i in us],chunksize=4): R[i]=desmul(o); e.append((x[0],i,x[1]))
    Cn=20; big=np.zeros((-(-len(C)//Cn)*H0*D3,Cn*W0*D3,4),np.uint8)
    for i,r in u.items(): y,x=i//Cn*H0*D3,i%Cn*W0*D3; big[y:y+H0*D3,x:x+W0*D3]=R[r]
    cv2.imwrite(f'out/{k}.png',cv2.cvtColor(tom(k,big),cv2.COLOR_RGBA2BGRA)); pickle.dump(J,open(f'out/{k}_caminho.pkl','wb')); e.sort(reverse=True)
    print(k,big.shape,'erro medio',round(float(np.mean([E[i][J[i]] for i in us])),3),'trocas',sum(J[a]!=J[b] for a,b in zip(us,us[1:])),'mosaicos',sum(len(x[2])>1 for x in e),'piores',[(round(x,2),i) for x,i,_ in e[:16]])

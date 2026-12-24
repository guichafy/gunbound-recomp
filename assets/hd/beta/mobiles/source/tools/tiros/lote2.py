"""Lote 2: tiros e explosoes de Armor, Trico, Boomer e Nak. Uso: lote2.py <mobile>"""
from bigfoot import *
import hashlib
sha=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest()
_cells=cells
def cells(k,n):
    """quadros nativos sem a linha branca de 1 pixel que o arquivo traz no rodape de algumas celulas"""
    o=[]
    for c in _cells(k,n):
        a=np.array(c)
        if (a[-1]==(255,255,255,68)).all(1).mean()>.9: a[-1]=0
        o.append(Image.fromarray(a))
    return o
def luzgiro(L,nat):
    """mancha que gira no original: claro e escuro de baixa frequencia"""
    G=[blur(lin(np.array(c))[...,:3].mean(2)*lin(np.array(c))[...,3],.9) for c in nat]; m=sum(G)/len(G); o=[]
    for q,g in zip(L,G): r=cv2.resize(np.clip(g/np.maximum(m,.05),.55,1.25),q.shape[1::-1],interpolation=cv2.INTER_CUBIC); q=q.copy(); q[...,:3]=np.clip(q[...,:3]*r[...,None],0,1); o.append(q)
    return o
def corpo(P,nat): return [sai(poe(p,c)) for p,c in zip(P,nat)]
def luz(P,nat,lim=.12,g0=.6,g1=1.25,tag=''):
    """luz somada: caixa do quadro nativo e mesma energia total"""
    o=[]; G=[]
    for p,c in zip(P,nat):
        na=np.asarray(c).astype(np.float32)/255; e=na[...,3]*na[...,:3].max(2); L=lim*e.max()/max(e.max(),.35) if e.max()<.35 else lim; s=p[...,3]
        x0,y0,x1,y1=bbox(e,L); sx0,sy0,sx1,sy1=bbox(s,lim); fx=(x1-x0)*Z/(sx1-sx0); fy=(y1-y0)*Z/(sy1-sy0); H,Wd=e.shape
        M=np.float32([[fx,0,x0*Z-sx0*fx],[0,fy,y0*Z-sy0*fy]]); src=blur(p,.42/max(min(fx,fy)*D/Z,.05)) if min(fx,fy)*D/Z<.8 else p
        q=cv2.resize(cv2.warpAffine(src,M,(Wd*Z,H*Z),flags=cv2.INTER_LINEAR),(Wd*D,H*D),interpolation=cv2.INTER_AREA)
        g=(na[...,:3]*na[...,3:]).sum()*D*D/max(q[...,:3].sum(),1e-3); G.append(round(float(g),2)); o.append(sai(np.clip(q*np.clip(g,g0,g1),0,1)))
    print(tag,'energia',G); return o
def liso(nat):
    """ampliacao suave do proprio quadro, para formas ja difusas"""
    o=[]
    for c in nat:
        a=lin(np.array(c)); p=np.dstack([a[...,:3]*a[...,3:],a[...,3]]); o.append(sai(cv2.resize(p,(p.shape[1]*D,p.shape[0]*D),interpolation=cv2.INTER_CUBIC).clip(0,1)))
    return o
def perto(nat,base):
    """indice do quadro de base mais parecido"""
    f=lambda c:(lambda a:np.dstack([a[...,:3]*a[...,3:],a[...,3]]))(lin(np.array(c)))
    B=[f(b) for b in base]; return [int(np.argmin([abs(f(c)-b).sum() for b in B])) for c in nat]
NOMES={'a_tiros':'armor_shells.png','a_missil1':'armor_missile_opening.png','a_missil2':'armor_missile_rolling.png','a_luzes':'armor_lights.png','a_exp1':'armor_trico_blast.png','a_exp3':'armor_blast_special.png',
 't_tiros':'trico_balls.png','t_bolota':'trico_acorn.png','t_luzes':'trico_lights.png','t_exp3':'trico_star.png','t_ss':'trico_wheel.png','o_tiros':'boomer_boomerang.png','o_ouro':'boomer_gold.png','o_flash':'boomer_flash.png','o_exp1':'boomer_blast.png','o_exp3':'boomer_blast_special.png','o_ss':'boomer_cross.png',
 'n_tiros':'nak_balls.png','n_raio':'nak_static.png','n_mini':'nak_mini.png','n_exp1':'nak_blast.png','n_exp3':'nak_blast_special.png'}
def grava(k,res,partes):
    dest=R+f'assets/hd/beta/mobiles/{k}/'; os.makedirs(dest,exist_ok=True); cat={'version':1,'scale':D,'kind':k,'frames_json':{'file':f'assets/classic/mobiles/{k}/frames.json','sha256':sha(C+k+'/frames.json')},'sheets':{}}
    for n,(nat,hd) in res.items():
        inf=info(k,n); src=Image.open(C+k+'/'+n); im=folha(hd,inf['columns'],src.size[1]//inf['cell'][1]); assert im.size==(src.size[0]*D,src.size[1]*D),(n,im.size,src.size)
        im.save(dest+n,optimize=True); cat['sheets'][n]={'scale':D,'size':list(im.size),'sha256':sha(dest+n),'source_size':list(src.size),'source_sha256':sha(C+k+'/'+n)}
    cat['shot_parts']={'source/'+NOMES[a]:sha(W+'../gen/t_'+a+'.png') for a in partes}
    json.dump(cat,open(dest+'catalog.json','w'),indent=2); open(dest+'catalog.json','a').write('\n'); print(k,len(res),'folhas',round(sum(os.path.getsize(dest+n) for n in res)/1e6,1),'MB')
def olha(res,nomes,arq,z=6,larg=1900,cor=(70,95,130)):
    o=Image.new('RGB',(larg,4000),cor); y=0
    for n,ids in nomes:
        nat,hd=res[n]; w,h=nat[0].size; ids=list(ids); cols=max(1,larg//(w*z+4))
        for s in range(0,len(ids),cols):
            for j,i in enumerate(ids[s:s+cols]):
                a=nat[i].resize((w*z,h*z),0); b=Image.fromarray((hd[i]*255).astype(np.uint8)).resize((w*z,h*z),Image.LANCZOS); o.paste(a,(j*(w*z+4),y),a); o.paste(b,(j*(w*z+4),y+h*z),b)
            y+=2*h*z+6
    o.crop((0,0,larg,y)).save(W+'out/'+arq); print(arq,(larg,y))
def armor():
    k='armor'; P=pecas('t_a_tiros',4,4,'verde'); b1,b2,b3=[cells(k,f'Bullet{i}.png') for i in(1,2,3)]; res={}
    res['Bullet1.png']=(b1,luzgiro(corpo([P[0]]*5,b1),b1)); res['Bullet2.png']=(b2,corpo(P[1:6],b2))
    A=P[6:16]; M1=pecas('t_a_missil1',3,3,'verde'); M2=pecas('t_a_missil2',4,3,'verde')
    res['Bullet3.png']=(b3,corpo(A+[A[0]]*3+M1[:8]+[M2[0]]+M2,b3))
    L=pecas('t_a_luzes',5,2,'preto')
    for i,n in enumerate(('Bullet1Light.png','Bullet2Light.png')): c=cells(k,n); res[n]=(c,luz(L[i*5:i*5+5],c,tag=n))
    F1=recorta('t_a_exp1',3,2,'verde'); F2=[(c[::-1].copy(),a[::-1].copy()) for c,a in F1]; F3=recorta('t_a_exp3',3,2,'preto')
    for ch,n,q in((F1,'Flame1.png',(2,5,8,11,14,17)),(F2,'Flame2.png',(2,5,8,11,14,17)),):
        nat=cells(k,n); hd,_=monta(k,nat,ch,q,D,fecha=(5,)); hd[0]=liso(nat[:1])[0]; res[n]=(nat,hd)
    nat=cells(k,'Flame3.png'); res['Flame3.png']=(nat,direto(nat,F3,(1,5,9,14,20,26),D,None,mistura=True,forca={0:1}))
    grava(k,res,('a_tiros','a_missil1','a_missil2','a_luzes','a_exp1','a_exp3'))
    olha(res,[('Bullet1.png',range(5)),('Bullet2.png',range(5)),('Bullet1Light.png',range(5)),('Bullet2Light.png',range(5)),('Bullet3.png',range(33))],'a_t.png',5)
    for i in(1,2,3): ver(*res[f'Flame{i}.png'],D,f'a_f{i}.png',(1,2,2)[i-1])
def trico():
    k='trico'; P=pecas('t_t_tiros',4,4,'magenta'); res={}
    for i in(0,1): n=f'Bullet{i+1}.png'; c=cells(k,n); res[n]=(c,corpo(P[i*8:i*8+8],c))
    c=cells(k,'Bullet3.png'); res['Bullet3.png']=(c,corpo(pecas('t_t_bolota',4,2,'magenta'),c)); L=pecas('t_t_luzes',4,4,'preto')
    for n,s in(('Bullet1Light.png',0),('Bullet2Light.png',0),('Bullet3Light.png',8)): c=cells(k,n); res[n]=(c,luz(L[s:s+8],c,g1=1.6,tag=n))
    F1=recorta('t_a_exp1',3,2,'verde'); F2=[(c[::-1].copy(),a[::-1].copy()) for c,a in F1]
    for ch,n,q,s in((F1,'Flame1.png',(2,5,8,11,14,17),False),(F2,'Flame2.png',(2,5,8,11,14,17),False)):
        nat=cells(k,n); hd,_=monta(k,nat,ch,q,D,fecha=(5,)); hd[0]=liso(nat[:1])[0]; res[n]=(nat,hd)
    nat=cells(k,'SSFlame.png'); S=recorta('t_t_ss',3,2,'preto'); roda=direto(nat[:13],S[:3],(1,4,8),D,None,rot=True,teto=1.3,forca={0:0,1:0,2:0,3:1,4:1,5:1,**{i:2 for i in range(6,13)}}); cara=direto(nat,S[3:],(13,20,27),D,None,mistura=True,esc=(.8,1.2)); hd=[]
    for i in range(len(nat)):
        u=float(np.clip((i-8)/4.,0,1))
        if i>12 or u>=1: hd.append(cara[i]); continue
        a,b=[np.dstack([q[...,:3]*q[...,3:],q[...,3]]).astype(np.float32) for q in(roda[i],cara[i])]; hd.append(sai(a*(1-u)+b*u))
    res['SSFlame.png']=(nat,hd)
    nat=cells(k,'Flame3.png'); hd=liso(nat); vis=[i for i,c in enumerate(nat) if np.asarray(c)[...,3].max()>60]; print('estrela visivel',vis)
    hd[5:10]=direto(nat[5:10],recorta('t_t_exp3',2,2,'luz'),(0,1,2,3),D,None,teto=2.5); res['Flame3.png']=(nat,hd)
    grava(k,res,('t_tiros','t_bolota','t_luzes','t_exp3','t_ss','a_exp1'))
    olha(res,[('Bullet1.png',range(8)),('Bullet2.png',range(8)),('Bullet3.png',range(8)),('Bullet1Light.png',range(8)),('Bullet3Light.png',range(8))],'t_t.png',4,1600)
    ver(*res['Flame3.png'],D,'t_f3.png',1); ver(res['SSFlame.png'][0][:16],res['SSFlame.png'][1][:16],D,'t_ss.png',1)
def boomer():
    k='boomer'; P=pecas('t_o_tiros',4,5,'verde'); res={}
    for n in('Bullet1.png','Bullet2.png'): c=cells(k,n); res[n]=(c,corpo(P,c))
    c=cells(k,'Bullet3.png'); O=pecas('t_o_ouro',3,2,'verde'); ix=perto(c[30:],c[30:36]); print('ciclo dourado',ix)
    fl=direto(c[20:30],recorta('t_o_flash',3,2,'luz'),(1,2,4,6,7,8),D,None,esc=(.2,1.5),teto=2.5); res['Bullet3.png']=(c,corpo(P,c[:20])+fl+corpo([O[i] for i in ix],c[30:]))
    E=recorta('t_o_exp1',2,2,'luz')
    for n in('Flame1.png','Flame2.png'): c=cells(k,n); res[n]=(c,direto(c[:3],E[:3],(0,1,2),D,None,teto=2.5)+direto(c[3:5],[E[0],E[3]],(0,1),D,None,teto=2.5)+liso(c[5:]))
    for g,n,q in(('t_o_exp3','Flame3.png',(1,3,5,7,9,11)),('t_o_ss','SSFlame.png',(1,4,6,8,11,13))):
        nat=cells(k,n); res[n]=(nat,direto(nat,recorta(g,3,2,'luz'),q,D,None,teto=2.5,forca={7:3,9:3,10:4} if n[0]=='S' else {}))
    grava(k,res,('o_tiros','o_ouro','o_flash','o_exp1','o_exp3','o_ss'))
    olha(res,[('Bullet1.png',range(20)),('Bullet3.png',range(18,40))],'o_t.png',4); ver(*res['Flame1.png'],D,'o_f1.png'); ver(*res['Flame3.png'],D,'o_f3.png'); ver(*res['SSFlame.png'],D,'o_ss.png')
def nak():
    k='nak'; P=pecas('t_n_tiros',4,3,'verde'); res={}; c=cells(k,'Bullet1.png'); res['Bullet1.png']=(c,corpo(P[:10],c))
    c=cells(k,'Bullet2.png'); res['Bullet2.png']=(c,corpo([P[10]]*8,c[:8])+liso(c[8:]))
    c=cells(k,'Bullet3.png'); L=corpo(pecas('t_n_mini',3,3,'verde'),c); e=[float((lin(np.array(x))[...,:3]*lin(np.array(x))[...,3:]).sum()*9/(q[...,:3]*q[...,3:]).sum()) for x,q in zip(c,L)]; print('mini',np.round(e,2)); g=min(1,sum(e)/len(e)); res['Bullet3.png']=(c,[np.dstack([q[...,:3]*g,q[...,3]]) for q in L]); c=cells(k,'Bullet1Light.png'); res['Bullet1Light.png']=(c,liso(c))
    c=cells(k,'Bullet2Light.png'); res['Bullet2Light.png']=(c,luz(pecas('t_n_raio',4,2,'preto'),c[:8],tag='raio')+liso(c[8:]))
    F1,F3=recorta('t_n_exp1',3,2,'preto'),recorta('t_n_exp3',3,2,'preto')
    for ch,n,q in((F3,'Flame3.png',(1,4,8,13,17,21)),):
        hd,nat=monta(k,n,ch,q,D,suave=True,sil=40); res[n]=(nat,hd)
    for n in('Flame1.png','Flame2.png'): nat=cells(k,n); res[n]=(nat,direto(nat,F1[:5]+recorta('t_n_exp1',3,2,'luz')[5:],(1,3,4,5,7,8),D,None,forca={2:1,6:3},soma={2:0}))
    grava(k,res,('n_tiros','n_raio','n_mini','n_exp1','n_exp3'))
    olha(res,[('Bullet1.png',range(10)),('Bullet1Light.png',range(10)),('Bullet2.png',range(16)),('Bullet2Light.png',range(16)),('Bullet3.png',range(9))],'n_t.png',5,1500); ver(*res['Flame1.png'],D,'n_f1.png'); ver(*res['Flame3.png'],D,'n_f3.png',2)
if __name__=='__main__': globals()[sys.argv[1]]()

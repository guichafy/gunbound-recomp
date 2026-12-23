"""Tiros do Bigfoot: bombas da arte HD 0.6 e brilhos novos, encaixados em cada quadro nativo."""
from chama import *
D=3; Z=8  # desenha em 8x e reduz
def pre(im): a=np.asarray(im.convert('RGBA')).astype(np.float32)/255; a[...,:3]*=a[...,3:]; return a
def sai(p): a=p[...,3:]; return np.dstack([np.where(a>1/512,p[...,:3]/np.maximum(a,1/512),0),a]).clip(0,1)
def bbox(a,l=.35): y,x=np.where(a>l); return x.min(),y.min(),x.max()+1,y.max()+1
def poe(src,nat,fino=1.0):
    """encaixa a peca (premultiplicada) na caixa opaca do quadro nativo, com meio pixel de contorno"""
    n=np.asarray(nat).astype(np.float32)/255; H,Wd=n.shape[:2]; x0,y0,x1,y1=bbox(n[...,3]);
    sx0,sy0,sx1,sy1=bbox(src[...,3]); fx=(x1-x0)*Z/(sx1-sx0); fy=(y1-y0)*Z/(sy1-sy0)
    M=np.float32([[fx,0,x0*Z-sx0*fx],[0,fy,y0*Z-sy0*fy]]); big=cv2.warpAffine(src,M,(Wd*Z,H*Z),flags=cv2.INTER_AREA if fx<1 else cv2.INTER_CUBIC,borderValue=0).clip(0,1)
    return cv2.resize(big,(Wd*D,H*D),interpolation=cv2.INTER_AREA)
heads=Image.open(R+'assets/hd/projectile_heads.png').convert('RGBA')
def cabeca(i,b): return heads.crop((i*512+b[0]-4,b[1]-4,i*512+b[2]+4,b[3]+4))
H1=pre(cabeca(0,(168,218,370,358))); H2=pre(cabeca(1,(205,238,328,338))); H3=pre(cabeca(2,(142,207,362,369)))
def reduz(p,fx): return p
# bomba 3: apaga a placa vermelha central com as colunas vizinhas do proprio corpo
def sem_placa(p):
    q=p.copy(); xs=slice(86,146); ys=slice(56,108); ref=p[:,150:154].mean(1,keepdims=True); q[ys,xs]=ref[ys]; return q
def ponta(p):
    q=p.copy(); xs=np.arange(p.shape[1]); m=np.clip((xs-172)/3,0,1)[None,:,None]; L=p[...,:3].max(2,keepdims=True); q[...,:3]=p[...,:3]*(1-m)+m*np.where(L>.12,L*np.array([.74,.13,.05])+np.clip(p[...,1:2]-.62,0,1)*np.array([.5,.6,.6]),p[...,:3]); return q
def rola(p,ang,x0,x1,meia,cor,z=1):
    """placa pintada num cilindro que gira no eixo longo"""
    q=p.copy(); h=p.shape[0]; cy=h/2; r=h/2-13
    for a in ang:
        a=(a+180)%360-180
        if abs(a)>=90+meia: continue
        s0,s1=[np.sin(np.radians(np.clip(v,-90,90))) for v in(a-meia,a+meia)]; ya,yb=cy+r*s0,cy+r*s1
        if yb-ya<3: continue
        yy=np.arange(h)[:,None]; xx=np.arange(p.shape[1])[None]
        def caixa(e): return (np.clip(yy-ya-e+.5,0,1)*np.clip(yb-e-yy+.5,0,1)*np.clip(xx-x0-e+.5,0,1)*np.clip(x1-e-xx+.5,0,1))[...,None]*p[...,3:]
        luz=(1.08-.55*np.abs(np.sin(np.radians(a)))-.25*(yy-cy)/r)[...,None]
        borda=min(7,(yb-ya)/3); fora,dentro=caixa(0),caixa(borda)
        q[...,:3]=q[...,:3]*(1-fora)+np.array([.03,.01,.02])*fora; c=np.clip(np.array(cor)*luz,0,1); q[...,:3]=q[...,:3]*(1-dentro)+c*dentro
    return q
def bombas():
    n1,n2,n3=[cells('bigfoot',f'Bullet{i}.png') for i in(1,2,3)]
    b1=[poe(H1,c) for c in n1]
    # bomba 2: corpo prateado liso com a faixa violeta e o entalhe preto que oscila no quadro nativo
    base=H2[:,28:].copy(); b2=[]; hh,ww=base.shape[:2]
    base[:, :7]=0; yy,xx=np.mgrid[:hh,:ww].astype(np.float32)
    borda=((yy>12)&(yy<hh-13)&(xx<13)&(xx>=6))[...,None]; base=np.where(borda,np.array([.02,.02,.04,1],np.float32),base)
    for c in n2:
        a=np.asarray(c).astype(float); esc=(a[...,:3].sum(2)<150)&(a[...,3]>200); x0,y0,x1,y1=bbox(a[...,3]/255); sub=esc[y0+1:y1-1,x0+5:x0+8]; ys=np.where(sub.any(1))[0]; y=(np.average(ys,weights=sub.sum(1)[ys])+.5)/(y1-y0-2) if len(ys) else .5
        cy=13+y*(hh-26); lim=66-np.abs(yy-cy)*.0; d=(np.abs(yy-cy)*1.05+(xx-46)*-1)  # triangulo apontando para a esquerda
        ent=np.clip(-(d)+.5,0,1)*(xx<64)*(np.abs(yy-cy)<17)*(yy>11)*(yy<hh-12); q=base.copy(); q[...,:3]=q[...,:3]*(1-ent[...,None])+np.array([.03,.03,.06])*ent[...,None]*q[...,3:]; b2.append(poe(q,c))
    liso=ponta(sem_placa(H3)); b3=[]
    for i,c in enumerate(n3): f=((i-4)%5)*36; b3.append(poe(rola(liso,(f,f-180),86,142,24,(.93,.10,.04)),c))
    return (n1,b1),(n2,b2),(n3,b3)
def brilhos():
    im=np.array(Image.open(W+'../gen/t_b_luzes.png').convert('RGB')).astype(np.float32)/255; o=[]
    for li,n in enumerate(('Bullet1Light.png','Bullet3Light.png')):
        nat=cells('bigfoot',n); L=[]
        m=im[li*512:(li+1)*512].max(2); col=m.max(0)>.12; bl=[]; ini=None
        for x,v in enumerate(list(col)+[False]):
            if v and ini is None: ini=x
            if not v and ini is not None:
                if x-ini>60: bl.append((ini,x))
                ini=None
        print(n,bl); assert len(bl)==5
        for (x0,x1),c in zip(bl,nat):
            c2=im[li*512:(li+1)*512,max(0,x0-6):x1+6]; a=np.clip((c2.max(2)-.02)/.98,0,1); p=np.dstack([c2,a])
            na=np.asarray(c).astype(np.float32)/255; e=na[...,3]*na[...,:3].max(2); nx0,ny0,nx1,ny1=bbox(e,.12); s=p[...,3]; sx0,sy0,sx1,sy1=bbox(s,.12)
            Hh,Ww=e.shape; fx=(nx1-nx0)*Z/(sx1-sx0); fy=(ny1-ny0)*Z/(sy1-sy0); M=np.float32([[fx,0,nx0*Z-sx0*fx],[0,fy,ny0*Z-sy0*fy]])
            q=cv2.resize(cv2.warpAffine(p,M,(Ww*Z,Hh*Z),flags=cv2.INTER_LINEAR),(Ww*D,Hh*D),interpolation=cv2.INTER_AREA)
            # mesma energia somada do original
            en=(na[...,:3]*na[...,3:]).sum()*D*D; eh=q[...,:3].sum(); g=np.clip(en/eh,.6,1.25); q=np.clip(q*g,0,1); L.append(q); print(round(float(en/eh),2),end=' ')
        o.append((nat,L)); print()
    return o
def fases(linha):
    e=np.asarray(Image.open(R+'assets/hd/effects.png').convert('RGBA')).astype(np.float32)/255; o=[]
    for c in range(6):
        q=e[linha*209:(linha+1)*209,c*209:(c+1)*209]; a=np.clip((q[...,3]-.04)/.96,0,1); m,l,s,_=cv2.connectedComponentsWithStats((a>.12).astype(np.uint8))
        for j in range(1,m):
            if s[j,4]<8: a[l==j]=0
        o.append((q[...,:3].copy(),a))
    return o
if __name__=='__main__':
    (n1,b1),(n2,b2),(n3,b3)=bombas(); (l1,h1),(l3,h3)=brilhos()
    res={'Bullet1.png':(n1,[sai(x) for x in b1]),'Bullet2.png':(n2,[sai(x) for x in b2]),'Bullet3.png':(n3,[sai(x) for x in b3]),'Bullet1Light.png':(l1,[sai(x) for x in h1]),'Bullet3Light.png':(l3,[sai(x) for x in h3])}
    for li,n,q in((0,'Flame1.png',(0,3,7,10,13,17)),(1,'Flame2.png',(0,3,7,10,13,17)),(2,'Flame3.png',(0,2,5,9,14,21))):
        hd,nat=monta('bigfoot',n,fases(li),q,D); res[n]=(nat,hd)
    import hashlib,shutil
    dest=R+'assets/hd/beta/mobiles/bigfoot/'; cat=json.load(open(dest+'catalog.json')); sha=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest(); cat['sheets']={}
    for n,(nat,hd) in res.items():
        inf=info('bigfoot',n); src=Image.open(C+'bigfoot/'+n); rows=src.size[1]//inf['cell'][1]; im=folha(hd,inf['columns'],rows); assert im.size==(src.size[0]*D,src.size[1]*D),(n,im.size,src.size)
        im.save(dest+n,optimize=True); cat['sheets'][n]={'scale':D,'size':list(im.size),'sha256':sha(dest+n),'source_size':list(src.size),'source_sha256':sha(C+'bigfoot/'+n)}
    cat['shot_parts']={p:sha(R+p) for p in('assets/hd/projectile_heads.png','assets/hd/effects.png')}; cat['shot_parts']['source/bigfoot_lights.png']=sha(W+'../gen/t_b_luzes.png')
    json.dump(cat,open(dest+'catalog.json','w'),indent=2); open(dest+'catalog.json','a').write('\n')
    pickle.dump({n:v[1] for n,v in res.items()},open(W+'out/bigfoot.pkl','wb'))
    z=6; rows=['Bullet1.png','Bullet2.png','Bullet3.png','Bullet1Light.png','Bullet3Light.png']; o=Image.new('RGB',(1500,1500),(70,95,130)); y=0
    for n in rows:
        nat,hd=res[n]; w,h=nat[0].size
        for i in range(5):
            a=nat[i].resize((w*z,h*z),0); b=Image.fromarray((hd[i]*255).astype(np.uint8)).resize((w*z,h*z),Image.LANCZOS); o.paste(a,(i*200,y),a); o.paste(b,(i*200,y+h*z),b)
        y+=h*z*2+6
    o.crop((0,0,1010,y)).save(W+'out/b_tiros.png')
    ver(res['Flame1.png'][0][:16],res['Flame1.png'][1][:16],D,'b_f1.png',2); ver(res['Flame2.png'][0][:16],res['Flame2.png'][1][:16],D,'b_f2.png',2); ver(res['Flame3.png'][0],res['Flame3.png'][1],D,'b_f3.png',3)

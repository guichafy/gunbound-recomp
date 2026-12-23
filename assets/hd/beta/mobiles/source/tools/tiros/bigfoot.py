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
def pecas(nome,cols,rows,fundo):
    return [np.dstack([rgb*a[...,None],a]).astype(np.float32) for rgb,a in recorta(nome,cols,rows,fundo)]
def bombas():
    """a folha nova ja traz cada posicao da placa e do entalhe, na ordem de refs.py"""
    n1,n2,n3=[cells('bigfoot',f'Bullet{i}.png') for i in(1,2,3)]; P=pecas('t_b_tiros',4,2,'verde'); b2=[]
    for c in n2:
        a=np.asarray(c).astype(float); esc=(a[...,:3].sum(2)<150)&(a[...,3]>200); x0,y0,x1,y1=bbox(a[...,3]/255); sub=esc[y0+1:y1-1,x0+5:x0+8]; ys=np.where(sub.any(1))[0]; y=(np.average(ys,weights=sub.sum(1)[ys])+.5)/(y1-y0-2) if len(ys) else .5
        b2.append(poe(P[1] if y>=.5 else P[2],c))
    return (n1,[poe(P[0],c) for c in n1]),(n2,b2),(n3,[poe(P[7-i],c) for i,c in enumerate(n3)])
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
if __name__=='__main__':
    (n1,b1),(n2,b2),(n3,b3)=bombas(); (l1,h1),(l3,h3)=brilhos()
    res={'Bullet1.png':(n1,[sai(x) for x in b1]),'Bullet2.png':(n2,[sai(x) for x in b2]),'Bullet3.png':(n3,[sai(x) for x in b3]),'Bullet1Light.png':(l1,[sai(x) for x in h1]),'Bullet3Light.png':(l3,[sai(x) for x in h3])}
    F1=recorta('t_b_exp1',3,2,'verde'); F3=recorta('t_b_exp3',3,2,'preto')
    F2=[(c[::-1,::-1].copy(),a[::-1,::-1].copy()) for c,a in F1]  # a do S2 nativa e a do S1 girada
    for ch,n,q in((F1,'Flame1.png',(1,3,5,8,11,14)),(F2,'Flame2.png',(1,3,5,8,11,14)),(F3,'Flame3.png',(0,2,4,8,13,20))):
        hd,nat=monta('bigfoot',n,ch,q,D,suave=ch is F3,casco=True); res[n]=(nat,hd)
    import hashlib,shutil
    dest=R+'assets/hd/beta/mobiles/bigfoot/'; cat=json.load(open(dest+'catalog.json')); sha=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest(); cat['sheets']={}
    for n,(nat,hd) in res.items():
        inf=info('bigfoot',n); src=Image.open(C+'bigfoot/'+n); rows=src.size[1]//inf['cell'][1]; im=folha(hd,inf['columns'],rows); assert im.size==(src.size[0]*D,src.size[1]*D),(n,im.size,src.size)
        im.save(dest+n,optimize=True); cat['sheets'][n]={'scale':D,'size':list(im.size),'sha256':sha(dest+n),'source_size':list(src.size),'source_sha256':sha(C+'bigfoot/'+n)}
    cat['shot_parts']={'source/'+b:sha(W+'../gen/'+a+'.png') for a,b in(('t_b_tiros','bigfoot_shots.png'),('t_b_luzes','bigfoot_lights.png'),('t_b_exp1','bigfoot_blast.png'),('t_b_exp3','bigfoot_blast_special.png'))}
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

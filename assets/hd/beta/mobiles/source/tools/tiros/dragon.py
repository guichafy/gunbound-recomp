"""Dragon: orbe, portal, explosoes e faiscas. Os filhotes vem de filho.py."""
from bigfoot import *
def main():
    dest=R+'assets/hd/beta/mobiles/dragon/'; cat=json.load(open(dest+'catalog.json')); import hashlib; sha=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest(); res={}
    F1=recorta('t_d_exp1',3,2,'preto'); F3=recorta('t_d_exp3',3,2,'preto')
    for ch,n,q in((F1,'Flame1.png',(2,5,8,12,18,25)),(F1,'Flame2.png',(2,5,8,12,17,21)),(F3,'Flame3.png',(1,6,12,17,22,26))):
        hd,nat=monta('dragon',n,ch,q,D,suave=True); res[n]=(nat,hd)
    nat=cells('dragon','Bullet3.png'); P=pecas('t_d_orbe',3,2,'verde'); L=[]
    for i,c in enumerate(nat):
        q=sai(poe(P[i],c)); a=lin(np.array(c)); mn=(a[...,:3]*a[...,3:]).sum((0,1))/a[...,3].sum(); mq=(q[...,:3]*q[...,3:]).sum((0,1))/q[...,3].sum(); q[...,:3]=np.clip(q[...,:3]+.6*(mn-mq),0,1); L.append(q)
    res['Bullet3.png']=(nat,L)
    nat=cells('dragon','SSChildLight.png'); L=[]
    for c in nat:
        a=lin(np.array(c)); p=np.dstack([a[...,:3]*a[...,3:],a[...,3]]); L.append(sai(cv2.resize(p,(p.shape[1]*D,p.shape[0]*D),interpolation=cv2.INTER_CUBIC).clip(0,1)))
    res['SSChildLight.png']=(nat,L); res['SSChild.png']=(cells('dragon','SSChild.png'),pickle.load(open(W+'out/filho.pkl','rb')))
    # faiscas: linha v=0.615 de CrashTexture, 8 celulas, com a mesma energia somada
    im=Image.open(R+'assets/xfs/weather/CrashTexture.png').convert('RGBA'); T=96; tira=np.zeros((T,8*T,4),np.float32); s=pecas('t_d_faiscas',4,2,'preto')
    for i in range(8):
        n=np.array(im)[157:189,i*32:i*32+32].astype(np.float32)/255; e=n[...,:3]*n[...,3:]; p=s[i]; x0,y0,x1,y1=bbox(p[...,3],.12); f=88/max(x1-x0,y1-y0); M=np.float32([[f,0,T/2-f*(x0+x1)/2],[0,f,T/2-f*(y0+y1)/2]])
        z=4; big=cv2.warpAffine(p,M*z,(T*z,T*z),flags=cv2.INTER_LINEAR); q=cv2.resize(big,(T,T),interpolation=cv2.INTER_AREA); g=e.sum()*9/q[...,:3].sum(); print('faisca',i,round(float(g),2),end=' '); q=np.clip(q*np.clip(g,.5,1.4),0,1); tira[:,i*T:i*T+T]=sai(q)
    print()
    cat['sheets']={}
    for n in info_nomes():
        nat,hd=res[n]; inf=info('dragon',n); src=Image.open(C+'dragon/'+n); im2=folha(hd,inf['columns'],src.size[1]//inf['cell'][1]); assert im2.size==(src.size[0]*D,src.size[1]*D),(n,im2.size,src.size)
        im2.save(dest+n,optimize=True); cat['sheets'][n]={'scale':D,'size':list(im2.size),'sha256':sha(dest+n),'source_size':list(src.size),'source_sha256':sha(C+'dragon/'+n)}
    Image.fromarray((tira*255+.5).astype(np.uint8)).save(dest+'Sparks.png',optimize=True)
    cat['sparks']={'file':'Sparks.png','size':[8*T,T],'sha256':sha(dest+'Sparks.png'),'source':'assets/xfs/weather/CrashTexture.png','source_sha256':sha(R+'assets/xfs/weather/CrashTexture.png')}
    cat['shot_parts']={'source/'+b:sha(W+'../gen/'+a+'.png') for a,b in(('t_d_orbe','dragon_orb.png'),('t_d_filho','dragon_child.png'),('t_d_exp1','dragon_blast.png'),('t_d_exp3','dragon_blast_special.png'),('t_d_faiscas','dragon_sparks.png'))}
    json.dump(cat,open(dest+'catalog.json','w'),indent=2); open(dest+'catalog.json','a').write('\n')
    for n in('1','2','3'): ver(res[f'Flame{n}.png'][0],res[f'Flame{n}.png'][1],D,f'd_f{n}.png',4)
    o=Image.new('RGB',(1100,560),(20,24,40)); z=8
    for i in range(5):
        a=res['Bullet3.png'][0][i].resize((208,208),0); o.paste(a,(i*215,0),a); b=Image.fromarray((res['Bullet3.png'][1][i]*255).astype(np.uint8)).resize((208,208),Image.LANCZOS); o.paste(b,(i*215,210),b)
    k=np.array(im)[157:189].astype(np.float32); k=Image.fromarray((k[...,:3]*k[...,3:]/255).astype(np.uint8)).resize((768,96),Image.BICUBIC); o.paste(k,(0,425)); t2=tira[...,:3]*tira[...,3:]; o.paste(Image.fromarray((t2*255).astype(np.uint8)),(0,0+462)) if False else None
    q=Image.fromarray((t2*255).astype(np.uint8)); o2=Image.new('RGB',(1100,630),(20,24,40)); o2.paste(o,(0,0)); o2.paste(q,(0,528)); o2.save(W+'out/d_orbe.png')
def info_nomes(): return list(json.load(open(C+'dragon/frames.json'))['sheets'])
if __name__=='__main__': main()

"""Lote 3: tiros e explosoes de Mage, ASate, Lightning, JD, Aduka e Knight. Uso: lote3.py <mobile>"""
import lote2
from lote2 import *
import circulos, selo
NOMES3={'m_orbe':'mage_orb.png','s_atomo':'asate_atom.png','l_bola':'lightning_ball.png','l_ave':'lightning_bird.png','j_bolas':'jd_balls.png','j_halo':'jd_halo.png','j_prisma':'jd_prism.png','a_bola':'aduka_ball.png','a_faisca':'aduka_spark.png','a_bicho':'aduka_beast.png','k_cruz':'knight_cross.png','k_espada':'knight_sword.png','k_cometa':'knight_comet.png','k_arcos':'knight_arcs.png','s_ion1':'asate_satellite_green.png','s_ion2':'asate_satellite_red.png','m_exp1':'mage_asate_blast.png','m_exp2':'mage_asate_blast_blue.png','s_exp3':'asate_blast_special.png','l_exp1':'lightning_jd_blast.png','d3_exp1':'aduka_blast.png','j_exp2':'jd_blast.png','j_exp3':'jd_blast_special.png'}
lote2.NOMES.update(NOMES3)
Q9=(0,1,2,4,6,8,10,12,14); LUZ=dict(teto=2.5)
def grade(k,arq,cel,cols,linhas=None):
    im=Image.open(R+f'assets/classic/mobiles/{k}/{arq}').convert('RGBA'); w,h=cel; n=im.size[1]//h; return im,[im.crop((i%cols*w,i//cols*h,i%cols*w+w,i//cols*h+h)) for i in range(n*cols)]
def extra(k,arq,src,im):
    """textura de efeito trocada inteira (feixe, raio, satelite): mesma grade em 3x"""
    dest=R+f'assets/hd/beta/mobiles/{k}/'; o=Image.open(R+src); assert im.size==(o.size[0]*D,o.size[1]*D),(im.size,o.size); im.save(dest+arq,optimize=True); c=json.load(open(dest+'catalog.json')); c.setdefault('effects',{})[arq]={'scale':D,'size':list(im.size),'sha256':sha(dest+arq),'source':src,'source_size':list(o.size),'source_sha256':sha(R+src)}; json.dump(c,open(dest+'catalog.json','w'),indent=2); open(dest+'catalog.json','a').write('\n'); print(' efeito',arq,im.size,round(os.path.getsize(dest+arq)/1e6,2),'MB')
def aberto(nat,hd,tag=''):
    e=[round(float((lin(np.array(c))[...,:3]*lin(np.array(c))[...,3:]).sum()*D*D/max((q[...,:3]*q[...,3:]).sum(),1e-3)),2) for c,q in zip(nat,hd)]; print(tag,'energia',e)
def explode(k,n,g,cols,rows,q,macio=(),**kw):
    nat=cells(k,n); hd=direto(nat,recorta(g,cols,rows,'luz')[:len(q)],q,D,None,**{**LUZ,**kw})
    for i,c in enumerate(nat):  # restos muito fracos: ampliacao suave
        a=np.asarray(c)[...,3].astype(float)*np.asarray(c)[...,:3].max(2)/255
        if a.max()<26 or i in macio: hd[i]=liso([c])[0]; continue
        p=lin(np.array(c)); e=(p[...,:3]*p[...,3:]).sum()*D*D/max((hd[i][...,:3]*hd[i][...,3:]).sum(),1e-3)
        if e<.85: hd[i][...,:3]*=max(e,.45)/.85; hd[i][...,3]*=.5+.5*max(e,.45)/.85
    aberto(nat,hd,k+' '+n); return nat,hd
def mage():
    k='mage'; res={}; c=cells(k,'Bullet3.png'); res['Bullet3.png']=(c,orbe(c)); aberto(*res['Bullet3.png'],'orbe')
    res['Flame1.png']=explode(k,'Flame1.png','t_m_exp1',3,3,Q9); res['Flame2.png']=explode(k,'Flame2.png','t_m_exp2',3,3,Q9)
    res['SSFlame.png']=pickle.load(open(W+'out/mage_ss.pkl','rb')) if 'cache' in sys.argv else circulos.mage(); grava(k,res,('m_orbe','m_exp1','m_exp2'))
    L=Image.open(C+'mage/LaserEffect.png').convert('RGBA'); extra(k,'LaserEffect.png','assets/classic/mobiles/mage/LaserEffect.png',laser(L))
    olha(res,[('Bullet3.png',range(15))],'m_t.png',8); ver(*res['Flame1.png'],D,'m_f1.png',2); ver(*res['Flame2.png'],D,'m_f2.png',2)
def orbe(nat):
    """redemoinho: as quatro poses desenhadas giram com o original; corpo opaco como no quadro nativo"""
    P=[np.dstack([x[...,:3]*x[...,3:],x[...,3]]).astype(np.float32) for x in [np.dstack(t) for t in recorta('t_m_orbe',2,2,'luz')]]; M=[pm(c) for c in nat]; h,w=M[0].shape[:2]; al=np.mean([m[...,3] for m in M],0); yy,xx=np.mgrid[:h,:w]; m=al>.45; cx,cy=xx[m].mean(),yy[m].mean(); rn=np.sqrt(m.sum()/np.pi); o=[]
    for i in range(len(nat)):
        k=min(3,i//4); p=P[k]; H,Wd=p.shape[:2]; s=p[...,3]>.35; Y,X=np.mgrid[:H,:Wd]; x0,y0,x1,y1=bbox(p[...,3],.35); gx,gy,rg=(x0+x1)/2,(y0+y1)/2,(x1-x0+y1-y0)/4; e=rn/rg; ang=-(i-k*4)*360/len(nat)
        A=cv2.getRotationMatrix2D((gx,gy),ang,e*Z); A[:,2]+=((cx+.5)*Z-gx,(cy+.5)*Z-gy); q=cv2.resize(cv2.warpAffine(blur(p,max(.42*D and .42/(e*D),.01)) if e*D<.8 else p,A,(w*Z,h*Z),flags=cv2.INTER_LINEAR),(w*D,h*D),interpolation=cv2.INTER_AREA)
        n=blur(up3(M[i]),1.6*D/1.5); a=np.maximum(q[...,3],np.clip(n[...,3],0,1)); q[...,:3]=np.clip(q[...,:3]+(a-q[...,3])[...,None]*n[...,:3]/np.maximum(n[...,3:],.05)*.9,0,1); q[...,3]=a; o.append(sai(q))
    return o
up3=lambda x:cv2.resize(x.astype(np.float32),(x.shape[1]*D,x.shape[0]*D),interpolation=cv2.INTER_CUBIC).clip(0,1)
def laser(L):
    q=np.concatenate([lin(np.array(L))[-8:],lin(np.array(L)),lin(np.array(L))[:8]],0); p=np.dstack([q[...,:3]*q[...,3:],q[...,3]]); o=np.zeros((p.shape[0]*D,p.shape[1]*D,4),np.float32)
    for x in range(0,p.shape[1],16): o[:,x*D:(x+16)*D]=selo.raio_nitido(np.pad(p[:,x:x+16],((0,0),(6,6),(0,0)),'edge'),.55)[:,6*D:-6*D]
    s=sai(o[8*D:-8*D]); s[s[...,3]<1/255]=0; return Image.fromarray((s*255+.5).astype(np.uint8))
def asate():
    k='asate'; res={}
    for n in('Bullet1.png','Bullet2.png'): c=cells(k,n); res[n]=(c,liso(c))
    c=cells(k,'Bullet3.png'); res['Bullet3.png']=(c,luz(pecas('t_s_atomo',3,3,'luz'),c,g1=1.6,tag='atomo'))
    res['Flame1.png']=explode(k,'Flame1.png','t_m_exp1',3,3,Q9,esc=(.2,1.5)); res['Flame2.png']=explode(k,'Flame2.png','t_m_exp2',3,3,Q9); res['Flame3.png']=explode(k,'Flame3.png','t_s_exp3',3,2,(1,3,6,10,14,18),forca={4:2,5:2})
    grava(k,res,('s_atomo','s_ion1','s_ion2','m_exp1','m_exp2','s_exp3'))
    extra(k,'LaserEffect.png','assets/classic/mobiles/mage/LaserEffect.png',laser(Image.open(C+'mage/LaserEffect.png').convert('RGBA')))
    im,I=grade(k,'Ion.png',(32,20),20); P=pecas('t_s_ion1',3,5,'magenta')[:15]; V=pecas('t_s_ion2',3,4,'verde')[:10]; a=perto(I[:20],I[:15]); b=perto(I[20:40],I[20:30]); d=perto(I[40:60],I[20:30]); print('ion',a,b,d)
    hd=corpo([P[i] for i in a],I[:20])+corpo([V[i] for i in b],I[20:40]); fg=corpo([V[i] for i in d],I[40:60]); hd+=tinta(fg,I[40:60],hd[20:40],I[20:40]); hd=[base(q,c) for q,c in zip(hd,I)]; extra(k,'Ion.png','assets/classic/mobiles/asate/Ion.png',folha(hd,20,3)); res['Ion']=(I,hd)
    olha(res,[('Bullet1.png',range(8)),('Bullet3.png',range(9)),('Ion',range(0,60,2))],'s_t.png',8); ver(*res['Flame1.png'],D,'s_f1.png',2); ver(*res['Flame3.png'],D,'s_f3.png',2)
def base(q,c,f=.75):
    """cor de base do quadro nativo em baixa frequencia"""
    a=lin(np.array(c)); H,Wd=q.shape[:2]; p=cv2.resize(np.dstack([a[...,:3]*a[...,3:],a[...,3]]),(Wd,H),interpolation=cv2.INTER_CUBIC).clip(0,1); s=1.8*D; n=blur(p,s); hp=np.dstack([q[...,:3]*q[...,3:],q[...,3]]).astype(np.float32); o=blur(hp,s)
    d=n[...,:3]/np.maximum(n[...,3:],.05)-o[...,:3]/np.maximum(o[...,3:],.05); r=q.copy(); r[...,:3]=np.clip(q[...,:3]+f*d*np.clip(q[...,3:],0,1),0,1); return r
def tinta(hd,nat,ref_hd,ref): return hd
def lightning():
    k='lightning'; res={}
    for n in('Bullet1.png','Bullet2.png'): c=cells(k,n); res[n]=(c,luz(pecas('t_l_bola',4,3,'luz')[:10],c,g1=1.8,tag=n))
    c=cells(k,'Bullet3.png'); res['Bullet3.png']=(c,luz(pecas('t_l_ave',3,4,'luz'),c,g1=1.8,tag='ave'))
    for n in('Flame1.png','Flame2.png'): res[n]=explode(k,n,'t_l_exp1',3,3,(2,3,4,5,6,8,9,10,11))
    res['SSFlame.png']=selo.lightning(); grava(k,res,('l_bola','l_ave','l_exp1'))
    r=Image.open(R+'assets/xfs/weather/Lightning.png').convert('RGBA'); p=pm(r); q=np.concatenate([p[-12:],p,p[:12]],0); o=np.zeros((q.shape[0]*3,q.shape[1]*3,4),np.float32)
    for x in range(0,256,64): o[:,x*3:(x+64)*3]=selo.raio_nitido(np.pad(q[:,x:x+64],((0,0),(6,6),(0,0)),'edge'),.8)[:,18:-18]
    s=sai(o[36:-36]); s[s[...,3]<1/255]=0; extra(k,'Lightning.png','assets/xfs/weather/Lightning.png',Image.fromarray((s*255+.5).astype(np.uint8)))
    olha(res,[('Bullet1.png',range(10)),('Bullet3.png',range(12))],'l_t.png',5); ver(*res['Flame1.png'],D,'l_f1.png'); ver(*res['SSFlame.png'],D,'l_ss.png',3)
from vetor import pm
def jd():
    k='jd'; res={}; B=pecas('t_j_bolas',4,4,'preto')
    for i in(0,1): n=f'Bullet{i+1}.png'; c=cells(k,n); hd=luz(B[i*8:i*8+8],c,lim=.2,g0=.8,g1=1.3,tag=n); res[n]=(c,hd)
    c=cells(k,'Bullet3.png'); res['Bullet3.png']=(c,corpo(pecas('t_j_prisma',4,2,'magenta'),c)); c=cells(k,'Bullet3Light.png'); res['Bullet3Light.png']=(c,luz(pecas('t_j_halo',4,2,'luz'),c,g1=1.5,tag='halo'))
    res['Flame1.png']=explode(k,'Flame1.png','t_l_exp1',3,3,(2,3,4,5,6,8,9,10,11)); n=cells(k,'Flame2.png'); hd,_=monta(k,n,recorta('t_j_exp2',3,3,'preto'),(0,2,4,6,8,10,11,13,16),D,suave=True,sil=40); hd[18:]=liso(n[18:]); res['Flame2.png']=(n,hd); res['Flame3.png']=explode(k,'Flame3.png','t_j_exp3',3,2,(2,4,8,12,16,19),rot=True,mistura=False)
    grava(k,res,('j_bolas','j_halo','j_prisma','l_exp1','j_exp2','j_exp3'))
    olha(res,[(f'Bullet{i}.png',range(8)) for i in('1','2','3','3Light')],'j_t.png',6); ver(*res['Flame2.png'],D,'j_f2.png',2); ver(*res['Flame3.png'],D,'j_f3.png',2)
def aduka():
    k='aduka'; res={}; c=cells(k,'Bullet1.png'); res['Bullet1.png']=(c,corpo(pecas('t_a_bola',4,3,'verde')[:10],c)); c=cells(k,'Bullet1Light.png'); res['Bullet1Light.png']=(c,luz(pecas('t_a_faisca',4,3,'luz')[:10],c,g1=1.8,tag='faisca')); q=res['Bullet1Light.png'][1][9]; q[...,3]*=.72
    P=pecas('t_a_bicho',4,2,'verde')
    for n in('Bullet2.png','Bullet3.png','Bullet3Light.png'):
        if n in info_(k): c=cells(k,n); res[n]=(c,corpo(P,c))
    res['Flame1.png']=explode(k,'Flame1.png','t_d3_exp1',4,3,tuple(range(1,13)),macio=(0,13,14,15)); grava(k,res,('a_bola','a_faisca','a_bicho','d3_exp1'))
    olha(res,[(n,range(res[n][0].__len__())) for n in res if n[0]=='B'],'d_t.png',6); ver(*res['Flame1.png'],D,'d_f1.png')
def info_(k): return [n for n in ("Bullet2.png","Bullet3.png","Bullet3Light.png") if os.path.exists(C+k+"/"+n) and tem(k,n)]
def tem(k,n):
    try: info(k,n); return True
    except Exception: return False
def knight():
    k='knight'; res={}; X=pecas('t_k_cruz',5,4,'luz')
    for n in('Bullet1.png','Bullet2.png','Bullet3.png','Bullet3Light.png'):
        c=cells(k,n); res[n]=(c,liso(c) if n[6] in '12' else luz(X,c,g1=1.8,tag=n))
    grava(k,res,('k_cruz','k_espada','k_cometa','k_arcos')); S=pecas('t_k_espada',3,4,'verde')[:10]
    im,I=grade(k,'Ion.png',(32,16),10); m=perto(I,I[:10]); print('ion',m); e=[base(q,c,.5) for q,c in zip(corpo([S[i] for i in m],I),I)]; extra(k,'Ion.png','assets/classic/mobiles/knight/Ion.png',folha(e,10,len(I)//10)); res['Ion']=(I,e)
    im,F=grade(k,'Child.png',(32,16),10); vis=[c for c in F]; m=perto(F,I[:10]); print('child',m); e=[base(q,c,.5) for q,c in zip(corpo([S[i] for i in m],F),F)]; extra(k,'Child.png','assets/classic/mobiles/knight/Child.png',folha(e,10,len(F)//10)); res['Child']=(F,e)
    def chaves(c,q): return [min(range(len(q)),key=lambda j:abs(q[j]-i)) for i in range(len(c))]
    im,A=grade(k,'IonLight.png',(28,22),10); K=pecas('t_k_arcos',4,4,'luz')[:15]; ok=[i for i,c in enumerate(A) if np.asarray(c)[...,3].max()>8]; e=[np.zeros((66,84,4),np.float32) for _ in A]
    for i,q in zip(ok[:15],luz(K[:len(ok)],[A[i] for i in ok[:15]],lim=.2,g1=1.8,tag='arcos')): e[i]=q
    extra(k,'IonLight.png','assets/classic/mobiles/knight/IonLight.png',folha(e,10,len(A)//10)); res['IonLight']=(A,e)
    im,B=grade(k,'ChildLight.png',(90,48),10); q=(0,1,2,4,6,8,10,12,14,16,18,19); e=direto(B[:20],recorta('t_k_cometa',3,4,'luz'),q,D,None,mistura=True,esc=(.6,1.2),teto=2.5); aberto(B,e,'cometa'); extra(k,'ChildLight.png','assets/classic/mobiles/knight/ChildLight.png',folha(e,10,2)); res['ChildLight']=(B,e)
    olha(res,[('Bullet1.png',range(0,20,3)),('Bullet3.png',range(0,20,2)),('Ion',range(0,40,2)),('Child',range(0,20,2)),('IonLight',range(15)),('ChildLight',range(0,20,3))],'k_t.png',5)
if __name__=='__main__': globals()[sys.argv[1]]()

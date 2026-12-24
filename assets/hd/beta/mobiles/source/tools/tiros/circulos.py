"""Circulos de simbolos do SS, por codigo: Mage (roda, aneis e runas) e Lightning (selo com letras)."""
from ss import *
from mede import anel
PX=256*D; YY,XX=np.mgrid[:PX,:PX].astype(np.float32); XN,YN=(XX+.5)/D-.5,(YY+.5)/D-.5   # coordenadas nativas
sm=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def polar(c): dx,dy=XN-c[0],YN-c[1]; return np.hypot(dx,dy),np.degrees(np.arctan2(dy,dx))%360
def runas(H,Q):
    """os 14 simbolos da faixa, em traco limpo; posicoes lidas na soma das quatro repeticoes (tela de 1440x480)"""
    K=2; im=np.zeros((480*K,1440*3*K),np.uint8); W_=21*K
    def p(L,f=False):
        for o in(0,1440,2880): cv2.polylines(im,[(np.array(L,float)*K+[o*K,0]).astype(np.int32)],f,255,W_,cv2.LINE_AA)
    def e(x,y,a,b=None):
        for o in(0,1440,2880): cv2.ellipse(im,((x+o)*K,y*K),(a*K,(b or a)*K),0,0,360,255,W_,cv2.LINE_AA)
    def d(x,y,a=11):
        for o in(0,1440,2880): cv2.circle(im,((x+o)*K,y*K),a*K,255,-1,cv2.LINE_AA)
    arco=lambda x,y,a,b,t0,t1:[(x+a*np.cos(np.radians(t)),y+b*np.sin(np.radians(t))) for t in np.linspace(t0,t1,40)]
    p([(256,14),(256,466)])
    p([(328,84),(434,84)]); p([(336,136),(380,202),(424,136)]); p([(380,202),(380,282)])
    p([(534,82),(592,176),(526,276),(474,178)],True); d(532,178)
    p([(642,94),(780,94),(780,246),(642,246)],True); e(734,170,20,44); p([(664,170),(694,170)])
    p(arco(932,166,84,84,180,360)); p([(932,82),(914,204)]); e(912,240,36)
    p([(1084,84),(1252,84),(1204,168)]); p(arco(1140,236,42,100,180,360)); d(1140,214)
    p([(1304,74),(1470,74)]); p([(1304,192),(1342,118),(1387,188),(1432,118),(1470,192)])
    e(150,116,28)
    p([(330,348),(416,348),(373,448)],True); d(373,380,9)
    e(492,376,32); p([(516,400),(594,330)]); p([(508,408),(528,456)]); p([(468,456),(548,456)])
    p([(752,324),(636,402),(746,402),(740,462),(668,462)])
    p([(836,372),(880,338),(950,338),(982,380),(934,456),(866,430)],True); p([(882,386),(938,386)])
    e(1140,384,90,72); e(1130,388,28)
    p([(1300,286),(1462,286)]); p([(1300,330),(1462,330)]); p([(1290,438),(1332,372),(1377,438),(1422,372),(1466,438)])
    e(140,276,42); p([(100,360),(186,360),(170,446),(112,446)],True)
    return cv2.resize(im[:,1440*K:2880*K],(Q,H),interpolation=cv2.INTER_AREA).astype(np.float32)/255
def mage():
    nat=[semlinha(c) for c in cells('mage','SSFlame.png')]; M=np.stack([pm(c) for c in nat]); N=len(M); f=np.arange(N)
    A=np.array([anel(M[i][...,0],90,108) for i in f]); B=np.array([anel(M[i][...,0],50,64) for i in f]); ra,rb=[np.polyval(np.polyfit(f,q[:,0],1),f) for q in(A,B)]; cen=127.5+(A[:,1:]+B[:,1:])/2
    # metal: o vermelho so existe na roda; bracos parados, aneis tratados a parte
    met=M[...,0]/.3333; est=np.median(met,0); R,T=polar((127.5,127.5)); r,t=np.hypot(*(np.mgrid[:256,:256]-127.5)[::-1]),np.degrees(np.arctan2(*(np.mgrid[:256,:256]-127.5)))%360
    bra=est.copy()
    for lo,hi in((93,104),(53.5,60.5)):
        k=(r>lo)&(r<hi); eixo=np.minimum(t%90,90-t%90); lateral=abs(np.sin(np.radians(eixo))*r); diag=abs(np.sin(np.radians(t%90-45))*r); bra[k&(lateral>9.5)&(diag>(3.2 if hi<70 else -1))]=0
    big=cv2.resize(np.clip(bra,0,1).astype(np.float32),None,fx=12,fy=12,interpolation=cv2.INTER_CUBIC); big=blur(big,3.2); m=cv2.resize(sm(big,.47,.57),(PX,PX),interpolation=cv2.INTER_AREA); cor=np.median(M[...,:][:, (bra>.95)&(r<90)],1); cor=np.median(cor,0); base=np.array([.3333,cor[1]*0+.47,.56,.75],np.float32)
    pix=M[0][(bra>.97)&(M[0][...,1]<.6)]; base=np.median(pix,0); print('metal',base.round(2),'n',len(pix)); h=blur(m,2.2); gx,gy=cv2.Sobel(h,5,1,0),cv2.Sobel(h,5,0,1); bis=np.clip((gx+gy)*1.1,-.5,.8)*m
    arms=m[...,None]*base; arms[...,:3]*=(1+.55*bis)[...,None]; arms[...,:3]=np.minimum(arms[...,:3],m[...,None])
    # runas: media de todos os quadros no referencial que gira com elas
    rho=np.linspace(0,1,40*D); th=np.arange(0,360,.25); acc=[];
    def tira(i,g):
        rr=rb[i]+2.5+rho[:,None]*(ra[i]-rb[i]-5); a=np.radians(th[None]+g); return cv2.remap(np.clip(M[i][...,2]-.55*M[i][...,1],0,1),(cen[i,0]+rr*np.cos(a)).astype(np.float32),(cen[i,1]+rr*np.sin(a)).astype(np.float32),cv2.INTER_CUBIC)
    hp=lambda x:x-blur(x,6*D); ref=hp(tira(15,0)); G={15:0.}
    for i in list(range(16,N))+list(range(14,2,-1)):
        p=G[i-1]-25.5 if i>15 else G[i+1]+25.5; G[i]=max((float((hp(tira(i,p+d))*ref).sum()),p+d) for d in np.arange(-3,3.1,.5))[1]
    k=np.array(sorted(G)); pf=np.polyfit(k,[G[i] for i in k],2); G={i:float(np.polyval(pf,i)) for i in f}
    for v in range(2):
        ref=np.mean([hp(tira(i,G[i])) for i in range(3,N)],0); novo={i:max((float((hp(tira(i,G[i]+d))*ref).sum()),G[i]+d) for d in np.arange(-1,1.01,.125))[1] for i in range(3,N)}; k=np.array(sorted(novo)); pf=np.polyfit(k,[novo[i] for i in k],3); G={i:float(np.polyval(pf,i)) for i in f}; print('ajuste',np.abs(np.polyval(pf,k)-[novo[i] for i in k]).max().round(2))
    ru=np.mean([tira(i,G[i]) for i in range(3,N)],0).astype(np.float32); H,L=ru.shape; Q=L//4; h=ru-blur(ru,6*D); seg=[]
    # quatro repeticoes iguais do mesmo trecho: alinha por colunas e soma
    for q in range(4):
        a=np.roll(ru,-q*Q,1); ha=np.roll(h,-q*Q,1); mx=np.zeros(L//4); my=np.zeros(L//4); cs=list(range(0,Q,30)); de=[]
        for c in cs:
            ix=np.arange(c-40,c+40)%L; best=(-1e9,0,0)
            for d in range(-14,15):
                for e in range(-10,11):
                    v=float((ha[max(0,e)+8:H-8+min(0,e)][:,(ix+d)%L]*h[max(0,-e)+8:H-8-max(0,e)][:,ix][:ha[max(0,e)+8:H-8+min(0,e)].shape[0]]).mean())
                    if v>best[0]: best=(v,d,e)
            de.append(best[1:])
        de=np.array(de,float); de=np.stack([np.convolve(np.pad(de[:,k],1,'edge'),[.25,.5,.25],'valid') for k in(0,1)],1); X=np.arange(Q,dtype=np.float32); dx=np.interp(X,cs,de[:,0]); dy=np.interp(X,cs,de[:,1]); y=np.mgrid[:H,:Q][0].astype(np.float32); seg.append(cv2.remap(np.concatenate([a[:,-40:],a,a[:,:40]],1),np.tile((X+dx+40).astype(np.float32),(H,1)),(y+dy).astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE))
    W3=runas(H,Q); W3=np.concatenate([W3]*4,1); W3=np.concatenate([W3[:,-60:],W3,W3[:,:60]],1)
    print('giro',[round(G[i],1) for i in(3,10,20,29)]); hd=[]
    for i in f:
        c=cen[i]; R,T=polar(c); an=np.zeros((PX,PX,4),np.float32); lados=(np.minimum(t%90,90-t%90)>14)&(abs(t%90-45)>8); rr=np.hypot(np.mgrid[:256,:256][1]-c[0],np.mgrid[:256,:256][0]-c[1])
        for q,q0 in((ra,A),(rb,B)):
            u=np.arange(-6,6.01,.25); pr=[]
            for v in u: k=lados&(abs(rr-q[i]-v)<.5); pr.append(np.median(M[i][k],0))
            pr=np.array(pr); bg=np.minimum(pr[0],pr[-1]); pr=np.clip(pr-bg,0,1); me=np.clip(pr[:,0]/.3333,0,1); az=np.clip(pr-me[:,None]*base,0,1); az[:,1]*=.6
            w=max((me>.5).sum()*.25-.5,1.6); d_=R-q[i]; mm=sm(-(abs(d_-u[np.argmax(me)])-w/2),-.22,.22); lu=np.clip(1-abs(d_-u[np.argmax(me)]+.35)/(w*.5),0,1)*.35
            an+=mm[...,None]*base*np.array([1,1,1,0],np.float32)*(1+lu[...,None])+mm[...,None]*base*np.array([0,0,0,1],np.float32)
            gl=np.stack([np.interp(d_,u,blur(az[:,j:j+1].astype(np.float32),1.5)[:,0],0,0) for j in range(4)],-1); an+=gl*(1-mm[...,None]*.5)
        y=(R-rb[i]-2.5)/(ra[i]-rb[i]-5)*(len(rho)-1); x=((T-G[i])%360)*4+60; rn=cv2.remap(W3,x.astype(np.float32),y.astype(np.float32),cv2.INTER_LINEAR,borderValue=0)
        k=(rr>rb[i]+4)&(rr<ra[i]-4); lb=np.clip(M[i][...,2]-M[i][...,1],0,1); dn=cv2.resize(rn,(256,256),interpolation=cv2.INTER_AREA); amp=float(np.clip((lb[k]*dn[k]).sum()/max((dn[k]**2).sum(),1),.42,1))*1.75 if i>1 else 0
        an=an*(1-m[...,None])+arms; rnc=rn[...,None]*np.array([.12,.3,1,.55],np.float32)*amp*(1-m[...,None]); est_=np.clip(an+rnc,0,1)
        res=np.clip(M[i]-cv2.resize(est_,(256,256),interpolation=cv2.INTER_AREA),-.2,1); g=blur(up(res,D).astype(np.float32),1.5*D); hd.append(np.clip(est_+g,0,1))
    return nat,[sai(np.dstack([q[...,:3],np.maximum(q[...,3],q[...,:3].max(2)*0+q[...,3])])) for q in hd]
if __name__=='__main__':
    S='/private/tmp/claude-501/s/753273170466/scratchpad/'; import time; t0=time.time(); nat,hd=mage(); print(round(time.time()-t0),'s'); pickle.dump((nat,hd),open(W+'out/mage_ss.pkl','wb'))
    o=Image.new('RGB',(1920,1920),(20,24,34))
    for j,i in enumerate((0,20)):
        n=nat[i].resize((960,960),0); o.paste(n,(j*960,0),n); q=Image.fromarray((hd[i]*255).astype(np.uint8)).resize((960,960),1); o.paste(q,(j*960,960),q)
    o.save(S+'mss.png')

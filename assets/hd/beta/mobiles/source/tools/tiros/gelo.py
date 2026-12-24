"""Circulo de letras do SS do Ice por codigo: soma as 22 vistas giradas do proprio original e devolve o traco limpo em cada quadro."""
from ss import *
import os,sys
K=6
def ice():
    nat=[semlinha(c) for c in cells('ice','SSFlame.png')]; M=np.stack([pm(c) for c in nat]); g=M[...,3].astype(np.float32); N,H,Wd=g.shape; yy,xx=np.mgrid[:H,:Wd]
    def ang(c,i,j,r0=86,r1=110):
        f=lambda a:(lambda q:q-blur(q,8))(cv2.warpPolar(a,(125,2880),c,125,cv2.WARP_POLAR_LINEAR)[:,r0:r1]); a,b=f(g[i]),f(g[j]); C=np.fft.ifft(np.fft.fft(b,axis=0)*np.conj(np.fft.fft(a,axis=0)),axis=0).real.sum(1)/np.sqrt((a*a).sum()*(b*b).sum()); s=int(np.argmax(C)); return (s-2880 if s>1440 else s)/8,float(C.max())
    best=max((ang((x,y),1,8)[1]+ang((x,y),9,20)[1],x,y) for x in np.arange(128,137,1.) for y in np.arange(118,127,1.)); best=max((ang((best[1]+u,best[2]+v),1,8)[1]+ang((best[1]+u,best[2]+v),9,20)[1],best[1]+u,best[2]+v) for u in np.arange(-.75,.76,.25) for v in np.arange(-.75,.76,.25)); c=best[1:]; print('centro',best)
    A=[0,0]
    for i in range(2,23): A.append(A[-1]+ang(c,i-1,i)[0])
    # giro refinado contra a media
    def endir(i,a,k=K,src=None):
        m=cv2.getRotationMatrix2D((0,0),a,k); m[:,2]=0; o=np.float32([[1,0,0],[0,1,0]]); th=np.radians(a); co,se=np.cos(th),np.sin(th); G=np.float32([[co/k,-se/k,c[0]-(co*(Wd*k/2)-se*(H*k/2))/k],[se/k,co/k,c[1]-(se*(Wd*k/2)+co*(H*k/2))/k]]); return cv2.warpAffine(g[i] if src is None else src,G,(Wd*k,H*k),flags=cv2.INTER_CUBIC|cv2.WARP_INVERSE_MAP)
    Y,X=np.mgrid[:H*K,:Wd*K]; R=np.hypot(X-Wd*K/2,Y-H*K/2)/K
    def soma(A):
        num=np.zeros((H*K,Wd*K),np.float32); den=num.copy()+1e-3
        for i in range(1,21):
            q=endir(i,A[i]); lo=blur(q,5*K); hp=q-lo; an=(R>84)&(R<110); am=hp[an].std(); w=np.clip((.62-blur(q,2.2*K))/.25,0,1) if i>2 else np.clip((.9-blur(q,1.2*K))/.2,0,1); w=np.where(R>84,1,w)*(1.6 if i<3 else 1); num+=w*q/am; den+=w
        return num/den,den
    S,den=soma(A);
    for _ in range(2):
        s=cv2.resize(S,(Wd*2,H*2),interpolation=cv2.INTER_AREA); s=s-blur(s,8); r2=np.hypot(*(np.mgrid[:H*2,:Wd*2]-np.array([H,Wd])[:,None,None]))/2; k=(r2>84)&(r2<110); B=list(A)
        for i in range(1,23):
            def sc(a): q=endir(i,a,2); q=q-blur(q,8); return float((q*s)[k].sum()/np.sqrt((q[k]**2).sum()*(s[k]**2).sum()))
            B[i]=max((sc(A[i]+d),A[i]+d) for d in np.arange(-1.5,1.51,.125))[1]
        A=B; S,den=soma(A)
    print('giro',[round(a,2) for a in A]); return nat,M,c,A,S,den,R,endir
if __name__=='__main__':
    nat,M,c,A,S,den,R=pickle.load(open(W+'out/ice_s.pkl','rb')) if os.path.exists(W+'out/ice_s.pkl') and len(sys.argv)>1 else ice()[:7]; pickle.dump((nat,M,c,A,S,den,R),open(W+'out/ice_s.pkl','wb')); T='/private/tmp/claude-501/s/753273170466/scratchpad/'
    s=S-blur(S,9*K)*.6; lo,hi=np.percentile(s[(R>84)&(R<108)],[4,96]); v=np.clip((s-lo)/(hi-lo),0,1); im=Image.fromarray((v*255).astype(np.uint8)).resize((1500,1500),1); a=nat[1].resize((1500,1500),0); o=Image.new('RGB',(1900,1900)); o.paste(im.crop((0,0,1500,950)),(0,0)); b=Image.new('RGB',(1500,1500),(20,22,28)); b.paste(a,(0,0),a); o.paste(b.crop((0,0,1500,950)),(0,950)); o.save(T+'gs.png')
def corrente(x,s,L):
    """suaviza so ao longo do traco (tangente local), sem alargar a linha"""
    g=blur(x,s); gx,gy=cv2.Sobel(g,5,1,0),cv2.Sobel(g,5,0,1); a,b,c=[blur(q,s*2.2) for q in(gx*gx,gx*gy,gy*gy)]; t=.5*np.arctan2(2*b,a-c)+np.pi/2; vx,vy=np.cos(t).astype(np.float32),np.sin(t).astype(np.float32)
    coe=np.sqrt((a-c)**2+4*b*b)/(a+c+1e-6); y,x0=np.mgrid[:x.shape[0],:x.shape[1]].astype(np.float32); ac=x.copy(); n=1.
    for sg in(1,-1):
        px,py=x0.copy(),y.copy(); lx,ly=vx*sg,vy*sg
        for j in range(L):
            px+=lx*2; py+=ly*2; ax=cv2.remap(vx,px,py,1); ay=cv2.remap(vy,px,py,1); q=np.sign(ax*lx+ay*ly); q[q==0]=1; lx,ly=ax*q,ay*q; w=np.exp(-(j/L)**2*2); ac+=w*cv2.remap(x,px,py,1,borderMode=cv2.BORDER_REPLICATE); n+=w/1
    k=np.clip((coe-.35)/.3,0,1); return (ac/n)*k+x*(1-k)
def quadros(nat,M,c,A,S,den,R):
    """baixa frequencia do proprio quadro + traco limpo da soma, girado para o angulo dele"""
    from selo import nitidez
    H,Wd=M.shape[1:3]; k=K; base=S.astype(np.float32); base=np.where(den>.6,base,np.nan); fill=np.nan_to_num(base,nan=float(np.nanmedian(base))); SG=4
    # a faixa das letras se repete quatro vezes: media das quatro; aneis: perfil unico por raio
    p2=cv2.resize(fill,(Wd*2,H*2),interpolation=cv2.INTER_AREA); p2=p2-blur(p2,8); YY,XX=np.mgrid[:H*2,:Wd*2]
    def sim(x,y):
        r_=np.hypot(XX-x,YY-y)/2; m=(r_>86)&(r_<109); q=cv2.warpAffine(p2,cv2.getRotationMatrix2D((x,y),90,1),(Wd*2,H*2)); return float((q*p2)[m].sum()/((q[m]**2).sum()*(p2[m]**2).sum())**.5)
    x0,y0=Wd+11.5,H+2.;
    for st_ in(4,2,1,.5,.25): _,x0,y0=max((sim(x0+i*st_,y0+j*st_),x0+i*st_,y0+j*st_) for i in(-2,-1,0,1,2) for j in(-2,-1,0,1,2))
    print('simetria',sim(x0,y0),x0/2-Wd/2,y0/2-H/2); ce=((x0+.5)/2*k-.5,(y0+.5)/2*k-.5); yy_,xx_=np.mgrid[:H*k,:Wd*k]; RC=(np.hypot(xx_-ce[0],yy_-ce[1])/k).astype(np.float32); q4=[]
    for j in range(4): q4.append(cv2.warpAffine(fill,cv2.getRotationMatrix2D(ce,90*j,1),(Wd*k,H*k),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE))
    m4=np.median(q4,0); w=np.clip((RC-85)/1.5,0,1).astype(np.float32); fill=fill*(1-w)+m4*w
    pol=cv2.warpPolar(fill,(125*k,1440),ce,125*k,cv2.WARP_POLAR_LINEAR); perf=np.median(pol,0); liso_=cv2.warpPolar(np.tile(perf,(1440,1)).astype(np.float32),(Wd*k,H*k),ce,125*k,cv2.WARP_POLAR_LINEAR|cv2.WARP_INVERSE_MAP); fora=np.clip((RC-104.5)/1,0,1); fill=(fill*(1-fora)+liso_*fora).astype(np.float32)
    li=fill*0+np.interp(RC,np.arange(125*k)/k,perf).astype(np.float32); wi=np.clip((2.6-abs(RC-64.6))/.8,0,1); le=np.clip((RC-87)/1,0,1)*np.clip((104-RC)/1,0,1); fill=(corrente(fill,1.0*k,14)*(RC<66)+corrente(fill,.8*k,6)*(RC>=66))*(1-le)+fill*le; fill=fill*(1-wi)+np.maximum(li,0)*wi
    big=fill.astype(np.float32); det=big+2.4*(big-blur(big,1.1*k)); lo_,hi_=[f(big,np.ones((k+3,k+3))) for f in(cv2.erode,cv2.dilate)]; det=np.clip(det,lo_,hi_); det=blur(det,.2*k); pr=[(r_,round(float(v),2)) for r_,v in zip(np.arange(60,116,.5),perf[::1][60*k:116*k:k//2])]; d=det-blur(big,SG*k)
    val=blur((den>.9).astype(np.float32),2*k); out=[]
    for i in range(len(M)):
        g=M[i][...,3]; u=up(g[...,None].repeat(4,2),3)[...,0] if False else cv2.resize(g,(Wd*3,H*3),interpolation=cv2.INTER_CUBIC)
        if 1<=i<=22:
            a=np.radians(A[i]); co,se=np.cos(a),np.sin(a); cx,cy=(c[0]+.5)*3-.5,(c[1]+.5)*3-.5; f=k/3
            # inverso de endir: ponto da tela -> ponto da soma
            G=np.float32([[co*f,se*f,Wd*k/2-(co*cx+se*cy)*f],[-se*f,co*f,H*k/2-(-se*cx+co*cy)*f]])
            t=lambda x:cv2.warpAffine(x,G,(Wd*3,H*3),flags=cv2.INTER_AREA|cv2.WARP_INVERSE_MAP)
            q=t(blur(d,.35*f)); w=t(val); Rn=t(RC); hf=u-blur(u,SG*3); m=w>.6
            gan=np.zeros_like(u)
            num=blur((q*hf*m).astype(np.float32),30); de=blur((q*q*m).astype(np.float32),30)+1e-5; gan=np.clip(num/de,0,3)
            hd=blur(u,SG*3)+q*gan; w=w*np.clip((111-Rn)/1.5,0,1); hd=u*(1-w)+hd*w; hd=np.where(u>.93,u,hd); sat=np.clip((blur(u,2)-.8)/.15,0,1); hd=hd*(1-sat)+np.maximum(hd,u)*sat
        else: hd=blur(u,1.6)
        hd=np.clip(hd,0,1); rgb=M[i][...,:3].reshape(-1,3); s=rgb.max(1); cor=np.median(rgb[s>.3]/s[s>.3][:,None],0) if (s>.3).any() else np.array([.8,1,1])
        ratio=cv2.resize(M[i][...,:3]/np.maximum(g[...,None],.02)*np.clip(g[...,None]/.05,0,1)+cor*(1-np.clip(g[...,None]/.05,0,1)),(Wd*3,H*3),interpolation=cv2.INTER_LINEAR)
        out.append(sai(np.dstack([np.clip(hd[...,None]*ratio,0,1),hd])))
    return out
if __name__=='__main__':
    hd=quadros(nat,M,c,A,S,den,R); pickle.dump((nat,hd),open(W+'out/ice_ss.pkl','wb')); o=Image.new('RGB',(1920,1920),(40,60,90))
    for j,i in enumerate((2,16)):
        n=nat[i].resize((960,960),0); o.paste(n,(j*960,0),n); q=Image.fromarray((np.array(hd[i])*255).astype(np.uint8)).resize((960,960),1); o.paste(q,(j*960,960),q)
    o.save(T+'iss.png'); Image.fromarray((np.array(hd[2])*255).astype(np.uint8)).crop((0,0,753,753)).resize((1500,1500),0).save(T+'iz.png')

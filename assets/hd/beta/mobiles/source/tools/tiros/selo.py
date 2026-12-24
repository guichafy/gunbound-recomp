"""Selo do SS do Lightning por codigo: reconstroi o selo parado em traco limpo e soma so o detalhe que falta em cada quadro."""
from ss import *
def raio_nitido(c,forca=1.0):
    """linhas isoladas (raio): contorno de traco"""
    b=cv2.resize(c.astype(np.float32),None,fx=6,fy=6,interpolation=cv2.INTER_CUBIC); q=blur(choque(blur(b,2.2),22,2.4,.5),.9); q=cv2.resize(q,(c.shape[1]*3,c.shape[0]*3),interpolation=cv2.INTER_AREA); return np.clip(q*forca+up(c,3)*(1-forca),0,1)
def nitidez(c,k=1.1,s=1.5):
    u=up(c,3); q=u+k*(u-blur(u,s*1.6)); lo=cv2.erode(u,np.ones((5,5))); hi=cv2.dilate(u,np.ones((5,5))); return np.clip(np.clip(q,lo,hi),0,1)
def lightning():
    nat=[semlinha(c) for c in cells('lightning','SSFlame.png')]; M=np.stack([pm(c) for c in nat]); H,Wd=M.shape[1:3]; N=len(M)
    e=lambda x:x[...,2]; J=M[9:17].min(0); a,b=e(J),e(M[17]); yy,xx=np.mgrid[:H,:Wd]
    # centro e raios do anel de fora
    m=b>.5*np.percentile(b,97); ys,xs=np.where(m); cx,cy=(xs.min()+xs.max())/2,(ys.min()+ys.max())/2; Rn=np.hypot(xx-cx,yy-cy); perf=[float(np.median(b[abs(Rn-r)<.5])) for r in range(60,128)]; print('centro',cx,cy,'perfil',[(r+60,round(v,2)) for r,v in enumerate(perf) if v>.12])
    s=b/np.percentile(b[(Rn>108)&(Rn<118)],80); s=np.clip(s,0,1.1).astype(np.float32); big=blur(cv2.resize(s,None,fx=12,fy=12,interpolation=cv2.INTER_CUBIC),4)
    dur=np.clip((big-.5)/.12+.5,0,1)*np.minimum(1,blur(cv2.resize(s,None,fx=12,fy=12,interpolation=cv2.INTER_CUBIC),14)*0+1); dur=cv2.resize(dur,(Wd*3,H*3),interpolation=cv2.INTER_AREA)
    mei=np.clip(choque(cv2.resize(s,None,fx=6,fy=6,interpolation=cv2.INTER_CUBIC),26,3.0,.5),0,1); mei=cv2.resize(blur(mei,1),(Wd*3,H*3),interpolation=cv2.INTER_AREA)
    Y,X=np.mgrid[:H*3,:Wd*3]; R=np.hypot((X+.5)/3-.5-cx,(Y+.5)/3-.5-cy); fora=np.clip((R-84)/4,0,1); selo=dur*fora+mei*(1-fora); tr=lambda r0,r1:np.clip((R-r0)*3+.5,0,1)*np.clip((r1-R)*3+.5,0,1); an=(R>107.5); selo=np.where(an,tr(110.7,116.8),np.maximum(selo,tr(88.8,91.2)))
    out=[]; G=[]
    def det(z,ang=0):
        A=cv2.getRotationMatrix2D(((cx+.5)*3-.5,(cy+.5)*3-.5),ang,z); q=cv2.warpAffine(blur(selo,max(.42/z,.01)) if z<.8 else selo,A,(Wd*3,H*3),flags=cv2.INTER_LINEAR); lo=cv2.resize(q,(Wd,H),interpolation=cv2.INTER_AREA); return q-up(lo,3),lo
    for i in range(N):
        n=M[i]; l=e(n); best=(0,1.)
        if i>=2:
            for z in ([1.] if i>7 else np.arange(.08,1.03,.01)):
                A=cv2.getRotationMatrix2D((cx,cy),0,z); q=cv2.warpAffine(blur(s,max(.42/z,.01)) if z<.8 else s,A,(Wd,H)); hq,hl=q-blur(q,2),l-blur(l,2); v=float((hq*hl).sum()/((hq*hq).sum()*(hl*hl).sum()+1e-9)**.5)
                if v>best[0]: best=(v,float(z))
        base=nitidez(n) if i<17 else blur(up(n,3),2.6)
        if i>=2 and best[0]>.12:
            D_,lo=det(best[1]); k=(lo>.6)&(np.hypot(xx-cx,yy-cy)>60*best[1]); v0=np.percentile(n[k],35,0) if k.any() else np.zeros(4); k2=(lo<.1)&(np.hypot(xx-cx,yy-cy)<118*best[1])&(np.hypot(xx-cx,yy-cy)>60*best[1]); v1=np.percentile(n[k2],35,0) if k2.any() else 0; amp=np.clip(v0-v1,0,1)
            livre=np.clip((1-base[...,:3].min(2))/.35,0,1)[...,None]; base=np.clip(base+D_[...,None]*amp*livre*(1.0 if i<17 else 1.15),0,1); G.append((i,round(best[0],2),round(best[1],2),amp.round(2).tolist()))
        base[...,3]=np.maximum(base[...,3],base[...,:3].max(2)); out.append(sai(base))
    print(*G,sep='\n'); return nat,out
if __name__=='__main__':
    S='/private/tmp/claude-501/s/753273170466/scratchpad/'; nat,hd=lightning(); pickle.dump((nat,hd),open(W+'out/light_ss.pkl','wb')); o=Image.new('RGB',(1920,1920),(70,95,130))
    for j,i in enumerate((4,6,14,17)):
        n=nat[i].resize((960,945),0); q=Image.fromarray((hd[i]*255).astype(np.uint8)).resize((960,945),1)
        o.paste(q,(j%2*960,j//2*960),q)
    o.save(S+'lss.png')

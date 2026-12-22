"""Pupila que gira no olho arregalado do Dragon (dano/choque), na direcao medida em cada quadro original."""
from fit import *
C=np.array([180.,75.]); RI=56.; RP=17.; DIST=35.
def blank(im):
    a=im[...,3:]; rgb=(np.where(a>0,im[...,:3]/np.maximum(a,1e-6),0)*255).clip(0,255).astype(np.uint8); yy,xx=np.mgrid[:im.shape[0],:im.shape[1]]
    m=((((xx-148)**2+(yy-52)**2)<20**2)&(((xx-C[0])**2+(yy-C[1])**2)<(RI-1)**2)).astype(np.uint8); r=cv2.inpaint(rgb,m,7,cv2.INPAINT_TELEA).astype(np.float32)/255
    return np.where(m[...,None]>0,np.dstack([r*a,a]),im).astype(np.float32)
def paint(bl,th):
    yy,xx=np.mgrid[:bl.shape[0],:bl.shape[1]]; x,y=C+DIST*np.array([np.cos(th),np.sin(th)]); k=np.clip(RP-np.hypot(xx-x,yy-y)+.5,0,1)*np.clip(RI-np.hypot(xx-C[0],yy-C[1])+.5,0,1); g=np.clip(4.5-np.hypot(xx-x+5,yy-y+6)+.5,0,1)*k
    o=bl.copy(); o[...,:3]=o[...,:3]*(1-k[...,None])+g[...,None]*bl[...,3:]; return o.astype(np.float32)
if __name__=='__main__':
    setup('dragon'); M,fa,fb=G['dragon']; res=pickle.load(open(W+'out/dragon_relax.pkl','rb')); h=fa.S['slots']['head'][0][4]; bl=blank(h.img); N=24
    P=[Part('h',paint(bl,2*np.pi*j/N),h.sc,h.piv) for j in range(N)]; out={}
    for pose in ('hurt','shock'):
        v=[i for i in dict.fromkeys(M.m['poses'][pose]) if res[i][2]['head'][0]==4]; E=[]
        for i in v:
            T=M.target(i); p=res[i][2]['head'][1]; row=np.full(N,1e9)
            c=h.point(p,C); Y,X=np.mgrid[:T.shape[0],:T.shape[1]]; m=(np.hypot((X+.5)/Q-PAD-c[0],(Y+.5)/Q-PAD-c[1])<5.6)[...,None]
            for dx in (-1,-.5,0,.5,1):
                for dy in (-1,-.5,0,.5,1):
                    q=p.copy(); q[0]+=dx; q[1]+=dy
                    for j in range(N):
                        l=cv2.GaussianBlur(P[j].draw(q,M.w,M.h,Q,PAD),(0,0),.8); row[j]=min(row[j],float((((l-T)[...,:3]*m)**2).sum()))
            E.append(row)
        E=np.array(E); E=(E-E.min(1,keepdims=True))/np.maximum(E.std(1,keepdims=True),1e-6)
        # caminho mais barato no tempo, sem exigir velocidade fixa
        J=np.arange(N); D=np.abs((J[:,None]-J[None]+N/2)%N-N/2); cost=E[0]; back=[]
        for r in E[1:]:
            t=cost[None]+.015*D**2; b=t.argmin(1); back.append(b); cost=t.min(1)+r
        j=int(cost.argmin()); path=[j]
        for b in back[::-1]: j=int(b[j]); path.append(j)
        path=path[::-1]; print(pose,[(i,a*15,int(r.argmin())*15) for i,a,r in zip(v,path,E)])
        for i,a in zip(v,path): out[i]=2*np.pi*a/N
    pickle.dump(out,open(W+'out/pupila.pkl','wb'))

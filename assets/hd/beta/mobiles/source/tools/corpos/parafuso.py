"""centro e angulo do parafuso do Grub em cada quadro nativo (pixels nativos, graus)"""
from comum import *
z=4
def compoe_(q): a=q.astype(np.float32)/255; return a[...,:3]*a[...,3:]+.45*(1-a[...,3:])
R=9*z
def borda(q): return cv2.copyMakeBorder(cv2.resize(compoe_(q),None,fx=z,fy=z,interpolation=cv2.INTER_CUBIC).clip(0,1),R,R,R,R,cv2.BORDER_REPLICATE)
def um(q):
    """acha o mostrador (sem o miolo, que gira) inclinado de -40 a 40 graus; o angulo da fenda sai dos pixels escuros do miolo"""
    M=borda(q); b=None
    for g,T in TS:
        s=cv2.matchTemplate(M,T,cv2.TM_SQDIFF,mask=W3); e,_,(x,y),_=cv2.minMaxLoc(s); b=min(b or (9e9,),(e/W3.sum(),x,y,g))
    e,x,y,g=b; cx,cy=(x+.5)/z-.5,(y+.5)/z-.5; m=M[R:-R,R:-R].mean(2); Y,X=np.mgrid[:m.shape[0],:m.shape[1]].astype(np.float32); X=(X+.5)/z-.5-cx; Y=(Y+.5)/z-.5-cy; k=np.hypot(X,Y)<3.2; w=np.clip(np.percentile(m[k],70)-m[k]-.1,0,1); x,y=X[k],Y[k]; c2,s2=(w*(x*x-y*y)).sum(),2*(w*x*y).sum(); return cx,cy,.5*np.degrees(np.arctan2(s2,c2)),e,np.hypot(c2,s2)/max((w*(x*x+y*y)).sum(),1e-6),g
def prepara(c0):
    global TS,W3
    M=borda(c0); cx,cy=50.4,34.2; x,y=round((cx+.5)*z-.5),round((cy+.5)*z-.5); p=M[y:y+2*R+1,x:x+2*R+1]; Y,X=np.mgrid[-R:R+1,-R:R+1]; d=np.hypot(X,Y); W3=np.dstack([((d<=8.6*z)&(d>4.6*z)).astype(np.float32)]*3)
    TS=[(g,cv2.resize(cv2.warpAffine(p,cv2.getRotationMatrix2D((R,R),-g,e),(2*R+1,2*R+1),borderMode=cv2.BORDER_REPLICATE),None,fx=1,fy=1)) for e in(1,.95,.9) for g in range(-40,41,8)]
    _=[(g,cv2.warpAffine(p,cv2.getRotationMatrix2D((R,R),-g,1),(2*R+1,2*R+1),borderMode=cv2.BORDER_REPLICATE)) for g in range(-40,41,8)]
def mede(C,us):
    from multiprocessing import Pool
    with Pool(8,initializer=prepara,initargs=(C[0],)) as p: return dict(zip(us,p.map(um,[C[i] for i in us],chunksize=8)))
if __name__=='__main__':
    C=celulas('grub')[3]; us=sorted(set(unicos(C).values())); o=mede(C,us); pickle.dump(o,open('out/grub_parafuso.pkl','wb'))
    for i in [*range(0,20),110,132,145,172,210,228,266,290,300,316,324,341,349]:
        if i in o: print(i,*[round(float(v),3) for v in o[i]])
    L=[]; print('nao achou',[i for i in us if o[i][3]>.03][:60])
    for i in(0,5,13,29,110,132,172,210,228,264,290,300,316,324,341,349,124,186,153,192,104,218,301,136):
        if i not in o: continue
        cx,cy,a=o[i][:3]; v=(cv2.resize(compoe_(C[i]),None,fx=8,fy=8,interpolation=0)*255).astype(np.uint8); p=(int((cx+.5)*8),int((cy+.5)*8)); cv2.circle(v,p,36,(255,0,0),1); t=np.radians(a); cv2.line(v,(int(p[0]-40*np.cos(t)),int(p[1]-40*np.sin(t))),(int(p[0]+40*np.cos(t)),int(p[1]+40*np.sin(t))),(255,0,255),1); v=v[max(p[1]-90,0):,max(p[0]-90,0):][:180,:180]; L.append(cv2.copyMakeBorder(v,0,182-v.shape[0],0,182-v.shape[1],0))
    cv2.imwrite('out/pf.png',cv2.cvtColor(np.vstack([np.hstack(L[:8]),np.hstack(L[8:16]),np.hstack((L[16:]+[L[0]*0]*8)[:8])]),4))

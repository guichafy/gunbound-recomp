"""Desenho por codigo: reconstroi linhas nitidas a partir do proprio original (circulos de simbolos, raio e laser)."""
from bigfoot import *
def up(x,D): return cv2.resize(x.astype(np.float32),(x.shape[1]*D,x.shape[0]*D),interpolation=cv2.INTER_CUBIC)
def choque(x,n=14,s=1.3,dt=.35):
    """filtro de choque: encosta cada rampa na borda, como um tracado vetorial"""
    x=x.astype(np.float32); K=x if x.ndim==3 else x[...,None]
    for _ in range(n):
        g=blur(K.mean(2) if K.shape[2]>1 else K[...,0],s); gx,gy=cv2.Sobel(g,5,1,0)/8,cv2.Sobel(g,5,0,1)/8
        xx,yy,xy=cv2.Sobel(g,5,2,0),cv2.Sobel(g,5,0,2),cv2.Sobel(g,5,1,1); nn=gx*gx+gy*gy+1e-9; seg=(gx*gx*xx+2*gx*gy*xy+gy*gy*yy)/nn
        sg=np.tanh(seg*60)
        for c in range(K.shape[2]):
            I=K[...,c]; l=np.roll(I,1,1);r=np.roll(I,-1,1);u=np.roll(I,1,0);d=np.roll(I,-1,0)
            mm=lambda a,b:np.where(a*b>0,np.where(abs(a)<abs(b),a,b),0); m=np.hypot(mm(r-I,I-l),mm(d-I,I-u)); K[...,c]=I-sg*m*dt*2
    return K if x.ndim==3 else K[...,0]
def pm(c): a=lin(np.array(c)); return np.dstack([a[...,:3]*a[...,3:],a[...,3]])

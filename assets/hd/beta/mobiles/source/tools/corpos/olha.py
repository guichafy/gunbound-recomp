"""olha.py <mobile> <saida> q1,q2,... [zoom]: nativo em cima, novo embaixo"""
from comum import *
k,sai,qs=sys.argv[1:4]; z=int(sys.argv[4]) if len(sys.argv)>4 else 4; m,w,h,c=celulas(k); g=cv2.cvtColor(cv2.imread(f'out/{k}.png',-1),cv2.COLOR_BGRA2RGBA)
a=np.max([x[...,3] for x in c],0); ys,xs=np.where(a>120);
if k=='armor': xs=np.array([25,95]); ys=np.array([20,ys.max()])
x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1; bg=np.float32([72,95,132]); L=[]
def comp(q): q=q.astype(np.float32); return (q[...,:3]*q[...,3:]/255+bg*(1-q[...,3:]/255)).astype(np.uint8)
for i in (range(*map(int,qs.split(':'))) if ':' in qs else map(int,qs.split(','))):
    n=cv2.resize(c[i][y0:y1,x0:x1],None,fx=z,fy=z,interpolation=cv2.INTER_NEAREST); d=g[i//20*h*3:,i%20*w*3:][y0*3:y1*3,x0*3:x1*3]; f=d.astype(np.float32); f[...,:3]*=f[...,3:]/255; f=cv2.resize(f,(n.shape[1],n.shape[0]),interpolation=cv2.INTER_AREA if z<3 else cv2.INTER_CUBIC).clip(0,255); q=np.vstack([comp(n),(f[...,:3]+bg*(1-f[...,3:]/255)).clip(0,255).astype(np.uint8)]); cv2.putText(q,str(i),(2,12),0,.4,(255,255,255)); L.append(q)
C=max(1,1900//L[0].shape[1]); L+=[np.zeros_like(L[0])]*(-len(L)%C); cv2.imwrite(sai,cv2.cvtColor(np.vstack([np.hstack(L[i:i+C]) for i in range(0,len(L),C)]),cv2.COLOR_RGB2BGR))

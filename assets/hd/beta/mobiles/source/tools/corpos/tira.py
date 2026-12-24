"""tira.py <mobile> <saida> ini:fim:passo [zoom/3]: so o novo, folha densa"""
from comum import *
k,sai,qs=sys.argv[1:4]; m,w,h,c=celulas(k); g=cv2.imread(f'out/{k}.png',-1); a=np.max([x[...,3] for x in c],0); ys,xs=np.where(a>120)
if k=='armor': xs=np.array([25,85]); ys=np.array([20,ys.max()])
x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1; L=[]
for i in range(*map(int,qs.split(':'))):
    d=g[i//20*h*3:,i%20*w*3:][y0*3:y1*3,x0*3:x1*3].astype(np.float32); d=d[...,:3]*d[...,3:]/255+np.float32([132,95,72])*(1-d[...,3:]/255); d=cv2.resize(d.clip(0,255).astype(np.uint8),None,fx=.75,fy=.75,interpolation=3); cv2.putText(d,str(i),(2,11),0,.38,(255,255,255)); L.append(d)
C=1900//L[0].shape[1]; L+=[np.zeros_like(L[0])]*(-len(L)%C); cv2.imwrite(sai,np.vstack([np.hstack(L[i:i+C]) for i in range(0,len(L),C)]))

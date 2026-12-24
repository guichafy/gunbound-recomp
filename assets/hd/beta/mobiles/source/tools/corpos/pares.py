"""pares.py <mobile> <saida> q1,q2,.. [colunas]: nativo e novo lado a lado, no mesmo enquadramento"""
from comum import *
import sys
k,s,q=sys.argv[1],sys.argv[2],[int(x) for x in sys.argv[3].split(',')]; C=int(sys.argv[4]) if len(sys.argv)>4 else 8
m,w,h,c=celulas(k); b=cv2.cvtColor(cv2.imread(f'out/{k}.png',-1),cv2.COLOR_BGRA2RGBA); o=[]
a=np.max([c[i][...,3] for i in q],0); ys,xs=np.where(a>60); x0,x1,y0,y1=max(xs.min()-1,0),xs.max()+2,max(ys.min()-1,0),ys.max()+2
f=lambda x:(x[...,:3]*(x[...,3:]/255.)+np.float32([72,95,132])*(1-x[...,3:]/255.)).astype(np.uint8)
for i in q:
    n=cv2.resize(f(c[i][y0:y1,x0:x1]),None,fx=3,fy=3,interpolation=0); y,x=i//20*h*3,i%20*w*3; v=f(b[y:y+h*3,x:x+w*3])[y0*3:y1*3,x0*3:x1*3]; n=n[:v.shape[0],:v.shape[1]]
    v=v[:n.shape[0],:n.shape[1]]; e=np.vstack([n,v]); cv2.putText(e,str(i),(2,12),0,.42,(255,255,255)); o.append(np.pad(e,((0,4),(0,3),(0,0))))
o+=[o[0]*0]*(-len(o)%C); cv2.imwrite(s,cv2.cvtColor(np.vstack([np.hstack(o[j:j+C]) for j in range(0,len(o),C)]),4))

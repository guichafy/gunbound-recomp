"""confere.py <mobile> <saida>: cada pose-chave, original em cima e a do GPT embaixo"""
import monta
from monta import *
k=sys.argv[1]; ini(k); M=monta; Q=pickle.load(open(f'out/{k}_chaves.pkl','rb'))[0]; L=[]
a=np.max([x[...,3] for x in M.C],0); ys,xs=np.where(a>120)
if k=='armor': xs=np.array([25,85]); ys=np.array([20,ys.max()])
bg=np.float32([72,95,132])/255
for j,i in enumerate(Q):
    h=cv2.resize(M.HD[j],(M.W0*3,M.H0*3),interpolation=cv2.INTER_AREA); n=cv2.resize(solido(M.C[i]),(M.W0*3,M.H0*3),interpolation=0).astype(np.float32)/255; n[...,:3]*=n[...,3:]
    s=(slice(ys.min()*3,ys.max()*3+3),slice(xs.min()*3,xs.max()*3+3)); q=np.vstack([(x[...,:3]+bg*(1-x[...,3:]))[s] for x in (n,h)]); q=(q.clip(0,1)*255).astype(np.uint8)[...,::-1].copy(); cv2.putText(q,f'{j}:{i}',(2,12),0,.42,(255,255,255)); L.append(q)
C=1900//L[0].shape[1]; L+=[np.zeros_like(L[0])]*(-len(L)%C); cv2.imwrite(sys.argv[2],np.vstack([np.hstack(L[i:i+C]) for i in range(0,len(L),C)]))

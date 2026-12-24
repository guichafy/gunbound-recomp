"""par.py <saida> <k_n>...: referencia e folha do GPT intercaladas linha a linha"""
import cv2,sys,numpy as np
L=[]
for n in sys.argv[2:]:
    a,b=[cv2.resize(cv2.imread(p),(1000,667),interpolation=cv2.INTER_AREA) for p in(f'ref/{n}.png',f'../gen/c_{n}.png')]; L.append(np.vstack([x[i*222:(i+1)*222] for i in range(3) for x in(a,b)]))
r=[np.hstack(L[i:i+2]) for i in range(0,len(L),2)]; w=max(x.shape[1] for x in r); cv2.imwrite(sys.argv[1],np.vstack([np.pad(x,((0,0),(0,w-x.shape[1]),(0,0))) for x in r]))

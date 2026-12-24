from comum import *
from multiprocessing import Pool
def linha(a):
    i,n=a; return i,[0. if i==j else erro(P[i],leva(P[j],fluxo(P[i],P[j]))) for j in K]
def ini(k):
    global P,U,K; m,w,h,c=celulas(k); U=sorted(set(unicos(c).values())); a=np.max([c[i][...,3] for i in U],0); ys,xs=np.where(a>8); y0,x0=max(0,ys.min()-2),max(0,xs.min()-2); P=[pre(c[i][y0:ys.max()+3,x0:xs.max()+3],2,.9) for i in U]; K=list(range(0,len(U),3))
if __name__=='__main__':
    for k in sys.argv[1:]:
        ini(k); n=len(U)
        with Pool(8,initializer=ini,initargs=(k,)) as p: E=np.array([v for _,v in sorted(p.imap_unordered(linha,[(i,n) for i in range(n)],chunksize=4))])
        pickle.dump((U,[U[j] for j in K],E),open(f'out/{k}_cob.pkl','wb')); m=json.load(open(A+k+'/frames.json'));
        ch=[0]; best=E[:,0].copy(); r=[]
        while len(ch)<60:
            g=np.maximum(best[:,None]-E,0).sum(0); j=int(np.argmax(g)); ch.append(j); best=np.minimum(best,E[:,j])
            if len(ch) in(6,12,18,24,36,48,60): r.append((len(ch),round(float(best.mean()),3),round(float(np.percentile(best,95)),3),round(float(best.max()),2)))
        print(k,n,r,flush=True)

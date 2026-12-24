"""extra.py <mobile> [n]: terceira folha com o quadro inicial e as poses que o mosaico ainda nao cobre"""
import monta
from monta import *
from chaves import folha,NOTA,D
def par(a):
    i,j=a; n=pre(solido(C[i],24),T,.9); q=pre(solido(C[j],24),T,.9); return i,(monta.mapa(n,leva(q,segue(n,q)))*255).astype(np.uint8)
def com(k,fl):
    ini(k,fl); globals().update({x:getattr(monta,x) for x in('C','W0','H0','NK')})
if __name__=='__main__':
    k=sys.argv[1]; n=12; fl=int(sys.argv[2]); com(k,fl); Q,R_=pickle.load(open(f'out/{k}_chaves.pkl','rb')); Q,R_=Q[:1+12*fl],R_[:fl]; u=unicos(C); us=sorted(set(u.values())); peso={i:sum(1 for a in u.values() if a==i) for i in us}
    with Pool(int(os.environ.get('NP','11')),initializer=com,initargs=(k,fl)) as p:
        M=mapas(k,p,us,list(range(len(Q))),'v3'); best={i:M[i][1:len(Q)].min(0) for i in us}; nov=[]; cand=Q[0] if fl==2 else None
        for t in range(n):
            if cand is None: cand=max((best[i].max()/255.+float(best[i].sum())/255/60,i) for i in us if fumaca(C[i])<.12)[1]
            nov.append(cand)
            for i,m in p.imap_unordered(par,[(i,cand) for i in us],chunksize=8): best[i]=np.minimum(best[i],m)
            r=sorted(((best[i].max()/255.+float(best[i].sum())/255/60,i) for i in us if fumaca(C[i])<.12 and i not in nov),reverse=True)
            # entre os piores, o quadro que representa mais vizinhos ruins
            top=r[:40]; cand=max(top,key=lambda x:x[0]+.12*sum(1 for y in top if abs(y[1]-x[1])<=4))[1];
            if t in(0,5,n-1): print(t,'pior',[(round(x,2),i) for x,i in r[:6]],'media',round(np.mean([x for x,_ in r]),3))
    cc=[solido(x) for x in C]; r=folha(k,nov,cc,f'ref/{k}_{fl}.png'); pickle.dump((Q+nov,R_+[r]),open(f'out/{k}_chaves.pkl','wb')); print(k,nov)
    t=open(f'../gen/c_{k}_1.txt').read(); t=t.replace(NOTA[k][1],'Notes: look closely at the eye of every cell: open, half closed or closed eyelid must be exactly as in image 1. Keep each cannon, trunk, tail and loose object exactly as shown.' if k!='armor' else 'Notes: keep each cannon, visor, helmet and loose object (steel balls, net, red bolts) exactly as shown in the same cell of image 1.'); open(f'../gen/c_{k}_{fl}.txt','w').write(t)

from relax import *
setup('bigfoot'); M,fa,fb=G['bigfoot']; res=pickle.load(open('out/bigfoot_relax.pkl','rb')); ch=False
for pose in ('moving','moving_low'):
    v=[i for i in dict.fromkeys(M.m['poses'][pose]) if res[i][0]=='A']; print(pose,len(v),v[0],v[-1])
    for n in ('front','rear'):
        D=[]
        for i in v[::2]:
            T=M.target(i); r=[]
            for ph in np.arange(0,LOBE,LOBE/14):
                p=res[i][2][n][1].copy(); p[2]=ph; l=fa.L(n,0,p); r.append(float((((l[...,:3]-T[...,:3])*l[...,3:])**2).sum()))
            D.append(r)
        D=np.array(D); jj=np.arange(0,len(v),2); best=[]
        for K in range(-8,9):
            for ph in range(14):
                idx=np.round((ph*LOBE/14+K*LOBE/len(v)*jj)%LOBE/(LOBE/14)).astype(int)%14; best.append((D[np.arange(len(jj)),idx].mean(),K,round(ph*LOBE/14,1)))
        best=[b for b in best if b[1]==(-3 if pose=='moving' else -6)] if n=='rear' else best; best.sort(); u=[]; [u.append(b) for b in best if b[1] not in [x[1] for x in u]]; print(' ',n,'gomos por ciclo:',[(b[1],round(b[0],2)) for b in u[:5]],'media',round(D.mean(),2))
        c,K,ph=best[0]
        for j,i in enumerate(v): res[i][2][n][1][2]=ph+K*LOBE/len(v)*j
pickle.dump(res,open('out/bigfoot_giro.pkl','wb'))

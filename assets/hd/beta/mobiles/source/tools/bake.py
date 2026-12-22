"""Suaviza os parametros por sequencia e grava a folha HD com a mesma grade do original."""
from ver import *
from pupila import blank,paint
D=3
PUP=pickle.load(open(W+'out/pupila.pkl','rb')) if os.path.exists(W+'out/pupila.pkl') else {}
def smooth(M,res,F):
    """media 1-2-1 entre quadros seguidos da mesma pose, com a mesma peca e movimento pequeno"""
    out={i:(s,c,{n:(v,p.copy()) for n,(v,p) in st.items()}) for i,(s,c,st) in res.items()}
    seqs=[(v,p in('idle','moving','idle_low','moving_low','charging_0','charging_1','charging_2','unable')) for p,v in M.m['poses'].items()]; done=set()
    for v,loop in seqs:
        L=len(v)
        for j,i in enumerate(v):
            if i in done or i not in res: continue
            a=v[(j-1)%L] if (loop or j) else None; b=v[(j+1)%L] if (loop or j<L-1) else None
            if a is None or b is None or a not in res or b not in res: continue
            done.add(i)
            for n in res[i][2]:
                if n not in res[a][2] or n not in res[b][2]: continue
                p=res[i][2][n][1]; q=[res[k][2][n][1].copy() for k in (a,b)]; ok=True
                for x in q:
                    if n in('front','rear'): x[2]=p[2]+(x[2]-p[2]+LOBE/2)%LOBE-LOBE/2
                    x[2]=p[2]+(x[2]-p[2]+180)%360-180
                    if np.hypot(*(x[:2]-p[:2]))>2.2 or abs(x[2]-p[2])>14: ok=False
                if ok: out[i][2][n][1][:]=.5*p+.25*q[0]+.25*q[1]
    return out
def job(a):
    k,i,s,st=a; M,fa,fb=G[k]
    if k=='dragon' and i in PUP and st['head'][0]==4:
        h=fa.S['slots']['head'][0][4]
        if not hasattr(h,'base'): h.base=blank(h.clean)
        h.clean=paint(h.base,PUP[i])
    return i,render(fb if s=='B' else (M.fc if s=='C' else fa),st,D)
if __name__=='__main__':
    k=sys.argv[1]; setup(k); M,fa,fb=G[k]; res=smooth(M,pickle.load(open(W+f'out/{k}_relax.pkl','rb')),fa); H,Wd=M.sheet.shape[:2]; big=np.zeros((H*D,Wd*D,4),np.float32)
    seen={};J=[]
    for i,(s,c,st) in sorted(res.items()): J.append((k,i,s,st))
    with Pool(10,initializer=setup,initargs=(k,)) as p:
        for i,o in p.imap_unordered(job,J,chunksize=4): x,y=i%20*M.w*D,i//20*M.h*D; big[y:y+M.h*D,x:x+M.w*D]=o
    al=big[...,3:]; rgb=np.where(al>1/512,big[...,:3]/np.maximum(al,1e-6),0); o=(np.dstack([rgb,al])*255+.5).clip(0,255).astype(np.uint8)
    cv2.imwrite(W+f'out/{k}_CharacterSpritesheet.png',cv2.cvtColor(o,cv2.COLOR_RGBA2BGRA),[cv2.IMWRITE_PNG_COMPRESSION,9]); print(k,o.shape,os.path.getsize(W+f'out/{k}_CharacterSpritesheet.png')//1024,'KB')

from fit import *
def tone(o,k):
    r,g,b,a=[o[...,c] for c in range(4)]
    if k=='dragon': w=np.clip((b-np.maximum(r,g))/np.maximum(a,1e-3)*5,0,1)*np.clip((r-g)/np.maximum(a,1e-3)*5,0,1); return np.stack([r*(1-.16*w),g*(1+.22*w)+.02*a*w,b*(1-.02*w),a],-1)
    w=np.clip((b-np.maximum(r,g))/np.maximum(a,1e-3)*3,0,1); return np.stack([r+.05*a*w,g*(1-.06*w),b*(1-.13*w),a],-1)
def neck(hq,hp,tq,tp,w,h,q):
    """Liga os cortes de cabeca e tronco com o perfil de cor das duas pecas."""
    a0,a1=hq.point(hp,hq.F),hq.point(hp,hq.B); b0,b1=tq.point(tp,tq.F),tq.point(tp,tq.B)
    nh=hq.point(hp,hq.F+hq.n*10)-a0; nh/=np.hypot(*nh); nt=tq.point(tp,tq.F+tq.n*10)-b0; nt/=np.hypot(*nt)
    gap=min(float(np.dot(b0-a0,nh)),float(np.dot(b1-a1,nh)))
    U,T=640,520; u=np.linspace(0,1,U)[None,:,None]; t=np.linspace(-.04,1.04,T)[:,None,None]; tc=np.clip(t,0,1)
    A=a0+(a1-a0)*u; B=b0+(b1-b0)*u; D=np.linalg.norm(B-A,axis=-1,keepdims=True); L=np.minimum(D*.9,9)
    h00=2*tc**3-3*tc**2+1; h10=tc**3-2*tc**2+tc; h01=1-h00; h11=tc**3-tc**2
    P=h00*A+h10*L*nh+h01*B-h11*L*nt; e=(t-tc)*6; P=P+np.where(e<0,-nh*-e*1.,nt*-1*0)+0
    ix=lambda pr:cv2.resize(pr[None],(U,1),interpolation=cv2.INTER_LINEAR)
    C=ix(hq.prof)*(1-tc)+ix(tq.prof)*tc
    big=np.zeros((h*q,w*q,4),np.float32); X=(P[...,0]*q).astype(int); Y=(P[...,1]*q).astype(int); ok=(X>=0)&(Y>=0)&(X<w*q)&(Y<h*q); big[Y[ok],X[ok]]=np.broadcast_to(C,(T,U,4))[ok]
    # listras do ventre, so quando ha pescoco visivel
    return big,float(D.mean())
def render(F,st,q=4):
    lay={};Z=q*2
    for n in F.S['order']:
        part=F.S['slots'][n][0][st[n][0]]; p=st[n][1]; im=None
        if hasattr(part,'clean'):
            f=min(1.,Z*1.25/part.sc); im=(cv2.resize(part.clean,None,fx=f,fy=f,interpolation=cv2.INTER_AREA) if f<1 else part.clean,f)
        lay[n]=part.draw(p,F.M.w,F.M.h,Z,img=im)
    L=[]
    for n in F.S['order']:
        if n=='head': L.append(neck(F.S['slots']['head'][0][st['head'][0]],st['head'][1],F.S['slots']['torso'][0][st['torso'][0]],st['torso'][1],F.M.w,F.M.h,Z)[0])
        L.append(lay[n])
    if 'head' in st: # pescoco logo acima do tronco, abaixo da perna e cabeca
        pass
    o=over(L); return tone(cv2.resize(o,(F.M.w*q,F.M.h*q),interpolation=cv2.INTER_AREA),'dragon' if 'head' in st else 'bigfoot')
if __name__=='__main__':
    k=sys.argv[1]; setup(k); M,fa,fb=G[k]; res=pickle.load(open(W+f'out/{k}_fit_teste.pkl','rb')); q=4; rows=[]
    I=sorted(res); n=7
    for a in range(0,len(I),n):
        r1=[];r2=[]
        for i in I[a:a+n]+[None]*(n-len(I[a:a+n])):
            bg=np.array([.78,.84,.9],np.float32); e=np.tile(bg,(M.h*q,M.w*q,1))
            if i is None: r1.append(e); r2.append(e); continue
            s,c,st=res[i]; x=cv2.resize(M.native(i),(M.w*q,M.h*q),interpolation=cv2.INTER_NEAREST); y=render(fb if s=='B' else fa,st,q)
            A=(x[...,:3]+e*(1-x[...,3:])).copy(); B=(y[...,:3]+e*(1-y[...,3:])).copy(); cv2.putText(A,f'{i} c={c:.0f}',(4,14),0,.45,(0,0,0),1); r1.append(A); r2.append(B)
        rows+=[np.hstack(r1),np.hstack(r2)]
    o=np.vstack(rows); cv2.imwrite(W+f'out/{k}_teste.png',cv2.cvtColor((o*255).clip(0,255).astype(np.uint8),cv2.COLOR_RGB2BGR)); print(o.shape)

from comum import *
k=sys.argv[1]; m,w,h,C=celulas(k,True); g=cv2.cvtColor(cv2.imread(f'out/{k}.png',-1),cv2.COLOR_BGRA2RGBA); J=pickle.load(open(f'out/{k}_caminho.pkl','rb'))
f=lambda q:cv2.GaussianBlur((q[...,:3].astype(np.float32)*(q[...,3:]/255.)/255+.5*(1-q[...,3:]/255.)),(0,0),.8)
N=[f(c) for c in C]; H=[f(cv2.resize(g[i//20*h*3:(i//20+1)*h*3,i%20*w*3:(i%20+1)*w*3],(w,h),interpolation=cv2.INTER_AREA)) for i in range(len(C))]; ar=[max((c[...,3]>150).sum(),1) for c in C]; L=[]
for p,q in m['poses'].items():
    for a,b in zip(q,q[1:]):
        if a==b: continue
        n=np.abs(N[a]-N[b]).max(2).sum()/ar[a]; d=np.abs(H[a]-H[b]).max(2).sum()/ar[a]; L.append((d-n,d,n,p,a,b,J.get(a),J.get(b)))
L.sort(reverse=True); print(k,'novo/original medio',round(np.mean([x[1] for x in L]),3),round(np.mean([x[2] for x in L]),3)); [print('  ',' '.join(f'{v:.3f}' if isinstance(v,(float,np.floating)) else str(v) for v in x)) for x in L[:14]]

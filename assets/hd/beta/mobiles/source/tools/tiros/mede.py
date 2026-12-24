from ss import *
M=np.stack([pm(semlinha(c)) for c in cells('mage','SSFlame.png')])
def anel(g,r0,r1,c=(127.5,127.5)):
    """raio e centro do anel pela borda de alpha, ignorando os bracos"""
    P=[]
    for t in np.arange(0,360,2):
        if min(abs((t%90)-0),abs((t%90)-90))<12 or abs(t%90-45)<8: continue
        a=np.radians(t); r=np.arange(r0,r1,.25); x,y=(c[0]+r*np.cos(a)).astype(np.float32),(c[1]+r*np.sin(a)).astype(np.float32)
        v=cv2.remap(g.astype(np.float32),x[None],y[None],cv2.INTER_LINEAR)[0]; v=v-np.median(v); w=np.clip(v-v.max()*.6,0,None)
        if w.sum()>0: P.append((a,(w*r).sum()/w.sum()))
    a,r=np.array(P).T; A=np.stack([np.ones_like(a),np.cos(a),np.sin(a)],1); s,_,_,_=np.linalg.lstsq(A,r,rcond=None); s2=np.linalg.lstsq(A,r,rcond=None)[0]; e=abs(A@s2-r); k=e<1; s2=np.linalg.lstsq(A[k],r[k],rcond=None)[0]; return [round(float(v),2) for v in s2]
for i in (range(0,30,2) if __name__=="__main__" else ()):
    red=M[i][...,0]; print(i,'fora',anel(red,90,108),'dentro',anel(red,50,64),end=' ')
    b=M[i][...,2]-M[i][...,1]; pol=cv2.warpPolar(b.astype(np.float32),(128,1440),(127.5,127.5),128,cv2.WARP_POLAR_LINEAR)[:,64:92]; ref=pol-blur(pol,6) if i==0 else ref
    q=pol-blur(pol,6)
    if i:
        c=np.fft.ifft(np.fft.fft(q,axis=0)*np.conj(np.fft.fft(ant,axis=0)),axis=0).real.sum(1); s=int(np.argmax(c)); s=s-1440 if s>720 else s; print('giro',s/4,'corr',round(float(c.max()/np.sqrt((q*q).sum()*(ant*ant).sum())),2),end='')
    ant=q; print(' azul',round(float(b[blur(b,1)>.1].mean()),2),'pico',M[i][...,1].max().round(2))

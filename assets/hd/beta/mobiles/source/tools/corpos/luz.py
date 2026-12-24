"""luz.py <nak|grub>: a luz do casco (tank3l/tank13l) ampliada para a densidade 3, na mesma grade.
Nao passa pelo GPT. No Grub a luz original para nas listras do corpo; aqui ela para nas listras do corpo novo."""
from comum import *
D3=3
def info(k,m): return m.get('hull_light') or m['sheets']['CharacterSpritesheetLight.png']
def tinta(c,a):
    """faixa amarela ou laranja do Grub (1) contra contorno, cabeca, mostrador e cano (0)"""
    c=c/np.maximum(a[...,None],1e-3); return np.clip((c[...,0]-.24)/.14,0,1)*np.clip((c[...,0]-c[...,2]-.14)/.14,0,1)*np.clip((c[...,1]-.10)/.10,0,1)*(a>.4)
def espalha(P,w,s):
    n=cv2.GaussianBlur(w,(0,0),s); return cv2.GaussianBlur(P*w[...,None],(0,0),s)/np.maximum(n,1e-4)[...,None],n
if __name__=='__main__':
    k=sys.argv[1]; m,w,h,C=celulas(k); i=info(k,m); lw,lh=map(int,i['cell']); n=int(i['columns']); s=cv2.cvtColor(cv2.imread(A+k+'/CharacterSpritesheetLight.png',-1),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255; H=cv2.cvtColor(cv2.imread(f'out/{k}.png',-1),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255
    big=np.zeros((s.shape[0]*D3,s.shape[1]*D3,4),np.float32); dx,dy=[int(i['origin'][q]-m['origin'][q]) for q in(0,1)]
    for f in range(int(i['frames'])):
        y,x=f//n*lh,f%n*lw; q=s[y:y+lh,x:x+lw]
        if q[...,3].max()<.01: continue
        P=q[...,:3]*q[...,3:]; B=cv2.resize(P,(lw*D3,lh*D3),interpolation=cv2.INTER_CUBIC).clip(0,1)
        if k=='grub':
            def poe(c,z):
                o=np.zeros((lh*z,lw*z,4),np.float32); a0,b0=max(0,dy*z),max(0,dx*z); r=c[max(0,-dy*z):,max(0,-dx*z):][:lh*z-a0,:lw*z-b0]; o[a0:a0+r.shape[0],b0:b0+r.shape[1]]=r; return o
            nat=poe(C[f].astype(np.float32)/255,1); hd=poe(H[f//20*h*3:(f//20+1)*h*3,f%20*w*3:(f%20+1)*w*3],D3)
            tn=tinta(nat[...,:3]*nat[...,3:],nat[...,3])
            # dentro do corpo: valor das faixas ate a borda nova da faixa; nas listras, o valor (quase zero) das listras
            corpo=(nat[...,3]>.6).astype(np.float32); Lf,nf=espalha(P,(tn>.6)*corpo,1.); Ld,nd=espalha(P,(tn<.25)*corpo,1.)
            up=lambda v:cv2.resize(v,(lw*D3,lh*D3),interpolation=cv2.INTER_CUBIC)
            th=hd[...,3]
            t=cv2.GaussianBlur(tinta(hd[...,:3],np.ones_like(th))*(th>.1),(0,0),.7)
            kf=np.clip(up(nf)/.08,0,1)[...,None]; kd=np.clip(up(nd)/.08,0,1)[...,None]; vf=up(Lf)*kf+B*(1-kf); vd=np.minimum(up(Ld)*kd+B*(1-kd),B+.02); d=vf*t[...,None]+vd*(1-t[...,None])
            g=cv2.GaussianBlur((th>.5).astype(np.float32),(0,0),1.)[...,None]; d=B*(1-g)+d*g
            # raio do choque e particulas do item passam por cima: ficam com a ampliacao simples
            br=np.clip((P[...,2]-.12)/.15,0,1); vd_=np.clip((P[...,1]-P[...,0]-.10)/.15,0,1); r=np.clip(up(cv2.GaussianBlur(cv2.dilate(np.maximum(br,vd_),np.ones((3,3),np.uint8)),(0,0),.8)),0,1)[...,None]; B=d*(1-r)+B*r
        big[y*D3:(y+lh)*D3,x*D3:(x+lw)*D3]=np.dstack([B,B.max(2)])
    a=big[...,3:]; c=np.where(a>1/512,big[...,:3]/np.maximum(a,1e-4),0); o=(np.dstack([c,a]).clip(0,1)*255+.5).astype(np.uint8); cv2.imwrite(f'out/{k}_luz.png',cv2.cvtColor(o,cv2.COLOR_RGBA2BGRA)); print(k,o.shape)

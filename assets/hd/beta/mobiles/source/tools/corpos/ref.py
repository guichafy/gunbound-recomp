"""ref.py <mobile> ...: referencia do mestre (quadro 0 ampliado) e das poses"""
from comum import *
def compoe(q,fundo): a=q.astype(np.float32)/255; return (a[...,:3]*a[...,3:]+np.float32(fundo)/255*(1-a[...,3:]))
def amplia(q,W,H,f,fundo=(0,255,0),cx=None,cy=None):
    """celula nativa ampliada f vezes, centrada pela caixa dada; borda nitida (nearest suavizado)"""
    im=compoe(q,fundo); h,w=im.shape[:2]; M=np.float32([[f,0,W/2-cx*f],[0,f,H/2-cy*f]]); big=cv2.resize(im,None,fx=4,fy=4,interpolation=cv2.INTER_NEAREST); big=cv2.GaussianBlur(big,(0,0),1.1); M[:,:2]/=4
    return (cv2.warpAffine(big,M,(W,H),flags=cv2.INTER_LINEAR if f>=4 else cv2.INTER_AREA,borderValue=[float(v)/255 for v in fundo]).clip(0,1)*255).astype(np.uint8)
def caixa(q): ys,xs=np.where(q[...,3]>40); return xs.min(),ys.min(),xs.max()+1,ys.max()+1
def poe(arq,im): cv2.imwrite(arq,cv2.cvtColor(im,cv2.COLOR_RGB2BGR))
if __name__=='__main__':
    os.makedirs('ref',exist_ok=True)
    for k in sys.argv[1:]:
        m,w,h,c=celulas(k); x0,y0,x1,y1=caixa(c[0]); f=870/max(x1-x0,y1-y0); poe(f'ref/{k}_m.png',amplia(c[0],1024,1024,f,cx=(x0+x1)/2,cy=(y0+y1)/2))

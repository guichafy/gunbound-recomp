from rig import *
import subprocess
Z=1.8; FPS=60; BG=np.array([.78,.84,.9],np.float32)
def rgba(p): a=cv2.cvtColor(cv2.imread(p,-1),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255; a[...,:3]*=a[...,3:]; return a
rb=rgba(R+'assets/openbound/bigfoot/RiderBody.png'); rh=rgba(R+'assets/openbound/bigfoot/RiderHead.png')
class V:
    def __init__(s,k):
        s.M=Mobile(k); s.hd=rgba(W+f'out/{k}_CharacterSpritesheet.png'); s.d=s.hd.shape[1]//s.M.sheet.shape[1]
        t=open(R+f'assets/classic/mobiles/{k}/RiderPivot.json').read().strip().removesuffix(']').strip().removesuffix(',')+']'; s.riv=json.loads(t)
    def cel(s,i,hd,scale,age):
        M=s.M; w,h=M.w,M.h; pad=14; Wc,Hc=round((w+2*pad)*scale),round((h+2*pad)*scale)
        if hd: d=s.d; c=s.hd[i//20*h*d:(i//20+1)*h*d,i%20*w*d:(i%20+1)*w*d]
        else: d=1; c=M.native(i)
        def put(img,x,y,d,interp):
            m=np.float32([[scale/d,0,(x+pad)*scale+(scale/d-1)/2],[0,scale/d,(y+pad)*scale+(scale/d-1)/2]])
            if scale<d: # mipmap
                ss=2; m2=np.float32([[scale*ss/d,0,(x+pad)*scale*ss],[0,scale*ss/d,(y+pad)*scale*ss]]); return cv2.resize(cv2.warpAffine(img,m2,(Wc*ss,Hc*ss),flags=cv2.INTER_LINEAR),(Wc,Hc),interpolation=cv2.INTER_AREA)
            return cv2.warpAffine(img,m,(Wc,Hc),flags=interp)
        o=np.tile(BG,(Hc,Wc,1)); L=[]
        f=int(age*10)%11; r=s.riv[min(i,len(s.riv)-1)]; ox,oy=M.m['origin'][0]+r[0],M.m['origin'][1]+r[1]
        L.append(put(rb[:28,f*44:f*44+44],ox-22,oy-12,1,cv2.INTER_NEAREST)); L.append(put(rh[:24,(11+f)*38:(11+f)*38+38],ox+7-25,oy-17-12,1,cv2.INTER_NEAREST))
        L.append(put(c,0,0,d,cv2.INTER_LINEAR if hd else cv2.INTER_NEAREST)) # como no jogo: mobile sobre o piloto
        for l in L: o=l[...,:3]+o*(1-l[...,3:])
        return o
def tl(M):
    out=[]
    for p,rep,nome in (('idle',3,'parado'),('moving',3,'andando'),('charging_0',2,'carregando'),('recoil_0',1,'atirando'),('hurt',1,'levando dano'),('destroyed',2,'destruido')):
        v=M.m['poses'][p]; u=M.m['pose_durations'][p]
        for _ in range(rep):
            for i,t in zip(v,u): out+=[(i,nome)]*(max(1,int(t))*3) # 20 Hz em video de 60
    return out
if __name__=='__main__':
    k=sys.argv[1]; v=V(k); f=W+f'out/{k}_comparacao.mp4'; T=tl(v.M); p=None
    for n,(i,nome) in enumerate(T):
        age=n/FPS; A=v.cel(i,False,8.,age); B=v.cel(i,True,8.,age); a=v.cel(i,False,Z,age); b=v.cel(i,True,Z,age); H=A.shape[0]+60; g=a.shape[1]+40
        F=np.tile(BG,(H//2*2,(A.shape[1]*2+g)//2*2,1)).astype(np.float32); F[60:60+A.shape[0],:A.shape[1]]=A; F[60:60+A.shape[0],A.shape[1]:2*A.shape[1]]=B; x=2*A.shape[1]+20; F[130:130+a.shape[0],x:x+a.shape[1]]=a; y=130+a.shape[0]+70; F[y:y+b.shape[0],x:x+b.shape[1]]=b
        F=F.copy()
        for t,px,py in ((f'ORIGINAL - {nome}',20,40),(f'HD BETA - {nome}',A.shape[1]+20,40),('tamanho real 2K',x,40),('original',x,120),('HD beta',x,y-10)): cv2.putText(F,t,(px,py),0,.7,(0,0,0),2,cv2.LINE_AA)
        if p is None: p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{F.shape[1]}x{F.shape[0]}','-r',str(FPS),'-i','-','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',f],stdin=subprocess.PIPE)
        p.stdin.write((F*255).clip(0,255).astype(np.uint8).tobytes())
        if n in (30,): cv2.imwrite(W+f'out/{k}_quadro.png',cv2.cvtColor((F*255).clip(0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
    p.stdin.close(); p.wait(); print(f,len(T)/FPS,'s')

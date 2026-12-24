"""video.py <mobile>: original e novo lado a lado, com piloto, em todas as poses do frames.json (20 quadros por segundo, como o jogo)"""
import sys,os; os.chdir('/Users/guichafy/Workspaces/gunbound-recomp/.tools/mobile-hd-prova'); sys.path.insert(0,'.'); sys.path.insert(1,'corpos'); import video as X; import comum
from video import *
NOME=dict(idle_low='parado, pouca vida',moving_low='andando, pouca vida',hurt_2='levando dano 2',falling='caindo',unable='sem acao',using_item='usando item',shock='choque',idle='parado',moving='andando',charging_0='carregando 1',charging_1='carregando 2',charging_2='carregando SS',recoil_0='atirando 1',recoil_1='atirando 2',recoil_2='atirando SS',hurt='levando dano',destroyed='destruido',bolha='bola de chiclete')
class C(V):
    def __init__(s,k):
        s.k=k; m,w,h,_=comum.celulas(k,True); s.M=Mobile.__new__(Mobile); s.M.m,s.M.w,s.M.h=m,w,h; s.M.sheet=cv2.cvtColor(cv2.imread(R+f'assets/classic/mobiles/{k}/CharacterSpritesheet.png',-1),cv2.COLOR_BGRA2RGBA); s.hd=rgba(W+f'corpos/out/{k}.png'); s.d=3; t=open(R+f'assets/{"openbound/nak" if k=="nak" else "classic/mobiles/"+k}/RiderPivot.json').read().strip().removesuffix(']').strip().removesuffix(',')+']'; s.riv=json.loads(t)
        if k=='nak': s.riv=[(a+5,b+4) for a,b,*_ in s.riv]
        s.luz=None
        if k in('nak','grub'): i=m.get('hull_light') or m['sheets']['CharacterSpritesheetLight.png']; s.li=i; s.luz=[rgba(p) for p in(R+f'assets/classic/mobiles/{k}/CharacterSpritesheetLight.png',W+f'corpos/out/{k}_luz.png')]
    def cel(s,i,hd,z,age):
        o=super().cel(i,hd,z,age)
        if s.luz is None or i>=s.li['frames']: return o
        d=3 if hd else 1; w,h=[int(v) for v in s.li['cell']]; n=int(s.li['columns']); l=s.luz[hd][i//n*h*d:(i//n+1)*h*d,i%n*w*d:(i%n+1)*w*d,:3]; x,y=[14+s.M.m['origin'][q]-s.li['origin'][q] for q in(0,1)]
        return np.minimum(o+cv2.warpAffine(l,np.float32([[z/d,0,x*z+(z/d-1)/2],[0,z/d,y*z+(z/d-1)/2]]),(o.shape[1],o.shape[0]),flags=(cv2.INTER_AREA if z<d else cv2.INTER_LINEAR) if hd else cv2.INTER_NEAREST),1)
k=sys.argv[1]; v=C(k); f=W+f'corpos/out/{k}_corpo.mp4'; P=v.M.m; T=[]
for p,q in P['poses'].items():
    if not q or p.startswith('EPA'): continue
    n=NOME.get(p,p);
    for _ in range(2 if p in('idle','moving') else 1):
        for i,t in zip(q,P['pose_durations'][p]): T+=[(i,n)]*max(1,int(t))
o=P['origin']; pad=14; x0,x1=max(-13,o[0]-58),min(v.M.w+13,o[0]+66); y0,y1=max(-13,o[1]-66),min(v.M.h,o[1]+34); G,Z=8.,1.8
def corta(q,z): return q[max(0,round((y0+pad)*z)):round((y1+pad)*z),max(0,round((x0+pad)*z)):round((x1+pad)*z)]
pr=None
for n,(i,nome) in enumerate(T):
    A,B,a,b=[corta(v.cel(i,h,z,n/20),z) for z,h in((G,False),(G,True),(Z,False),(Z,True))]; g=max(a.shape[1]+60,230); F=np.tile(BG,((A.shape[0]+60)//2*2,(A.shape[1]*2+g)//2*2,1)).astype(np.float32); h=min(A.shape[0],F.shape[0]-60); w=A.shape[1]; F[60:60+h,:w]=A[:h]; F[60:60+h,w:2*w]=B[:h]; x=2*w+30; F[150:150+a.shape[0],x:x+a.shape[1]]=a; y=150+a.shape[0]+80; F[y:y+b.shape[0],x:x+b.shape[1]]=b; F=(F*255).clip(0,255).astype(np.uint8).copy()
    for t,px,py in((f'ORIGINAL - {nome}',20,40),(f'NOVO - {nome}',w+20,40),('tamanho no jogo',x-20,40),('original',x,140),('novo',x,y-12)): cv2.putText(F,t,(px,py),0,.65,(0,0,0),2,cv2.LINE_AA)
    if pr is None: pr=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{F.shape[1]}x{F.shape[0]}','-r','20','-i','-','-c:v','libx264','-crf','17','-pix_fmt','yuv420p','-movflags','+faststart',f],stdin=subprocess.PIPE)
    pr.stdin.write(F.tobytes())
pr.stdin.close(); pr.wait(); print(f,F.shape,len(T)/20,'s')

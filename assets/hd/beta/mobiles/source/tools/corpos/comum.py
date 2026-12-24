import json,sys,os,pickle
import numpy as np, cv2
cv2.setNumThreads(1)
R=str(__import__('pathlib').Path(__file__).resolve().parents[3])+'/'; A=R+'assets/classic/mobiles/'
TODOS='mage nak armor trico boomer raon lightning jd asate ice turtle grub knight aduka'.split()
Z=4
# o Nak guarda as poses no codigo (nak_sprite.gd), nao no frames.json
NAK=dict(idle=(0,19),idle_low=(38,57),moving=(20,37),moving_low=(58,79),charging_0=(193,202),charging_1=(243,250),charging_2=(374,381),recoil_0=(98,112),recoil_1=(291,300),recoil_2=(382,391),hurt=(324,348),hurt_2=(349,373),shock=(113,132),falling=(153,172),unable=(80,97),using_item=(203,222),destroyed=(173,192),bolha=(301,320))
def opaco(q):
    """Grub: as faixas da barriga sao translucidas; o desenho parte do corpo opaco e a transparencia volta na montagem"""
    a=q[...,3]; v=cv2.copyMakeBorder((a<=40).astype(np.uint8),1,1,1,1,cv2.BORDER_CONSTANT,value=1); n,l=cv2.connectedComponents(v,connectivity=4); m=(l!=l[0,0])[1:-1,1:-1].astype(np.uint8); o=q.copy(); f=((m>0)&(a<30)).astype(np.uint8)
    if f.any(): o[...,:3]=np.where(f[...,None]>0,cv2.inpaint(q[...,:3].copy(),f,3,cv2.INPAINT_TELEA),q[...,:3])
    o[cv2.erode(m,np.ones((3,3),np.uint8),borderValue=0)>0,3]=255; return o
def rosa(q):
    """Mage: as luzinhas piscam em verde, a cor do fundo da folha; o desenho usa rosa e a cor certa volta na montagem"""
    p=q.astype(int); v=(p[...,1]-np.maximum(p[...,0],p[...,2])>40)&(p[...,3]>0); o=q.copy(); o[v]=np.stack([p[...,1],p[...,1]//5,p[...,1]*7//10,p[...,3]],-1).clip(0,255).astype(np.uint8)[v]; return o
AJUSTE=dict(grub=opaco,mage=rosa)
def celulas(k,cru=False):
    m=json.load(open(A+k+'/frames.json'))
    if k=='nak': P={p:list(range(a,b+1)) for p,(a,b) in NAK.items()}; m.update(cell=[74,57],origin=[37,50],poses=P,pose_durations={p:[1]*len(v) for p,v in P.items()})
    w,h=m['cell']; s=cv2.cvtColor(cv2.imread(A+k+'/CharacterSpritesheet.png',-1),cv2.COLOR_BGRA2RGBA); C=s.shape[1]//w; n=C*(s.shape[0]//h)
    L=[s[i//C*h:i//C*h+h,i%C*w:i%C*w+w].copy() for i in range(n)]; return m,w,h,L if cru or k not in AJUSTE else [AJUSTE[k](q) for q in L]
def unicos(c):
    """quadro -> representante (celulas vazias ficam fora)"""
    v={}; o={}
    for i,q in enumerate(c):
        if q[...,3].max()<8: continue
        o[i]=v.setdefault(q.tobytes(),i)
    return o
def pre(q,z=Z,s=.9):
    """RGBA pre-multiplicado, ampliado z vezes e levemente suavizado"""
    a=q.astype(np.float32)/255; a[...,:3]*=a[...,3:]; a=cv2.resize(a,None,fx=z,fy=z,interpolation=cv2.INTER_CUBIC).clip(0,1); return cv2.GaussianBlur(a,(0,0),s*z/2)
def cinza(p):
    """luminancia sobre fundo medio, com a silhueta reforcada"""
    y=p[...,:3]@np.float32([.35,.5,.15]); return ((y+(1-p[...,3])*.62).clip(0,1)*255).astype(np.uint8)
_D=None
def fluxo(alvo,chave,s=2.):
    global _D
    if _D is None:
        _D=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM); _D.setFinestScale(1)
    return cv2.GaussianBlur(_D.calc(cinza(alvo),cinza(chave),None),(0,0),s)
def leva(img,f):
    h,w=f.shape[:2]; y,x=np.mgrid[:h,:w].astype(np.float32); return cv2.remap(img,x+f[...,0],y+f[...,1],cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT,borderValue=0)
def erro(a,b):
    """fracao do corpo que ficou visivelmente diferente (tolerancia de 1 pixel nativo de borrao)"""
    d=np.abs(cv2.GaussianBlur(a,(0,0),2.5)-cv2.GaussianBlur(b,(0,0),2.5)).max(2); return float(np.clip((d-.10)/.12,0,1).sum()/max((a[...,3]>.5).sum(),1))

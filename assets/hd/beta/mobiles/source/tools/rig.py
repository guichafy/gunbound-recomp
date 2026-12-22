"""Prova: encaixa pecas HD constantes nos quadros nativos. Coordenadas em pixel nativo da celula."""
import json,os,sys
import numpy as np, cv2
cv2.setNumThreads(1)
R=str(__import__('pathlib').Path(__file__).resolve().parents[6])+'/'; W=R+'.tools/mobile-hd-prova/'
Q=2 # texels por pixel nativo no ajuste
def key(path):
    """Verde -> alpha, com remocao do verde nas bordas. Devolve RGBA pre-multiplicado 0..1."""
    a=cv2.cvtColor(cv2.imread(path),cv2.COLOR_BGR2RGB).astype(np.float32)/255
    ex=a[...,1]-np.maximum(a[...,0],a[...,2]); al=1-np.clip((ex-.08)/.62,0,1)
    c=a.copy(); c[...,1]=np.minimum(c[...,1],np.maximum(a[...,0],a[...,2]))
    # cor observada = cor*al + verde*(1-al): o verde ja saiu, resta c ~ cor*al nos canais R e B
    al[al<.04]=0; return np.dstack([np.minimum(c,al[...,None]),al])
def cells(path,cols=3,rows=2):
    a=key(path); h,w=a.shape[:2]; m=(a[...,3]>.3).astype(np.uint8); n,lab,st,ce=cv2.connectedComponentsWithStats(m,connectivity=8); out=[None]*(cols*rows); acc=[np.zeros((h,w),bool) for _ in out]
    for i in range(1,n):
        if st[i,4]<60: continue
        c=min(cols-1,int(ce[i][0]*cols/w)); r=min(rows-1,int(ce[i][1]*rows/h)); acc[r*cols+c]|=lab==i
    for j,k in enumerate(acc):
        if not k.any(): continue
        k=cv2.dilate(k.astype(np.uint8),np.ones((7,7),np.uint8)); ys,xs=np.where(k); b=a*k[...,None]
        out[j]=b[max(0,ys.min()-2):ys.max()+3,max(0,xs.min()-2):xs.max()+3].astype(np.float32)
    return out
class Mobile:
    def __init__(s,k):
        s.m=json.load(open(R+f'assets/classic/mobiles/{k}/frames.json')); s.w,s.h=s.m['cell']
        s.sheet=cv2.cvtColor(cv2.imread(R+f'assets/classic/mobiles/{k}/CharacterSpritesheet.png',-1),cv2.COLOR_BGRA2RGBA)
        s.count=s.sheet.shape[1]//s.w*(s.sheet.shape[0]//s.h)
    def native(s,i):
        a=s.sheet[i//20*s.h:i//20*s.h+s.h,i%20*s.w:i%20*s.w+s.w].astype(np.float32)/255; a=a.copy(); a[...,:3]*=a[...,3:]; return a
    def target(s,i):
        t=cv2.copyMakeBorder(cv2.resize(s.native(i),(s.w*Q,s.h*Q),interpolation=cv2.INTER_LINEAR),8*Q,8*Q,8*Q,8*Q,cv2.BORDER_CONSTANT,value=0); return cv2.GaussianBlur(t,(0,0),.8)
class Part:
    """img pre-multiplicada; piv em texel da peca; sc = texels da peca por pixel nativo."""
    def __init__(s,name,img,sc,piv,bend=False,flex=0.):
        s.name,s.img,s.sc,s.piv,s.bend,s.flex=name,img,sc,np.array(piv,float),bend,flex; s.mips={}
    def mip(s,q):
        if q not in s.mips:
            f=min(1.,q*1.25/s.sc); s.mips[q]=(cv2.resize(s.img,None,fx=f,fy=f,interpolation=cv2.INTER_AREA) if f<1 else s.img,f)
        return s.mips[q]
    def draw(s,p,w,h,q,pad=0,img=None):
        # p: x,y (nativo) do pivo, angulo graus, log-escala x, log-escala y, curva
        im,f=s.mip(q) if img is None else img; x,y,a,lx,ly,b=p; c,d=np.cos(np.radians(a)),np.sin(np.radians(a))
        X,Y=np.meshgrid((np.arange((w+2*pad)*q)+.5)/q-pad-x,(np.arange((h+2*pad)*q)+.5)/q-pad-y)
        u=c*X+d*Y; v=-d*X+c*Y
        u=u*np.exp(-lx); v=v*np.exp(-ly)
        if b and s.bend=='v': u=u-b*np.minimum(v,0)**2/20.
        elif b: v=v-b*u*np.abs(u)/20.
        g=s.sc*f; px,py=s.piv*f
        return cv2.remap(im,(u*g+px-.5).astype(np.float32),(v*g+py-.5).astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT,borderValue=0)
    def point(s,p,t):
        """texel t da peca -> pixel nativo"""
        x,y,a,lx,ly,b=p; u,v=(np.array(t,float)-s.piv)/s.sc
        if b and s.bend=='v': u=u+b*min(v,0)**2/20.
        elif b: v=v+b*u*abs(u)/20.
        u*=np.exp(lx); v*=np.exp(ly); c,d=np.cos(np.radians(a)),np.sin(np.radians(a)); return np.array([x+c*u-d*v,y+d*u+c*v])
LOBE=360/7
class Wheel(Part):
    """Pneu de 7 gomos: o giro mistura duas copias a um gomo de distancia, sem salto e com a luz sempre do mesmo lado."""
    def draw(s,p,w,h,q,pad=0,img=None):
        a=p[2]%LOBE; t=a/LOBE; o=0
        for k,ang in ((1-t,a),(t,a-LOBE)):
            if k>.01: r=np.array(p,float); r[2]=ang; o=o+k*Part.draw(s,r,w,h,q,pad,img)
        return o
def over(layers):
    o=np.zeros_like(layers[0])
    for l in layers: o=l+o*(1-l[...,3:])
    return o

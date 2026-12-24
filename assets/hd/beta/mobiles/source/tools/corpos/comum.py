import json,sys,os,pickle
import numpy as np, cv2
cv2.setNumThreads(1)
R=str(__import__('pathlib').Path(__file__).resolve().parents[3])+'/'; A=R+'assets/classic/mobiles/'
TODOS='mage nak armor trico boomer raon lightning jd asate ice turtle grub knight aduka'.split()
Z=4
def celulas(k):
    m=json.load(open(A+k+'/frames.json')); w,h=(74,57) if k=='nak' else m['cell']; s=cv2.cvtColor(cv2.imread(A+k+'/CharacterSpritesheet.png',-1),cv2.COLOR_BGRA2RGBA); C=s.shape[1]//w; n=C*(s.shape[0]//h)
    return m,w,h,[s[i//C*h:i//C*h+h,i%C*w:i%C*w+w].copy() for i in range(n)]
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

import json,os,sys,pickle
import numpy as np
from PIL import Image,ImageDraw
R=str(__import__('pathlib').Path(__file__).resolve().parents[3])+'/'
W=R+'.tools/mobile-hd-prova/tiros/'
C=R+'assets/classic/mobiles/'
def info(k,n): return json.load(open(C+k+'/frames.json'))['sheets'][n]
def cells(k,n):
    s=info(k,n); im=Image.open(C+k+'/'+n).convert('RGBA'); c=s['columns'];w,h=s['cell']
    return [im.crop((i%c*w,i//c*h,i%c*w+w,i//c*h+h)) for i in range(s['frames'])]

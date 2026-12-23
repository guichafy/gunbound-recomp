"""Recortes em 100% (acima: atual; abaixo: novo)."""
import sys
from PIL import Image,ImageChops
import numpy as np
F=sys.argv[1]; P=[(p.split(':')[0],int(p.split(':')[1])) for p in sys.argv[3:]]
h,wd=340,480; o=Image.new('RGB',(4*wd,-(-len(P)//4)*2*h))
for i,(w,f) in enumerate(P):
    a,b=[Image.open(f'{F}/{w}-{f:03d}-{t}.jpg').convert('RGB') for t in('off','on')]; W,H=a.size
    m=np.array(ImageChops.difference(a,b)).max(2)>40; m[:120]=0; I=np.pad(m.astype(np.int64).cumsum(0).cumsum(1),((1,0),(1,0)))
    _,x,y=max((I[y+h,x+wd]-I[y,x+wd]-I[y+h,x]+I[y,x],x,y) for y in range(110,H-h-60,30) for x in range(0,W-wd,30))
    bx=(x,y,x+wd,y+h); c=i%4; r=i//4*2; o.paste(a.crop(bx),(c*wd,r*h)); o.paste(b.crop(bx),(c*wd,(r+1)*h))
o.save(sys.argv[2])

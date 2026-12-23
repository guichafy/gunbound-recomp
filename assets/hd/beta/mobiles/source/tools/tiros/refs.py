"""Referencias em grade para o GPT Images: quadros nativos ampliados, na mesma ordem pedida."""
from comum import *
BG=(58,66,84,255)
def grade(L,cols,rows,cw,ch,nome,esc=None,filtro=Image.BICUBIC):
    o=Image.new('RGBA',(cols*cw,rows*ch),BG); d=ImageDraw.Draw(o)
    z=esc or min(min((cw-40)/c.size[0],(ch-40)/c.size[1]) for c in L)
    for i,c in enumerate(L):
        q=c.resize((int(c.size[0]*z),int(c.size[1]*z)),filtro); x=i%cols*cw+(cw-q.size[0])//2; y=i//cols*ch+(ch-q.size[1])//2; o.alpha_composite(q,(x,y))
    for x in range(1,cols): d.line([(x*cw,0),(x*cw,rows*ch)],fill=(110,120,140,255))
    for y in range(1,rows): d.line([(0,y*ch),(cols*cw,y*ch)],fill=(110,120,140,255))
    o.convert('RGB').save(W+'ref/'+nome)
B={n:cells('bigfoot',n+'.png') for n in('Bullet1','Bullet2','Bullet3','Bullet1Light','Bullet3Light','Flame1','Flame3')}
K={n:cells('dragon',n+'.png') for n in('Bullet3','SSChild','Flame1','Flame3')}
N=Image.NEAREST
pad=lambda c,w,h:(lambda o:(o.paste(c,((w-c.size[0])//2,(h-c.size[1])//2)),o)[1])(Image.new('RGBA',(w,h)))
grade([pad(c,22,22) for c in[B['Bullet1'][0],B['Bullet2'][0],B['Bullet2'][5],B['Bullet3'][4],B['Bullet3'][3],B['Bullet3'][2],B['Bullet3'][1],B['Bullet3'][0]]],4,2,384,512,'b_tiros.png',16,N)
grade(B['Bullet1Light']+B['Bullet3Light'],5,2,307,512,'b_luzes.png',9)
grade([B['Flame1'][i] for i in(1,3,5,8,11,14)],3,2,512,512,'b_exp1.png')
grade([B['Flame3'][i] for i in(0,2,4,8,13,20)],3,2,512,512,'b_exp3.png')
grade([K['Bullet3'][i%5] for i in range(6)],3,2,512,512,'d_orbe.png',15,N)
grade([K['SSChild'][i] for i in(18,19,22,29,28,30)],3,2,512,512,'d_filho.png',10,N)
grade([K['Flame1'][i] for i in(2,5,8,12,18,25)],3,2,512,512,'d_exp1.png')
grade([K['Flame3'][i] for i in(1,6,12,17,22,26)],3,2,512,512,'d_exp3.png')
im=Image.open(R+'assets/xfs/weather/CrashTexture.png').convert('RGBA'); y=round(.615*256)
grade([im.crop((i*32,y,i*32+32,y+32)) for i in range(8)],4,2,384,512,'d_faiscas.png',11)

import json
from PIL import Image,ImageDraw
R=str(__import__('pathlib').Path(__file__).resolve().parents[6])+'/'; W=R+'.tools/mobile-hd-prova/'
BG=(200,215,230,255)
def load(k):
    m=json.load(open(R+f'assets/classic/mobiles/{k}/frames.json')); return m,Image.open(R+f'assets/classic/mobiles/{k}/CharacterSpritesheet.png').convert('RGBA')
def cell(m,im,i):
    w,h=m['cell']; return im.crop((i%20*w,i//20*h,i%20*w+w,i//20*h+h))
if __name__=='__main__':
    for k in ('dragon','bigfoot'):
        m,im=load(k); w,h=m['cell']
        print(k,m['cell'],m['origin'],m.get('contact_feet'),{p:(m['poses'][p],m['pose_durations'].get(p)) for p in ('idle','moving','charging_0','recoil_0','hurt','destroyed')})
        c=cell(m,im,m['poses']['idle'][0]); c=c.crop(c.getbbox()); s=900//max(c.size); x=Image.new('RGBA',(c.width*s+120,c.height*s+120),(255,255,255,255)); y=c.resize((c.width*s,c.height*s),Image.NEAREST); x.alpha_composite(y,(60,60)); x.convert('RGB').save(W+f'ref/{k}_idle.png')
        rows=('idle','moving','charging_0','recoil_0','hurt','destroyed'); z=3; n=9
        o=Image.new('RGBA',(n*w*z,len(rows)*(h*z+16)),BG); d=ImageDraw.Draw(o)
        for r,p in enumerate(rows):
            v=m['poses'][p]
            for j in range(n):
                i=v[min(len(v)-1,j*len(v)//n)]; q=cell(m,im,i).resize((w*z,h*z),Image.NEAREST); o.alpha_composite(q,(j*w*z,r*(h*z+16)+16)); d.text((j*w*z+3,r*(h*z+16)+2),f'{p} #{i}',fill='black')
        o.convert('RGB').save(W+f'ref/{k}_poses.png'); print(o.size)

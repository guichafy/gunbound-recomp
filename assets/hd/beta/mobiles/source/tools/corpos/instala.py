"""instala.py <mobile>...: grava a folha montada no projeto e os campos do corpo no catalogo"""
import hashlib,json,os,sys
import cv2
from comum import celulas
R='/Users/guichafy/Workspaces/gunbound-recomp/'; h=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest()
for k in sys.argv[1:]:
    a=f'assets/classic/mobiles/{k}/'; d=R+f'assets/hd/beta/mobiles/{k}/'; c=json.load(open(d+'catalog.json')); f=json.load(open(R+a+'frames.json')); w,hh=celulas(k)[1:3]
    n=cv2.imread(R+a+'CharacterSpritesheet.png',-1).shape[1::-1]; s=cv2.imread(f'out/{k}.png',-1); assert s.shape[1::-1]==(n[0]*3,n[1]*3),(s.shape,n)
    cv2.imwrite(d+'CharacterSpritesheet.png',s,[cv2.IMWRITE_PNG_COMPRESSION,9])
    from comum import pickle
    q,layouts=pickle.load(open(f'out/{k}_chaves.pkl','rb')); parts={}
    for x in ['m']+list(range(len(layouts))): parts[f'source/corpos/{k}_{x}.png']=h(f'../gen/c_{k}_{x}.png')
    assert c['kind']==k and c['frames_json']['sha256']==h(R+a+'frames.json')
    c.update(method='GPT Images key poses (Codex CLI) warped to each native frame, on the native grid',source=dict(file=a+'CharacterSpritesheet.png',sha256=h(R+a+'CharacterSpritesheet.png'),size=list(n)),parts=parts,key_frames=q[1:],sha256=h(d+'CharacterSpritesheet.png'),size=[n[0]*3,n[1]*3],cell=[w,hh],columns=n[0]//w,rows=n[1]//hh)
    if os.path.exists(f'out/{k}_luz.png'):
        i=f.get('hull_light') or f['sheets']['CharacterSpritesheetLight.png']; o=a+'CharacterSpritesheetLight.png'; ln=cv2.imread(R+o,-1).shape[1::-1]; l=cv2.imread(f'out/{k}_luz.png',-1); assert l.shape[1::-1]==(ln[0]*3,ln[1]*3)
        cv2.imwrite(d+'CharacterSpritesheetLight.png',l,[cv2.IMWRITE_PNG_COMPRESSION,9]); c['light']=dict(source=o,source_sha256=h(R+o),source_size=list(ln),size=[ln[0]*3,ln[1]*3],scale=3,cell=i['cell'],method='native light enlarged on the native grid'+(', cut by the stripes of the new body' if k=='grub' else ''),sha256=h(d+'CharacterSpritesheetLight.png'))
    json.dump(c,open(d+'catalog.json','w'),indent=2,ensure_ascii=False); open(d+'catalog.json','a').write('\n'); print(k,c['size'],c['columns'],c['rows'],len(q)-1)

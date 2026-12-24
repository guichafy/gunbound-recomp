"""chaves.py <mobile> [n]: escolhe poses-chave (alem do mestre) e monta as folhas de referencia 4x3"""
from ref import *
from mestre import FUNDO,VER,D
def solido(q,mini=14):
    """tira fumaca translucida e respingos: a IA desenha so o corpo e os objetos"""
    m=(q[...,3]>150).astype(np.uint8); n,l,st,_=cv2.connectedComponentsWithStats(m,connectivity=8); ok=np.isin(l,[i for i in range(1,n) if st[i,4]>=mini]); o=q.copy(); o[~ok]=0; return o
def fumaca(q): a=q[...,3]; return ((a>12)&(a<150)).sum()/max((a>=150).sum(),1)
def escolhe(k,n,c):
    t=pickle.load(open(f'out/{k}_cob.pkl','rb')); U,K,E=t if len(t)==3 else (t[0],t[0],t[1]); E=E+np.array([9. if fumaca(c[j])>.12 and j!=U[0] else 0. for j in K])[None]; ch=[0]; best=E[:,K.index(U[0])].copy()
    while len(ch)<n+1:
        g=np.maximum(best[:,None]-E,0); g=(g+2*np.maximum(best[:,None]-.12,0)*(g>0.02)*g).sum(0); j=int(np.argmax(g)); ch.append(K[j]); best=np.minimum(best,E[:,j])
    return [U[0]]+sorted(ch[1:]),best,U
def folha(k,q,c,arq,cols=4,lin=3,W=1536,H=1024):
    """todas as poses na mesma escala; devolve onde cada celula nativa caiu"""
    bx=[caixa(c[i]) for i in q]; cw,chh=W//cols,H//lin; fs=[min((cw-34)/(b[2]-b[0]),(chh-30)/(b[3]-b[1])) for b in bx]; f0=min(fs); im=np.zeros((H,W,3),np.uint8); im[:]=FUNDO.get(k,VER); L=[]
    for j,(i,b) in enumerate(zip(q,bx)):
        f=min(fs[j],f0*1.3)
        cx,cy=(b[0]+b[2])/2,(b[1]+b[3])/2; x,y=j%cols*cw,j//cols*chh; im[y:y+chh,x:x+cw]=amplia(c[i],cw,chh,f,FUNDO.get(k,VER),cx,cy); L.append((i,cx,cy,f))
    poe(arq,im); return L
NOTA=dict(
raon=["Notes: look closely at every cell: the head changes between cells: closed cap (a full colored ball crossed by one thin black line, NO white), a thin white slit, half white, or a big fully white ball with a black patch. Copy exactly the state of the same cell. The yellow torso can float above the red body on a thin black spring; brown broken wheel pieces can fly loose. In one state only a dark scorched red body with a black broken spring is left. Keep every loose piece where it is."]*7,
jd=["Notes: look closely at every cell: the head changes between cells: closed cap (a full colored ball crossed by one thin black line, NO white), a thin white slit, half white, or a big fully white ball with a black patch. Copy exactly the state of the same cell. The coil spring can be grey, white or bright cyan blue, and the ball red, pink or white. The magenta gem is always magenta. In some cells the spring is gone, or a dark blue toy box floats above the lid. In one state everything is dark and scorched. Keep the tilt exactly."]*7,
lightning=["Notes: look closely at every cell: the head changes between cells: closed cap (a full colored ball crossed by one thin black line, NO white), a thin white slit, half white, or a big fully white ball with a black patch. Copy exactly the state of the same cell. The two white prongs open, tilt, bend or break loose; the brown track can hang broken and wheels can fall off. In one state everything is a dark scorched wreck. The black and white split on each wheel is rotated differently in every cell. Keep every loose piece where it is."]*7,
aduka=["Notes: look closely at every cell: the head changes between cells: closed cap (a full colored ball crossed by one thin black line, NO white), a thin white slit, half white, or a big fully white ball with a black patch. Copy exactly the state of the same cell. The body bends, curls and lies down; count the legs of the same cell and keep each leg direction. In one state everything is darker and collapsed. Keep the antenna and both yellow claws exactly where they are."]*7,
boomer=['Notes: look closely at the red blade: its length, tilt and whether it is there at all change between cells; in some cells the blade is missing and only the brown post is left. The white face band and black visor line change between cells: keep them exactly as in the same cell.', 'Notes: THE HELMET IS SHUT in cells 1, 2, 3, 4, 5, 6, 7, 8, 11 and 12: the head is a plain round coral-red ball crossed only by ONE THIN BLACK LINE near its bottom, with a sliver of red below the line. There is NO white face and NO white band in those cells. Cell 9 is a dark scorched collapsed wreck. Only cell 10 shows a narrow white band. Keep the red blade length and tilt exactly as in the same cell.', 'Notes: look closely at the red blade: its length, tilt and whether it is there at all change between cells; in some cells the blade is missing and only the brown post is left. The white face band and black visor line change between cells: keep them exactly as in the same cell.', 'Notes: THE HELMET IS SHUT in ALL twelve cells: the head is a plain round coral-red ball crossed only by ONE THIN BLACK LINE near its bottom, with a sliver of red below the line. There is NO white face and NO white band anywhere in this image. Keep the red blade length and tilt exactly as in the same cell.'],
asate=['Notes: look closely at the head of every cell: the white eye band can be open, half closed or fully covered by the brown dome, exactly as in image 1. Keep the snout and nozzle length, and the color of the two small round gauges, exactly as in the same cell.']*4,
turtle=['Notes: look closely at the eye of every cell: open tall black eye, half closed eye or closed eyelid (a thin dark line) must be exactly as in image 1. Keep the cannon and the navy sight angle, and the color of the round lamp, exactly as in the same cell. A cell can show only the dark green shell.']*4,
knight=['Notes: look closely at the head angle, the horn direction, the legs and the tail of every cell: they must be exactly as in image 1. The dark eye slit and the face plate stay exactly as in the same cell.']*4,
trico=['Notes: in some frames the barrel opens into a wide red and yellow trumpet; in one the triceratops sits upright with closed eyes, without leaf and barrel. Keep each barrel exactly as shown.','Notes: one frame has a small striped bee flying at the left of the barrel. In the falling frames the legs hang and the tail is straight.'],
ice=['Notes: in one frame the mammoth lies with closed eye and the cannon parts float apart from the bowl. Keep each trunk direction exactly as shown.','Notes: in two frames the cannon opens into a wide orange-brown trumpet or a round bell; in one the trunk holds a tiny blue drop. Keep each trunk direction exactly as shown.'],
armor=['Notes: cell 2 is a scorched dark tilted wreck holding a small white flag on a pole; some cells show grey steel balls in the air, a small blue hand net at the left, or a tiny red bolt; in cell 10 the helmet is white with a dark eye; in cells 11 and 12 the thin grey exhaust pipe is longer and bent.','Notes: some cells show grey steel balls in the air or a tiny red bolt; the cannon can be short, turned up, or a longer grey tube with a red tip. The helmet visor band changes between cells.'])
if __name__=='__main__':
    n=int(sys.argv[2]) if len(sys.argv)>2 else 24; k=sys.argv[1]; m,w,h,c=celulas(k); q,b,U=escolhe(k,n,c); c=[solido(x) for x in c]; inv=[(p,min(v),max(v)) for p,v in (m.get('poses') or {}).items()]
    print(k,'media',b.mean().round(3),'p95',np.percentile(b,95).round(3),'max',b.max().round(2)); r=[]
    for s in range(0,n,12): r.append(folha(k,q[1+s:13+s],c,f'ref/{k}_{s//12}.png')); print([(i,[p for p,a,z in inv if a<=i<=z][:2]) for i in q[1+s:13+s]])
    fu=FUNDO.get(k,VER); cor='green #00FF00' if fu==VER else 'magenta #FF00FF'
    for s in range(len(r)): open(f'../gen/c_{k}_{s}.txt','w').write(f"""Use case: HD animation pose sheet of ONE mobile of a classic 2D game (Gunbound 2004 style).
Image 1 is the POSE and GEOMETRY reference: twelve original pixel frames, enlarged, 4 columns by 3 rows. Image 2 is the approved HD master of the same mobile: IDENTITY, colors, outline thickness, shading and finish.
Redraw the twelve frames of image 1 in the exact finish of image 2. Each cell keeps EXACTLY the pose, silhouette, tilt, proportions, position and size of the same cell of image 1: same head angle, same cannon angle and shape, same legs or wheels, same expression (open, half closed or closed eye, mouth), same extra objects. Do not make the cells alike: every small difference between frames matters. Do not add anything that image 1 does not show.
The mobile: {D[k]}. NO rider.
{NOTA.get(k,['',''])[s]}
Create ONE image 1536x1024, EXACTLY 4 columns by 3 rows of equal 384x341 cells, in the same reading order as image 1, nothing crossing cell borders, no grid lines.
Background: one perfectly flat solid pure {cor} everywhere (chroma key), no gradient, no shadow, no floor, no glow, no smoke, no text, no labels, no numbers.
""")
    pickle.dump((q,r),open(f'out/{k}_chaves.pkl','wb'))

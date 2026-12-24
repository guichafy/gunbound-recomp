"""referencia e pedido do desenho-mestre de cada mobile"""
from ref import *
MAG=(255,0,255); VER=(0,255,0)
FUNDO=dict(trico=MAG,ice=MAG,turtle=MAG,nak=MAG,asate=VER,grub=MAG,raon=VER)
D=dict(
armor="a small red armored tank robot: a round red-orange helmet dome with a light grey visor band and a thin grey rod pointing right; a stubby grey horn-shaped cannon pointing up-left; a bulky red-orange body whose lower front is a snout with three small black holes; a white vertical panel in the middle of the body; a small dark red box behind it with a thin grey exhaust pipe standing at the right; and ONE triangular dark maroon caterpillar track with chunky square treads around THREE white-grey round wheels with small dark hubs (one on top, two below)",
trico="a chubby baby triceratops with warm orange-tan skin, big round black eye with a white glint, two long white horns on the brow and a small white nose horn, a bony frill, short thick legs, small white tail spikes, a yellow patch on the hip and a brown leather belt with a round grey metal buckle; on its back lies a big glossy green leaf used as a saddle, with a curled stem at the right; from the leaf a short yellow curved neck holds a red paper-lantern-like round barrel with a darker red band and a yellow rim opening at its left",
ice="a chubby baby white woolly mammoth with shaggy light grey-white fur, a peach-skin face with a small dark angry eye, a cream ear, a short curled trunk with a white tusk, peach feet and a thin tail with a white tuft at the right; on its back a wide wooden bowl saddle with brown rims, decorated with light blue and cream pattern and big brown dots; at the front of the bowl a small cannon: white muzzle ring at the left, orange and peach barrel, bright blue block at its right, held by a thin brown-grey arm; on top of the cannon a small dark green rectangular antenna loop with lighter green inside")
if __name__=='__main__':
    for k in sys.argv[1:]:
        m,w,h,c=celulas(k); fu=FUNDO.get(k,VER); x0,y0,x1,y1=caixa(c[0]); f=870/max(x1-x0,y1-y0); poe(f'ref/{k}_m.png',amplia(c[0],1024,1024,f,fu,(x0+x1)/2,(y0+y1)/2)); cor='green #00FF00' if fu==VER else 'magenta #FF00FF'
        open(f'../gen/c_{k}_m.txt','w').write(f"""Use case: HD remaster of a classic 2D game sprite (Gunbound 2004 style).
Image 1 is the IDENTITY and GEOMETRY reference: the original pixel sprite, enlarged. Image 2 is a FINISH reference only (approved HD mobile of the same game): copy its thick clean dark outline, smooth cel-shaded volumes, soft glossy highlights, light from the upper left. Do NOT copy its object or colors.
Redraw EXACTLY the mobile of image 1 in HD, same pose, same silhouette, same proportions, same colors, facing LEFT, side view: {D[k]}. NO rider.
Keep the framing of image 1 exactly: every part at the same place and size on the canvas as in image 1. One mobile only. Do not redesign, do not add parts.
Background: one perfectly flat solid pure {cor} everywhere (chroma key), no gradient, no shadow, no floor, no glow, no text, no labels. Square image.
""")

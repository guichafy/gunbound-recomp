"""luzpar.py <nak|grub> <saida> q1,q2,.. [zoom]: nativo e novo com a luz do casco somada, como no jogo"""
from comum import *; from luz import info
k,s,q=sys.argv[1],sys.argv[2],[int(x) for x in sys.argv[3].split(',')]; Z=int(sys.argv[4]) if len(sys.argv)>4 else 3
m,w,h,C=celulas(k,True); i=info(k,m); lw,lh=map(int,i['cell']); n=int(i['columns']); rd=lambda p:cv2.cvtColor(cv2.imread(p,-1),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255
B=[rd(A+k+'/CharacterSpritesheet.png'),rd(f'out/{k}.png')]; L=[rd(A+k+'/CharacterSpritesheetLight.png'),rd(f'out/{k}_luz.png')]; dx,dy=[int(i['origin'][a]-m['origin'][a]) for a in(0,1)]; o=[]
for f in q:
    e=[]
    for d,b,l in((1,B[0],L[0]),(3,B[1],L[1])):
        F=np.zeros((lh*d,lw*d,3),np.float32)+np.float32([72,95,132])/255; c=b[f//20*h*d:(f//20+1)*h*d,f%20*w*d:(f%20+1)*w*d]; y0,x0=max(0,dy*d),max(0,dx*d); c=c[max(0,-dy*d):,max(0,-dx*d):][:lh*d-y0,:lw*d-x0]; F[y0:y0+c.shape[0],x0:x0+c.shape[1]]=c[...,:3]*c[...,3:]+F[y0:y0+c.shape[0],x0:x0+c.shape[1]]*(1-c[...,3:])
        if f<i['frames']: t=l[f//n*lh*d:(f//n+1)*lh*d,f%n*lw*d:(f%n+1)*lw*d]; F=F+t[...,:3]*t[...,3:]
        F=(F.clip(0,1)*255).astype(np.uint8); e.append(cv2.resize(F,(lw*Z,lh*Z),interpolation=cv2.INTER_NEAREST if d==1 else cv2.INTER_AREA if Z<3 else cv2.INTER_CUBIC)[28*Z:])
    e=np.vstack(e); cv2.putText(e,str(f),(2,14),0,.45,(255,255,255)); o.append(np.pad(e,((0,4),(0,3),(0,0))))
K=min(len(o),max(2,2200//(lw*Z))); o+=[o[0]*0]*(-len(o)%K); cv2.imwrite(s,cv2.cvtColor(np.vstack([np.hstack(o[j:j+K]) for j in range(0,len(o),K)]),4))

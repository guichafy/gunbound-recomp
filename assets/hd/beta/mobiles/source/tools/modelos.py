from rig import *
def ramp(img,p,n,width):
    """Some com o contorno na ponta da junta: alpha cai alem do ponto p, na direcao n (texel)."""
    h,w=img.shape[:2]; X,Y=np.meshgrid(np.arange(w),np.arange(h)); n=np.array(n,float)/np.hypot(*n)
    d=(X-p[0])*n[0]+(Y-p[1])*n[1]; k=1-np.clip(d/width+.5,0,1); return (img*k[...,None]).astype(np.float32)
def master_xy(M,k,vx,vy):
    """ponto na vista 500px do mestre -> pixel nativo"""
    a=M.native(0)[...,3]>0; ys,xs=np.where(a); bw,bh=xs.max()+1-xs.min(),ys.max()+1-ys.min(); s=900//max(bw,bh); f=(bw*s+120)/500.
    return np.array([(vx*f-60)/s+xs.min(),(vy*f-60)/s+ys.min()])
def dragon():
    M=Mobile('dragon'); b=cells(W+'gen/dragon_body.png'); hs=cells(W+'gen/dragon_heads.png')
    necks=[(262,315),(262,315),(225,305),(238,315),(192,328),(255,340)]; dirs=[(.05,1),(.05,1),(.05,1),(.1,1),(.1,1),(.35,1)]
    if os.path.exists(W+'gen/dragon_heads2.png') and os.path.exists(W+'gen/heads2.json'):
        J=json.load(open(W+'gen/heads2.json')); hs+=cells(W+'gen/dragon_heads2.png'); necks+=[tuple(x) for x in J['necks']]; dirs+=[tuple(x) for x in J['dirs']]
    def lid(dst,cx,cy,k,ang):
        # palpebra fechada (cabeca 2) sobre outra expressao
        src=hs[1]; S=np.zeros_like(src); yy,xx=np.mgrid[:src.shape[0],:src.shape[1]]; e=((xx-163)/72.)**2+((yy-113)/71.)**2; S=src*np.clip((1.0-e)*14,0,1)[...,None].astype(np.float32)
        m=cv2.getRotationMatrix2D((163,113),ang,k); m[:,2]+=[cx-163,cy-113]; L=cv2.warpAffine(S,m,(dst.shape[1],dst.shape[0])); return L+dst*(1-L[...,3:])
    hs+=[lid(hs[6],137,152,.98,28),lid(hs[11],165,100,1.,0)]; necks+=[necks[6],necks[11]]; dirs+=[dirs[6],dirs[11]]
    cuts=[((190,287),(316,258)),((192,287),(318,258)),((133,272),(306,262)),((170,278),(302,250)),((118,266),(266,276)),((196,312),(322,272)),((203,296),(320,262)),((184,303),(314,268)),((174,290),(306,258)),((183,282),(312,255)),((182,285),(314,258)),((182,285),(314,258))]
    cuts+=[cuts[6],cuts[11]]
    def seam(q,raw,F,B,side):
        F,B=np.array(F,float),np.array(B,float); d=(B-F)/np.hypot(*(B-F)); n=np.array([-d[1],d[0]])*side # n aponta para a outra peca
        t=np.arange(-28,np.hypot(*(B-F))+28,.5); P=F+t[:,None]*d; prof=cv2.remap(raw,P[None,:,0].astype(np.float32),P[None,:,1].astype(np.float32),cv2.INTER_LINEAR)[0]
        on=np.where(prof[:,3]>.5)[0]; mid=len(t)//2; a=mid
        while a>0 and prof[a-1,3]>.5: a-=1
        b=mid
        while b<len(t)-1 and prof[b+1,3]>.5: b+=1
        a=max(0,a-2); b=min(len(t)-1,b+2); q.F,q.B=P[a],P[b]; q.prof=cv2.resize(prof[a:b+1][None],(160,1),interpolation=cv2.INTER_AREA)[0]
        q.n=n; c=ramp(raw,(q.F+q.B)/2+n*3,n,5); yy,xx=np.mgrid[:raw.shape[0],:raw.shape[1]]; tt=(xx-q.F[0])*d[0]+(yy-q.F[1])*d[1]; Lw=np.hypot(*(q.B-q.F))
        inside=np.clip((tt+3)/3,0,1)*np.clip((Lw+3-tt)/3,0,1) if side>0 else np.ones_like(tt); inside=inside[...,None].astype(np.float32); q.clean=raw*(1-inside)+c*inside
        if side>0: # sobra do toco fora da largura do corte (curva da nuca)
            m=((q.clean[...,3]>.4)).astype(np.uint8); k,lab,stt,_=cv2.connectedComponentsWithStats(m); big=1+int(np.argmax(stt[1:,4])); keep=cv2.dilate((lab==big).astype(np.uint8),np.ones((3,3),np.uint8)); q.clean=(q.clean*keep[...,None]).astype(np.float32)
    heads=[Part(f'head{i}',ramp(h,(n[0],n[1]+6),d,16),10.8,n) for i,(h,n,d) in enumerate(zip(hs,necks,dirs))]
    torso=Part('torso',ramp(b[0],(70,52),(-.25,-1),14),14.8,(205,255),flex=.16,bend='v')
    sit=Part('sit',ramp(b[5],(82,52),(-.25,-1),14),12.5,(155,235),flex=.10,bend='v')
    for q,raw,c in zip(heads,hs,cuts): seam(q,raw,*c,1)
    seam(torso,b[0],(14,128),(158,84),-1); seam(sit,b[5],(34,128),(150,86),-1)
    tail=Part('tail',b[1],15.,(45,85),bend=True,flex=.12); leg=Part('leg',b[2],13.3,(95,110),flex=.10)
    wu=Part('wing_up',b[3],18.5,(32,195),flex=.5); wd=Part('wing_down',b[4],18.5,(35,100),flex=.5)
    v=lambda x,y:master_xy(M,'dragon',x,y)
    # slot: (nome, variantes, junta: slot-pai, peso, inicio, angulo max)
    A=dict(order=['wing','tail','torso','leg','head'],slots=dict(
        torso=([torso],None,0,v(272,320)), tail=([tail],'torso',6,v(330,300)), leg=([leg],'torso',6,v(272,320)),
        wing=([wu,wd],'torso',4,v(268,195)), head=(heads,'torso',5,v(187,213))))
    B=dict(order=['wing','torso','head'],slots=dict(torso=([sit],None,0,np.array([44.,56.])),wing=([wu,wd],'torso',3,np.array([47.,44.])),head=([heads[5]],'torso',5,np.array([43.,42.]))))
    C=dict(order=['wing','tail','leg2','torso','leg','head'],slots=dict(A['slots'])); C['slots']['leg2']=([leg],'torso',2.5,v(300,322))
    return M,dict(A=A,B=B,C=C),0
def bigfoot():
    M=Mobile('bigfoot'); b=cells(W+'gen/bigfoot_parts.png')
    g=b[1].copy(); r=(g[...,0]>g[...,1]*1.6)&(np.arange(g.shape[1])[None,:]>400); t=g[r].copy(); g[r]=np.stack([t[:,1]*.6,t[:,0]*.62,t[:,2]*.6,t[:,3]],-1)
    wf=Wheel('tire',b[0],15.1,(178,173),flex=.06); wr=Wheel('tire',b[0],15.1,(178,173),flex=.06)
    ch=Part('chassis',b[1],18.4,(230,120),flex=.12); cg=Part('chassis_green',g,18.4,(230,120),flex=.12)
    e=cells(W+'gen/bigfoot_eye.png'); eyes=[Part(f'eye{i}',e[i],23.,(133,132),flex=.08) for i in range(3)]; struts=Part('struts',e[3],21.,(60,25),flex=.12); la=Part('launcher',b[3],24.,(262,170),flex=.08); lid=Part('lid',b[4],22.,(125,22),flex=.08)
    wreck=Part('wreck',e[4],9.3,(228,230),flex=.1)
    v=lambda x,y:master_xy(M,'bigfoot',x,y)
    A=dict(order=['struts','eye','chassis','launcher','lid','rear','front'],slots=dict(
        chassis=([ch,cg],None,0,v(310,235)),front=([wf],'chassis',.6,v(151,327)),rear=([wr],'chassis',.6,v(352,327)),
        eye=(eyes,'chassis',1.2,v(125,205)),struts=([struts],'chassis',.8,v(172,128)),launcher=([la],'struts',3.,v(172,118)),lid=([lid],'launcher',5,v(78,32))))
    return M,dict(A=A,B=dict(order=['wreck'],slots=dict(wreck=([wreck],None,0,np.array([55.,48.]))))),0

HEADS=dict(idle=(0,1),moving=(0,1),idle_low=(6,12),moving_low=(6,12),charging_0=(2,),charging_1=(2,),charging_2=(7,),recoil_0=(2,3),recoil_1=(2,8),recoil_2=(2,3),hurt=(0,4),shock=(0,4),hurt_2=(9,),falling=(11,13),unable=(10,),using_item=(0,8))
def allowed(M,i):
    o=set()
    for p,h in HEADS.items():
        if i in M.m['poses'][p]: o|=set(h)
    for p,n in (('hurt',5),('shock',5)):
        v=M.m['poses'][p]
        if i in v: o={0} if v.index(i)<n else {4}
    return sorted(o) or list(range(14))

from vetor import *
def semlinha(c):
    a=np.array(c)
    if (a[-1]==(255,255,255,68)).all(1).mean()>.9: a[-1]=0
    return Image.fromarray(a)
if __name__=='__main__':
    S='/private/tmp/claude-501/s/753273170466/scratchpad/'
    M=np.stack([pm(semlinha(c)) for c in cells('mage','SSFlame.png')]); print(M.shape)
    st=M.min(0); print('estatico',st.max((0,1))); late=M[14:]; med=np.median(late,0)
    L=np.stack([pm(semlinha(c)) for c in cells('lightning','SSFlame.png')])
    J=L[8:17].min(0)
    # simetria da roda do mage
    g=st[...,3];
    for nm,q in(('rot90',np.rot90(g)),('esp-h',g[:,::-1]),('esp-v',g[::-1])): print(nm,[(dx,dy,round(float((np.roll(q,(dy,dx),(0,1))*g).sum()/((q*q).sum()*(g*g).sum())**.5),4)) for dx in(-1,0,1) for dy in(-1,0,1)])
    f=lambda p:Image.fromarray(((p[...,:3]+(1-p[...,3:])*np.array([.08,.09,.12])).clip(0,1)*255).astype(np.uint8)).resize((940,940),3)
    o=Image.new('RGB',(1880,1880)); o.paste(f(st),(0,0)); o.paste(f(med-st*.0),(940,0)); o.paste(f(J),(0,940)); o.paste(f(np.dstack([M[20][...,:3]-st[...,:3],np.zeros((256,256))]).clip(0,1)),(940,940)); o.save(S+'ssdec.png')

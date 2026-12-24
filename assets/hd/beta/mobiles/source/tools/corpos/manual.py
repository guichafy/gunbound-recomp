"""manual.py <mobile> <fl> q1,...,q12 "<nota>": folha extra com poses escolhidas olhando o resultado"""
from comum import *
from chaves import folha,NOTA,solido
k,fl,qs,nota=sys.argv[1],int(sys.argv[2]),list(map(int,sys.argv[3].split(','))),sys.argv[4]; assert len(qs)==12
Q,R_=pickle.load(open(f'out/{k}_chaves.pkl','rb')); Q,R_=Q[:1+12*fl],R_[:fl]; C=celulas(k)[3]
r=folha(k,qs,[solido(x,24) for x in C],f'ref/{k}_{fl}.png'); pickle.dump((Q+qs,R_+[r]),open(f'out/{k}_chaves.pkl','wb'))
t=open(f'../gen/c_{k}_1.txt').read(); assert NOTA[k][1] in t; open(f'../gen/c_{k}_{fl}.txt','w').write(t.replace(NOTA[k][1],nota))

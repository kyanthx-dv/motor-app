"""Os sons prontos que um jogo pode usar (uso: sons_jogo.py PASTA; pede numpy e scipy). Feitos por contas: sao nossos e livres."""
import numpy as np, sys, wave
from scipy.signal import butter, sosfilt
R=22050; rng=np.random.default_rng(5)
T=lambda d: np.arange(int(R*d))/R
def filtro(y,a,b): return sosfilt(butter(2,[a,b],'band',fs=R,output='sos'),y)
def onda(f,d,forma='sen',k=8,ataque=.004):
    x=T(d); f=np.broadcast_to(f(x) if callable(f) else float(f),x.shape); p=np.cumsum(f)/R
    y={'sen':np.sin(2*np.pi*p),'quad':np.tanh(3*np.sin(2*np.pi*p)),'tri':2/np.pi*np.arcsin(np.sin(2*np.pi*p))}[forma]
    return y*np.minimum(1,x/ataque)*np.exp(-x*k)
def chia(d,a,b,k,ataque=.002): x=T(d); return filtro(rng.normal(size=len(x)),a,b)*np.minimum(1,x/ataque)*np.exp(-x*k)
def junta(*l):
    z=np.zeros(max(int(o*R)+len(y) for o,y in l))
    for o,y in l: z[int(o*R):int(o*R)+len(y)]+=y
    return z
notas=lambda fs,passo,d,forma='tri',k=7: junta(*[(i*passo,onda(f,d,forma,k)) for i,f in enumerate(fs)])
S={
 'moeda':   notas([988,1319],.07,.32,'quad',9)*.6,
 'pulo':    onda(lambda x:260+520*(x/.18)**.7,.18,'tri',9),
 'dano':    junta((0,onda(lambda x:300*np.exp(-x*9)+70,.26,'quad',11)*.7),(0,chia(.14,300,2500,26)*1.2)),
 'explosao':junta((0,chia(.9,40,900,5)*3),(0,onda(lambda x:110*np.exp(-x*5)+32,.7,'sen',5)),(0,chia(.1,1000,6000,40))),
 'tiro':    junta((0,onda(lambda x:1400*np.exp(-x*17)+160,.2,'quad',14)*.7),(0,chia(.05,1500,8000,60)*.6)),
 'espada':  chia(.22,1800,7000,13,.05)*2,
 'clique':  junta((0,onda(900,.05,'tri',70)),(0,chia(.012,2000,7000,300)*.5)),
 'porta':   junta((0,onda(lambda x:150+30*np.sin(2*np.pi*13*x),.3,'quad',5)*.25),(.28,onda(85,.22,'sen',17)),(.28,chia(.08,200,1500,40))),
 'passo':   junta((0,onda(95,.09,'sen',38)),(0,chia(.06,250,1600,60)*.9)),
 'poder':   notas([523,659,784,1047,1319],.065,.3,'tri',8),
 'vida':    notas([659,880,1109],.09,.4,'sen',6),
 'vitoria': junta((0,notas([523,659,784],.13,.3,'quad',7)*.5),(.39,junta(*[(0,onda(f,.9,'tri',3)*.5) for f in (523,659,784,1047)]))),
 'derrota': junta(*[(i*.2,onda(f,.5,'tri',5)) for i,f in enumerate([440,415,370])],(.6,onda(lambda x:311-25*x+6*np.sin(2*np.pi*6*x),.9,'tri',3))),
 'erro':    notas([196,156],.11,.22,'quad',9)*.6,
 'magia':   junta((0,notas([1568,1976,2349,2637],.05,.5,'sen',6)*.6),(0,chia(.5,4000,9000,7,.1)*.3)),
 'agua':    junta(*[(o,onda(lambda x,f=f:f*(1+3*x),.13,'sen',22)) for o,f in ((0,420),(.08,610),(.15,500))]),
}
for n,y in S.items():
    b=int(R*.015); y=y.copy(); y[-b:]*=np.linspace(1,0,b); y=y/np.abs(y).max()*.7
    w=wave.open(f'{sys.argv[1]}/{n}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes()); w.close()
print(len(S))

import numpy as np, wave
R=44100; rng=np.random.default_rng(7)
def t(d): return np.arange(int(R*d))/R
def madeira(f,d=.11,brilho=.35,am=1.):      # corpo de madeira: modos que nao sao multiplos certos
    x=t(d); y=sum(a*np.sin(2*np.pi*f*m*x)*np.exp(-x*k) for m,a,k in((1,1,42),(2.76,brilho,75),(5.4,brilho*.45,130)))
    n=rng.normal(size=len(x)); n=np.convolve(n,np.ones(6)/6,'same')*np.exp(-x*420)*.55
    return am*(y+n)
def desliza(f0,f1,d,k): 
    x=t(d); f=f0*(f1/f0)**(x/d); return np.sin(2*np.pi*np.cumsum(f)/R)*np.exp(-x*k)
def junta(*l):
    n=max(int(o*R)+len(y) for o,y in l); z=np.zeros(n)
    for o,y in l: z[int(o*R):int(o*R)+len(y)]+=y
    return z
def grava(n,y,pico):
    y=y.copy(); a=int(R*.0015); y[:a]*=np.linspace(0,1,a); b=int(R*.012); y[-b:]*=np.linspace(1,0,b)
    y=np.tanh(y/np.abs(y).max()*1.15); y=y/np.abs(y).max()*pico
    w=wave.open(n+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes()); w.close(); return y
S={}
S['pegar']=grava('pegar',desliza(420,640,.055,55)+.25*madeira(900,.055,.2),.30)
for i,f in enumerate((262,277,294),1): S[f'encaixar{i}']=grava(f'encaixar{i}',junta((0,madeira(f)),(0,.7*desliza(150,85,.09,38)),(.028,.32*madeira(f*2.02,.06))),.62)
S['pilula']=grava('pilula',junta((0,madeira(660,.07,.25)),(.032,.55*madeira(990,.08,.2))),.42)
x=t(.17); ar=np.convolve(rng.normal(size=len(x)),np.ones(14)/14,'same')*np.sin(np.pi*np.minimum(x/.17,1))**2*np.exp(-x*9)
S['apagar']=grava('apagar',junta((0,desliza(420,120,.15,17)),(0,1.5*ar),(.115,.35*madeira(170,.07))),.45)
S['ligar']=grava('ligar',junta((0,madeira(523,.06,.2)),(.045,.8*madeira(784,.09,.2))),.36)
S['desligar']=grava('desligar',junta((0,madeira(659,.06,.2)),(.045,.8*madeira(440,.09,.2))),.32)
z=np.zeros(int(R*.25)); L=[]
for k in ('pegar','encaixar1','pegar','encaixar2','pegar','encaixar3','pegar','pilula','pegar','apagar','ligar','desligar'): L+= [S[k],z if k!='pegar' else np.zeros(int(R*.32)),z if k!='pegar' else z[:0]]
grava('demo',np.concatenate(L)/.62,.62)

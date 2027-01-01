"""Os sons do editor (uso: sons.py PASTA; pede numpy e scipy). Tres jeitos: macio, estalo e gota. Baixos, curtos e sem agudo forte, para muitas horas.
O encaixe tem cinco notas que sobem (pentatonica): quem encaixa seguido ouve uma escala, nunca um erro."""
import numpy as np, wave, sys
from scipy.signal import butter, sosfilt
R=44100; rng=np.random.default_rng(11)
t=lambda d: np.arange(int(R*d))/R
def lp(y,f,o=2): return sosfilt(butter(o,f,'low',fs=R,output='sos'),y)
def bp(y,a,b): return sosfilt(butter(2,[a,b],'band',fs=R,output='sos'),y)
def sobe(x,ms): return 1-np.exp(-x*1000/ms)                       # ataque arredondado, sem estalo
def nota(f,d,k,ms=1.2,h=((1,1),)): x=t(d); return sobe(x,ms)*sum(a*np.sin(2*np.pi*f*m*x)*np.exp(-x*k*m**.7) for m,a in h)
def cai(f0,f1,d,k,ms=1.2): x=t(d); f=f1+(f0-f1)*np.exp(-x*55); return sobe(x,ms)*np.sin(2*np.pi*np.cumsum(f)/R)*np.exp(-x*k)
def sopro(d,a,b,k,ms=.5): x=t(d); return sobe(x,ms)*bp(rng.normal(size=len(x)),a,b)*np.exp(-x*k)
def junta(*l):
    n=max(int(o*R)+len(y) for o,y in l); z=np.zeros(n)
    for o,y in l: z[int(o*R):int(o*R)+len(y)]+=y
    return z
def forca(y):                                                     # volume que se ouve, nos 50 ms mais fortes
    q=np.convolve(bp(y,350,6000)**2,np.ones(2205)/2205,'same'); return np.sqrt(q.max())
def grava(n,y,alvo):
    b=int(R*.02); y=y.copy(); y[-b:]*=np.linspace(1,0,b)**2; y=y/forca(y)*alvo*2.6; y*=min(1,.9/np.abs(y).max())  # a app toca-os a 36% quando o volume esta a meio
    w=wave.open(n+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes()); w.close(); return y
PENTA=[2**(s/12) for s in (0,2,4,7,9)]
def jeito(nome):
    S={}
    for i,r in enumerate(PENTA,1):
        if nome=='macio':   y=junta((0,.9*cai(190,95,.12,34)),(.004,.85*nota(415*r,.15,32,2.5,((1,1),(2.01,.2)))),(0,.5*sopro(.02,500,1800,260)))
        elif nome=='estalo':y=junta((0,.55*sopro(.012,1400,3600,520,.2)),(.016,.9*sopro(.03,700,2200,210,.3)),(.016,.8*cai(300,140,.07,60,.8)),(.018,.34*nota(440*r,.10,46,1.5)))
        else:               x=t(.11); f=300*r*(1+1.15*(x/.11)**.7); y=junta((0,sobe(x,2)*np.sin(2*np.pi*np.cumsum(f)/R)*np.exp(-x*36)),(0,.45*cai(150,90,.08,50)))
        S[f'encaixar{i}']=lp(y,5200),.05
    if nome=='macio':
        S['pegar']=lp(junta((0,nota(247,.07,55,3)),(0,.35*sopro(.02,500,1500,240))),4000),.026
        S['pilula']=lp(junta((0,nota(440,.09,48,2,((1,1),(2,.2)))),(0,.3*cai(200,120,.05,70))),4500),.04
        S['apagar']=lp(junta((0,cai(420,210,.15,24,3)),(0,.7*sopro(.12,300,1100,26,8))),3000),.046
        S['ligar']=lp(junta((0,nota(330,.08,45,2)),(.055,nota(440,.12,36,2))),4000),.036
        S['desligar']=lp(junta((0,nota(392,.08,45,2)),(.055,nota(294,.12,36,2))),4000),.034
    elif nome=='estalo':
        S['pegar']=lp(junta((0,sopro(.014,900,2600,420,.2)),(0,.5*cai(420,260,.04,90))),5000),.024
        S['pilula']=lp(junta((0,sopro(.018,1100,3000,330,.2)),(.006,.5*nota(587,.06,70))),5200),.038
        S['apagar']=lp(junta((0,.8*sopro(.02,700,2200,260,.3)),(.05,.9*sopro(.03,400,1400,170,.4)),(.05,.6*cai(330,190,.08,50))),4500),.046
        S['ligar']=lp(junta((0,sopro(.014,900,2400,400,.2)),(.04,sopro(.016,1400,3200,360,.2))),5200),.032
        S['desligar']=lp(junta((0,sopro(.014,1400,3200,400,.2)),(.04,sopro(.02,700,1800,300,.2))),5200),.03
    else:
        g=lambda f,d,k: (lambda x: sobe(x,2)*np.sin(2*np.pi*np.cumsum(f*(1+.8*x/d))/R)*np.exp(-x*k))(t(d))
        S['pegar']=lp(g(420,.05,60),4500),.024
        S['pilula']=lp(g(560,.07,48),4800),.036
        x=t(.16); S['apagar']=lp(sobe(x,3)*np.sin(2*np.pi*np.cumsum(480*(1-.62*(x/.16)**.6))/R)*np.exp(-x*19),4000),.046
        S['ligar']=lp(junta((0,g(330,.06,50)),(.06,g(480,.08,42))),4500),.034
        S['desligar']=lp(junta((0,g(480,.06,50)),(.06,g(300,.08,42))),4500),.032
    return S
if __name__=='__main__':
    for j in ('macio','estalo','gota'):
        for k,(y,a) in jeito(j).items():
            z=grava(f'{sys.argv[1]}/{j}_{k}',y,a)
            if k in('pegar','encaixar1','encaixar5','apagar'):
                F=np.abs(np.fft.rfft(z,8192*4))**2; q=np.fft.rfftfreq(8192*4,1/R); print(j,k,f'{len(z)/R*1000:.0f}ms pico {np.abs(z).max():.2f} forca {forca(z):.3f} centro {(F*q).sum()/F.sum():.0f}Hz')

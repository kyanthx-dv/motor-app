"""Desenha a paisagem da Veyra (vetor) e grava assets/paisagem.json. Medidas: a altura da tela vale 1000."""
import json, math, random, sys
W = 1800
R = random.Random(11)
f = lambda v: ('%.1f' % v).rstrip('0').rstrip('.')
P = lambda x, y: f(x) + ' ' + f(y)

def redondo(pts, r, fechado=True):
    """Linha com os cantos arredondados."""
    n = len(pts); out = []
    for i in range(n):
        a, b, c = pts[i-1], pts[i], pts[(i+1) % n]
        if not fechado and i in (0, n-1):
            out.append(('M' if i == 0 else 'L') + P(*b)); continue
        da, dc = math.dist(a, b), math.dist(b, c)
        ka, kc = min(r, da*.45)/(da or 1), min(r, dc*.45)/(dc or 1)
        p = (b[0]+(a[0]-b[0])*ka, b[1]+(a[1]-b[1])*ka); q = (b[0]+(c[0]-b[0])*kc, b[1]+(c[1]-b[1])*kc)
        out.append(('L' if out else 'M') + P(*p) + 'Q' + P(*b) + ' ' + P(*q))
    return ''.join(out) + ('Z' if fechado else '')

def circulo(x, y, rx, ry=None):
    ry = ry or rx; k = .5523
    return (f"M{P(x-rx,y)}C{P(x-rx,y-ry*k)} {P(x-rx*k,y-ry)} {P(x,y-ry)}C{P(x+rx*k,y-ry)} {P(x+rx,y-ry*k)} {P(x+rx,y)}"
            f"C{P(x+rx,y+ry*k)} {P(x+rx*k,y+ry)} {P(x,y+ry)}C{P(x-rx*k,y+ry)} {P(x-rx,y+ry*k)} {P(x-rx,y)}Z")

camadas = []
class Camada:
    def __init__(s, vel): s.d = dict(v=vel, p=[]); camadas.append(s.d)
    def __call__(s, cor, d, ate=None, y=None):
        """cor: nome na paleta. ate + y=(y1,y2): degrade vertical ate outra cor."""
        s.d['p'].append([cor, d] if ate is None else [cor, d, ate, *y])

lerp = lambda a, b, t: (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t)

# --- nuvens: bolas juntas com a base reta e uma sombra leve por baixo
c = Camada(7)
for x, y, s in [(130, 165, .95), (520, 300, .6), (840, 120, .8), (1080, 330, .5), (1420, 270, 1.05), (1730, 90, .5)]:
    bolas = [(-92, -14, 34), (-48, -36, 46), (8, -52, 58), (62, -30, 44), (102, -12, 30)]
    corpo = ''.join(circulo(x+a*s, y+b*s, r*s) for a, b, r in bolas) + redondo([(x-128*s, y-24*s), (x+132*s, y-24*s), (x+132*s, y+20*s), (x-128*s, y+20*s)], 22*s)
    c('nuvem', corpo, 'nuvem2', (y-110*s, y+20*s))
    c('nuvemLuz', ''.join(circulo(x+(a-6)*s, y+(b-9)*s, r*.72*s) for a, b, r in bolas[1:4]))

# --- montanhas
def montanha(c, x, topo, base, e, d, luz, sombra, neve):
    p = (x, topo)
    def lado(larg, sinal, n=5):
        pts = []
        for i in range(1, n+1):
            t = i/n; q = lerp(p, (x+sinal*larg, base), t)
            pts.append((q[0]+R.uniform(-1, 1)*larg*.035, q[1]+(R.uniform(-1, 1)*9 if i < n else 0)))
        return pts
    E_, D_ = lado(e, -1), lado(d, 1)
    meio = [(x+(R.uniform(-.09, .16)*d*(i/5)+(i % 2)*16-4), topo+(base-topo)*i/5) for i in range(1, 6)]
    c(sombra, redondo([p]+D_+[(x-10, base)]+[(m[0]-14, m[1]) for m in meio[::-1][1:]], 9), sombra+'B', (topo, base))
    c(luz, redondo([p]+meio+E_[::-1], 9), luz+'B', (topo, base))
    if neve:
        t = .27; pe, pd = lerp(p, E_[1], t*2.4), lerp(p, D_[1], t*2.4); pm = lerp(p, meio[1], t*2.9)
        h = base-topo
        c('neve', redondo([p, pm, lerp(pm, pe, .3+.0)[0:1]+(lerp(pm, pe, .3)[1]-h*.045,), (lerp(pm, pe, .55)[0], lerp(pm, pe, .55)[1]+h*.035), (lerp(pm, pe, .78)[0], lerp(pm, pe, .78)[1]-h*.04), pe], 6))
        c('neve2', redondo([p, pd, (lerp(pd, pm, .25)[0], lerp(pd, pm, .25)[1]-h*.04), (lerp(pd, pm, .5)[0], lerp(pd, pm, .5)[1]+h*.04), (lerp(pd, pm, .75)[0], lerp(pd, pm, .75)[1]-h*.035), pm], 6))

c = Camada(9)
for x, t, e, d in [(30, 600, 210, 230), (420, 565, 250, 230), (980, 590, 230, 250), (1390, 555, 260, 240)]: montanha(c, x, t, 800, e, d, 'longeL', 'longeS', False)
for x, t, e, d in [(215, 505, 285, 300), (720, 462, 330, 320), (1190, 520, 270, 290), (1620, 478, 310, 300)]: montanha(c, x, t, 820, e, d, 'montL', 'montS', True)

# --- colinas: curvas que se repetem certinho
def colina(c, y, amps, cor, cor2, prof=200, passo=30):
    alt = lambda x: y + sum(a*math.sin(2*math.pi*n*x/W+fz) for a, n, fz in amps)
    pts = [(x, alt(x)) for x in range(0, W+passo+1, passo)]
    d = 'M'+P(*pts[0])
    for i in range(1, len(pts)-1):
        m = lerp(pts[i], pts[i+1], .5); d += 'Q'+P(*pts[i])+' '+P(*m)
    d += 'L'+P(W+2, alt(W+2))+'L'+P(W+2, y+prof)+'L'+P(0, y+prof)+'Z'
    c(cor, d, cor2, (y-40, y+prof*.7)); return alt
c = Camada(17); colina(c, 748, [(26, 2, .4), (13, 5, 1.1)], 'colA', 'colA2')
c = Camada(26); alt = colina(c, 792, [(20, 3, 2.2), (9, 7, .3)], 'colB', 'colB2')

# --- pinheiros
def pinheiro(c, x, y, h, w, cor, luz, tronco):
    n = 4; e = []; c(tronco, redondo([(x-w*.05, y-h*.16), (x+w*.05, y-h*.16), (x+w*.06, y+4), (x-w*.06, y+4)], 2))
    topo = y-h
    def meio(s, k):
        d = ''
        for i in range(n):
            t1 = (i+1)/n; yy = topo+h*.9*t1; lw = w*.5*(.30+.70*t1)*k
            ya = topo+h*.9*i/n if i else topo
            x0 = w*.5*(.30+.70*i/n)*k*.42 if i else 0
            d += ('L'+P(x+s*x0, ya-h*.015) if i else '')+'Q'+P(x+s*(x0+(lw-x0)*.42), yy-h*.075)+' '+P(x+s*lw, yy)
        return d
    fundo = topo+h*.9
    esq = 'M'+P(x, topo)+meio(-1, 1)+'Q'+P(x-w*.2, fundo+h*.035)+' '+P(x, fundo+h*.03)+'Z'
    dire = 'M'+P(x, topo)+meio(1, 1)+'Q'+P(x+w*.2, fundo+h*.035)+' '+P(x-w*.03, fundo+h*.03)+'Z'
    c(cor, dire); c(luz, esq)

c = Camada(44); xs = []; x = 0
while x < W-16: xs.append(x); x += R.uniform(24, 46)
for i, x in enumerate(xs):
    if i % 2: pinheiro(c, x, 868, R.uniform(120, 175), R.uniform(52, 68), 'florF', 'florFL', 'florF')
for i, x in enumerate(xs):
    if not i % 2: pinheiro(c, x+8, 882, R.uniform(95, 140), R.uniform(48, 62), 'florG', 'florGL', 'florG')
c('florG', f'M0 862L{W+2} 862L{W+2} 960L0 960Z', 'florG2', (862, 910))

# --- arvores perto e o chao, na mesma velocidade
c = Camada(88)
def copada(x, y, h):
    r = h*.27; cy = y-h*.66
    c('tronco', redondo([(x-h*.035, cy), (x+h*.035, cy), (x+h*.05, y+6), (x-h*.05, y+6)], 3)); c('troncoL', redondo([(x-h*.035, cy), (x-h*.008, cy), (x-h*.012, y+6), (x-h*.05, y+6)], 2))
    b = [(-.75, .25, .72), (.75, .28, .70), (0, .42, .78), (-.42, -.32, .78), (.45, -.28, .74), (0, -.62, .66)]
    c('copaS', ''.join(circulo(x+a*r, cy+q*r+r*.10, s*r) for a, q, s in b)); c('copa', ''.join(circulo(x+a*r-r*.05, cy+q*r-r*.05, s*r*.93) for a, q, s in b))
    c('copaL', ''.join(circulo(x+a*r-r*.2, cy+q*r-r*.22, s*r*.55) for a, q, s in [b[0], b[3], b[5]]))
    for a, q in [(-.7, .1), (-.35, -.6), (.1, -.15), (.5, -.45), (.75, .2), (-.1, .5)]: c('folha', circulo(x+a*r, cy+q*r, r*.085, r*.05))
for x, h in [(90, 215), (330, 170), (585, 235), (1010, 190), (1235, 230), (1560, 180), (1700, 220)]: pinheiro(c, x, 912, h, h*.46, 'pertoS', 'perto', 'tronco')
for x, h in [(210, 150), (790, 165), (1390, 150)]: copada(x, 912, h)
for x, s in [(450, 1), (900, .8), (1130, .7), (1650, .9)]:
    c('copaS', circulo(x-20*s, 906, 24*s, 17*s)+circulo(x+8*s, 900, 28*s, 24*s)+circulo(x+34*s, 907, 20*s, 15*s)); c('copa', circulo(x-23*s, 903, 20*s, 13*s)+circulo(x+3*s, 896, 23*s, 18*s))
colina(c, 912, [(3.5, 3, 0), (2, 8, 1)], 'terra', 'terra2', 130, 20)
for _ in range(34):
    x, y, a = R.uniform(10, W-30), R.uniform(948, 994), R.uniform(5, 13); c('pedra', circulo(x, y, a, a*.45))
g = lambda x: 912+3.5*math.sin(2*math.pi*3*x/W)+2*math.sin(2*math.pi*8*x/W+1)
d = 'M'+P(0, g(0)-7)
for x in range(20, W+21, 20): d += 'L'+P(min(x, W+2), g(min(x, W+2))-7)
x = W+2; d += 'L'+P(x, g(x)+13)
while x > 0:  # a relva cai sobre a terra em pontas moles
    n = max(0, x-R.uniform(16, 30)); d += 'Q'+P((x+n)/2+4, g((x+n)/2)+R.uniform(24, 34))+' '+P(n, g(n)+13); x = n
c('relva', d+'Z', 'relva2', (905, 940))
d = 'M'+P(0, g(0)-9)
for x in range(20, W+21, 20): d += 'L'+P(min(x, W+2), g(min(x, W+2))-9)
for x in range(W, -1, -20): d += 'L'+P(x, g(x)-3.5)
c('relvaL', d+'Z')
for _ in range(60):
    x = R.uniform(5, W-10); y = g(x)-6; h = R.uniform(9, 19)
    c(R.choice(['relvaL', 'relva']), f"M{P(x-3,y)}Q{P(x-2,y-h*.6)} {P(x-7,y-h)}Q{P(x+1,y-h*.7)} {P(x+1,y)}Q{P(x+3,y-h*.7)} {P(x+8,y-h*.9)}Q{P(x+5,y-h*.4)} {P(x+5,y)}Z")
for _ in range(13):
    x = R.uniform(20, W-20); y = g(x)-7; c('relva', f'M{P(x-.9,y)}L{P(x-.6,y-14)}L{P(x+.6,y-14)}L{P(x+.9,y)}Z'); c('flor', ''.join(circulo(x+math.cos(k*1.2566)*3.4, y-16+math.sin(k*1.2566)*3.4, 2.7) for k in range(5))); c('florM', circulo(x, y-16, 2))

paletas = {
 'noite': dict(ceu=[['#0A1020', 0], ['#101B3C', .30], ['#283063', .52], ['#5A4580', .68], ['#A5698A', .82]], astro=['#F1F3FF', '#C3CBEF', '#8FA2F0'], astroY=.105, estrelas=1,
  nuvem='#3E4C86', nuvem2='#2B3668', nuvemLuz='#5363A266', longeL='#4A4A86', longeLB='#6E5686', longeS='#3F4079', longeSB='#64507F', longeSV='#3F407966', montL='#3C4C8C', montLB='#5C5590', montS='#27336A', montSB='#46437A', montSV='#27336A55',
  neve='#F0F3FF', neve2='#A9B7E8', colA='#2C3A68', colA2='#2A4A66', colB='#1F3C58', colB2='#1B4A54', florF='#143C44', florFL='#1B4E50', florG='#0F3137', florGL='#17443F', florG2='#0C262B',
  perto='#23765A', pertoS='#17553F', tronco='#4A3328', troncoL='#6A4A38', copa='#23805F', copaS='#165741', copaL='#35A076', folha='#6BE8BB', relva='#3A9468', relva2='#246B4C', relvaL='#6BE8BB', terra='#523829', terra2='#33221B', pedra='#6E4E38', flor='#F4F1FF', florM='#FFC857'),
 'amanhecer': dict(ceu=[['#26305E', 0], ['#5B4F8E', .28], ['#B96F92', .50], ['#F29E83', .67], ['#FFD39A', .82]], astro=['#FFF3D6', '#FFE2A8', '#FFC98A'], astroY=.47, estrelas=.25,
  nuvem='#E9A0A2', nuvem2='#B9779A', nuvemLuz='#FFC9B088', longeL='#A9779F', longeLB='#E8A595', longeS='#93689A', longeSB='#D6948F', longeSV='#93689A66', montL='#7C5F98', montLB='#CB8C98', montS='#574684', montSB='#A9738E', montSV='#57468455',
  neve='#FFF1E6', neve2='#D8B4CF', colA='#6E5B8A', colA2='#8B7A86', colB='#4F5F7E', colB2='#4B7472', florF='#335E66', florFL='#457573', florG='#264C54', florGL='#36635F', florG2='#1C3B42',
  perto='#3D8C68', pertoS='#29684F', tronco='#5A3D31', troncoL='#8A5F48', copa='#4A9A6C', copaS='#2C6E52', copaL='#7DBE80', folha='#FFE3A0', relva='#57A872', relva2='#357B58', relvaL='#B8EDA0', terra='#6B4735', terra2='#452D24', pedra='#8E654A', flor='#FFF4EC', florM='#FFB84D'),
 'dia': dict(ceu=[['#1F6FC0', 0], ['#3F8FDA', .32], ['#7DBDEE', .58], ['#C9E8F7', .82]], astro=['#FFF9DF', '#FFEFAE', '#FFE79A'], astroY=.115, estrelas=0,
  nuvem='#FFFFFF', nuvem2='#C4DFF4', nuvemLuz='#FFFFFFAA', longeL='#8FB6DE', longeLB='#B9D8EC', longeS='#7BA3D0', longeSB='#A9CCE4', longeSV='#7BA3D066', montL='#6F98CC', montLB='#A7CBE2', montS='#4F78B0', montSB='#86AFD0', montSV='#4F78B055',
  neve='#FFFFFF', neve2='#CFE0F5', colA='#6FAE9C', colA2='#7FBF93', colB='#4F9C7E', colB2='#58AB78', florF='#2F7F68', florFL='#3F977A', florG='#256A57', florGL='#348568', florG2='#1C5648',
  perto='#3FA66E', pertoS='#2A7F55', tronco='#6B4835', troncoL='#94674C', copa='#4DB56F', copaS='#2F8A55', copaL='#86D788', folha='#D4F7A6', relva='#5CC27A', relva2='#3B9460', relvaL='#B4F0A2', terra='#80563D', terra2='#55382A', pedra='#A37553', flor='#FFFFFF', florM='#FFC23C'),
 'entardecer': dict(ceu=[['#1B1D46', 0], ['#46296B', .26], ['#963F73', .46], ['#E2655C', .64], ['#FFB266', .82]], astro=['#FFE9B8', '#FFC37A', '#FF9A5C'], astroY=.50, estrelas=.35,
  nuvem='#B8527A', nuvem2='#7A3A72', nuvemLuz='#F08A7A88', longeL='#8A3F72', longeLB='#D5695F', longeS='#74366B', longeSB='#BC5A5E', longeSV='#74366B66', montL='#5F3470', montLB='#A84D66', montS='#41265C', montSB='#823E60', montSV='#41265C55',
  neve='#FFE0CF', neve2='#C78BA8', colA='#4C305F', colA2='#6A3F5C', colB='#35305A', colB2='#3A4657', florF='#24384F', florFL='#304B58', florG='#1B2C40', florGL='#284148', florG2='#142230',
  perto='#2F6A58', pertoS='#1E4A42', tronco='#4A2E2A', troncoL='#7E4A3A', copa='#377A5C', copaS='#205245', copaL='#6FA565', folha='#FFCB7A', relva='#4A8A5C', relva2='#2D6048', relvaL='#E8C872', terra='#5A3830', terra2='#38221F', pedra='#7E5140', flor='#FFE9DC', florM='#FFB347'),
}
nomes = {p[0] for k in camadas for p in k['p']} | {p[2] for k in camadas for p in k['p'] if len(p) > 2}
for n, p in paletas.items():
    falta = [x for x in nomes if x not in p]; assert not falta, (n, falta)
json.dump(dict(w=W, camadas=camadas, paletas=paletas), open(sys.argv[1], 'w'), separators=(',', ':'))

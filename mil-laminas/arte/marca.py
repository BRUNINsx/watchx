# Ícone do app, abertura e o desenho do punho. Uso: python3 arte/marca.py (depois de tools/icones.tscn)
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math, os
A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets'); H=Image.open(os.path.join(A,'..','arte','heroi.png')).convert('RGBA')
def fundo(n):
    k=4; im=Image.new('RGB',(n*k//2,)*2,(28,17,22)); d=ImageDraw.Draw(im); s=im.width; c=s/2
    for i in range(24):
        a=i*math.tau/24; d.polygon([(c,c),(c+s*math.cos(a),c+s*math.sin(a)),(c+s*math.cos(a+.13),c+s*math.sin(a+.13))],fill=(48,24,31))
    r=s*.335; d.ellipse([c-r-s*.012]*2+[c+r+s*.012]*2,fill=(219,165,68)); d.ellipse([c-r]*2+[c+r]*2,fill=(190,38,45)); return im.resize((n,n),Image.LANCZOS)
b=H.getbbox(); h=H.crop(b)
def heroi(n,f):
    im=Image.new('RGBA',(n,n)); e=n*f/max(h.size); q=h.resize((int(h.width*e),int(h.height*e)),Image.LANCZOS); p=((n-q.width)//2,int((n-q.height)*.5))
    m=q.split()[3].filter(ImageFilter.MaxFilter(5)); im.paste((28,17,22,255),p,m); im.alpha_composite(q,p); return im
m=os.path.join(A,'marca'); os.makedirs(m,exist_ok=True)
fundo(432).save(m+'/fundo.png'); heroi(432,.60).save(m+'/frente.png')
q=heroi(432,.60); w=Image.new('RGBA',q.size,(255,255,255,0)); w.putalpha(q.split()[3]); w.save(m+'/mono.png')
i=fundo(864).crop((160,160,704,704)).resize((512,512),Image.LANCZOS).convert('RGBA'); i.alpha_composite(heroi(512,.86)); i.convert('RGB').save(m+'/icone.png'); i.resize((192,192),Image.LANCZOS).convert('RGB').save(m+'/icone192.png')
a=Image.new('RGB',(2880,1440),(25,16,20)); d=ImageDraw.Draw(a); d.ellipse((1060,340,1820,1100),fill=(179,36,43))
try: f=ImageFont.truetype(A+'/fontes/dela.woff2',230)
except Exception: f=None
if f: d.text((1440,790),'Mil Lâminas',font=f,fill=(245,234,212),anchor='mm',stroke_width=22,stroke_fill=(25,16,20))
a.resize((1440,720),Image.LANCZOS).save(m+'/abertura.png')
# punho enfaixado
k=6; p=Image.new('RGBA',(160*k,)*2); d=ImageDraw.Draw(p); T=(28,17,22,255); P=(240,190,150,255); F=(245,234,212,255)
def rr(x0,y0,x1,y1,r,c): d.rounded_rectangle([(x0-4)*k,(y0-4)*k,(x1+4)*k,(y1+4)*k],(r+4)*k,fill=T); d.rounded_rectangle([x0*k,y0*k,x1*k,y1*k],r*k,fill=c)
rr(52,96,112,146,10,F)
for y in (108,120,132): d.line([(54*k,y*k),(110*k,(y-7)*k)],fill=(205,190,165,255),width=3*k)
rr(36,40,124,104,20,P)
for x in range(4): rr(36+x*22,22,36+x*22+20,62,9,P)
rr(30,60,92,84,12,P); rr(38,86,122,102,6,F)
p.resize((160,160),Image.LANCZOS).save(A+'/armas/punho.webp',quality=88)

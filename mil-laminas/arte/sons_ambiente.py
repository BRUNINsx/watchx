# Gera o som ambiente, o coração, o saque e a moeda. Precisa de numpy e ffmpeg.
import numpy as np, wave, subprocess
import os, tempfile
D=tempfile.mkdtemp()+'/'; O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/som/'); R=22050; g=np.random.default_rng(7)
def grava(f,x):
    x=np.clip(x,-1,1); w=wave.open(f,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32000).astype('<i2').tobytes()); w.close()
def banda(n,a,b):
    F=np.fft.rfft(g.standard_normal(n)); f=np.fft.rfftfreq(n,1/R); F*=np.exp(-((np.log(f+1)-np.log((a*b)**.5))/(np.log(b/a)/2))**2); x=np.fft.irfft(F,n); return x/abs(x).max()
# ambiente: vento, burburinho e passarinhos; o fim emenda no começo
n=R*24; e=R*2; N=n+e; t=np.arange(N)/R
x=banda(N,150,600)*(.16+.08*np.sin(t*.5)+.05*np.sin(t*1.3))+banda(N,300,1500)*(.10+.04*np.sin(t*2.1)*np.sin(t*.7))
for i in range(26):
    p=g.uniform(0,25); f0=g.uniform(2400,4300); k=g.integers(2,6); vol=g.uniform(.05,.16)
    for j in range(k):
        s=int((p+j*g.uniform(.10,.16))*R); d=int(g.uniform(.05,.10)*R)
        if s+d>N: break
        q=np.arange(d)/R; u=q/q[-1]; x[s:s+d]+=vol*np.sin(2*np.pi*(f0*q+g.uniform(-2500,3500)*q*q))*np.sin(np.pi*u)**1.5
r=np.linspace(0,1,e); y=x[:n].copy(); y[:e]=x[:e]*r**.5+x[n:]*(1-r)**.5; y*=.75/abs(y).max(); grava(D+'amb.wav',y)
subprocess.run(['ffmpeg','-y','-loglevel','error','-i',D+'amb.wav','-c:a','libvorbis','-q:a','2',O+'ambiente.ogg'],check=True)
def bate(q,f): t=np.arange(int(R*.16))/R; return np.sin(2*np.pi*f*t*(1-t*1.4))*np.exp(-t*26)*q
c=np.zeros(int(R*.5)); a=bate(.9,62); c[:len(a)]+=a; b=bate(.65,52); s=int(R*.17); c[s:s+len(b)]+=b; grava(O+'coracao.wav',c)
t=np.arange(int(R*.55))/R; s=sum(np.sin(2*np.pi*f*t)*np.exp(-t*d)*v for f,d,v in((2870,7,.20),(4310,9,.14),(6120,12,.09),(1930,8,.10))); z=banda(len(t),2500,8000)*np.exp(-((t-.07)/.05)**2)*.5; s=s*(1-np.exp(-t*30))+z; grava(O+'saque.wav',s*.8)
t=np.arange(int(R*.12))/R; grava(O+'moeda.wav',(np.sin(2*np.pi*1318*t)*(t<.045)+np.sin(2*np.pi*1975*t)*(t>=.045))*np.exp(-t*18)*.45)

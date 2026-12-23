import sys; sys.path.insert(0,'.')
from core import *; from lucas import *; from gait import *
import numpy as np, skia
from PIL import Image
# passos planos
tw=92; dt=0.5
falls=[(0.2+i*dt, 60+tw*(i+1), 0.0) for i in range(8)]
g=Gait(falls, init=[(60,0),(40,0)])
def pose_at(t):
    hs,hy=g.hip(t); fn,ff=g.pose_feet(t)
    sw=g.swing_amount(t,hs)
    shx=0
    # alvos de pulso por FK a partir do ombro aprox.
    shoulder=np.array([-3+0.0, hy-94.0])
    def wr(k):
        a=math.radians(-30*sw*k); b=a+math.radians(20+8*abs(sw))
        return shoulder+np.array([UPARM*math.sin(a)+FOREARM*math.sin(b), UPARM*math.cos(a)+FOREARM*math.cos(b)])
    return dict(hip=(0,hy), lean=6, headtilt=-2, feet={'n':np.array([fn[0]-hs,fn[1]]),'f':np.array([ff[0]-hs,ff[1]]),'n_ang':fn[2],'f_ang':ff[2]},
                arms={'n':wr(1),'f':wr(-1)}, elbow_sign=-1)
S=skia.Surface(1280,720); c=S.getCanvas()
ims=[]
for i,t in enumerate(np.arange(0.2,2.2,0.125)):
    if i==0: c.clear(col(120,126,140))
    c.save(); c.translate(320+ (i%4)*0,0); c.restore()
    p=pose_at(t)
    c.save(); c.translate(160+(i%8)*140,330+ (i//8)*340); c.scale(-0.55,0.55)
    lucas_profile(c,p); c.restore()
Image.fromarray(S.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType)[:,:,:3]).save('/tmp/walk.png')

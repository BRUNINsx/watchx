import sys; sys.path.insert(0,'.')
from core import *; from lucas import *
import numpy as np, skia
from PIL import Image
S=skia.Surface(1280,720); c=S.getCanvas(); c.clear(col(120,126,140))
def stand(c, ox, face, sc):
    c.save(); c.translate(ox,640); c.scale(face*sc, sc)
    pose=dict(hip=(0,-180), lean=3, headtilt=0, blink=0, look=(0,0), mouth=0,
      feet={'n':(10,-0+0),'f':(-6,0)}, arms={'n':(8,-148+75),'f':(-2,-148+75)}, elbow_sign=-1, hand_n_ang=80, hand_f_ang=80)
    pose['feet']={'n':np.array([14.0,-2.0]),'f':np.array([-14.0,-2.0])}
    pose['arms']={'n':np.array([6.0,-65.0]),'f':np.array([-4.0,-65.0])}
    lucas_profile(c,pose); c.restore()
stand(c,320,-1,1.0); stand(c,720,1,1.4)
# sentado
c.save(); c.translate(1050,640); c.scale(-1,1)
pose=dict(hip=(0,-108), lean=14, headtilt=18, blink=0,
  feet={'n':np.array([88.0,-2.0]),'f':np.array([76.0,-2.0])}, arms={'n':np.array([70.0,-118.0]),'f':np.array([64.0,-116.0])}, elbow_sign=-1, phone=dict(pos=(80,-112),ang=-30))
lucas_profile(c,pose); c.restore()
Image.fromarray(S.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType)[:,:,:3]).save('/tmp/pose.png')

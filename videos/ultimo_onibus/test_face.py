import sys; sys.path.insert(0,'.')
from core import *; from face import *
import skia
from PIL import Image
S=skia.Surface(1280,720); c=S.getCanvas(); c.clear(col(70,90,100))
head_front(c,(230,300),1.25)
head_front(c,(640,300),1.25,look=(-0.8,0.1),fear=0.9,mouth=0.6,brow=0.5,sweat=0.6)
head_front(c,(1050,300),1.25,look=(0.6,0.4),fear=0.3,mouth=0.2,blink=0.0,tilt=-3)
Image.fromarray(S.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType)[:,:,:3]).save('/tmp/face.png')

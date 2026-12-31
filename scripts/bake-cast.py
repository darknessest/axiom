"""Generate the seamless 4.65 metre cast material. Optional offline bake.
Run with Python, Numpy, Scipy and Pillow from the repository root.
Packed channels are cast cement, shutter stains and polished aggregate.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import fft
from scipy.ndimage import gaussian_filter as blur

n=2048
rng=np.random.default_rng(433231)
x=fft.rfftfreq(n).astype('f')*n
y=fft.fftfreq(n).astype('f')[:,None]*n

def norm(z):
    return (z-z.mean())/z.std()

def field(min_freq, max_freq, y_scale=1., exponent=1.):
    radius=np.sqrt(1+x*x+y*y*y_scale**2)
    amp=np.minimum(1.,(radius/min_freq)**2)*np.exp(-(radius/max_freq)**2)*radius**(-exponent)
    return norm(fft.irfft2(fft.rfft2(rng.standard_normal((n,n),dtype='f')) * amp))

def edge(arr,threshold,spread):
    return np.clip(.5+(arr-threshold)/spread,0.,1.)

def soft(arr,radius):
    return blur(arr,radius,mode='wrap')

powder=field(48,1024,exponent=.5)
relief=field(8,880)
drips=field(4,170,11)
plank=field(38,600,40,0.65)
patch=field(2,33,1.4)
wear=edge(field(5,180)+.58*relief,.6,.7)
mortar=powder*.064+relief*.085+patch*.077+plank*.018
holes=edge(field(126,740,exponent=.66)+.45*patch,2.0,.62)
cast=.51+mortar-.15*holes+.18*(np.roll(holes,1,axis=0)-np.roll(holes,-1,axis=0))+.04*wear
leaks=.53+.08*patch+.107*drips+.054*plank
stains=edge(.64*field(12,65,3)+.33*relief+.9*drips,.9,.42)
leaks-=stains*(.045+.08*wear)
leaks+=.065*edge(.7*powder+plank,.93,.35)
shards=field(160,830,exponent=.9)
grit=edge(shards,1.1,.38)*.17-edge(-shards,1.26,.43)*.16
floor=.47+.078*field(1.7,210)+.05*powder+.065*relief+grit
# Marble seams are level sets of two independent periodic fractures.
for seed in range(2):
    vein=field(2,24,1.2)+.087*field(20,250)+.03*relief
    floor+=(np.exp(-abs(vein)*17)*.083+np.exp(-abs(vein)*50)*.143)*(.27+.66*wear)
floor+=.042*soft(field(6,250),[.36,5])
tex=np.uint8(np.clip(np.stack((cast,leaks,floor),axis=-1)*255.,0,255))
Image.fromarray(tex).save(Path('game/cast.png'))

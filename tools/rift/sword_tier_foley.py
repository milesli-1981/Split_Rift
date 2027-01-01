"""Rebuild only the two promotion accents from this project's own sound effects.
Run with Python, NumPy and SciPy. The playable game needs no Python modules.
The original held blades, tier-one glint and ultimate are never rewritten.
"""
from pathlib import Path
from scipy import signal
from scipy.io import wavfile
import numpy as np
base = Path(__file__).resolve().parents[2] / 'rift/music/foley'
r=32000

def layer(buf,key,start,src,speed,length,level,lo,hi,attack=.006,tail=.08):
 rate,x=wavfile.read(base/(key+'.wav'))
 assert rate==r
 x=x.astype('float64')/32768
 if x.ndim>1:x=x.mean(axis=1)
 offset=round(start*r)
 n=min(round(length*r),len(buf)-offset)
 a=round(src*r);b=min(len(x),a+round(n*speed))
 x=x[a:b]
 y=signal.resample_poly(x,100,round(100*speed))[:n]
 y=signal.sosfilt(signal.butter(3,[lo,hi],fs=r,btype='band',output='sos'),y)
 sec=np.arange(len(y))/r
 y*=np.sin(np.minimum(1,sec/attack)*np.pi/2)**2*np.sin(np.minimum(1,(sec.max()-sec)/tail)*np.pi/2)**2
 y*=10**(level/20)/abs(y).max()
 buf[offset:offset+len(y)]+=y
def save(name,m,peak,drive=1.21):
 m=signal.sosfilt(signal.butter(2,75,fs=r,btype='highpass',output='sos'),m)
 m=np.tanh(m*drive)
 m=m/np.abs(m).max()*10**(peak/20)
 m[:32]*=np.linspace(0,1,32)
 m[-220:]*=np.linspace(1,0,220)
 wavfile.write(base/(name+'.wav'),r,np.round(m*32767).astype('<i2'))
 print(name,'duration',round(len(m)/r,2),'rms',round(10*np.log10((m*m).mean()),1),'pk',round(20*np.log10(abs(m).max()),1))

# Stagger the two draws. Keep their high edges distinct over the held steel.
m=np.zeros(round(.805*r))
layer(m,'jian_draw',0,.053,1.29,.152,-3.7,606,8340,.007,.059)
layer(m,'sheath',.021,.176,1.47,.201,-5.4,1205,9860,.003,.075)
layer(m,'jian_draw',.123,.047,.92,.232,-3.7,380,7450,.008,.09)
layer(m,'sheath',.145,.17,1.12,.595,-5.2,1060,9450,.005,.34)
layer(m,'sword_wind',.135,.067,1.4,.33,-9,110,760,.01,.226)
layer(m,'jian_hum',.188,.241,1.17,.6,-12,1310,7630,.059,.35)
save('jian_pair',m,-4.0)

# The rising silhouettes catch a low resonance and fainter upper partials.
m=np.zeros(round(1.18*r))
layer(m,'birth',0,.013,1.29,.649,-3.8,83,701,.006,.35)
layer(m,'gong',.003,.017,1.18,.76,-12.8,109,590,.006,.49)
layer(m,'frost',.007,.127,.67,.66,-10.,540,5370,.024,.28)
layer(m,'jian_hum',.009,.114,.684,1.15,-5.,582,6295,.011,.55)
layer(m,'jian_hum',.056,.108,.813,.96,-8.7,831,6548,.008,.37)
layer(m,'jian_hum',.083,.123,1.013,.89,-12.,1225,6935,.009,.37)
layer(m,'jian_quiver',.012,2.8,.824,1.162,-10.,405,3360,.118,.508)
save('jian_crest',m,-4.1)

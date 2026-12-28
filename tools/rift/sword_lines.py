"""Master three uninterrupted Mandarin lines from the ElevenLabs Martin Li session.
python tools/rift/sword_lines.py <original MP3> [--destination folder]
Only the offline editor needs FFmpeg, NumPy and SciPy. See docs/声音设计.md
for the attribution and noncommercial terms of this specific recording.
"""
from pathlib import Path
import argparse
import hashlib
import subprocess
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR=48000
TAKE_SHA256='09424aedb00ed3b6f01035991a9e60941a9ee911b61b5984b4e5b3a5291a9587'

def smp(t):
    return round(t*SR)

def band(x, lo, hi):
    filt=signal.butter(2,[lo,hi],btype='bandpass',fs=SR,output='sos')
    return signal.sosfilt(filt,x)

def edit(source, dst, name, start, stop, lift=(), level=-15.6):
    # Keep the original pitch, speed, space between syllables and attack.
    x=source[smp(start):smp(stop)].copy()
    t=np.arange(len(x))/SR
    x*=np.sin(np.clip(t/.023,0,1)*np.pi*.5)**2
    x*=np.sin(np.clip(t[::-1]/.082,0,1)*np.pi*.5)**2
    x=band(x,76.,13400.)
    if lift:
        when,db=zip(*lift)
        x*=10**(np.interp(t,when,db)/20.)
    # Slow phrase-level control keeps the whispered "lai" audible.
    env=signal.fftconvolve(x*x,signal.windows.hann(4097)/2048.,mode='same')
    ref=np.percentile(env,92)
    x*=np.clip((np.maximum(env,0.)/ref+.09)**(-.16),.78,1.40)
    x=.9*np.tanh(x*(10**(level/20.)/np.sqrt(np.mean(x*x)))/.9)
    # A little pre-delay and a very short, diffuse stone courtyard tail.
    y=np.pad(x,(0,smp(.34)))
    room=band(x,220.,4550.)
    rng=np.random.default_rng(7108)
    ir=rng.standard_normal(smp(.295))
    ir*=np.exp(-np.arange(len(ir))/smp(.074))
    ir*=.095/np.linalg.norm(ir)
    ret=signal.fftconvolve(room,ir)
    y[smp(.033):smp(.033)+len(ret)]+=ret
    y=signal.resample_poly(y,2,3)
    y*=min(1.,.78/max(abs(y)))
    print(name,round(len(y)/32000,3),'s',round(10*np.log10((y*y).mean()),2),'dB RMS',round(20*np.log10(max(abs(y))),2),'dB peak')
    wavfile.write(dst/(name+'.wav'),32000,np.rint(y*32767).astype('<i2'))

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('master',type=Path)
    cli.add_argument('--destination',type=Path,default=Path(__file__).resolve().parents[2]/'rift/music/lines')
    args=cli.parse_args()
    if hashlib.sha256(args.master.read_bytes()).hexdigest()!=TAKE_SHA256:
        cli.error('Cue points refer to the original Martin Li MP3. Retake and retime together.')
    pcm=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-i',str(args.master),
                                 '-vn','-ac','1','-ar',str(SR),'-f','f32le','pipe:1'])
    src=np.frombuffer(pcm,dtype='<f4').astype(float)
    if len(src)<smp(7.50) or not np.isfinite(src).all():
        cli.error('Incomplete or invalid decoded audio')
    out=args.destination
    out.mkdir(exist_ok=True,parents=True)
    # 剑来 trails into the sword contact at step 54 (0.90 s).
    edit(src,out,'jian_call',2.646,3.700,[(.36,0),(.50,6.),(.72,6.),(.91,8.)],-15.0)
    edit(src,out,'jian_again',4.066,5.455,[(.16,0),(.39,1.),(.80,2.5),(1.06,1.)],-15.1)
    # Keep the chuckle and intake of breath before 还不算老 in one take.
    edit(src,out,'jian_years',5.641,7.477,[(.42,-1.),(.62,2.),(1.01,0),(1.40,1.),(1.70,4.)],-15.0)

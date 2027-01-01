"""Prepare the Split Rift game mix from the project's local Sound masters.
No downloads. Python 3 + NumPy/SciPy and ffmpeg. Supply a directory containing
the named 48 kHz WAVs, or the private local session manifest and incoming/.
Each role has a close attack and a distinct resonating material.
"""
from pathlib import Path
import argparse, hashlib, json, re, subprocess
import numpy as np
from scipy import signal
from scipy.io import wavfile

ROOT=Path(__file__).resolve().parents[2]
MUSIC=ROOT/'rift/music'
SR=48000
SCORE=MUSIC/'score'
FX=MUSIC/'foley'
def n(t):return round(t*SR)
def db(a):return 10**(a/20.)
def peak(x):return float(np.abs(x).max())
def gain(x,d):return x*db(d)
def ramp(k):return .5-.5*np.cos(np.linspace(0,np.pi,k))
def soften(x,a=.002,b=.04):
    x=x.copy()
    for y,d in [(x,a),(x[::-1],b)]:
        m=min(n(d),len(y))
        y[:m]*=ramp(m).reshape((-1,)+(1,)*(y.ndim-1))
    return x
def band(x,lo=36,hi=None):
    if lo:x=signal.sosfilt(signal.butter(2,lo,'high',fs=SR,output='sos'),x,axis=0)
    if hi:x=signal.sosfilt(signal.butter(2,hi,'low',fs=SR,output='sos'),x,axis=0)
    return x
def bell(x,hz,q,g):
    a=db(g/2)
    w=2*np.pi*hz/SR
    al=np.sin(w)/(2*q)
    c=-2*np.cos(w)
    return signal.lfilter([1+al*a,c,1-al*a],[1+al/a,c,1-al/a],x,axis=0)
def loop(x,first,last,overlap):
    # Join in the sustain, before the pickup. The downbeat is never doubled.
    y=x[n(first):n(last)].copy()
    k=n(overlap)
    if k:
        assert n(last)+k<=len(x)
        t=ramp(k)[:,None]*np.pi/2
        y[:k]=x[n(last):n(last)+k]*np.cos(t)+y[:k]*np.sin(t)
    # Vorbis pads the two ends independently. Keep the wrap near zero.
    y=soften(y,.0016,.0016)
    return y
def local(name):
    if name in manifest:
        file,digest,_=manifest[name]
        source=masters/'incoming'/file
        assert hashlib.sha256(source.read_bytes()).hexdigest()==digest,name
    else:source=masters/(name+'.wav')
    rate,a=wavfile.read(source)
    assert rate==SR and a.dtype==np.int16 and a.shape[1]==2
    return a.astype(np.float64)/32768.
def master(x,goal):
    # Measure in program loudness before the player's own music/fx sliders.
    base=['ffmpeg','-hide_banner','-nostdin','-f','f32le','-ar',str(SR),'-ac','2','-i','pipe:0']
    stats=subprocess.run(base+['-af','ebur128=peak=true','-f','null','-'],input=x.astype('<f4').tobytes(),capture_output=True,check=True)
    summary=stats.stderr.decode(errors='replace').split('Summary:')[-1]
    lk=float(re.search(r'I:\s*(-?[\d.]+)',summary)[1])
    tp=float(re.search(r'Peak:\s*(-?[\d.]+)',summary)[1])
    change=min(goal-lk,-2.-tp+2.4)
    # Only soften isolated peaks. Leave the quiet passages and room tone intact.
    y=gain(x,change)
    excess=np.maximum(abs(y)-.62,0)
    y=np.sign(y)*(np.minimum(abs(y),.62)+.165*np.tanh(excess/.165))
    return y,lk,change

def encode(name,x,goal):
    y,lk,change=master(x,goal)
    base=['ffmpeg','-hide_banner','-nostdin','-f','f32le','-ar',str(SR),'-ac','2','-i','pipe:0']
    subprocess.run(base+['-loglevel','error','-y','-c:a','libvorbis','-q:a','6','-map_metadata','-1',str(SCORE/(name+'.ogg'))],input=y.astype('<f4').tobytes(),check=True)
    print('%-13s %6.2fs  %5.1f LUFS input, trim %+5.1f dB'%(name,len(x)/SR,lk,change),flush=True)

def arrange(k):
    x=band(local(k),40)
    if k=='grove':x=bell(x,1820,.78,-2.6)
    if k=='nuptial':x=bell(bell(x,2160,1.3,-2.1),920,1.6,-1.4)
    if k=='basalt':x=bell(x,106,.7,-2.7)
    if k!='pines':x=bell(x,3500,1.,-1.7)
    return x

def scores():
    # Avoid the low register of combat and open a small window for impacts.
    for k,start,end,overlap,goal in [
        ('pines',0,46.95,.022,-19.4),
        ('river',0,75.978,.007,-18.1),
        ('nuptial',1.685,71.285,.074,-18.7),
        ('grove',0,64.654,.54,-18.7),
        ('basalt',0,74.98,.026,-18.0)]:
        x=arrange(k)
        # Clean the tail after the last pickup on the cloud map.
        if k=='river':x=soften(x[:n(end)+n(overlap)+1],.002,.015)
        encode(k,loop(x,start,end,overlap),goal)
    air=local('courts')
    for k,src,start,end,overlap,hi in [
        ('ridge',local('summit'),.22,17.23,1.39,8800),
        ('courtyard',air,17.46,32.44,.91,8100),
        ('bamboo',air,34.66,49.26,1.24,9900),
        ('cavern',air,51.63,59.72,.81,2100)]:
        x=loop(src,start,end,overlap)
        if k=='cavern':
            # Let the low wind outlast the intermittent stone clicks.
            x=np.tanh(2.5*x/np.percentile(abs(x),99.92))
            x=np.concatenate([x,np.roll(x[::-1,::-1],n(.7),axis=0)*.67+x*.56])
            x=soften(x,.02,.02)
        encode(k,band(x,63,hi),-23.)
    # Result cadences use complete phrase endings, never a detuned victory cue.
    encode('homeward',soften(local('river')[n(65.97):n(78.39)],.28,.85),-19.1)
    encode('dusk',soften(local('basalt')[n(66.35):n(75.48)],.16,1.21),-20.4)

def suite(destination):
    # Restore the phrase endings that the looping arrangements turn around
    # before. Make the harp fall into the clapper, then close on three drums.
    parts=[
        ('pines','松风入局',47.68,0.,-19.0),
        ('grove','林间逐影',65.96,1.93,-17.5),
        ('nuptial','月下红轿',71.95,1.07,-18.3),
        ('basalt','玄岩战鼓',75.72,1.74,-17.6),
        ('river','剑渡云海',79.83,1.24,-17.2),
    ]
    total=sum(n(end)-n(overlap) for k,title,end,overlap,dbfs in parts)
    out=np.zeros((total,2),dtype='f4')
    cues=[]
    end_frame=0
    for k,title,end,overlap,dbfs in parts:
        x,lk,change=master(soften(arrange(k)[:n(end)],.022,.26 if k!='river' else 1.32),dbfs)
        start=end_frame-n(overlap)
        cues.append((round(start*1000/SR),title))
        print(title,round(start/SR,3),'s',round(lk+change,1),'LUFS',flush=True)
        if overlap:
            w=ramp(n(overlap))[:,None]*np.pi*.5
            out[start:end_frame]*=np.cos(w)
            x[:n(overlap)]*=np.sin(w)
        end_frame=start+len(x)
        out[start:end_frame]+=x
    assert end_frame==total and np.isfinite(out).all() and peak(out)<1.
    destination.mkdir(exist_ok=True,parents=True)
    wav=destination/'裂隙斗法·五曲联奏.wav'
    wavfile.write(wav,SR,np.rint(out*32767).astype('<i2'))
    cues.append((round(total*1000/SR),''))
    meta=';FFMETADATA1\ntitle=裂隙斗法 · 五曲联奏\nalbum=裂隙斗法\n'
    for (start,title),(end,_) in zip(cues,cues[1:]):
        meta+=f'[CHAPTER]\nTIMEBASE=1/1000\nSTART={start}\nEND={end}\ntitle={title}\n'
    subprocess.run(['ffmpeg','-v','error','-y','-i',str(wav),'-f','ffmetadata','-i','pipe:0',
        '-map','0:a','-map_metadata','1','-map_chapters','1','-c:a','libmp3lame','-q:a','2',str(wav.with_suffix('.mp3'))],
        input=meta.encode('utf-8'),check=True)

def respeed(x,p):
    if p==1:return x
    return signal.resample_poly(x,1000,round(p*1000),axis=0)
def cut(src,a,b,p=1,lo=65,hi=None,tail=.04,attack=.001):
    x=bank[src][n(a):n(b)]
    x=band(respeed(x,p),lo,hi)
    x=soften(x,attack,tail)
    assert peak(x)>1e-5,(src,a)
    # Guard against a single spurious impulse setting an entire layer's gain.
    return x/max(peak(x)*.52,np.percentile(np.abs(x),99.89))
def combine(*layers):
    y=np.zeros(max(n(t)+len(x) for t,x,d in layers))
    for t,x,d in layers:y[n(t):n(t)+len(x)]+=gain(x,d)
    return y
def effect(name,*layers):
    y=combine(*layers)
    assert np.isfinite(y).all() and peak(y)>0
    y=soften(y,.0006,.019)
    # Preserve the leading edge but rein in extremely percussive samples.
    y=np.tanh(y*(1.5/peak(y)))
    y=signal.resample_poly(y,2,3)
    y*=db(-3.4)/peak(y)
    wavfile.write(FX/(name+'.wav'),32000,np.rint(y*32767).astype('<i2'))
def old(k):
    fs,data=wavfile.read(MUSIC/(k+'.wav'))
    return signal.resample_poly(data.astype(float)/32768.,SR,fs)

def foley():
    global bank
    bank={k:local(k).mean(axis=1) for k in ['relics','duelkit','elements','ember','courts','summit','nuptial','pines']}
    # A short transient is voiced separately from the resonant portion.
    wood=cut('duelkit',2.986,3.125,.9,154,7900,.025)
    jade=cut('duelkit',11.984,12.54,.745,440,10700)
    brass=cut('duelkit',14.986,17.95,.89,56)
    steel=cut('duelkit',0,2.32,.826,231,12700)
    glass=cut('duelkit',5.982,6.94,1,681,12300)
    snap=cut('relics',9.064,9.19,.81)
    ratchet=cut('relics',14.986,15.68,.881,122,11800)
    latch=cut('relics',15.73,16.42,1.02)
    ring=bell(cut('relics',12.13,13.93,.70,279,8100),3780,.92,-5.)
    robe=cut('relics',3.22,3.81,.61,123,8200)
    page=cut('relics',9.35,9.965,.943,187,9300)
    rib=cut('relics',6.14,6.98,.836,99,9400)
    sting=cut('relics',17.98,20.73,.99,81)
    draw=cut('relics',.073,2.28,.86,148,14300)
    split=cut('elements',19.01,20.67,1.22,43,9700)
    wash=cut('elements',.19,2.75,1.05,59,11900)
    foam=cut('elements',11.49,14.75,.94,280,10500)
    bolt=cut('elements',4.56,9.5,1.,50,12500,.63)
    rumble=cut('elements',5.21,9.8,.882,38,1280,.85)
    blaze=cut('ember',.301,2.71,1.24,61)
    ash=cut('ember',4.188,4.692,1.26,88,9400)
    flare=cut('ember',4.83,5.86,1.032,89)
    tin=cut('duelkit',9.02,9.87,.79,302)
    willow=cut('summit',6.,8.24,1.26,97,None,.82,.38)
    drop=cut('courts',19.32,21.96,.772,218,5300,.5)
    whistle=cut('summit',2.03,4.13,.83,165,3800,.97,.39)
    # A theatre huqin sigh behind the ghostly bridal sedan; no sung line.
    veil=bell(cut('nuptial',7.5,9.57,.81,340,1870,.69,.17),780,1.2,3.)
    shadow=soften(respeed(veil[::-1],.9),.34,.71)
    effect('leaf',(0,wood,-5),(.019,soften(page[:n(.141)],.002,.094),-10))
    effect('token',(0,wood,-3),(.027,jade,-5),(.071,respeed(jade,1.45),-12))
    effect('choose',(0,robe,-4),(.02,snap,-7),(.059,respeed(jade,.8),-8))
    effect('start',(0,brass,-4),(.0,wood,-3),(.01,blaze,-8))
    effect('ready',(0,willow,-7),(.0,respeed(robe,.71),-7),(.032,respeed(sting,1.45),-11))
    effect('rank',(0,jade,-2),(.032,ring[:n(.302)],-10),(.004,old('tier'),-15))
    effect('break',(0,latch,-4),(.01,respeed(glass,.74),-5),(.01,ash,-5))
    effect('strike',(0,respeed(wood,1.22),-5),(.0,soften(tin[:n(.165)],.001,.09),-5),(.0,old('hit'),-13))
    effect('vanish',(0,ash,-1),(.0,respeed(snap,.68),-8),(.038,soften(tin[:n(.238)],.004,.11),-12))
    effect('wound',(0,latch,-3),(.0,respeed(split,.74),-4),(.04,respeed(robe,.84),-8),(.0,old('hurt'),-8))
    effect('alarm',(0,brass,-7),(.0,respeed(jade,1.37),-4),(.124,respeed(wood,1.32),-8))
    effect('pickup',(0,soften(respeed(ring,1.4)[:n(.52)],.001,.08),-7),(.0,jade,-5),(.083,respeed(jade,1.58),-5))
    effect('moon',(0,ring,-8),(.0,sting,-5),(.08,willow,-7))
    effect('rift',(0,respeed(glass,.55),-6),(.016,respeed(blaze,.68),-2),(.09,steel,-9))
    effect('birth',(0,respeed(brass,.72),-2),(.013,blaze,-3),(.095,rumble,-10))
    effect('guard',(0,ash,-6),(.0,respeed(wood,.63),-6),(.04,soften(robe[::-1],.012,.16),-3))
    # The impact stays in the defending ear. The airborne portion has
    # a separate player whose pan follows the simulation transfer.
    effect('repel',(0,respeed(steel,1.34),-5),(.014,flare,-1),(.016,respeed(jade,1.46),-7))
    effect('reverse',(0,split,-5),(.0,jade,-3),(.016,glass,-7),(.034,blaze,-3))
    effect('spark',(0,respeed(ash,1.41),-5),(.016,respeed(tin,1.85),-13))
    effect('flame',(0,soften(respeed(blaze,.79),.064,.56),-2),(.0,respeed(ash,.52),-3),(.233,tin,-10))
    effect('fall',(0,flare,-4),(.0,respeed(wood,.94),-9),(.017,respeed(robe,1.4),-7))
    # Six light, short signatures for automatic fire.
    def head(x,t):return soften(x[:n(t)],.001,.44*t)
    # Sweep wind past a small sliver of the ringing blade. Keep out the
    # low, regularly repeated thump of the fireball launch.
    air=cut('summit',1.96,2.22,1.,268,8500,.14,.026)
    blade=cut('relics',.249,.57,1.58,1250,10900,.139,.016)
    glide=np.cumsum(np.linspace(1.76,.71,n(.19)))
    hiss=np.interp(glide,np.arange(len(air)),air)
    effect('send0',(0,soften(hiss,.015,.11),-2),(.006,blade,-9))
    effect('send1',(0,head(respeed(robe,1.66),.166),-9),(.003,head(respeed(drop,1.45),.183),-11),(0,air[::-1],-5))
    effect('send2',(0,head(respeed(page,2.15),.16),-2),(.01,head(respeed(tin,2.5),.12),-9))
    effect('send3',(0,head(respeed(ash,1.21),.197),-4),(.01,head(respeed(ring,1.72),.191),-11))
    effect('send4',(0,head(respeed(ratchet,1.88),.149),-6),(.0,head(respeed(wood,.727),.133),-6))
    effect('send5',(0,head(respeed(sting,1.72),.253),-5),(.002,head(respeed(robe,1.47),.151),-8))
    # Cast materials, also used by the movement viewer and character select.
    effect('art0',(0,draw,-3),(.0,ash,-4),(.091,flare,-4),(.158,respeed(ash,.94),-4),(.036,old('cast0'),-12))
    effect('art1',(0,respeed(robe,.81),-4),(.063,willow,-5),(.12,respeed(ring,.6),-12))
    effect('art2',(0,page,-2),(.085,respeed(tin,1.42),-6),(.045,snap,-6))
    effect('art3',(0,ring,-3),(.018,ash,-3),(.112,respeed(ash,1.43),-5),(.216,flare,-6))
    effect('art4',(0,ratchet,-3),(.05,latch,-3),(.214,respeed(ratchet,1.2),-5))
    effect('art5',(0,sting,-2),(.017,willow,-8),(.1,respeed(rib,1.42),-11))
    effect('sheath',(0,draw,-2),(.031,robe,-10))
    effect('open',(0,respeed(snap,.7),-3),(.0,rib,-3),(.038,robe,-6))
    effect('cloth',(0,robe,-2),(.048,respeed(robe,.72),-5))
    effect('crackle',(0,head(respeed(bolt,2.05),.44),-3),(.007,respeed(tin,1.41),-5))
    effect('thunderclap',(0,bolt,-2),(.012,split,-9),(.067,rumble,-10))
    effect('collar',(0,ring,-3),(.045,respeed(wood,1.65),-10))
    effect('ratchet',(0,ratchet,-4),(.079,wood,-5))
    effect('iron',(0,split,-3),(.0,latch,-5),(.003,steel,-7))
    effect('pluck',(0,sting,-2),(.008,respeed(page,1.26),-14))
    effect('wave',(0,foam,-3),(.03,willow,-5))
    effect('frost',(0,glass,-5),(.013,willow,-7),(.044,draw,-4))
    # The first 30 ms of each blow contain the dry main impact, so the
    # corresponding contact frame can directly start the sample.
    # Preserve the separately mastered steel contact when rebuilding the general bank.
    if not (FX/'jian_draw.wav').exists() or not (FX/'blow0.wav').exists():
        effect('blow0',(0,steel,-3),(.003,split,-5),(.011,respeed(blaze,.95),-4),(.09,respeed(draw,.74),-13))
    effect('blow1',(0,snap,-2),(.0,respeed(rib,.72),-3),(.0,respeed(ash,.65),-4),(.065,veil,-7),(.32,drop,-12))
    effect('blow2',(0,bolt,-2),(.0,respeed(tin,.82),-8),(.028,split,-8),(.12,respeed(brass,.76),-9))
    effect('blow3',(0,respeed(ash,.69),-3),(.0,respeed(robe,1.46),-5),(.038,glass,-6),(.054,respeed(ring,1.1),-9))
    effect('blow4',(0,respeed(split,.75),-3),(.0,latch,-4),(.004,respeed(steel,.55),-5),(.047,blaze,-4),(.135,respeed(tin,.783),-6))
    effect('blow5',(0,respeed(sting,.72),-3),(.008,wash,-4),(.014,respeed(brass,1.29),-10),(.145,foam,-8))
    effect('shade',(0,whistle,-5),(.0,shadow,-3),(.058,drop,-10))
    effect('gong',(0,brass,-4),(.0,wood,-7))
    effect('embers',(0,tin,-8),(.001,blaze,-3),(.17,respeed(tin,1.321),-6))
    effect('surge',(0,soften(foam[::-1],.19,.4),-5),(.0,willow,-8))
    print(len(list(FX.glob('*.wav'))),'isolated accents',flush=True)

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('masters',type=Path)
    cli.add_argument('--only',choices=['foley','scores','suite'])
    cli.add_argument('--destination',type=Path,default=ROOT/'build',help='directory for --only suite')
    opt=cli.parse_args()
    masters=opt.masters
    manifest=json.loads((masters/'manifest.json').read_text()) if (masters/'manifest.json').exists() else {}
    for d in [FX,SCORE]:d.mkdir(parents=True,exist_ok=True)
    if opt.only=='suite':suite(opt.destination)
    if opt.only in (None,'scores'):scores()
    if opt.only in (None,'foley'):foley()

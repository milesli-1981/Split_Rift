"""Original nonmusical cue bank for the combat timeline. Requires numpy."""
import math, wave
from pathlib import Path
import numpy as np

OUT=Path(__file__).resolve().parents[2]/'rift'/'music'
OUT.mkdir(parents=True,exist_ok=True)
rate=32000
gen=np.random.default_rng(8745)

def voice(length):
    return np.zeros(round(length*rate))

def partial(dest,time,duration,hz,end,level,attack=.002,decay=4.,noise=0.,q=.28):
    n=min(len(dest)-int(time*rate),round(duration*rate))
    if n<2:return
    t=np.arange(n)/rate
    dt=np.maximum(t/duration,0.)
    env=np.minimum(1,t/attack)*np.exp(-decay*dt)*np.minimum(1,(n-np.arange(n))/100)
    freq=end+(hz-end)*np.exp(-dt*5)
    tone=np.sin(np.cumsum(2*math.pi*freq/rate))
    if noise:
        # A band of air or metal, spectrally separate from the main transient.
        f=np.fft.rfftfreq(n,1/rate)
        spectrum=np.fft.rfft(gen.standard_normal(n))
        air=np.fft.irfft(spectrum*np.exp(-.5*((f-hz)/(q*hz))**2),n)
        tone=tone*(1-noise)+noise*air/(np.std(air)+1e-8)*.62
    dest[int(time*rate):int(time*rate)+n]+=env*tone*level

def chime(v,time,f,d,level):
    for mul,l,r in [(1,1,4),(2.66,.38,6),(4.37,.14,7),(1.009,.4,5)]:
        partial(v,time,d,f*mul*1.04,f*mul,level*l,.003,r)

def impact(v,time,low,gain):
    partial(v,time,.28,low*2.85,low,gain,.002,5)
    partial(v,time,.27,440,120,gain*.64,.001,5,1,.84)
    partial(v,time,.079,2381,500,gain*.41,.001,6,1,.7)

def sweep(v,time,d,f,level):
    partial(v,time,d,f,86,level,d*.34,3,1,.44)
    partial(v,time+.03,d,f*3,130,level*.6,d*.29,4,.96,.5)
    partial(v,time,d*.8,f*.5,78,level*.29,d*.24,5)

def save(name,v,echo=.15):
    for k,g in [(888,.35),(1597,.23),(2553,.15),(3857,.09),(7304,.05)]:
        v[k:]+=v[:-k]*g*echo*2
    x=np.tanh(v)
    x*=.76/max(.7,np.max(np.abs(x)))
    with wave.open(str(OUT/(name+'.wav')),'wb') as f:
        f.setparams((1,2,rate,0,'NONE','NONE'))
        f.writeframes(np.asarray(x*31000,dtype='<i2').tobytes())

v=voice(.18);partial(v,0,.095,1680,570,.47,.002,5);partial(v,0,.05,3650,600,.37,.001,6,1);save("tick",v)
v=voice(.42);chime(v,0,735,.3,.49);impact(v,0,133,.27);save("ok",v)
v=voice(.83);sweep(v,0,.37,370,.62);chime(v,.081,570,.59,.36);save("focus",v,.38)
v=voice(.46);chime(v,0,912,.38,.36);partial(v,0,.27,380,1240,.21,.031,4);save("tier",v)
v=voice(.28);impact(v,0,133,.58);partial(v,.015,.25,1150,510,.32,.002,4,.86);save("pop",v)
v=voice(.16);partial(v,0,.14,2064,165,.68,.001,5,.86,.52);save("hit",v)
v=voice(.48);sweep(v,0,.14,1461,.48);partial(v,0,.126,2127,1399,.38,.001,5,.56);chime(v,.019,1583,.41,.28);partial(v,.025,.27,761,1011,.25,.004,5,.28);save("return",v,.21)
v=voice(.75);impact(v,0,73,1.13);impact(v,.061,51,.85);sweep(v,0,.53,601,.97);save("hurt",v,.4)
v=voice(1.54);impact(v,0,63,1.04);sweep(v,0,1.12,315,1.75);chime(v,.056,185,1.3,.62);save("boom",v,.63)
v=voice(1.7);chime(v,0,109,1.52,.73);sweep(v,0,.76,561,.82);impact(v,.11,57,.82);save("boss",v,.42)
v=voice(.39);partial(v,0,.33,461,525,.44,.02,3,.31);partial(v,.077,.29,1029,816,.23,.025,4,.4);save("warn",v)
v=voice(1.6);impact(v,0,74,.91);chime(v,.03,390,1.32,.43);sweep(v,.012,.81,500,.78);save("finish",v,.48)
v=voice(.8);impact(v,0,67,1);partial(v,.0,.7,183,99,1.38,.005,5,1,.74);partial(v,0,.38,3246,45,.84,.001,5,1,.82);save("thunder",v)
v=voice(.45);chime(v,0,309,.4,.48);partial(v,0,.37,288,240,.24);save("string",v)
for i,hz in enumerate([758,1195,387,829,276,561]):
    v=voice(.24)
    partial(v,0,.159,hz,hz*.72,.44,.003,4,.67)
    partial(v,0,.068,hz*3,441,.43,.001,6,1,.56)
    save("shot"+str(i),v)
    v=voice(1.18)
    if i==0:
        for t in [0,.08,.115]:
            sweep(v,t,.40,1270,.94)
            partial(v,t,.43,2353,715,.22,.018,5)
        chime(v,.025,1204,.78,.23)
    if i==1:
        sweep(v,0,.39,729,1.13)
        for j in range(7):partial(v,j*.023,.079,1976,283,.58,.001,5,1)
        chime(v,.07,565,.97,.43)
    if i==2:
        partial(v,0,.55,139,911,.48,.034,3)
        sweep(v,.04,.46,3201,1.19)
    if i==3:
        for t in [0,.09,.18,.27]:chime(v,t,1150,.63,.29)
        sweep(v,0,.47,1206,.92)
        partial(v,.036,.45,2369,699,.25,.058,4)
    if i==4:
        for t in [0,.065,.11,.154]:
            impact(v,t,143,.54)
            chime(v,t,414,.19,.22)
        sweep(v,.02,.64,513,.66)
    if i==5:
        chime(v,0,179,1.12,.47)
        partial(v,0,.80,736,359,.26,.003,5)
        sweep(v,.02,.43,377,.74)
    save("cast"+str(i),v,.3)

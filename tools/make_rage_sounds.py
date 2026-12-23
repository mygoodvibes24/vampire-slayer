"""Dominic's rage: two roars, the breath before it and the one after, made from noise and sine waves here: nothing recorded,
nothing borrowed. A throat is a buzz at the pitch of his voice, broken up as the cords let go of it, through the few
resonances of an open mouth. Needs numpy and ffmpeg."""
import os, subprocess
import numpy as np
SR=44100; rng=np.random.default_rng(21); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/assets/audio/')
def t(d): return np.arange(int(SR*d))/SR
def n(d): return rng.standard_normal(int(SR*d))
def lp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(fr/f)**4)**.5,len(x))
def hp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X*(1-1/(1+(fr/f)**4)**.5),len(x))
def ring(x,f,w): # one resonance
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+1j*(fr-f)/(w/2))*(fr>20),len(x))
def save(name,x,peak=.9,q=4):
    x=x/np.abs(x).max()*peak; k=int(.01*SR); x[-k:]*=np.linspace(1,0,k)
    p=subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),OUT+name+'.ogg'],input=x.astype('f4').tobytes()); assert p.returncode==0
def shape(T,pts): return np.interp(T,[p[0] for p in pts],[p[1] for p in pts])
def roar(d,f0,seed):
    T=t(d)
    wob=1+.035*lp(n(d),14)/lp(n(d),14).std()+.02*np.sin(2*np.pi*6.1*T+seed)
    f=shape(T,[(0,f0*.62),(.10,f0),(.30,f0*1.34),(.62*d,f0*1.22),(d,f0*.58)])*wob
    ph=2*np.pi*np.cumsum(f)/SR
    buzz=sum(np.sin(k*ph+.3*k*k)/k**.75 for k in range(1,46))
    # the cords catch only every other time, and shake: that is what makes a voice rough
    half=.5+.5*np.sin(ph*.5+seed); shake=.5+.5*np.sin(2*np.pi*np.cumsum(27+6*np.sin(2*np.pi*3*T))/SR)
    rough=.30+.95*half**2*(.55+.45*shake)
    air=hp(n(d),500)*(.35+.65*half)*1.5
    src=buzz*rough*shape(T,[(0,.5),(.12,1),(.7*d,1),(d,.35)])+air*shape(T,[(0,.8),(.15,.55),(.6*d,.8),(d,1.4)])
    open_=shape(T,[(0,0),(.16,1),(.7*d,1),(d,.25)])
    a=sum(ring(src,fr,w)*g for fr,w,g in [(430,120,1.0),(950,170,.35),(2300,300,.14),(3100,400,.07)]) # nearly shut
    b=sum(ring(src,fr,w)*g for fr,w,g in [(690,140,1.0),(1130,180,.80),(2450,300,.33),(3300,420,.18)]) # wide open
    y=a*(1-open_)+b*open_
    chest=lp(buzz*rough,190)*.55
    y=y/np.abs(y).max()+chest/np.abs(chest).max()*.42
    env=np.clip(T/.055,0,1)*np.clip((d-T)/(.42*d),0,1)**1.3
    y=np.tanh(y*env*2.1)
    wall=np.zeros(len(y)+int(.5*SR)); wall[:len(y)]=y # the street gives a little of it back
    for at,g in [(.043,.20),(.079,.15),(.131,.12),(.21,.08),(.31,.05)]:
        i=int(at*SR); wall[i:i+len(y)]+=lp(y,1700)*g
    return hp(wall,45)
save('rage_roar_1',roar(1.02,104,0.0)); save('rage_roar_2',roar(1.10,98,1.9))
def breath(d,up,rasp):
    T=t(d); x=n(d)
    f=shape(T,[(0,.8),(1*d,1.35)] if up else [(0,1.2),(d,.72)])
    lo=sum(ring(x,fr,w)*g for fr,w,g in [(520,380,1),(1350,520,.7),(2700,900,.4)]); hi=sum(ring(x,fr*1.35,w)*g for fr,w,g in [(520,380,1),(1350,520,.8),(2700,900,.55)])
    k=(f-f.min())/(f.max()-f.min()+1e-9); y=lo*(1-k)+hi*k
    return y*(1+rasp*np.sin(2*np.pi*np.cumsum(31+9*np.sin(2*np.pi*2.2*T))/SR))
x=np.zeros(int(1.25*SR))
for at,d,up,g,r in [(0,.46,True,.55,.25),(.50,.26,False,.8,.6),(.80,.42,True,.9,.45)]: # in through his teeth, out, and in
    b=breath(d,up,r)*np.sin(np.pi*np.clip(t(d)/d,0,1))**(1.3); i=int(at*SR); x[i:i+len(b)]+=b*g
save('rage_breath',hp(x,220),.6,3)
d=1.7; b=breath(d,False,.18)*np.clip(t(d)/.14,0,1)*np.clip((d-t(d))/1.3,0,1)**1.6
save('rage_out',hp(b,180),.55,3)

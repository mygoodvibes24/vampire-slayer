"""The Doorman's growl, a heartbeat and a bandage, made from noise and sine waves here: nothing recorded, nothing borrowed. Needs numpy and ffmpeg."""
import os, subprocess
import numpy as np
SR=44100; rng=np.random.default_rng(7); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/assets/audio/')
def t(d): return np.arange(int(SR*d))/SR
def lp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(fr/f)**4)**.5,len(x))
def hp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X*(1-1/(1+(fr/f)**4)**.5),len(x))
def n(d): return rng.standard_normal(int(SR*d))
def save(name,x,peak=.89,q=4):
    x=x/np.abs(x).max()*peak; k=int(.004*SR); x[-k:]*=np.linspace(1,0,k)
    p=subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),OUT+name+'.ogg'],input=x.astype('f4').tobytes()); assert p.returncode==0
def put(a,b,at,g=1):
    i=int(at*SR); e=min(len(a),i+len(b)); a[i:e]+=b[:e-i]*g
def growl(f,d,seed):
    T=t(d); wob=1+.10*np.sin(2*np.pi*3.1*T+seed)+.05*lp(n(d),9)/.02*.05
    ph=2*np.pi*np.cumsum(f*(1+.35*np.sin(np.pi*T/d))*wob)/SR
    saw=sum(np.sin(ph*k+k*k)/k**.8 for k in range(1,26))
    rough=.55+.45*np.sign(np.sin(ph*.5+.6*np.sin(2*np.pi*21*T))) # the cords catch every other time
    x=saw*lp(rough,320)+lp(hp(n(d),300),1400)*2.2*(.4+.6*np.abs(np.sin(ph*.5)))
    y=sum(lp(hp(x,a),b)*g for a,b,g in [(70,260,1.0),(380,620,.9),(900,1300,.45)]) # a big chest, a throat, a mouth
    return np.tanh(y/np.abs(y).max()*2.2)*np.clip(T/.12,0,1)*np.clip((d-T)/.45,0,1)**1.5
save('growl_1',growl(52,1.15,0),.85); save('growl_2',growl(46,1.4,2),.85)
x=np.zeros(int(.7*SR))
for at,g in [(0,1),(.24,.7)]: T=t(.2); put(x,np.sin(2*np.pi*(48*T+14*(1-np.exp(-T*30))/30))*np.exp(-T*20)*np.clip(T/.006,0,1),at,g)
save('heartbeat',x,.8)
x=np.zeros(int(.8*SR))
for at,d,g in [(0,.28,.8),(.24,.2,.5),(.42,.34,1)]: T=t(d); put(x,lp(hp(n(d),700),4200)*np.sin(np.pi*T/d)**2*(1+.8*np.sin(2*np.pi*38*T)),at,g)
save('cloth',x,.5)

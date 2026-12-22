"""The story's own sounds, made from noise and sine waves here: nothing recorded, nothing borrowed. The radio's click
and static, fists on a glazed door, a street lamp giving out, a door bolt, a low swell. Needs numpy and ffmpeg."""
import os, subprocess
import numpy as np
SR=44100; rng=np.random.default_rng(14); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/assets/audio/')
def t(d): return np.arange(int(SR*d))/SR
def n(d): return rng.standard_normal(int(SR*d))
def lp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(fr/f)**4)**.5,len(x))
def hp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X*(1-1/(1+(fr/f)**4)**.5),len(x))
def put(a,b,at,g=1):
    i=int(at*SR); e=min(len(a),i+len(b)); a[i:e]+=b[:e-i]*g
def save(name,x,peak=.89,q=4):
    x=x/np.abs(x).max()*peak; k=int(.006*SR); x[-k:]*=np.linspace(1,0,k)
    p=subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),OUT+name+'.ogg'],input=x.astype('f4').tobytes()); assert p.returncode==0
def click(f=1900,k=420): T=t(.03); return np.sin(2*np.pi*f*T)*np.exp(-T*k)+n(.03)*np.exp(-T*700)*.5
def static(d): T=t(d); return hp(lp(n(d),3300),700)*(.55+.45*np.clip(lp(n(d),14)*22,-1,1))*np.clip(T/.015,0,1)*np.clip((d-T)/.06,0,1)
for name,d,g in [('radio_in_1',.34,.30),('radio_in_2',.26,.34)]:
    x=np.zeros(int((d+.1)*SR)); put(x,click(),0); put(x,static(d),.02,g); put(x,click(1300,300),d+.02,.35); save(name,x,.6)
x=np.zeros(int(.2*SR)); put(x,click(1500,500),0,.8); put(x,static(.09),.01,.22); put(x,click(1100,400),.10,.5); save('radio_key',x,.5)
def thump(f,g=1):
    T=t(.42); b=np.sin(2*np.pi*(f*T+26*(1-np.exp(-T*45))/45))*np.exp(-T*17)
    glass=sum(np.sin(2*np.pi*q*T+q)*np.exp(-T*w) for q,w in [(412,26),(957,38),(1730,55)])*.16*(1+.7*np.sign(np.sin(2*np.pi*61*T)))
    return (b+glass+lp(n(.42),900)*np.exp(-T*60)*.9)*g*np.clip(T/.002,0,1)
for i,row in enumerate([[(0,1),(.30,.9),(.58,1)],[(0,.9),(.13,.8),(.48,1),(.62,.85)]]):
    x=np.zeros(int(1.15*SR))
    for at,g in row: put(x,thump(74+rng.uniform(-6,6)),at,g)
    save(f'pound_{i+1}',x,.85)
T=t(1.5); hum=sum(np.sin(2*np.pi*100*k*T+k)/k for k in range(1,14)); cut=np.where(T<.95,(np.sin(2*np.pi*13*T+3*np.sin(2*np.pi*3.7*T))>-.35)*1.,0); cut=lp(cut,260)
x=hum*cut*.32*np.clip(T/.05,0,1); T2=t(.25); put(x,(hp(n(.25),900)*np.exp(-T2*55)*1.4+np.sin(2*np.pi*140*T2)*np.exp(-T2*28)),.95,1); put(x,sum(np.sin(2*np.pi*f*t(.5))*np.exp(-t(.5)*14)*.1 for f in (3120,4710,5230)),1.0); save('lamp_out',x,.7)
x=np.zeros(int(.9*SR))
for at,f,g in [(0,520,.7),(.05,300,.9),(.36,240,1)]: T=t(.2); put(x,(np.sin(2*np.pi*f*T)*np.exp(-T*60)+np.sin(2*np.pi*f*2.76*T)*np.exp(-T*90)*.5+hp(n(.2),1200)*np.exp(-T*120)*.6),at,g)
T=t(.34); put(x,lp(hp(n(.34),300),1600)*np.sin(np.pi*T/.34)**2*(1+np.sin(2*np.pi*27*T)),.5,.35); save('bolt',x,.6)
x=np.zeros(int(2.1*SR)) # a payphone's bell, twice
for at in (0,.62):
    d=.42; T=t(d); gate=np.clip(T/.008,0,1)*np.exp(-np.clip(T-.36,0,1)*28); hits=.55+.45*np.sign(np.sin(2*np.pi*21*T))
    put(x,sum(np.sin(2*np.pi*f*T)*a for f,a in [(1190,1),(1487,.9),(2710,.35),(3340,.25)])*lp(hits,160)*gate,at)
    put(x,sum(np.sin(2*np.pi*f*t(.7))*a for f,a in [(1190,.5),(1487,.4)])*np.exp(-t(.7)*9)*.5,at+d-.01)
save('ring',x,.6)
D=7.0; T=t(D); e=np.sin(np.pi*np.clip(T/D,0,1)**1.4)**2
x=(np.sin(2*np.pi*41*T)+.7*np.sin(2*np.pi*43.6*T+1)+.35*np.sin(2*np.pi*82.6*T+.5*np.sin(2*np.pi*.4*T))+lp(n(D),190)*.9+hp(lp(n(D),900),420)*.10*(1+np.sin(2*np.pi*.7*T)))*e; save('swell',x,.75,3)

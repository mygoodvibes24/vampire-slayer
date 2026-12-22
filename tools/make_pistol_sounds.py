"""The pistol's sounds, made from noise and sine waves here: nothing recorded, nothing borrowed. Needs numpy and ffmpeg."""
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
def shot(v):
    d=1.5; T=t(d); x=np.zeros(len(T))
    crack=hp(n(d),1200)*np.exp(-T*(95+v*10)); x+=crack*1.6
    body=lp(n(d),900-v*60)*np.exp(-T*26); x+=body*5.0
    f=62+v*4; x+=np.sin(2*np.pi*(f*T+ (150)*(1-np.exp(-T*38))/38))*np.exp(-T*15)*1.9
    x=np.tanh(x*1.5)
    # the street gives it back: slaps off the walls 26 m apart and a long dull tail
    y=x.copy()
    for at,g,c in [(.075,.30,2600),(.152,.22,1700),(.235,.15,1200),(.33,.10,900)]: put(y,lp(x,c),at*(1+.03*v),g)
    tail=lp(n(d),700)*np.exp(-T*4.2)*np.clip(T/.05,0,1); y+=tail*.30
    return y*np.clip((d-T)/.3,0,1)
for v in (0,1): save(f'pistol_shot_{v+1}',shot(v),.95)
def click(f,d=.05,s=90,noise=.6):
    T=t(d); return (sum(np.sin(2*np.pi*f*k*T+k)*a for k,a in [(1,1),(1.52,.6),(2.31,.5),(3.7,.3)])+hp(n(d),2500)*noise)*np.exp(-T*s)
x=np.zeros(int(.16*SR)); put(x,click(1900),0,.6); put(x,click(1200,s=140),.022); save('pistol_empty',x,.6)
x=np.zeros(int(.30*SR)); put(x,click(900,.08,60),0); put(x,lp(n(.12),1800)*np.exp(-t(.12)*30),.02,1.2); put(x,click(620,.1,50),.10,1.1); save('pistol_load',x,.8)
x=np.zeros(int(.26*SR)); put(x,lp(hp(n(.06),700),5000)*np.linspace(.2,1,int(.06*SR)),0,.7); put(x,click(1350,.12,42,1.0),.055,1.2); put(x,click(480,.1,60),.057,1.0); save('pistol_slide',x,.8)
x=np.zeros(int(.7*SR))
for at,g in [(0,1),(.11,.55),(.19,.35),(.245,.2),(.28,.12)]: put(x,click(4300+at*900,.12,38,.15),at,g)
save('case_drop',x,.5)
x=np.zeros(int(.5*SR)); put(x,hp(n(.08),1500)*np.exp(-t(.08)*70),0,1.4); T=t(.42); put(x,np.sin(2*np.pi*(2900*T-1900*T**2))*np.exp(-T*11)*.5,.01); put(x,lp(n(.2),1200)*np.exp(-t(.2)*30),0,1.6); save('ricochet',x,.7)
x=lp(hp(n(.22),900),5200)*np.clip(t(.22)/.05,0,1)*np.exp(-t(.22)*14); put(x,click(700,.05,90),.02,.4); save('holster',x,.5)
T=t(.9); x=hp(n(.9),2600)*np.exp(-T*4.5)*(0.6+.4*np.abs(lp(n(.9),30)/.03)).clip(0,2); save('silver_burn',x,.45)

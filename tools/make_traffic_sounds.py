"""The traffic's sounds, made from noise and sine waves here: nothing recorded, nothing borrowed. An old engine and
tyres on a wet street (one loop), two horns, brakes, a body against a bonnet. Needs numpy and ffmpeg."""
import os, subprocess
import numpy as np
SR=44100; rng=np.random.default_rng(27); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/assets/audio/')
def t(d): return np.arange(int(SR*d))/SR
def n(d): return rng.standard_normal(int(SR*d))
def band(x,lo,hi): # (round and round: what goes in as a loop comes out as one)
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR)
    return np.fft.irfft(X*(1-1/(1+(f/lo)**4)**.5)/(1+(f/hi)**4)**.5,len(x))
def put(a,b,at,g=1):
    i=int(at*SR); e=min(len(a),i+len(b)); a[i:e]+=b[:e-i]*g
def save(name,x,peak=.8,q=3,loop=False):
    x=x/np.abs(x).max()*peak
    if not loop: k=int(.008*SR); x[-k:]*=np.linspace(1,0,k)
    p=subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),OUT+name+'.ogg'],input=x.astype('f4').tobytes()); assert p.returncode==0
D=4.0; T=t(D) # every wave fits the four seconds a whole number of times
fire=sum(np.sin(2*np.pi*31*k*T+k*k+.25*np.sin(2*np.pi*1.5*T+k))*g for k,g in [(1,.8),(2,1),(3,.55),(4,.5),(6,.22),(8,.12)])
fire*=1+.18*np.sin(2*np.pi*15.5*T)
air=1+.35*np.interp(T,np.linspace(0,D,17),np.append(q:=rng.uniform(-1,1,16),q[0]))
wet=band(n(D),1100,5200)*air; wet/=wet.std(); road=band(n(D),90,420); road/=road.std()
save('car_by',fire/fire.std()*.42+road*.5+wet*.62,.7,3,True)
def horn(fs,d):
    T=t(d); s=sum(np.sin(2*np.pi*f*k*T*(1-.004*np.exp(-T*30))+k)*g for f in fs for k,g in [(1,.6),(2,.8),(3,1),(4,.6),(5,.5),(7,.25)])
    return band(np.tanh(s*.5),250,2600)*np.clip(T/.02,0,1)*np.clip((d-T)/.05,0,1)
def room(x,d=.5): # the walls of the street give it back
    y=np.concatenate([x,np.zeros(int(d*SR))]); z=y.copy()
    for at,g in [(.043,.30),(.081,.22),(.137,.16),(.211,.11),(.32,.06)]: k=int(at*SR); z[k:]+=band(y,150,1500)[:-k]*g
    return z
x=np.zeros(int(.62*SR)); put(x,horn((349,440),.16),0); put(x,horn((349,440),.26),.25); save('horn_1',room(x),.7)
save('horn_2',room(horn((311,392),1.0)),.7)
T=t(1.0); g=np.clip(T/.04,0,1)*np.exp(-np.clip(T-.35,0,9)*5)
f=1550-330*T; ph=2*np.pi*np.cumsum(f+40*band(n(1.0),2,14)*30)/SR
save('brakes',(np.sin(ph)*.35+np.sin(2.01*ph)*.12)*g*(.6+.4*np.sin(2*np.pi*23*T))+band(n(1.0),700,3600)*g*.9,.6)
T=t(.7); x=np.sin(2*np.pi*(58*T+34*(1-np.exp(-T*40))/40))*np.exp(-T*13)+band(n(.7),60,500)*np.exp(-T*24)*1.6
x+=sum(np.sin(2*np.pi*f*T+f)*np.exp(-T*w) for f,w in [(233,20),(391,26),(617,32),(1120,44)])*.13; save('bump',x*np.clip(T/.002,0,1),.85)

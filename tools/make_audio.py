"""合成全部音效與環境音樂（原創，無外部素材）"""
import numpy as np,wave,os
from scipy.signal import butter,sosfilt,fftconvolve
R=32000;O=os.path.join(os.path.dirname(__file__),'../assets/audio');os.makedirs(O,exist_ok=True);g=np.random.default_rng(3)
T=lambda d:np.arange(int(d*R))/R
N=lambda d:g.normal(0,1,int(d*R))
def f(x,lo=None,hi=None,o=2):
    if lo:x=sosfilt(butter(o,lo,'hp',fs=R,output='sos'),x)
    if hi:x=sosfilt(butter(o,hi,'lp',fs=R,output='sos'),x)
    return x
E=lambda d,k,a=.002:np.minimum(T(d)/a,1)*np.exp(-T(d)*k)
sweep=lambda a,b,d,k=8:np.sin(2*np.pi*np.cumsum(b+(a-b)*np.exp(-T(d)*k))/R)
def ir(d,k,hi):x=f(N(d),200,hi)*np.exp(-T(d)*k);return x/np.sqrt((x*x).sum())
def rev(x,d=1.2,k=5,hi=3500,m=.25):
    y=np.concatenate([x,np.zeros(int(d*R))]);return y+m*fftconvolve(y,ir(d,k,hi))[:len(y)]
def add(*xs):
    n=max(map(len,xs));o=np.zeros(n)
    for x in xs:o[:len(x)]+=x
    return o
sh=lambda x,t:np.concatenate([np.zeros(int(t*R)),x])
def save(n,x,v=.9,loop=False):
    x=np.tanh(x/np.abs(x).max()*1.3);x=x/np.abs(x).max()*v
    if not loop:x[-200:]*=np.linspace(1,0,200)
    w=wave.open(f'{O}/{n}.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes((x*32767).astype('<i2').tobytes());w.close()
def shot(d,body,crack,low,k):return rev(add(f(N(d),300,crack)*E(d,k,.0005)*1.3,f(N(d),60,body)*E(d,k*.45,.001),sweep(low*3,low,d,30)*E(d,k*.5)*1.1),1.1,5,2600,.35)
save('pistol',shot(.28,1800,9000,70,34));save('smg',shot(.16,2200,9000,95,48),.75);save('shotgun',add(shot(.5,1300,8000,48,15),sh(rev(f(N(.05),1500,6000)*E(.05,70)*.35,.2,20),.36),sh(rev(f(N(.05),1200,5000)*E(.05,70)*.4,.2,20),.5)))
save('rocket',rev(add(f(N(.9),100,1600)*E(.9,4,.02),sweep(300,60,.5,6)*E(.5,6)),1,4));save('boom',rev(add(f(N(1.6),20,900)*E(1.6,3,.003)*1.6,f(N(.3),500,7000)*E(.3,18,.001),sweep(150,26,1.4,5)*E(1.4,3)*1.8),1.8,2.6,1200,.5))
save('hit',add(f(N(.12),200,1500)*E(.12,40),sweep(260,90,.12,30)*E(.12,30)*.7),.6);save('head',rev(add(f(N(.22),400,4500)*E(.22,22),sweep(900,180,.2,25)*E(.2,18),sh(f(N(.2),600,3000)*E(.2,20)*.6,.05)),.3,14),.85)
def voice(f0,f1,d,fm,rough=.35,vib=6):
    t=T(d);p=f0+(f1-f0)*t/d+np.sin(t*vib*6.28)*f0*.05+f(N(d),None,14)*f0*1.1*rough*4;ph=np.cumsum(p)/R;src=(2*(ph%1)-1)+rough*N(d)*.5;src*=1+.6*np.sign(np.sin(2*np.pi*ph*.5))*rough;y=np.zeros_like(src)
    for q,b,a in fm:y+=a*sosfilt(butter(2,[max(40,q-b),q+b],'bp',fs=R,output='sos'),src)
    return y*np.sin(np.pi*np.clip(t/d,0,1))**.5
for i,(a,b,d) in enumerate([(92,70,1.3),(110,64,1.0),(78,96,1.5)]):save(f'moan{i}',rev(voice(a,b,d,[(480+i*90,130,1),(1050,200,.6),(2400,300,.25)]),.7,6),.7)
save('attack',rev(voice(150,95,.55,[(700,200,1),(1500,300,.7),(2800,500,.4)],.6),.4,8),.8);save('die',rev(voice(140,45,.8,[(600,200,1),(1200,250,.6)],.6),.6,6),.75);save('roar',rev(add(voice(62,40,1.9,[(300,120,1),(750,200,.8),(1700,400,.4)],.8,4),f(N(1.9),30,300)*np.sin(np.pi*T(1.9)/1.9)*.7),1.6,3,2200,.5))
save('bat',add(*[sh(sweep(4200,2600,.05,30)*E(.05,40),i*.07) for i in range(4)]),.35);save('spit',rev(add(f(N(.25),300,2500)*E(.25,14,.03),sweep(280,700,.2,10)*E(.2,14)*.7),.3,12),.6);save('splash',f(N(.3),200,2600)*E(.3,14,.006),.55)
save('hurt',add(voice(200,130,.3,[(650,180,1),(1300,250,.6)],.3),f(N(.2),50,500)*E(.2,20)),.8);save('dirt',f(N(.9),60,900)*np.abs(f(N(.9),None,18))*E(.9,2,.05),.6)
clk=lambda d=.05,h=5000:f(N(d),1200,h)*E(d,90,.0005)
save('reload0',add(clk(),sh(clk(.05,3500)*.7,.09)),.55);save('reload1',add(clk(.06,4000),sh(clk(.07,6000)*1.2,.12)),.65);save('empty',clk(.03,3000),.4);save('swap',f(N(.16),400,3000)*np.sin(np.pi*T(.16)/.16)*.5+np.pad(clk(),(int(.08*R),len(T(.16))-int(.08*R)-len(clk()))),.4)
save('pick',rev(add(*[sh(np.sin(2*np.pi*q*T(.3))*E(.3,12),i*.07) for i,q in enumerate((660,880,1320))]),.4,8),.5);save('up',rev(add(*[sh((np.sin(2*np.pi*q*T(.8))+.4*np.sin(4*np.pi*q*T(.8)))*E(.8,5,.01),i*.11) for i,q in enumerate((294,440,587,740,880))]),1.2,3),.6);save('ui',np.sin(2*np.pi*520*T(.07))*E(.07,50),.35)
for i in range(3):save(f'step{i}',f(N(.12),80,700+i*200)*E(.12,34,.004)+np.pad(f(N(.05),800,3000)*E(.05,60)*.12,(0,len(T(.12))-len(T(.05)))),.35)
save('throw',f(N(.22),500,2500)*np.sin(np.pi*T(.22)/.22),.35);save('wave',rev(add(*[np.sin(2*np.pi*q*T(2.4))*E(2.4,1.5+i*.5,.004)/(i+1) for i,q in enumerate((110,220.7,277,329,563,741))]),2,2,2500,.5),.7)
D=24.;t=T(D);per=lambda q:np.round(q*D)/D
def loopn(lo,hi,mod):
    x=f(np.tile(N(D),2),lo,hi)[int(D*R):];return x*(.55+.45*np.sin(2*np.pi*per(mod)*t+1))
amb=loopn(120,520,.09)*.55+loopn(500,1100,.13)*.12
for q in(41.2,55,82.4,61.7):
    amb+=np.sin(2*np.pi*per(q)*t+np.sin(2*np.pi*per(.21)*t)*1.5)*.055*(.6+.4*np.sin(2*np.pi*per(.043+q/2000)*t+q))
for s0 in g.uniform(0,D-2,9):
    c=np.sin(2*np.pi*4100*T(.5))*(np.sin(2*np.pi*22*T(.5))>0)*np.sin(np.pi*T(.5)/.5)*.012;i=int(s0*R);amb[i:i+len(c)]+=c
for s0 in(5.2,16.8):
    for k,(a,d) in enumerate(((430,.35),(400,.9))):
        h=np.sin(2*np.pi*np.cumsum(a-30*T(d)/d)/R)*np.sin(np.pi*T(d)/d)*.045;i=int((s0+k*.55)*R);amb[i:i+len(h)]+=h
save('ambient',amb,.6,True)
bpm=96;b=60/bpm;L=b*32;m=np.zeros(int(L*R)+R*3)
def put(x,at,v):i=int(at*R);m[i:i+len(x)]+=x*v
bass=[55,55,65.4,49]
for bar in range(8):
    r0=bass[bar//2]
    for k in range(8):put((2*((r0*T(b*.45))%1)-1)*E(b*.45,7,.004),(bar*4+k*.5)*b,.16*(1 if k%4 else 1.5))
    for k in(0,2.5):put(sweep(130,40,.3,22)*E(.3,10),(bar*4+k)*b,.8)
    for k in(1,3):put(f(N(.2),300,3500)*E(.2,20),(bar*4+k)*b,.13)
    for k in range(8):put(f(N(.05),5000)*E(.05,70),(bar*4+k*.5)*b,.04)
    for q in(4,4.757,6):
        d=b*4;w=(2*((r0*q*T(d))%1)-1)+(2*((r0*q*1.006*T(d))%1)-1);put(f(w,150,900)*np.sin(np.pi*T(d)/d)**.6,bar*4*b,.035)
n=int(L*R);m[:len(m)-n]+=m[n:];save('music',m[:n],.7,True)

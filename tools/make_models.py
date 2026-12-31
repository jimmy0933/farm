"""怪獸墓園 3D：用有號距離場 (SDF) 雕塑所有模型，烘焙環境遮蔽與骨架權重。
輸出 assets/models/*.mdl（JSON 標頭 + float32/int32 區塊，由 scripts/models.gd 讀取）
用法：python3 tools/make_models.py [模型名...]"""
import sys,json,os,struct
import numpy as np
from multiprocessing import Pool
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes
import fast_simplification as fs
OUT=os.path.join(os.path.dirname(__file__),'../assets/models')
A=lambda *v:np.array(v,np.float32)
_g=np.random.default_rng(7).random((32,32,32)).astype(np.float32)
def noise(p,f,o=2):
    r=0;a=1;s=0
    for i in range(o):
        q=(p*f*2**i+i*7.3).T
        r=r+a*map_coordinates(_g,q,order=1,mode='grid-wrap');s+=a;a*=.5
    return r/s*2-1
L=lambda v:np.sqrt((v*v).sum(-1))
# ---- 基本形 ----
def sph(c,r):c=A(*c);return lambda p:L(p-c)-r
def ell(c,r):
    c=A(*c);r=A(*r)
    def f(p):
        q=p-c;k0=L(q/r);k1=L(q/(r*r))+1e-9;return np.where(k0<.05,-r.min(),k0*(k0-1)/k1)
    return f
def cap(a,b,ra,rb=None):
    a=A(*a);b=A(*b);rb=ra if rb is None else rb;ab=b-a;n=(ab*ab).sum()+1e-9
    def f(p):
        t=np.clip(((p-a)@ab)/n,0,1);return L(p-a-t[:,None]*ab)-(ra+(rb-ra)*t)
    return f
def rot(rx=0,ry=0,rz=0):
    c,s=np.cos,np.sin
    X=np.array([[1,0,0],[0,c(rx),-s(rx)],[0,s(rx),c(rx)]]);Y=np.array([[c(ry),0,s(ry)],[0,1,0],[-s(ry),0,c(ry)]]);Z=np.array([[c(rz),-s(rz),0],[s(rz),c(rz),0],[0,0,1]])
    return (Y@X@Z).astype(np.float32)
def box(c,h,r=.01,R=None):
    c=A(*c);h=A(*h)-r
    def f(p):
        q=p-c
        if R is not None:q=q@R
        q=np.abs(q)-h;return L(np.maximum(q,0))+np.minimum(q.max(-1),0)-r
    return f
def cyl(c,rad,h,r=.01,ax=1,R=None):
    c=A(*c);o=[i for i in range(3) if i!=ax]
    def f(p):
        q=p-c
        if R is not None:q=q@R
        a=np.sqrt(q[:,o[0]]**2+q[:,o[1]]**2)-rad+r;b=np.abs(q[:,ax])-h+r;return np.minimum(np.maximum(a,b),0)+np.sqrt(np.maximum(a,0)**2+np.maximum(b,0)**2)-r
    return f
def tor(c,R0,r,ax=1):
    c=A(*c);o=[i for i in range(3) if i!=ax]
    return lambda p:np.sqrt((np.sqrt((p[:,o[0]]-c[o[0]])**2+(p[:,o[1]]-c[o[1]])**2)-R0)**2+(p[:,ax]-c[ax])**2)-r
def poly(c,h,n,rad,ax=1,rad2=None):  # n 角柱（可收尖）
    c=A(*c);rad2=rad if rad2 is None else rad2
    def f(p):
        q=p-c;t=np.clip(q[:,1]/(2*h)+.5,0,1);r=rad+(rad2-rad)*t;d=np.max([q[:,0]*np.cos(i*2*np.pi/n)+q[:,2]*np.sin(i*2*np.pi/n) for i in range(n)],0)-r
        return np.maximum(d*.85,np.abs(q[:,1])-h)
    return f
def smin(a,b,k):
    if k<=0:return np.minimum(a,b)
    h=np.maximum(k-np.abs(a-b),0)/k;return np.minimum(a,b)-h*h*k*.25
smax=lambda a,b,k:-smin(-a,-b,k)
def union(fs_,k=.05):
    def f(p):
        d=fs_[0](p)
        for g in fs_[1:]:d=smin(d,g(p),k)
        return d
    return f
hexc=lambda h:A(*[int(h[i:i+2],16)/255 for i in(1,3,5)])
class Part:
    def __init__(s,f,col,bone=0,k=0.,sub=False,col2=None,cloth=0.,rough=.75,nf=9.,cf=None):
        s.f=f;s.c=hexc(col);s.c2=hexc(col2) if col2 else s.c*.72;s.b=bone;s.k=k;s.sub=sub;s.cloth=cloth;s.r=rough;s.nf=nf;s.cf=cf
class Surf:
    def __init__(s,name,vox,tris,bump=0.,bf=20.,lod=0,ao=1.,uv=1.):s.n=name;s.v=vox;s.t=tris;s.bump=bump;s.bf=bf;s.p=[];s.lod=lod;s.ao=ao;s.uv=uv
    def add(s,f,col,*a,**k):s.p.append(Part(f,col,*a,**k));return s
    def d(s,p):
        d=None
        for q in s.p:
            x=q.f(p)
            d=x if d is None else (smax(d,-x,max(q.k,1e-4)) if q.sub else smin(d,x,q.k))
        return d
    def D(s,p):
        d=s.d(p);return d+noise(p,s.bf,3)*s.bump if s.bump else d
def mesh(S,lo,hi,nb,soft,all_d):
    n=[int(np.ceil((hi[i]-lo[i])/S.v))+1 for i in range(3)];ax=[lo[i]+np.arange(n[i],dtype=np.float32)*S.v for i in range(3)]
    vol=np.empty(n,np.float32)
    for i0 in range(0,n[0],12):
        X,Y,Z=np.meshgrid(ax[0][i0:i0+12],ax[1],ax[2],indexing='ij');vol[i0:i0+12]=S.D(np.stack([X,Y,Z],-1).reshape(-1,3).astype(np.float32)).reshape(X.shape)
    v,f,_,_=marching_cubes(vol,0);v=(v*S.v+np.array(lo)).astype(np.float32);f=f.astype(np.int64)
    out=[]
    for tgt in [S.t]+([S.lod] if S.lod else []):
        vv,ff=(v,f) if len(f)<=tgt else fs.simplify(v,f.astype(np.int32),1-tgt/len(f),agg=5);vv=vv.astype(np.float32);ff=np.asarray(ff,np.int64)
        fn=np.cross(vv[ff[:,1]]-vv[ff[:,0]],vv[ff[:,2]]-vv[ff[:,0]]);ok=L(fn)>1e-12;ff=ff[ok];fn=fn[ok]
        e=S.v*.8;N=np.stack([S.D(vv+A(*(e*(np.arange(3)==i))))-S.D(vv-A(*(e*(np.arange(3)==i)))) for i in range(3)],-1);N/=L(N)[:,None]+1e-9
        if ((fn*N[ff].mean(1)).sum(-1)>0).mean()>.5:ff=ff[:,[0,2,1]];fn=-fn  # Godot 正面為順時針
        fn=-fn
        # 依面法線主軸做方塊投影 UV，接縫處拆頂點
        axis=np.abs(fn).argmax(1);key=ff*3+axis[:,None];u,inv=np.unique(key.reshape(-1),return_inverse=True);idx=u//3;ua=u%3;P=vv[idx];NN=N[idx];ff=inv.reshape(-1,3)
        uv=np.where((ua==0)[:,None],P[:,[2,1]],np.where((ua==1)[:,None],P[:,[0,2]],P[:,[0,1]]))*A(1,-1)*S.uv
        ds=np.stack([np.abs(q.f(P)) if q.sub else np.maximum(q.f(P),0) for q in S.p],1)
        w=np.exp(-ds/max(.005,S.v*.55));w/=w.sum(1,keepdims=True)+1e-12
        w[~np.isfinite(w).all(1)]=1/len(S.p)
        col=np.zeros_like(P);cl=np.zeros(len(P),np.float32);ro=np.zeros(len(P),np.float32)
        for i,q in enumerate(S.p):
            c=q.cf(P) if q.cf else (lambda t:q.c*(1-t)+q.c2*t)(np.clip(noise(P,q.nf,3)*1.3+.45,0,1)[:,None]);col+=w[:,i:i+1]*c;cl+=w[:,i]*q.cloth;ro+=w[:,i]*q.r
        ao=np.ones(len(P),np.float32)
        for h,k in((.02,.5),(.05,.45),(.12,.4),(.26,.3)):h=h*S.ao;ao-=k*np.clip(1-all_d(P+NN*h)/h,0,1)*.75
        ao=np.clip(ao,.12,1)
        bw=np.zeros((len(P),nb),np.float32);bs=np.exp(-ds/soft)
        for i,q in enumerate(S.p):bw[:,q.b]=np.maximum(bw[:,q.b],bs[:,i])
        bw=bw**2;o=np.argsort(-bw,1)[:,:4]
        if o.shape[1]<4:o=np.pad(o,((0,0),(0,4-o.shape[1])))
        ww=np.take_along_axis(bw,o,1);
        if nb<4:ww[:,nb:]=0
        ww/=ww.sum(1,keepdims=True)+1e-12
        out.append(dict(p=P,n=NN,c=np.concatenate([np.clip(col,0,1),ao[:,None]],1),uv=uv,uv2=np.stack([cl,ro],1),b=o,w=ww,i=ff))
    return out
def save(name,surfs,bones=None,soft=.03,pad=.05,bounds=None):
    lo,hi=bounds;meta=dict(bones=bones or [],surfaces=[]);blob=b'';alld=lambda p:np.min([s.d(p) for s in surfs if s.n not in('glow',)] or [surfs[0].d(p)],0)
    for s in surfs:
        for l,m in enumerate(mesh(s,lo,hi,max(1,len(bones or [])),soft,alld)):
            meta['surfaces'].append(dict(name=s.n,lod=l,nv=len(m['p']),ni=int(m['i'].size)))
            for k in('p','n','c','uv','uv2'):blob+=m[k].astype('<f4').tobytes()
            if bones:blob+=m['b'].astype('<i4').tobytes()+m['w'].astype('<f4').tobytes()
            blob+=m['i'].astype('<i4').tobytes()
    h=json.dumps(meta).encode();h+=b' '*((-len(h))%4);open(f'{OUT}/{name}.mdl','wb').write(struct.pack('<I',len(h))+h+blob);return name+' '+' '.join(f"{s['name']}{s['lod']}:{s['ni']//3}" for s in meta['surfaces'])

# ================= 人形怪 =================
B=dict(root=0,chest=1,head=2,jaw=3,uaL=4,faL=5,uaR=6,faR=7,thL=8,shL=9,thR=10,shR=11)
def humanoid(o):
    s=o.get('s',1.);wd=o.get('w',1.);t=o.get('t',1.);hs=o.get('hs',1.2);sk,sk2=o['skin'];body=Surf('body',.0095*s,o.get('tris',9000),bump=o.get('bump',.0022)*s,bf=o.get('bf',26)/s,lod=2600,ao=s)
    P=lambda x,y,z:(x*s,y*s,z*s);sx=.2*wd;hx=.1*wd
    J={'root':P(0,.95,0),'chest':P(0,1.1,0),'head':P(0,1.5,.05),'jaw':P(0,1.6,.06)}
    for sd,n in((-1,'L'),(1,'R')):J['ua'+n]=P(sd*sx,1.42,.01);J['fa'+n]=P(sd*(sx+.045),1.3,.27);J['th'+n]=P(sd*hx,.92,0);J['sh'+n]=P(sd*(hx+.015),.51,.02)
    a=lambda f,c=sk,b='chest',k=.05,**kw:body.add(f,c,B[b],k*s,**{'col2':sk2,'rough':.62,**kw})
    # 軀幹
    T=[ell(P(0,1.33,.0),P(.165*wd,.17,.115*t)),ell(P(0,1.16,.005),P(.125*wd*o.get('belly',1),.15,.09*t*o.get('belly',1))),cap(P(-sx*.8,1.42,-.01),P(sx*.8,1.42,-.01),.062*s*t)]
    co=o.get('core',sk);a(T[0],co,k=.0);a(T[1],co);a(T[2]);hip=ell(P(0,.95,0),P(.14*wd,.1,.105*t));a(hip,b='root',k=.07)
    a(cap(P(0,1.42,.0),P(0,1.54,.05),.058*s*o.get('neck',1),.05*s*o.get('neck',1)),k=.05)
    if o.get('gut'):g=ell(P(0,1.1,.1),P(*o['gut']));T.append(g);a(g,k=.08)
    if o.get('ribs'):
        for i in range(4):
            for sd in(-1,1):a(cap(P(sd*.03,1.38-i*.045,.105),P(sd*.13,1.34-i*.045,.06),.013*s),'#cdbf96',k=.012,col2='#8f8158')
        a(cap(P(0,1.4,.112),P(0,1.23,.112),.013*s),'#cdbf96',k=.012,col2='#8f8158')
    legs=[];ar=o.get('arm',1.);lg=o.get('leg',1.)
    for sd,n in((-1,'L'),(1,'R')):
        S0,E=J['ua'+n],J['fa'+n];W0=P(sd*(sx+.0),1.35,.5)
        a(sph(S0,.066*s*ar),b='ua'+n,k=.06);a(cap(S0,E,.05*s*ar,.036*s*ar),b='ua'+n,k=.04);a(sph(E,.04*s*ar),b='fa'+n,k=.03);a(cap(E,W0,.043*s*ar,.026*s*ar),b='fa'+n,k=.03)
        hm=o.get('hand',1.15);w=np.array(W0);H=lambda x,y,z:tuple(w+np.array([sd*x,y,z])*s*hm)
        a(ell(H(0,-.005,.05),(.04*s*hm,.02*s*hm,.05*s*hm)),b='fa'+n,k=.025)
        for i,x in enumerate((-.03,-.011,.009,.028)):
            m=H(x*1.35,.012-abs(i-1.5)*.004,.125);e=H(x*1.6,-.025,.175);a(cap(H(x,0,.08),m,.0115*s*hm,.0095*s*hm),b='fa'+n,k=.012);a(cap(m,e,.0095*s*hm,.007*s*hm),b='fa'+n,k=.006);a(cap(e,H(x*1.62,-.052,.19),.0075*s*hm,.002*s*hm),'#2c2620',b='fa'+n,k=0,rough=.3,col2='#1c1815')
        m=H(-.062,-.01,.075);a(cap(H(-.03,-.005,.035),m,.013*s*hm,.01*s*hm),b='fa'+n,k=.012);a(cap(m,H(-.06,-.035,.115),.009*s*hm,.003*s*hm),b='fa'+n,k=.005)
        K=J['sh'+n];F=P(sd*(hx+.02),.09,-.01);a(cap(J['th'+n],K,.082*s*lg,.055*s*lg),b='th'+n,k=.06);a(cap(K,F,.055*s*lg,.036*s*lg),b='sh'+n,k=.03);legs.append((sd,n,J['th'+n],K,F))
        a(ell(P(sd*(hx+.025),.045,.055),P(.05*lg,.045,.125)),o.get('shoe','#2a211c'),b='sh'+n,k=.03 if not o.get('shoe') else .005,rough=.5,col2='#17120f')
    # 頭
    c=np.array(P(0,1.66,.085));h=s*hs;Q=lambda x,y,z:tuple(c+np.array([x,y,z])*h);R=lambda *r:tuple(np.array(r)*h);hd=lambda f,col=sk,k=.03,b='head',**kw:a(f,col,b,k*hs,**kw)
    hd(ell(Q(0,.035,-.015),R(.095,.108,.115)),k=.03);fc=o.get('face',sk);hd(ell(Q(0,-.02,.04),R(.07,.085,.07)),fc,k=.04);hd(cap(Q(-.05,.043,.082),Q(.05,.043,.082),.019*h),fc,k=.02)
    for x in(-1,1):hd(sph(Q(x*.052,-.018,.075),.022*h),fc,k=.025);hd(ell(Q(x*.1,.0,-.01),R(.012,.032,.022)),k=.012)
    hd(ell(Q(0,-.098,.045),R(.055,.03,.062)),k=.022,b='jaw')
    dk='#1b0d10'
    if o.get('cyclops'):hd(sph(Q(0,.02,.112),.043*h),dk,k=.012,sub=True,col2=dk)
    else:
        for x in(-1,1):hd(sph(Q(x*.037,.013,.108),.026*h),dk,k=.012,sub=True,col2=dk)
    hd(ell(Q(0,-.024,.122),R(.012,.02,.02)),dk,k=.008,sub=True,col2=dk);hd(ell(Q(0,-.067,.1),R(.048,.02,.055)),dk,k=.008,sub=True,col2=dk)
    for i in range(6):
        x=(i-2.5)*.0145;z=.108-abs(x)*.45;f=1.9 if o.get('fang') and i in(1,4) else 1
        hd(cap(Q(x,-.047,z),Q(x*1.0,-.047-.017*f,z+.004),.0068*h,.0028*h),'#d9cb9a',k=0,rough=.25,col2='#8a7440');x*=.93;hd(cap(Q(x,-.088,z-.004),Q(x,-.071+(.012*(f-1)),z),.0066*h,.003*h),'#cbbb85',k=0,b='jaw',rough=.25,col2='#7a6536')
    if o.get('hair'):
        r=np.random.default_rng(o.get('seed',1))
        for i in range(26):
            th=r.uniform(-2.6,-.55) if i%2 else r.uniform(-np.pi,np.pi);el_=r.uniform(.35,1.2);d=np.array([np.cos(th)*np.cos(el_),np.sin(el_),np.sin(th)*np.cos(el_)]);b0=np.array([0,.035,-.015])+d*[.09,.1,.108];e=b0+d*.018+np.array([0,-r.uniform(.015,.06),-.01]);hd(cap(Q(*b0),Q(*e),.012*h,.004*h),o['hair'],k=.008,rough=.85)
    # 衣物
    if o.get('shirt'):
        c1,c2=o['shirt'];tors=union(T,.05*s);base=o.get('hem',1.02)
        def shirt(p,off=.02*s):
            d=tors(p)-off-noise(p,9/s,2)*.007*s;q=(base*s-p[:,1])+noise(p*A(1,.35,1),16/s,2)*.07*s;d=np.maximum(d,q*.7);d=np.maximum(d,(p[:,1]-1.475*s)*.8)
            if o.get('holes',1):d=np.maximum(d,(noise(p+3.1*s,7/s,2)-.33)*.09*s)
            return d
        a(shirt,c1,k=0,col2=c2,cloth=1.,rough=.95)
        for sd,n in((-1,'L'),(1,'R')):
            S0=np.array(J['ua'+n]);E=np.array(J['fa'+n]);ln=o.get('sleeve',.75 if sd<0 else 1.15);ax=(E-S0)/np.linalg.norm(E-S0);g=cap(S0,S0+(E-S0)*min(ln,1),.07*s*ar,.054*s*ar);lim=np.linalg.norm(E-S0)*min(ln,.97)
            a((lambda g,S0,ax,lim:lambda p:np.maximum(g(p)-noise(p,11/s,2)*.006*s,((p-S0.astype(np.float32))@ax.astype(np.float32)-lim)+noise(p,24/s,2)*.045*s))(g,S0,ax,lim),c1,b='ua'+n,k=.012,col2=c2,cloth=1.,rough=.95)
    if o.get('pants'):
        c1,c2=o['pants'];a(lambda p:np.maximum(np.maximum(hip(p)-.02*s,p[:,1]-1.03*s),-1),c1,b='root',k=0,col2=c2,cloth=1.,rough=.9)
        for sd,n,h0,K,F in legs:
            cut=(.3 if sd<0 else .13)*s;g1=cap(h0,K,.102*s*lg,.072*s*lg);g2=cap(K,F,.072*s*lg,.062*s*lg)
            a((lambda g:lambda p:g(p)-noise(p,8/s,2)*.008*s)(g1),c1,b='th'+n,k=.02,col2=c2,cloth=1.,rough=.9);a((lambda g,cut:lambda p:np.maximum(g(p)-noise(p,9/s,2)*.008*s,cut-p[:,1]+noise(p*A(1,.3,1),22/s,2)*.07*s))(g2,cut),c1,b='sh'+n,k=.02,col2=c2,cloth=1.,rough=.9)
        a(tor(P(0,1.0,0),.135*s*wd,.017*s),'#3a2618',b='root',k=.004,cloth=.6,rough=.5) if wd<1.2 else 0
    glow=Surf('glow',.004*s*hs,700,ao=s)
    def eye(cx,r,iris):
        c0=A(*cx)
        def cf(p):
            q=(p-c0)/r;m=np.sqrt(q[:,0]**2+q[:,1]**2);z=q[:,2]>0;k=np.where((m<.28)&z,0,np.where((m<.62)&z,1,2));return np.stack([A(.03,.0,.0),hexc(iris),hexc(o.get('sclera','#fff0a8'))])[k]
        glow.add(sph(cx,r),'#ffffff',B['head'],cf=cf)
    if o.get('cyclops'):eye(Q(0,.02,.088),.04*h,'#ff4a14')
    else:
        for x in(-1,1):eye(Q(x*.037,.013,.09),.0225*h,o.get('iris','#ff3a10'))
    surfs=[body,glow]
    if 'extra' in o:o['extra'](o,surfs,a,P,Q,R,J,s,h)
    bones=[[k,[-1,0,1,2,1,4,1,6,0,8,0,10][i],[float(x) for x in J[k]]] for i,k in enumerate(B)]
    xb=o.get('xb',(.5,1.95,.72));return save(o['name'],surfs,bones,soft=.022*s,bounds=((-xb[0]*s,-.02*s,-.42*s),(xb[0]*s,xb[1]*s,xb[2]*s)))
def walker():
    def ex(o,S,a,P,Q,R,J,s,h):
        tie='#a8261c';a(cap(P(.0,1.45,.1),P(.012,1.3,.135),.013,.022),tie,k=0,col2='#6e1512',cloth=1);a(cap(P(.012,1.3,.135),P(.04,1.13,.135),.022,.006),tie,k=.004,col2='#6e1512',cloth=1)
        a(ell(Q(.03,.125,-.01),R(.055,.035,.06)),'#c96a70',b='head',k=.006,col2='#8a3a48',rough=.25,nf=45)
    return humanoid(dict(name='walker',skin=('#8ea667','#5c7547'),shirt=('#7892a6','#46586a'),pants=('#3d3a45','#25232c'),shoe='#2b211b',extra=ex,ribs=1,hair='#2a2420'))
def walker2():
    return humanoid(dict(name='walker2',skin=('#a3a98a','#6b7a68'),shirt=('#b08a4c','#6b4e28'),pants=('#4a5a4a','#2b372e'),shoe='#1f1a18',hair='#6b6258',seed=5,hem=.9,sleeve=.97,holes=0,hs=1.15,iris='#ffae10'))
def runner():
    def ex(o,S,a,P,Q,R,J,s,h):
        hood=ell(Q(0,.03,-.02),R(.128,.15,.145))
        def f(p):
            q=p-A(*Q(0,.0,.1));d=np.abs(hood(p)+.008)-.011;face=L(q/A(.085*h,.12*h,.11*h))-1;return np.maximum(np.maximum(d,-face*.07),A(*P(0,1.45,0))[1]-p[:,1])
        a(f,'#b8351f',b='head',k=0,col2='#6d1c14',cloth=1.,rough=.95);a(tor(P(0,1.475,.035),.085,.034),'#b8351f',k=.03,col2='#6d1c14',cloth=1.,rough=.95)
    return humanoid(dict(name='runner',w=.88,t=.85,skin=('#b3b98a','#73804f'),shirt=('#b8351f','#6d1c14'),pants=('#2f4454','#1b2833'),shoe='#d8d2c4',arm=.85,leg=.85,hem=.96,sleeve=.97,holes=1,extra=ex,hs=1.18,fang=1))
def brute():
    def ex(o,S,a,P,Q,R,J,s,h):
        for i in range(7):y=1.27-i*.05;a(cap(P(.05+.035,y+.01,.345-abs(i-3)*.016),P(.05-.035,y-.012,.345-abs(i-3)*.016),.007*s),'#1f1712',k=.002)
        a(cap(P(.05,1.3,.31),P(.05,.95,.31),.011*s),'#5a2f38',k=.01)
        m=Surf('metal',.007*s,900,ao=s);S.append(m)
        for x in(-1,1):m.add(cap(P(x*.16,1.42,.09),P(x*.13,1.2,.3),.014*s),'#77787a',1);m.add(cyl(P(x*.13,1.2,.31),.028*s,.012*s,.004,2),'#a08a5a',1)
    return humanoid(dict(name='brute',s=1.18,w=1.55,t=1.5,belly=1.4,gut=(.3,.27,.24),neck=1.6,arm=1.75,leg=1.6,hand=1.5,skin=('#7f9c5e','#54713f'),pants=('#4b3a2c','#2c2119'),shoe='#231a15',hs=1.15,extra=ex,xb=(.62,1.9,.8),fang=1,tris=10000))
def king():
    def ex(o,S,a,P,Q,R,J,s,h):
        gold=Surf('metal',.006*s,3200,ao=s);S.append(gold);g='#d9a03a'
        ring=lambda p:np.maximum(np.abs(L((p-A(*Q(0,0,-.015)))[:,[0,2]]*A(1,.86))-.097*h)-.006*h,np.abs(p[:,1]-Q(0,.105,0)[1])-.022*h);gold.add(ring,g,2)
        for i in range(8):t=i*np.pi/4+.39;x,z=np.sin(t)*.098,np.cos(t)*.112-.015;gold.add(cap(Q(x,.11,z),Q(x*1.18,.2 if i%2 else .165,z*1.18),.014*h,.003*h),g,2,.004*h);gold.add(sph(Q(x*1.18,.205 if i%2 else .17,z*1.18),.0085*h),'#f0c868',2)
        for sd,n in((-1,'uaL'),(1,'uaR')):
            for i in range(3):gold.add((lambda e:lambda p:np.maximum(np.abs(e(p))-.008*s,J['uaL'][1]-.02*s-p[:,1]+i*.0))(ell(P(sd*(.215+i*.018),1.43-i*.03,.01),P(.1-i*.01,.085,.115))),'#8f7440' if i else g,B[n],0)
            for i in range(3):gold.add(cap(P(sd*(.25+i*.025),1.5-i*.022,.01),P(sd*(.29+i*.045),1.6-i*.03,-.02),.018*s,.002*s),'#c9b98a',B[n])
        gold.add(tor(P(0,1.0,0),.16*s,.024*s),'#8f7440',0);gold.add(sph(P(0,1.0,.165),.036*s),g,0)
        def cape(p):
            y=p[:,1]/s;z=p[:,2]/s;x=p[:,0]/s;w=.2+(1.45-y)*.16;zc=-.13-(1.45-y)*.17+np.cos(x*34)*.018*(1.5-y)+x*x*.8;return np.maximum(np.maximum(np.abs(z-zc)-.011,np.abs(x)-w),np.maximum(y-1.47,.16-y+noise(p*A(1,.3,1),9/s,2)*.12))*s*.75
        a(cape,'#8a1c1c',k=0,col2='#4a0d14',cloth=1.,rough=.9);a(tor(P(0,1.47,.0),.14*s,.045*s),'#d9d0b8',k=.01,col2='#8d8570',nf=30,cloth=.3)
        S[1].add(sph(Q(0,.108,.1),.013*h),'#ff2a10',2,cf=lambda p:np.tile(A(1,.1,.03),(len(p),1)))
    return humanoid(dict(name='king',s=1.85,w=1.15,t=1.1,skin=('#9db565','#5d7a40'),shirt=('#3e2f57','#1f1830'),pants=('#28213a','#15111f'),shoe='#3a2a1c',extra=ex,hem=.8,holes=0,sleeve=1.1,arm=1.15,hand=1.4,hs=1.25,fang=1,xb=(.5,2.02,.76),tris=15000,iris='#ff2000',sclera='#ffd34a'))
def troll():
    def ex(o,S,a,P,Q,R,J,s,h):
        for x in(-1,1):a(cap(Q(x*.075,.09,.0),Q(x*.14,.15,.02),.026*h,.018*h),'#d6c9a2',b='head',k=.01,col2='#7f704a',rough=.4);a(cap(Q(x*.14,.15,.02),Q(x*.135,.23,.05),.018*h,.003*h),'#d6c9a2',b='head',k=.01,col2='#7f704a',rough=.4);a(cap(Q(x*.03,-.095,.105),Q(x*.036,-.035,.135),.011*h,.003*h),'#e6dab0',b='jaw',k=.003,rough=.3)
        def loin(p):
            y=p[:,1]/s;d=hipd(p)-.035*s;return np.maximum(d,np.maximum(y-1.02,.66-y+noise(p*A(1,.2,1),12/s,2)*.14)*s)
        hipd=lambda p:L(p[:,[0,2]]*A(1,1.15))-.27*s
        a(lambda p:np.maximum(loin(p),-(hipd(p)+.0*s)),'#6b4a2e',b='root',k=0,col2='#38251a',cloth=1.,rough=.95,nf=14)
        w=np.array(P(.33,1.35,.53));e=w+np.array([.02,.62,.3])*s*.8;a(cap(w-(e-w)*.25,e,.03*s,.1*s),'#6f4c30',b='faR',k=0,col2='#3c2718',cloth=.4,rough=.85,nf=16)
        m=Surf('metal',.009*s,1800,ao=s);S.append(m)
        for f in(.62,.86):m.add(cap(w+(e-w)*(f-.025),w+(e-w)*(f+.025),(.03+.07*f+.012)*s),'#6d6f72',7)
        for i in range(9):t=i*2.4;c=w+(e-w)*(.6+.045*i);d=np.array([np.cos(t),0,np.sin(t)]);m.add(cap(c+d*.07*s,c+d*.17*s,.02*s,.002*s),'#b5b3a8',7)
    return humanoid(dict(name='troll',s=1.95,w=1.65,t=1.6,belly=1.25,gut=(.24,.22,.15),neck=2.,arm=2.,leg=1.7,hand=1.7,skin=('#6f959b','#3f5f6c'),hs=1.32,cyclops=1,extra=ex,xb=(.66,2.1,1.0),tris=14000))
# ================= 其他怪物 =================
def spitter():
    b=Surf('body',.012,10000,bump=.004,bf=14,lod=2600);c,c2='#b0506f','#6a2a4c'
    b.add(ell((0,1.12,0),(.4,.46,.38)),c,0,col2=c2,rough=.3).add(ell((0,.72,0),(.46,.26,.44)),c,0,.16,col2=c2,rough=.3);b.add(tor((0,1.25,.3),.235,.05,2),'#8a3a5a',0,.05,rough=.3)
    for i in range(18):t=i*2.4;y=.72+i*.043;r=.42*np.sqrt(max(.05,1-((y-1.05)/.55)**2));b.add(sph((np.cos(t)*r,y,-abs(np.sin(t))*r if i%3 else np.sin(t)*r*.6-.1),.035+.02*(i%3)),'#d9a05c',0,.03,col2='#b0506f',rough=.25)
    b.add(ell((0,1.25,.36),(.21,.2,.2)),'#2a0a18',0,.03,sub=True,col2='#2a0a18');b.add(ell((0,.8,.44),(.24,.1,.16)),'#250812',0,.03,sub=True,col2='#250812',rough=.2)
    for i in range(9):x=(i-4)*.05;z=.44-abs(x)*.35;b.add(cap((x,.885-abs(x)*.12,z),(x,.82,z+.01),.018,.004),'#e2d5a4',0,.004,rough=.2);b.add(cap((x*.9,.7+abs(x)*.12,z),(x*.9,.765,z+.01),.017,.004),'#cdbd88',0,.004,rough=.2)
    bones=[['root',-1,[0,.7,0]]]
    for i in range(6):
        t=i*np.pi/3+.5;d=np.array([np.sin(t),0,np.cos(t)]);p0=d*.27+[0,.62,0];p1=d*.52+[0,.36,0];p2=d*.62+[0,.07,0];p3=d*.86+[0,.05,0];n=1+i;b.add(cap(p0,p1,.13,.09),c,n,.09,col2=c2,rough=.3).add(cap(p1,p2,.09,.06),c,n,.04,col2=c2,rough=.3).add(cap(p2,p3,.06,.018),c,n,.04,col2=c2,rough=.3);bones.append([f't{i}',0,[float(x) for x in p0]])
    g=Surf('glow',.009,1500);o=A(0,1.25,.24)
    def cf(p):
        q=(p-o)/.2;m=np.sqrt(q[:,0]**2+q[:,1]**2);an=np.arctan2(q[:,1],q[:,0]);ir=np.clip(.55+.45*np.sin(an*17),0,1)[:,None];iris=A(.05,.55,.42)*(1-ir)+A(.35,1,.6)*ir;k=(m<.24)&(q[:,2]>0);i=(m<.56)&(q[:,2]>0);return np.where(k[:,None],A(0,0,0),np.where(i[:,None],iris,A(.95,.9,.72)-np.clip(noise(p,30,2),0,1)[:,None]*A(.1,.4,.3)))
    g.add(sph(o,.2),'#ffffff',0,cf=cf);bones.append(['stalk',0,[0,1.5,0]])
    for x,y in((-.26,1.78),(0,1.9),(.26,1.78)):b.add(cap((x*.7,1.45,-.02),(x*1.25,y,.04),.05,.026),c,7,.05,col2=c2,rough=.3);g.add(sph((x*1.3,y+.05,.05),.06),'#ffc23a',7,cf=lambda p:np.tile(A(1,.62,.12),(len(p),1)))
    return save('spitter',[b,g],bones,soft=.05,bounds=((-1,-.03,-1),(1,2.05,1)))
def bat():
    b=Surf('body',.0075,8000,bump=.003,bf=45,lod=2200);c,c2='#5d4a6e','#34283f';bones=[['root',-1,[0,0,0]]];f='#3c2a44'
    b.add(ell((0,0,-.02),(.15,.17,.15)),c,0,col2=c2,nf=30).add(ell((0,.1,.08),(.115,.105,.105)),c,0,.05,col2=c2,nf=30).add(ell((0,.055,.175),(.05,.038,.04)),'#8a6d86',0,.03);b.add(ell((0,.028,.2),(.045,.02,.035)),'#2a0a12',0,.006,sub=True,col2='#2a0a12')
    for x in(-1,1):
        b.add(cap((x*.055,.17,.05),(x*.12,.36,.02),.05,.008),c,0,.02,col2=c2);b.add(cap((x*.065,.2,.09),(x*.112,.31,.055),.028,.004),'#a0708a',0,.004,sub=True);b.add(sph((x*.045,.12,.17),.03),'#120a10',0,.01,sub=True);b.add(cap((x*.022,.045,.205),(x*.022,-.005,.21),.009,.001),'#f0e6c0',0,.002,rough=.2);b.add(cap((x*.05,-.14,0),(x*.06,-.24,.04),.02,.008),c,0,.02,col2=c2)
        n=1 if x<0 else 3;bones+= [['w1',0,[x*.12,.06,-.02]],['w2',n,[x*.5,.2,-.02]]];S,E,W=(x*.12,.06,-.02),(x*.5,.2,-.02),(x*.72,.26,.02)
        b.add(cap(S,E,.026,.016),c,n,.03,col2=c2);b.add(cap(E,W,.016,.01),c,n+1,.01,col2=c2)
        tips=[(x*1.12,.16,-.08),(x*.98,-.1,-.13),(x*.74,-.22,-.12),(x*.42,-.22,-.08)]
        for i,t in enumerate(tips):b.add(cap(W if i<2 else E,t,.011,.004),c,n+1 if i<3 else n,.008,col2=c2)
        V=[(x*.12,.06),(x*.5,.2),(x*.72,.26),(x*1.12,.16),(x*1.0,.02),(x*.98,-.1),(x*.85,-.1),(x*.74,-.22),(x*.58,-.13),(x*.42,-.22),(x*.27,-.12),(x*.1,-.12)]
        def mem(p,V=np.array(V,np.float32),lo=None,x=x):
            d=np.full(len(p),1e9,np.float32);s=np.ones(len(p));q=p[:,:2]
            for i in range(len(V)):
                a_,b_=V[i],V[i-1];e=b_-a_;w=q-a_;t=np.clip((w@e)/(e@e),0,1);d=np.minimum(d,L(w-t[:,None]*e));c1=q[:,1]>=a_[1];c2_=q[:,1]<b_[1];c3=e[0]*w[:,1]>e[1]*w[:,0];s=np.where((c1&c2_&c3)|(~c1&~c2_&~c3),-s,s)
            z=-.02-np.abs(p[:,0])*.07-np.clip(.2-p[:,1],0,1)*.12;return np.maximum(d*s,np.abs(p[:,2]-z)-.0065).astype(np.float32)
        b.add(lambda p,m=mem,x=x:np.maximum(m(p),np.abs(p[:,0])-.5),f,n,.004,col2='#6d2c40',rough=.5,nf=6);b.add(lambda p,m=mem:np.maximum(m(p),.5-np.abs(p[:,0])),f,n+1,.004,col2='#6d2c40',rough=.5,nf=6)
    g=Surf('glow',.005,500)
    for x in(-1,1):g.add(sph((x*.045,.12,.155),.026),'#ffd21a',0,cf=lambda p,x=x:np.where((L((p-A(x*.045,.12,.181))*A(2.2,.8,1))<.017)[:,None],A(.05,0,0),A(1,.75,.08)))
    bones[1][0]='wL';bones[2][0]='wL2';bones[3][0]='wR';bones[4][0]='wR2'
    return save('bat',[b,g],bones,soft=.02,bounds=((-1.2,-.3,-.3),(1.2,.42,.3)))
def slime():
    j=Surf('jelly',.018,5000,bump=.006,bf=7,uv=1.);c='#2fd0a8';j.add(ell((0,.36,0),(.56,.48,.54)),c,col2='#1a9a90',rough=.08).add(ell((0,.09,0),(.7,.13,.68)),c,0,.2,col2='#1a9a90',rough=.08)
    for i in range(7):t=i*.9+.3;j.add(ell((np.cos(t)*.6,.05,np.sin(t)*.6),(.16+.05*(i%3),.06,.16)),c,0,.1,col2='#1a9a90',rough=.08)
    b=Surf('body',.012,3500,bump=.002,ao=1);w='#e0d5b0'
    b.add(ell((.0,.42,.12),(.15,.15,.16)),w,rough=.4).add(ell((0,.32,.2),(.1,.09,.09)),w,0,.05)
    for x in(-1,1):b.add(sph((x*.06,.42,.27),.043),'#1a1510',0,.01,sub=True,col2='#1a1510');b.add(cap((x*.25,.2,-.1),(x*.36,.4,-.05),.022),w,0,.0);b.add(sph((x*.36,.41,-.05),.035),w,0,.01)
    for i in range(5):b.add(cap(((i-2)*.026,.27,.27),((i-2)*.026,.225,.275),.012,.008),w)
    g=Surf('glow',.009,500);[g.add(sph((x*.06,.42,.235),.034),'#ffffff',cf=lambda p:np.tile(A(.6,1,.35),(len(p),1))) for x in(-1,1)]
    return save('slime',[b,g,j],None,bounds=((-.95,-.04,-.95),(.95,.95,.95)))
# ================= 場景物件 =================
def tomb(v):
    s=Surf('stone',.016,2600,bump=.006,bf=9,lod=700,uv=.7);c,c2='#a9b0a6','#76806f';m='#5f7a4a'
    crack=lambda p:np.maximum(np.abs(p[:,0]-.12+noise(p*A(0,1,0),7,3)*.1)-.008,np.maximum(.55-p[:,1],-(p[:,2]-.03)))
    if v==0:
        s.add(box((0,.42,0),(.4,.46,.1),.03),c,col2=c2).add(cyl((0,.86,0),.4,.1,.03,2),c,0,.01,col2=c2).add(box((0,.06,.02),(.52,.12,.24),.03),c,0,0,col2=m);s.add(cyl((0,.8,.115),.29,.02,.005,2),c2,0,.01,sub=True)
        for y,w in((.86,.2),(.76,.16),(.55,.24),(.46,.2)):s.add(box((0,y,.095),(w,.014,.03),.004),'#4c524a',0,.004,sub=True)
        s.add(crack,'#3f443c',0,.005,sub=True);bd=((-.65,-.12,-.35),(.65,1.36,.4))
    elif v==1:
        s.add(box((0,.12,0),(.42,.16,.28),.03),c,col2=m).add(box((0,.32,0),(.28,.1,.19),.03),c,0,0,col2=c2).add(box((0,.98,0),(.105,.66,.085),.025),c,0,.02,col2=c2).add(box((0,1.22,0),(.4,.1,.08),.025),c,0,.02,col2=c2).add(tor((0,1.22,0),.25,.045,2),c,0,.02,col2=c2);bd=((-.55,-.1,-.4),(.55,1.76,.4))
    elif v==2:
        s.add(box((0,.13,0),(.44,.18,.44),.03),c,col2=m).add(box((0,.4,0),(.33,.14,.33),.03),c,0,0,col2=c2).add(poly((0,1.2,0),.72,4,.24,1,.15),c,0,.02,col2=c2).add(poly((0,2.0,0),.1,4,.15,1,.01),c,0,.02,col2=c2);s.add(box((0,.95,.22),(.12,.18,.03),.01),c2,0,.01,sub=True);bd=((-.55,-.1,-.55),(.55,2.2,.55))
    elif v==3: # 斷裂的墓碑
        R=rot(.12,0,.16);s.add(lambda p:np.maximum(box((0,.4,0),(.36,.5,.09),.03,R)(p),(p[:,1]-.62-p[:,0]*.55+noise(p,8,3)*.12)*.8),c,col2=c2).add(ell((0,.02,.0),(.6,.12,.4)),'#5a5240',0,.05,col2=m).add(box((.35,.1,.38),(.24,.07,.17),.03,rot(.2,.6,.25)),c,0,.0,col2=c2);bd=((-.75,-.12,-.5),(.8,1.1,.7))
    else: # 天使像
        s.add(box((0,.18,0),(.4,.24,.4),.03),c,col2=m).add(box((0,.46,0),(.3,.08,.3),.03),c,0,0,col2=c2)
        s.add(lambda p:(L((p-A(0,.5,0))[:,[0,2]])-(.27-np.clip((p[:,1]-.5)/.85,0,1)*.13)-np.sin(np.arctan2(p[:,2],p[:,0])*11)*.014*np.clip(1.4-p[:,1],0,1))*.8+np.maximum(0,np.maximum(.5-p[:,1],p[:,1]-1.3)),c,0,.02,col2=c2)
        s.add(ell((0,1.32,0),(.16,.19,.12)),c,0,.06,col2=c2).add(ell((0,1.62,.03),(.09,.115,.1)),c,0,.03,col2=c2).add(ell((0,1.64,-.02),(.11,.12,.1)),c,0,.02,col2=c2)
        for x in(-1,1):
            s.add(cap((x*.16,1.4,.02),(x*.17,1.2,.13),.05,.04),c,0,.03,col2=c2).add(cap((x*.17,1.2,.13),(x*.02,1.33,.2),.04,.028),c,0,.02,col2=c2)
            for i in range(8):s.add(cap((x*(.08+.035*i),1.5-abs(i-2)*.02,-.12),(x*(.16+.055*i),.78+i*.105+max(0,i-4)*.06,-.17),.045,.026),c,0,.018,col2=c2)
            s.add(cap((x*.07,1.42,-.12),(x*.42,1.72,-.14),.06,.05),c,0,.05,col2=c2)
        bd=((-.8,-.1,-.5),(.8,2.1,.5))
    return save(f'tomb{v}',[s],bounds=bd)
def crypt():
    w=Surf('wall',.045,5200,bump=.01,bf=3,ao=4,uv=.42,lod=1500);c='#d5d3c8';w.add(poly((0,1.85,0),1.75,8,2.62),c,col2='#a7aa98',nf=1.2);w.add(poly((0,.18,0),.24,8,3.2),c,0,0,col2='#8b9a78',nf=1.2).add(poly((0,3.68,0),.16,8,3.02),c,0,.02,nf=1.2)
    for i in range(8):t=(i+.5)*np.pi/4;x,z=np.sin(t)*2.75,np.cos(t)*2.75;w.add(cyl((x,1.95,z),.2,1.65,.03),'#e2e0d6',0,.0,nf=2).add(box((x,3.5,z),(.29,.1,.29),.03,rot(0,t)),'#e2e0d6').add(box((x,.5,z),(.29,.12,.29),.03,rot(0,t)),'#e2e0d6')
    w.add(box((0,1.55,2.75),(1.0,1.45,.3),.04),c,0,.0).add(box((0,3.02,2.8),(1.15,.14,.36),.04),'#e2e0d6');w.add(lambda p:np.minimum(box((0,1.15,2.8),(.62,1.15,.5),.01)(p),cyl((0,2.2,2.8),.62,.5,.01,2)(p)),'#20262a',0,.02,sub=True,col2='#14181c')
    r=Surf('roof',.045,1800,bump=.012,bf=4,ao=4,uv=.5);r.add(poly((0,4.75,0),.95,8,3.15,1,.25),'#8aa0a2',col2='#566a70',nf=1.5)
    m=Surf('metal',.018,2600,ao=2);m.add(cap((0,5.6,0),(0,6.5,0),.05,.02),'#8a7440').add(sph((0,5.95,0),.16),'#a58a4a').add(cap((-.24,6.25,0),(.24,6.25,0),.03),'#8a7440')
    for x in(-.42,-.21,0,.21,.42):m.add(cyl((x,1.4,2.85),.024,1.3,.01),'#3c4348')
    for y in(.7,1.5,2.2):m.add(box((0,y,2.85),(.6,.03,.02),.008),'#3c4348')
    g=Surf('glow',.03,300);g.add(box((0,1.5,2.42),(.6,1.3,.03),.01),'#3fae7a',cf=lambda p:A(.12,.5,.33)*np.clip(1.25-p[:,1:2]/2.4,0,1))
    return save('crypt',[w,r,m,g],bounds=((-3.6,-.15,-3.6),(3.6,6.7,3.6)))
def tree(v):
    r=np.random.default_rng(20+v);s=Surf('bark',.042,5200,bump=.022,bf=3.5,lod=1300,ao=3,uv=.55);c,c2='#8d8378','#4d463f'
    def br(p,d,l,rad,n):
        m=p+d*l*.5+r.normal(0,.09,3)*l*.6;e=p+d*l+r.normal(0,.05,3)*l;s.add(cap(p,m,rad,rad*.82),c,0,rad*.7,col2=c2,nf=3);s.add(cap(m,e,rad*.82,rad*.62),c,0,rad*.5,col2=c2,nf=3)
        if n:
            for i in range(3 if n>2 else 2):
                q=d*.75+r.normal(0,.62,3);q[1]=q[1]*.6+.22;q/=np.linalg.norm(q);br(e if i<2 else m,q,l*r.uniform(.62,.82),max(rad*.6,.035),n-1)
    br(np.zeros(3),np.array([.06*(-1)**v,1,.05]),1.75,.34,4)
    for i in range(6):t=i*1.05+v;s.add(cap((np.cos(t)*.15,.32,np.sin(t)*.15),(np.cos(t)*.85,-.06,np.sin(t)*.85),.15,.05),c,0,.14,col2='#5f6b48')
    s.add(ell((.02,1.25,.34),(.1,.17,.14)),'#17120f',0,.04,sub=True,col2='#17120f');return save(f'tree{v}',[s],bounds=((-4,-.15,-4),(4,6.4,4)))
def lamp():
    m=Surf('metal',.011,3000);c='#3b4246';m.add(cyl((0,.12,0),.17,.12,.03),c).add(cyl((0,.3,0),.1,.09,.03),c,0,.02).add(cap((0,.3,0),(0,2.55,0),.05,.036),c,0,.02).add(tor((0,1.3,0),.045,.022),c,0,.01).add(cyl((0,2.6,0),.17,.025,.01),c).add(poly((0,3.23,0),.1,6,.23,1,.05),c).add(sph((0,3.38,0),.045),c)
    for i in range(6):t=(i+.5)*np.pi/3;m.add(cap((np.sin(t)*.14,2.6,np.cos(t)*.14),(np.sin(t)*.19,3.14,np.cos(t)*.19),.014),c)
    g=Surf('glow',.014,500);g.add(cap((0,2.72,0),(0,2.98,0),.095,.12),'#ffb040',cf=lambda p:A(1,.62,.2)*np.clip(1.2-np.abs(p[:,1:2]-2.85)*1.2,0,1));return save('lamp',[m,g],bounds=((-.3,-.03,-.3),(.3,3.5,.3)))
def fence():
    m=Surf('metal',.014,1500);c='#343b3f'
    for i in range(8):x=-.875+i*.25;m.add(cap((x,.0,0),(x,1.75,0),.018),c).add(cap((x,1.75,0),(x,1.98,0),.045,.004),c,0,.01)
    for y in(.3,1.55):m.add(box((0,y,0),(1.0,.028,.018),.006),c)
    return save('fence',[m],bounds=((-1.02,-.05,-.08),(1.02,2.05,.08)))
def pillar():
    s=Surf('stone',.025,900,bump=.007,bf=6,ao=2,uv=.6);c='#9fa49a';s.add(box((0,1.05,0),(.24,1.1,.24),.03),c,col2='#687260').add(box((0,.12,0),(.32,.2,.32),.03),c,col2='#5f7a4a').add(box((0,2.2,0),(.33,.09,.33),.03),c).add(sph((0,2.45,0),.2),c,0,.03);return save('pillar',[s],bounds=((-.45,-.1,-.45),(.45,2.75,.45)))
def barrel():
    m=Surf('paint',.013,2600);c='#c2331d';m.add(lambda p:np.maximum(L(p[:,[0,2]])-.335-.012*np.cos((p[:,1]-.5)*42)*(np.abs(p[:,1]-.5)<.36),np.abs(p[:,1]-.52)-.5),c,col2='#7e2415',nf=7,rough=.45)
    for y in(.03,.36,.68,1.01):m.add(tor((0,y,0),.34,.022),'#6e2015',0,.005,rough=.45)
    m.add(cyl((0,1.03,0),.3,.04,.01),'#8a2a1a',0,0,sub=True);g=Surf('glow',.01,500);g.add(lambda p:np.maximum(np.abs(L(p[:,[0,2]])-.352)-.007,np.maximum(np.maximum(-(p[:,1]-.4),(p[:,1]-.64)+np.abs(p[:,0])*1.7),-(p[:,2]))),'#ffb020',cf=lambda p:np.where(((np.abs(p[:,0])<.016)&(p[:,1]>.44)&(p[:,1]<.58))[:,None],A(.05,.02,0),A(1,.6,.08)));return save('barrel',[m,g],bounds=((-.42,-.03,-.42),(.42,1.1,.42)))
def pumpkin():
    s=Surf('body',.012,3000,ao=1);ang=lambda p:np.arctan2(p[:,2],p[:,0]);s.add(lambda p:(ell((0,.25,0),(.33,.26,.33))(p)+.022*np.abs(np.cos(ang(p)*5))),'#d8701c',col2='#9a4412',rough=.45).add(cap((0,.45,0),(.05,.62,.02),.04,.025),'#5f6a34',0,.03)
    def face(p):
        x,y=np.abs(p[:,0]),p[:,1];e=np.maximum(np.abs(y-.33)-.05,x-.1+np.abs(y-.29)*.0-(.05-(y-.33))*.45+np.maximum(0,.04-x)*3);m=np.maximum(np.abs(y-.17-x*x*1.6)-.035-.018*np.sign(np.sin(x*70)),x-.19);n=np.maximum(np.abs(y-.245)-.02,x-.018);return np.maximum(np.minimum(np.minimum(e,m),n),.12-p[:,2])
    s.add(face,'#ffb03a',0,.004,sub=True,col2='#ff8a1a');s.add(ell((0,.24,0),(.27,.2,.27)),'#ff9a2a',0,.0,sub=True);g=Surf('glow',.02,400);g.add(ell((0,.24,0),(.25,.19,.25)),'#ff8a1a',cf=lambda p:np.tile(A(1,.45,.06),(len(p),1)));return save('pumpkin',[s,g],bounds=((-.42,-.05,-.42),(.42,.7,.42)))
def rock():
    s=Surf('stone',.025,900,bump=.05,bf=3,ao=2,uv=.7);s.add(ell((0,.12,0),(.5,.3,.38)),'#8d938a',col2='#56604d').add(ell((.4,.05,.25),(.22,.16,.2)),'#8d938a',0,.05,col2='#5f7a4a');return save('rock',[s],bounds=((-.75,-.3,-.65),(.85,.6,.65)))
def loot():
    m=Surf('paint',.009,2200);m.add(box((0,.2,0),(.27,.2,.18),.03),'#e8e2d0',col2='#c4bca4',rough=.4).add(cap((-.09,.44,0),(.09,.44,0),.018),'#8a8478').add(cap((-.09,.44,0),(-.11,.39,0),.018),'#8a8478').add(cap((.09,.44,0),(.11,.39,0),.018),'#8a8478');g=Surf('glow',.008,400);g.add(box((0,.2,.175),(.035,.11,.014),.004),'#ff2a14',cf=lambda p:np.tile(A(1,.12,.05),(len(p),1))).add(box((0,.2,.175),(.11,.035,.014),.004),'#ff2a14',cf=lambda p:np.tile(A(1,.12,.05),(len(p),1)));r=[save('medkit',[m,g],bounds=((-.33,-.04,-.24),(.33,.5,.24)))]
    m=Surf('paint',.009,2200);m.add(box((0,.17,0),(.28,.17,.18),.015),'#5d6b3c',col2='#3c4727',rough=.6).add(box((0,.3,0),(.295,.05,.195),.012),'#4c5832',rough=.6).add(box((0,.17,.18),(.05,.07,.015),.005),'#2d3320');b=Surf('metal',.007,1500)
    for i in range(7):x=-.21+i*.07;b.add(cap((x,.32,0),(x,.44,0),.024),'#c9963a').add(cap((x,.44,0),(x,.5,0),.022,.006),'#a4552a')
    r.append(save('ammo',[m,b],bounds=((-.34,-.04,-.24),(.34,.56,.24))))
    m=Surf('paint',.004,2200);grid=lambda p:ell((0,0,0),(.075,.095,.075))(p)-.006*(np.cos(p[:,1]*150)*np.cos(np.arctan2(p[:,2],p[:,0])*6)>-.2);m.add(grid,'#556338',col2='#38431f',rough=.5);b=Surf('metal',.004,900);b.add(cyl((0,.105,0),.026,.025,.005),'#9a9c98').add(cap((.02,.13,0),(.07,.08,0),.01),'#9a9c98').add(cap((.07,.08,0),(.09,-.02,0),.01),'#9a9c98').add(tor((-.045,.125,0),.026,.005,2),'#c9a040');r.append(save('grenade',[m,b],bounds=((-.11,-.11,-.1),(.12,.17,.1))))
    m=Surf('paint',.006,900);m.add(cap((0,0,-.2),(0,0,.12),.045),'#59663a').add(cap((0,0,.14),(0,0,.3),.062,.012),'#b83a1c',0,.01);[m.add(box((np.cos(t)*.07,np.sin(t)*.07,-.2),(.045,.006,.05),.003,rot(0,0,t)),'#8a8c88') for t in(.8,2.36,3.93,5.5)];r.append(save('rocket',[m],bounds=((-.15,-.15,-.3),(.15,.15,.34))));return ' | '.join(r)
# ================= 第一人稱槍械（槍口朝 -z） =================
def fist(s,c,e,flip=1,k=1.):
    """戴手套的手 + 袖子：c 為握點，e 為手肘方向"""
    c=np.array(c);e=np.array(e);G,G2='#3a322c','#211c19';s.add(ell(c+[.0,.0,.012],(.034,.045,.04)),G,0,.0,col2=G2,cloth=.5,rough=.6)
    for i in range(4):y=.03-i*.02;s.add(cap(c+[flip*.03,y,.0],c+[flip*.022,y-.003,-.036],.0115),G,0,.008,col2=G2,cloth=.5,rough=.6);s.add(cap(c+[flip*.022,y-.003,-.036],c+[-flip*.022,y-.004,-.034],.0105),G,0,.006,col2=G2,cloth=.5,rough=.6)
    s.add(cap(c+[-flip*.026,.028,.012],c+[-flip*.03,.04,-.03],.0125,.0105),G,0,.01,col2=G2,cloth=.5,rough=.6);w=c+(e-c)*.2;s.add(cap(c+[0,-.01,.03],w,.03,.031),G,0,.02,col2=G2,cloth=.5,rough=.6);s.add(tor(w,.001,.036),'#7a7f3a',0,.01,cloth=1.)
    def sl(p):q=cap(w,e,.038,.056)(p);t=(p-w.astype(np.float32))@((e-w)/np.linalg.norm(e-w)).astype(np.float32);return q-np.sin(t*70+noise(p,9,2)*3)*.0016
    s.add(sl,'#6a5238',0,.004,col2='#40301f',cloth=1.,rough=.95)
def guns():
    r=[];M='#5a6166';D='#33383c';bd=((-.42,-.42,-.75),(.2,.2,.52))
    def go(n,fm,bounds):
        m=Surf('metal',.0034,7000,ao=.5,uv=3.);p=Surf('grip',.0036,4200,ao=.5,uv=3.);h=Surf('body',.0048,6500,bump=.0008,bf=60,ao=.5,uv=2.2);g=Surf('glow',.003,300,ao=.5);fm(m,p,h,g);r.append(save(n,[x for x in(m,p,h,g) if x.p],bounds=bounds))
    def pistol(m,p,h,g):
        m.add(box((0,.035,-.1),(.0165,.021,.15),.005),'#8b9296',col2='#6d7478');[m.add(box((x*.0165,.035,.015+i*.008),(.003,.017,.0018),.0005),D,0,0,sub=True) for x in(-1,1) for i in range(5)];m.add(box((.014,.045,-.08),(.008,.009,.028),.002),'#25292c',0,.001,sub=True)
        m.add(cyl((0,.036,-.25),.008,.012,.002,2),D).add(box((0,.062,-.232),(.003,.007,.006),.001),D).add(box((0,.062,.035),(.012,.006,.006),.001),D);m.add(box((0,.006,-.11),(.014,.012,.115),.004),M).add(lambda q:tor((0,-.022,-.045),.024,.0042,0)(q),M,0,.002).add(cap((0,-.008,-.04),(0,-.026,-.046),.004),D)
        p.add(box((0,-.05,.015),(.0165,.062,.027),.009,rot(-.22)),'#4a3626',col2='#2c1f16');g.add(sph((0,.0665,-.2285),.0035),'#5affa0',cf=lambda q:np.tile(A(.3,1,.5),(len(q),1)));fist(h,(0,-.055,.02),(.06,-.24,.42));fist(h,(-.012,-.075,.0),(-.27,-.27,.36),-1)
    go('gun_pistol',pistol,((-.36,-.36,-.29),(.16,.09,.5)))
    def shotgun(m,p,h,g):
        m.add(cyl((0,.042,-.38),.0145,.33,.002,2),M,col2=D).add(cyl((0,.042,-.72),.0105,.03,.001,2),'#0a0a0a',0,0,sub=True).add(cyl((0,.01,-.33),.0125,.27,.003,2),'#6d7478').add(box((0,.022,.01),(.021,.034,.105),.007),'#767d80',col2=M).add(box((.02,.03,-.01),(.006,.012,.04),.002),'#1a1c1e',0,.001,sub=True).add(sph((0,.06,-.695),.005),'#d9b04a').add(box((0,.026,-.58),(.012,.03,.01),.004),D).add(lambda q:tor((0,-.03,.04),.025,.0045,0)(q),D)
        p.add(box((0,.006,-.27),(.025,.024,.095),.012),'#7a4a28',col2='#4a2a15',nf=20);[p.add(box((0,.006,-.34+i*.02),(.03,.03,.0025),.001),'#3a2010',0,.003,sub=True) for i in range(8)];p.add(cap((0,.0,.1),(0,-.045,.2),.022,.024),'#7a4a28',0,.0,col2='#4a2a15',nf=20).add(box((0,-.075,.33),(.02,.056,.14),.014,rot(.2)),'#7a4a28',0,.03,col2='#4a2a15',nf=20);fist(h,(0,-.03,.12),(.09,-.26,.5));fist(h,(0,-.012,-.27),(-.27,-.28,.2),-1)
    go('gun_shotgun',shotgun,((-.36,-.4,-.74),(.18,.1,.56)))
    def smg(m,p,h,g):
        m.add(box((0,.03,-.07),(.022,.03,.17),.006),M,col2=D).add(box((0,.068,-.08),(.011,.01,.15),.002),D);[m.add(box((0,.077,-.21+i*.02),(.013,.004,.004),.001),D,0,0,sub=True) for i in range(14)];m.add(cyl((0,.034,-.3),.019,.075,.004,2),D);[m.add(cyl((np.cos(t)*.019,.034+np.sin(t)*.019,-.34+i*.022),.006,.009,.001,2),'#0c0d0e',0,.001,sub=True) for i in range(4) for t in(0,1.57,3.14,4.71)];m.add(cyl((0,.034,-.4),.0105,.04,.002,2),M);m.add(box((0,-.1,-.12),(.013,.1,.026),.005,rot(.16)),'#4a5054',col2=D).add(cap((0,.03,.1),(0,.03,.27),.007),D).add(box((0,.0,.28),(.01,.05,.008),.004),D).add(box((0,.1,-.03),(.016,.016,.034),.006),D).add(cyl((0,.1,-.03),.0115,.05,.001,2),'#101214',0,0,sub=True).add(lambda q:tor((0,-.02,-.0),.022,.0045,0)(q),D)
        p.add(box((0,-.06,.055),(.016,.055,.024),.009,rot(-.25)),'#23272a').add(box((0,.0,-.24),(.021,.018,.055),.008),'#23272a');g.add(sph((0,.1,-.045),.0035),'#ff3010',cf=lambda q:np.tile(A(1,.12,.03),(len(q),1)));fist(h,(0,-.06,.06),(.07,-.25,.46));fist(h,(0,-.01,-.245),(-.26,-.27,.2),-1)
    go('gun_smg',smg,((-.36,-.4,-.46),(.17,.14,.52)))
    def launcher(m,p,h,g):
        p.add(cyl((0,.03,-.16),.056,.42,.006,2),'#5b6838',col2='#39431f',nf=9).add(cyl((0,.03,-.62),.045,.12,.002,2),'#111111',0,0,sub=True);[m.add(cyl((0,.03,z),.063,.017,.005,2),M) for z in(-.56,-.3,.0,.22)];m.add(box((-.07,.1,-.16),(.012,.026,.05),.004),D).add(box((-.055,.085,-.16),(.02,.006,.02),.002),D);p.add(box((0,-.085,-.02),(.016,.055,.024),.009,rot(-.2)),'#23272a').add(box((0,-.075,-.3),(.016,.045,.022),.009),'#23272a');g.add(box((-.07,.104,-.212),(.008,.018,.003),.001),'#ff8a20',cf=lambda q:np.tile(A(1,.35,.05),(len(q),1)));p.add(cap((0,.03,-.52),(0,.03,-.64),.042,.008),'#b83a1c',col2='#7a2412');fist(h,(0,-.09,-.01),(.1,-.3,.4));fist(h,(0,-.08,-.3),(-.27,-.33,.14),-1)
    go('gun_rocket',launcher,((-.36,-.42,-.68),(.2,.15,.48)));return ' | '.join(r)
# ================= 其他地圖的怪物 =================
def glowc(*c):return lambda p:np.tile(A(*c),(len(p),1))
def mummy():
    def ex(o,S,a,P,Q,R,J,s,h):
        r=np.random.default_rng(3);w='#d8c9a0';w2='#a08c62'
        for i in range(9):a(tor(P(0,1.0+i*.055,.0),.135+.03*np.sin(i*.5),.02),w,b='chest' if i else 'root',k=.012,col2=w2,cloth=.0,rough=.95)
        for i in range(5):t=r.uniform(-.5,.5);a(tor(Q(0,-.06+i*.042,.0),.098*h*(1-.12*max(0,i-2)),.017*h),w,b='head',k=.01,col2=w2,rough=.95) if i not in(1,2) else a(cap(Q(-.09,-.03+i*.05,.05),Q(.05,.05+i*.03,.1),.018*h),w,b='head',k=.01,col2=w2,rough=.95) if i==2 else None
        for sd,n in((-1,'L'),(1,'R')):
            for q0,q1,b in((J['ua'+n],J['fa'+n],'ua'+n),(J['fa'+n],P(sd*.2,1.35,.5),'fa'+n),(J['th'+n],J['sh'+n],'th'+n),(J['sh'+n],P(sd*.12,.09,0),'sh'+n)):
                q0,q1=np.array(q0),np.array(q1);d=(q1-q0)
                for i in range(4):c=q0+d*(i+.5)/4;j=r.normal(0,.012,3);rr=(.075-.012*i/2) if b[0] in'ts' else .052-.003*i;a(ell(tuple(c+j),(rr*1.02,rr*.5 if b[0]!='f' else rr,rr*1.02 if b[0]!='f' else .024)),w,b=b,k=.008,col2=w2,rough=.95)
            a(cap(P(sd*.2,1.3,.42),P(sd*.24,.95,.44),.016,.007),w,b='fa'+n,k=.01,col2=w2,rough=.95)
        a(cap(Q(.07,.0,-.08),P(.16,1.2,-.16),.02,.01),w,b='head',k=.01,col2=w2,rough=.95)
    return humanoid(dict(name='mummy',skin=('#c9b98e','#8a7850'),core='#bcab80',hs=1.2,iris='#18b8ff',sclera='#b8f4ff',extra=ex,bump=.004,bf=34,shoe='#b5a57a',tris=10000))
def skeleton():
    def ex(o,S,a,P,Q,R,J,s,h):
        b='#e6dcc0';b2='#9c8c66'
        for i in range(5):
            for sd in(-1,1):a(cap(P(sd*.02,1.4-i*.05,.1),P(sd*.135,1.37-i*.05,.03),.013),b,k=.008,col2=b2);a(cap(P(sd*.135,1.37-i*.05,.03),P(sd*.05,1.38-i*.05,-.075),.012),b,k=.008,col2=b2)
        for i in range(7):a(sph(P(0,.98+i*.06,-.04),.027),b,b='chest' if i>1 else 'root',k=.01,col2=b2)
        for sd in(-1,1):a(ell(P(sd*.075,.97,.0),P(.065,.07,.045)),b,b='root',k=.02,col2=b2)
        m=Surf('metal',.007,2200,ao=s);S.append(m);m.add(lambda p:np.maximum(np.abs(L((p-A(*Q(0,.045,-.01)))/A(1,1,1.1))-.118*h)-.008,Q(0,.05,0)[1]-p[:,1]),'#6d5a3a',2,col2='#3e3020').add(tor(Q(0,.05,-.01),.117*h,.012),'#a07a3a',2)
        for x in(-1,1):m.add(cap(Q(x*.11,.09,-.01),Q(x*.2,.2,-.01),.022*h,.003*h),'#d6c9a2',2,.01)
        g=np.array(P(.2,1.34,.55));m.add(cap(g-[0,.13,0],g+[0,.1,0],.014),'#4a3020',7).add(box(g+[0,.11,0],(.08,.014,.02),.005),'#a07a3a',7).add(lambda p:np.maximum(box(g+[0,.45,0],(.034,.34,.007),.002)(p),(p[:,1]-(g[1]+.79)+np.abs(p[:,0]-g[0])*1.6)*.6),'#a9b4ba',7,col2='#6a5648')
    return humanoid(dict(name='skeleton',w=.92,t=.55,belly=.5,skin=('#e2d8ba','#a39470'),core='#1d1512',arm=.52,leg=.48,neck=.6,hand=1.2,hs=1.22,iris='#ff7a10',sclera='#ffd060',shoe='#cfc3a2',extra=ex,xb=(.5,2.35,.8),tris=10000))
def yeti():
    def ex(o,S,a,P,Q,R,J,s,h):
        r=np.random.default_rng(8);w='#e9f1f5';w2='#9fb9cc'
        for x in(-1,1):a(cap(Q(x*.08,.08,-.01),Q(x*.155,.13,.0),.027*h,.02*h),'#5a6a7a',b='head',k=.01,col2='#2c3640',rough=.4);a(cap(Q(x*.155,.13,.0),Q(x*.165,.22,.06),.02*h,.003*h),'#5a6a7a',b='head',k=.01,col2='#2c3640',rough=.4);a(cap(Q(x*.03,-.09,.105),Q(x*.036,-.03,.128),.01*h,.002*h),'#f4eed2',b='jaw',k=.003,rough=.3)
        def tuft(c,d,l,b,rr=.045):c=np.array(c);d=np.array(d);a(cap(tuple(c),tuple(c+d*l),rr*s,.004*s),w,b=b,k=.03,col2=w2,rough=.95)
        for i in range(46):t=r.uniform(0,6.28);y=r.uniform(.95,1.5);q=.2 if y>1.15 else .17;tuft(P(np.sin(t)*q*1.25,y,np.cos(t)*q*.95),(np.sin(t)*.45,-.85,np.cos(t)*.45),.13*s,'chest' if y>1.02 else 'root')
        for sd,n in((-1,'L'),(1,'R')):
            for q0,q1,b in((J['ua'+n],J['fa'+n],'ua'+n),(J['fa'+n],P(sd*.3,1.35,.46),'fa'+n),(J['th'+n],J['sh'+n],'th'+n),(J['sh'+n],P(sd*.16,.12,0),'sh'+n)):
                q0,q1=np.array(q0),np.array(q1)
                for i in range(7):t=r.uniform(0,6.28);c=q0+(q1-q0)*(i+.5)/7;tuft(c+np.array([np.sin(t),0,np.cos(t)])*.05*s,(np.sin(t)*.4,-.9,np.cos(t)*.4),.12*s,b,.04)
        for i in range(34):t=i*.37;q=1+.12*(i%3);tuft(P(np.sin(t)*.2*q,1.04-.05*(i%3),np.cos(t)*.17*q),(np.sin(t)*.16,-.97,np.cos(t)*.16),.3*s,'root',.055)
        a(tor(P(0,1.05,0),.2*s,.026*s),'#6a4628',b='root',k=.008,col2='#3a2414',rough=.7)
        for i in range(14):t=r.uniform(1.2,5.1);tuft(Q(np.sin(t)*.08,.05+r.uniform(-.05,.05),np.cos(t)*.09),(np.sin(t)*.5,-.8,np.cos(t)*.5),.09*s,'head',.035)
    return humanoid(dict(name='yeti',s=1.2,w=1.4,t=1.4,belly=1.35,neck=1.9,arm=1.75,leg=1.55,hand=1.55,skin=('#e6eef3','#a3bccd'),face='#5d8fb0',shoe='#4f7c9a',bump=.007,bf=30,hs=1.25,fang=1,iris='#0a6aff',sclera='#d8f6ff',extra=ex,xb=(.72,1.98,.85),tris=14000))
def golem():
    def ex(o,S,a,P,Q,R,J,s,h):
        r=np.random.default_rng(12);g=S[1];g.v=.012;g.t=5200;lava=lambda p:A(1,.32,.03)+np.clip(noise(p,5,2),0,1)[:,None]*A(0,.45,.12)
        def slab(c,b,z,q=None):c=np.array(c);R_=rot(*r.uniform(-.5,.5,3));a(box(tuple(c),tuple(np.array(z)*s),.03*s,R_),'#3a3231',b=b,k=.012,col2='#1b1718',rough=.8,nf=5)
        for x,y,z,b in((-.17,1.4,.1,'chest'),(.16,1.42,.11,'chest'),(0,1.24,.17,'chest'),(-.12,1.12,.14,'chest'),(.14,1.1,.13,'chest'),(-.17,1.36,-.14,'chest'),(.17,1.36,-.14,'chest'),(0,1.18,-.16,'chest'),(0,.97,.12,'root'),(-.17,.97,0,'root'),(.17,.97,0,'root')):slab(P(x*1.25,y,z*1.35),b,(.1,.075,.06))
        for sd,n in((-1,'L'),(1,'R')):
            a(ell(P(sd*.36,1.5,0),P(.17,.13,.16)),'#3a3231',b='ua'+n,k=.02,col2='#1b1718',nf=5);[a(cap(P(sd*(.32+.07*i),1.56,-.03+.05*i),P(sd*(.38+.12*i),1.78-.05*i,-.08),.05*s,.006*s),'#241d1e',b='ua'+n,k=.01,col2='#5a2a18') for i in range(3)]
            for q0,q1,b,w in((J['ua'+n],J['fa'+n],'ua'+n,.1),(J['fa'+n],P(sd*.33,1.35,.48),'fa'+n,.12),(J['th'+n],J['sh'+n],'th'+n,.1),(J['sh'+n],P(sd*.17,.14,0),'sh'+n,.11)):
                q0,q1=np.array(q0),np.array(q1)
                for i in range(3):slab(q0+(q1-q0)*(i+.6)/3+r.normal(0,.03,3)*s,b,(w*.75,w*.6,w*.7))
                g.add(cap(tuple(q0),tuple(q1),.08*s if b[0] in'fu' else .083*s),'#ffffff',B[b],.03*s,cf=lava)
        g.add(ell(P(0,1.28,0),P(.285,.25,.212)),'#ffffff',1,.03*s,cf=lava).add(ell(P(0,1.0,0),P(.24,.13,.18)),'#ffffff',0,.05*s,cf=lava)
        for x in(-1,1):a(cap(Q(x*.07,.09,0),Q(x*.16,.2,-.02),.035*h,.004*h),'#241d1e',b='head',k=.01,col2='#5a2a18')
        g.add(ell(Q(0,-.06,.07),R(.045,.025,.045)),'#ffffff',2,cf=lava)
    return humanoid(dict(name='golem',s=2.0,w=1.6,t=1.6,belly=1.2,neck=1.8,arm=1.9,leg=1.75,hand=1.75,skin=('#3a3231','#191516'),shoe='#241d1e',bump=.007,bf=12,hs=1.25,iris='#ffffff',sclera='#ffb020',extra=ex,xb=(.8,2.1,1.0),tris=16000))
def scorpion():
    b=Surf('body',.012,9000,bump=.002,bf=26,lod=2400);c,c2='#a8622a','#5a2c16';kw=dict(col2=c2,rough=.32);bones=[['root',-1,[0,.3,0]]]
    b.add(ell((0,.34,.12),(.25,.13,.3)),c,0,**kw)
    for i in range(5):b.add(ell((0,.35,-.1-i*.1),(.25-.028*i,.125-.008*i,.09)),c,0,.012,**kw)
    b.add(ell((0,.36,.36),(.17,.09,.1)),c2,0,.03,col2='#2c140c',rough=.3)
    n=1
    for x in(-1,1):
        p=[np.array(v)*A(x,1,1) for v in((.18,.32,.32),(.42,.38,.5),(.36,.34,.8))];bones.append(['cL' if x<0 else 'cR',0,[float(v) for v in p[0]]]);b.add(cap(p[0],p[1],.05,.045),c,n,.03,**kw).add(cap(p[1],p[2],.05,.07),c,n,.02,**kw).add(ell(p[2]+[0,0,.06],(.1,.085,.15)),c,n,.02,**kw)
        b.add(cap(p[2]+[x*.05,0,.16],p[2]+[x*.0,0,.4],.05,.008),c2,n,.02,col2='#2c140c',rough=.3).add(cap(p[2]+[-x*.06,0,.14],p[2]+[-x*.06,0,.36],.035,.006),c2,n,.02,col2='#2c140c',rough=.3);n+=1
    T=[(0,.38,-.55),(0,.56,-.78),(0,.84,-.86),(0,1.1,-.76),(0,1.24,-.52),(0,1.2,-.3)];pr=0
    for i in range(5):
        if i in(0,2,4):bones.append([f'q{i//2}',pr,[float(v) for v in T[i]]]);pr=n;n+=1
        b.add(cap(T[i],T[i+1],.075-.007*i,.062-.007*i),c,pr,.012,**kw)
    b.add(ell((0,1.2,-.27),(.075,.085,.095)),c,pr,.01,**kw).add(cap((0,1.2,-.2),(0,1.06,-.02),.035,.004),'#1c0d0a',pr,.02,rough=.2)
    for x in(-1,1):
        for i in range(4):
            z=.25-i*.15;p0=A(x*.18,.3,z);p1=A(x*.48,.5,z+(.12-.09*i));p2=A(x*.78,.0,z+(.2-.15*i));bones.append([f'l{(0 if x<0 else 4)+i}',0,[float(v) for v in p0]]);b.add(cap(p0,p1,.036,.028),c,n,.02,**kw).add(cap(p1,p2,.028,.008),c2,n,.008,col2='#2c140c',rough=.3);n+=1
    g=Surf('glow',.006,700);[g.add(sph((x*.06,.42,.41-abs(x)*.02),.022 if abs(x)<1.5 else .015),'#ffffff',0,cf=glowc(1,.75,.1)) for x in(-1,1,-2,2)]
    return save('scorpion',[b,g],bones,soft=.02,bounds=((-.9,-.03,-1.05),(.9,1.36,1.32)))
def spider():
    b=Surf('body',.012,10000,bump=.006,bf=38,lod=2600);c,c2='#4b3a66','#1e1630';kw=dict(col2=c2,rough=.6);bones=[['root',-1,[0,.45,0]]]
    b.add(ell((0,.52,.12),(.2,.15,.23)),c,0,**kw).add(ell((0,.62,-.38),(.33,.3,.38)),c,0,.05,**kw)
    for i in range(6):
        for x in(-1,1):b.add(ell((x*(.1+.02*i),.86-abs(i-2)*.035,-.18-i*.08),(.04,.035,.045)),'#c43a6a',0,.01,col2='#7a1c48',rough=.4)
    r=np.random.default_rng(4)
    for i in range(60):t=r.uniform(0,6.28);u=r.uniform(-.2,1.3);d=A(np.cos(t)*np.cos(u),np.sin(u),np.sin(t)*np.cos(u));q=A(0,.62,-.38)+d*A(.32,.29,.37);b.add(cap(q,q+d*.09,.012,.002),c2,0,.01,col2=c2)
    for x in(-1,1):b.add(cap((x*.06,.48,.3),(x*.07,.36,.4),.045,.03),c2,0,.02,col2=c2).add(cap((x*.07,.36,.4),(x*.04,.22,.38),.02,.003),'#e8dcc0',0,.005,rough=.2)
    n=1
    for x in(-1,1):
        for i in range(4):
            z=.24-i*.09;p0=A(x*.15,.5,z);p1=A(x*.55,.98,z+(.3-.2*i));p2=A(x*.88,.45,z+(.5-.33*i));p3=A(x*1.02,.0,z+(.58-.38*i));bones.append([f'l{(0 if x<0 else 4)+i}',0,[float(v) for v in p0]]);b.add(cap(p0,p1,.045,.034),c,n,.02,**kw).add(sph(p1,.045),'#c43a6a',n,.01,col2='#7a1c48').add(cap(p1,p2,.036,.026),c,n,.01,**kw).add(cap(p2,p3,.026,.007),c2,n,.006,col2=c2);n+=1
    g=Surf('glow',.006,900)
    for x,y,z,q in((.05,.57,.325,.034),(.115,.59,.28,.026),(.04,.635,.28,.02),(.1,.65,.22,.018)):[g.add(sph((e*x,y,z),q),'#ffffff',0,cf=glowc(.45,1,.15)) for e in(-1,1)]
    return save('spider',[b,g],bones,soft=.02,bounds=((-1.15,-.03,-.95),(1.15,1.1,.95)))
def snowman():
    b=Surf('body',.012,8000,bump=.007,bf=16,lod=2400);c,c2='#eef5fa','#a9c4d8';kw=dict(col2=c2,rough=.85);k='#4a3222'
    b.add(ell((0,.42,0),(.48,.45,.46)),c,0,**kw).add(ell((0,1.02,0),(.35,.32,.33)),c,0,.05,**kw).add(ell((0,1.48,0),(.26,.25,.25)),c,1,.04,**kw)
    b.add(ell((0,1.36,.22),(.15,.05,.1)),'#1a2430',1,.01,sub=True,col2='#1a2430');[b.add(cap(((i-2.5)*.045,1.4,.235-abs(i-2.5)*.012),((i-2.5)*.045,1.35,.24-abs(i-2.5)*.012),.017,.003),'#cfeaff',1,.002,rough=.1) for i in range(6)]
    for x in(-1,1):b.add(sph((x*.1,1.54,.22),.05),'#10161c',1,.01,sub=True,col2='#10161c').add(cap((x*.05,1.6,.24),(x*.17,1.67,.2),.02),k,1,.005,col2='#2a1c12')
    b.add(cap((0,1.49,.23),(.02,1.47,.5),.045,.006),'#e2701c',1,.004,col2='#a84a10',rough=.6);[b.add(sph((0,.88+i*.14,.335-abs(i-1)*.012),.03),'#1a1c20',0,.002) for i in range(3)]
    b.add(tor((0,1.27,0),.2,.055),'#c2302a',0,.01,col2='#7a1a1c',cloth=.0).add(cap((.12,1.25,.2),(.2,.92,.34),.05,.055),'#c2302a',0,.01,col2='#7a1a1c')
    b.add(cyl((0,1.7,0),.27,.018,.01),'#23262e',1,.004).add(cyl((0,1.86,0),.17,.16,.02),'#23262e',1,.01).add(cyl((0,1.76,0),.178,.03,.005),'#c2302a',1)
    for x,n in((-1,2),(1,3)):b.add(cap((x*.3,1.08,.02),(x*.62,1.22,.25),.03,.024),k,n,.01,col2='#2a1c12').add(cap((x*.62,1.22,.25),(x*.72,1.34,.55),.024,.016),k,n,.01,col2='#2a1c12');[b.add(cap((x*.72,1.34,.55),(x*(.72+.09*(i-1)),1.44+.02*i,.68),.013,.005),k,n,.005,col2='#2a1c12') for i in range(3)]
    g=Surf('glow',.006,500);[g.add(sph((x*.1,1.54,.205),.036),'#ffffff',1,cf=glowc(.2,.75,1)) for x in(-1,1)]
    return save('snowman',[b,g],[['root',-1,[0,0,0]],['head',0,[0,1.28,0]],['aL',0,[-.3,1.08,.02]],['aR',0,[.3,1.08,.02]]],soft=.03,bounds=((-.95,-.03,-.55),(.95,2.08,.78)))
def shroom():
    b=Surf('body',.012,9000,bump=.003,bf=16,lod=2400);c,c2='#d9cba8','#8f7f62';kw=dict(col2=c2,rough=.6)
    b.add(ell((0,.55,0),(.3,.42,.28)),c,0,**kw).add(ell((0,.4,.02),(.36,.28,.33)),c,0,.06,**kw)
    cap_=lambda p:np.maximum(ell((0,.98,0),(.62,.5,.62))(p),(.97-np.minimum(L(p[:,[0,2]]),.6)*.15-p[:,1]))
    b.add(cap_,'#b8282e',1,.02,col2='#6a1226',rough=.25,nf=5)
    for i in range(17):t=i*2.4;u=.25+.075*(i%9)*1.6;d=A(np.cos(t)*np.sin(u),np.cos(u),np.sin(t)*np.sin(u));b.add(ell(tuple(A(0,.98,0)+d*A(.62,.5,.62)),(.05+.03*(i%3),)*3),'#f0e4c4',1,.008,col2='#c8b48c')
    b.add(ell((0,.46,.33),(.15,.06,.12)),'#2a0f14',0,.015,sub=True,col2='#2a0f14');[b.add(cap(((i-2)*.05,.505,.32-abs(i-2)*.012),((i-2)*.05,.455,.335-abs(i-2)*.012),.018,.004),'#efe6c8',0,.002,rough=.2) for i in range(5)]
    for x in(-1,1):b.add(sph((x*.1,.68,.25),.05),'#1a0c10',0,.01,sub=True,col2='#1a0c10').add(cap((x*.04,.735,.28),(x*.17,.785,.22),.022),c2,0,.01,col2='#5c4e3a');b.add(cap((x*.3,.52,.05),(x*.46,.42,.25),.065,.05),c,4 if x<0 else 5,.04,**kw).add(ell((x*.17,.07,.06),(.13,.09,.18)),c2,2 if x<0 else 3,.03,col2='#5c4e3a')
    g=Surf('glow',.007,1600);[g.add(sph((x*.1,.68,.235),.035),'#ffffff',0,cf=glowc(.9,1,.2)) for x in(-1,1)]
    return save('shroom',[b,g],[['root',-1,[0,.1,0]],['cap',0,[0,.9,0]],['fL',0,[-.17,.25,0]],['fR',0,[.17,.25,0]],['aL',0,[-.3,.52,.05]],['aR',0,[.3,.52,.05]]],soft=.04,bounds=((-.72,-.04,-.72),(.72,1.56,.72)))
def fskull():
    b=Surf('body',.0075,7000,bump=.002,bf=30,lod=2000);c,c2='#e4d9b8','#a8916a';kw=dict(col2=c2,rough=.5)
    b.add(ell((0,.05,-.03),(.21,.21,.24)),c,0,**kw).add(ell((0,-.06,.1),(.14,.12,.12)),c,0,.06,**kw).add(cap((-.11,.07,.16),(.11,.07,.16),.04),c,0,.03,**kw).add(ell((0,-.21,.07),(.11,.05,.13)),c,1,.02,**kw)
    for x in(-1,1):b.add(sph((x*.085,.01,.2),.06),'#1b0d08',0,.015,sub=True,col2='#1b0d08').add(cap((x*.14,.16,.02),(x*.27,.32,.0),.05,.032),'#4a2a20',0,.01,col2='#1c100c',rough=.3).add(cap((x*.27,.32,0),(x*.24,.46,.07),.032,.004),'#4a2a20',0,.01,col2='#1c100c',rough=.3)
    b.add(ell((0,-.06,.24),(.026,.04,.04)),'#1b0d08',0,.01,sub=True,col2='#1b0d08')
    for i in range(7):x=(i-3)*.03;z=.2-abs(x)*.5;b.add(cap((x,-.13,z),(x,-.175,z+.005),.014,.007),'#efe4c0',0,.001,rough=.2).add(cap((x*.93,-.215,z-.02),(x*.93,-.18,z-.01),.013,.007),'#dccfa4',1,.001,rough=.2)
    g=Surf('glow',.01,3000);[g.add(sph((x*.085,.01,.185),.036),'#ffffff',0,cf=glowc(1,.8,.2)) for x in(-1,1)];r=np.random.default_rng(6);fl=lambda p:A(1,.25,.02)+np.clip((.3-p[:,2:3]*1.2-p[:,1:2])*.9,0,1)*A(0,.5,.12)
    for i in range(16):t=i*2.4;d=A(np.cos(t)*.17,.03+np.sin(t)*.17,-.12);l=r.uniform(.18,.42);g.add(cap(d,d+A(np.cos(t)*.09,.1+l*.35,-l),.06,.004),'#ffffff',0,.03,cf=fl)
    return save('fskull',[b,g],[['root',-1,[0,0,0]],['jaw',0,[0,-.12,0]]],soft=.02,bounds=((-.36,-.32,-.66),(.36,.5,.34)))
# ================= 其他地圖的場景 =================
SS,S2='#d9b27c','#a87c4c'
def temple():
    w=Surf('sstone',.05,6500,bump=.012,bf=3,ao=4,uv=.42,lod=1700)
    for i,(h,z) in enumerate(((.25,3.1),(.7,2.75))):w.add(box((0,h*.5+i*.2,0),(z,h*.5+.05,z),.05),SS,0,0,col2=S2,nf=1.2)
    w.add(box((0,2.2,-.3),(2.0,1.5,1.9),.05),SS,0,0,col2=S2,nf=1.2).add(box((0,4.05,0),(2.75,.3,2.75),.05),SS,0,0,col2=S2,nf=1.2).add(box((0,4.6,0),(2.1,.3,2.1),.05),SS,0,0,col2=S2,nf=1.2)
    for x in(-2.3,-1.0,1.0,2.3):
        for z in(2.3,-2.3):w.add(cyl((x,2.2,z),.27,1.55,.04),SS,0,.02,col2=S2,nf=2).add(cyl((x,3.62,z),.38,.14,.04),SS,0,.02,col2=S2).add(cyl((x,.82,z),.36,.14,.04),SS,0,.02,col2=S2)
    w.add(box((0,1.75,1.8),(.62,1.05,.7),.02),'#241a14',0,.02,sub=True,col2='#17100c');[w.add(box((0,4.05,2.8),(2.0-.4*i,.05,.06),.01),'#6a4a2a',0,.01,sub=True) for i in range(1)]
    m=Surf('metal',.02,1200,ao=2);m.add(cyl((0,4.62,2.13),.36,.05,.02,2),'#e0a83a').add(cap((-.36,4.62,2.13),(-1.5,4.75,2.13),.1,.02),'#c08a2a',0,.03).add(cap((.36,4.62,2.13),(1.5,4.75,2.13),.1,.02),'#c08a2a',0,.03)
    g=Surf('glow',.03,300);g.add(box((0,1.75,1.16),(.62,1.05,.03),.01),'#ffffff',cf=lambda p:A(1,.5,.12)*np.clip(1.15-p[:,1:2]/3,0,1)*.7)
    return save('temple',[w,m,g],bounds=((-3.3,-.15,-3.3),(3.3,5.1,3.3)))
def obelisk():
    s=Surf('sstone',.03,2600,bump=.008,bf=5,lod=700,uv=.6,ao=2);s.add(box((0,.2,0),(.55,.25,.55),.04),SS,col2=S2).add(poly((0,1.9,0),1.5,4,.36,1,.24),SS,0,.01,col2=S2).add(poly((0,3.62,0),.24,4,.25,1,.01),'#e0b050',0,.01,col2='#a8762a')
    for y in(.9,1.3,1.7,2.1,2.5):s.add(box((0,y,.36-(y-.4)*.04),(.13,.05,.05),.01),'#5c4024',0,.008,sub=True)
    return save('obelisk',[s],bounds=((-.65,-.12,-.65),(.65,4.0,.65)))
def column():
    s=Surf('sstone',.022,2600,bump=.007,bf=6,lod=700,uv=.6,ao=2);s.add(box((0,.12,0),(.48,.16,.48),.04),SS,col2=S2).add(lambda p:np.maximum(L(p[:,[0,2]])-.3-np.cos(np.arctan2(p[:,2],p[:,0])*12)*.014,(p[:,1]-1.5-p[:,0]*.7+noise(p,6,3)*.25)*.75),SS,0,.02,col2=S2).add(cyl((.72,.24,.3),.27,.36,.04,2,rot(0,.6)),SS,0,.0,col2=S2)
    return save('column',[s],bounds=((-.6,-.12,-.6),(1.3,2.1,1.0)))
def cactus():
    s=Surf('body',.02,3600,bump=.004,bf=20,lod=900,ao=1.5);c,c2='#4f8a48','#2c5a34'
    def rib(f,ax=1):return lambda p:f(p)-np.cos(np.arctan2(p[:,2],p[:,0])*11)*.014
    s.add(rib(cap((0,.0,0),(0,2.1,0),.24,.2)),c,col2=c2,rough=.6)
    for x,y,t in((-1,1.0,1.75),(1,.75,1.95)):s.add(cap((x*.12,y,0),(x*.55,y+.06,0),.13),c,0,.05,col2=c2,rough=.6).add(cap((x*.55,y+.06,0),(x*.58,t,0),.14,.12),c,0,.06,col2=c2,rough=.6)
    r=np.random.default_rng(2)
    for i in range(70):t=r.uniform(0,6.28);y=r.uniform(.2,2.1);d=A(np.cos(t),0,np.sin(t));s.add(cap(d*.21+A(0,y,0),d*.3+A(0,y+.02,0),.007,.002),'#efe6c0')
    s.add(sph((0,2.32,0),.08),'#e8487a',0,.02,col2='#ffb0c0').add(sph((.58,2.08,0),.06),'#e8487a',0,.02,col2='#ffb0c0');return save('cactus',[s],bounds=((-.85,-.08,-.4),(.85,2.48,.4)))
def swall():
    s=Surf('sstone',.035,1300,bump=.012,bf=4,uv=.5,ao=2);r=np.random.default_rng(1)
    for y in range(3):
        for i in range(3):
            if y==2 and i==1:continue
            s.add(box(((i-1)*.68+(.18 if y%2 else -.04),.25+y*.44,0),(.35,.22,.3),.04,rot(0,r.uniform(-.06,.06),r.uniform(-.03,.03))),SS,0,0,col2=S2)
    return save('swall',[s],bounds=((-1.25,-.1,-.45),(1.35,1.6,.45)))
SN,SN2='#f2f7fb','#b4cde0'
def pine(v):
    r=np.random.default_rng(40+v);s=Surf('body',.045,5200,bump=.02,bf=6,lod=1300,ao=3);H=5.4-v*.9;s.add(cap((0,-.1,0),(0,H*.8,0),.19,.06),'#5a4030',col2='#33241c')
    n=7
    for i in range(n):
        y=.95+i*(H-1.2)/n;R=(1.45-v*.15)*(1-i/n*.86);cone=lambda p,y=y,R=R,i=i:(L(p[:,[0,2]])-np.clip((y+R*.95-p[:,1])/(R*1.05),0,1)*(R+np.cos(np.arctan2(p[:,2],p[:,0])*9+i*1.3)*R*.13))*.62
        s.add(lambda p,c=cone,y=y,R=R:np.maximum(np.maximum(c(p),(p[:,1]-y-R*.93)*.8),(y-p[:,1]-L(p[:,[0,2]])*-.18)*.8),'#2f5a4a',0,.05,col2='#173630',rough=.9)
        s.add(lambda p,c=cone,y=y,R=R:np.maximum(np.abs(c(p)-.02)-.045,np.maximum((y+R*.3-p[:,1]+noise(p,3,2)*.35)*.8,(p[:,1]-y-R*.97)*.8)),SN,0,.03,col2=SN2,rough=.8)
    return save(f'pine{v}',[s],bounds=((-1.9,-.12,-1.9),(1.9,H+.9,1.9)))
def crystal():
    g=Surf('jelly',.022,3000,bump=.0,ao=2);r=np.random.default_rng(9)
    for i in range(8):t=i*2.4;d=A(np.cos(t)*(.12+.3*(i>0)),1.6 if i==0 else r.uniform(.6,1.2),np.sin(t)*(.12+.3*(i>0)));l=L(d[None])[0];u=d/l;e=np.cross(u,A(1,0,.2));e/=np.linalg.norm(e);f_=np.cross(u,e);M=np.stack([e,u,f_],1).astype(np.float32);o=A(np.cos(t)*.22*(i>0),0,np.sin(t)*.22*(i>0));w=.2 if i==0 else r.uniform(.1,.15);g.add((lambda M,o,l,w:lambda p:poly((0,l*.5,0),l*.5+.1,6,w,1,.012)((p-o)@M))(M,o,l,w),'#7fd4f4',0,0,col2='#3a8fd0',rough=.05)
    s=Surf('body',.03,1200,bump=.01,bf=8);s.add(ell((0,.0,0),(.75,.16,.7)),SN,col2=SN2);return save('crystal',[s,g],bounds=((-.95,-.08,-.95),(.95,1.95,.95)))
def cabin():
    w=Surf('bark',.045,6000,bump=.01,bf=5,ao=3,uv=.7,lod=1500);c,c2='#a87a52','#5e3f28'
    for i in range(9):
        y=.2+i*.31
        for z in(-2.1,2.1):w.add(cap((-2.5,y,z),(2.5,y,z),.17),c,0,0,col2=c2,nf=3)
        for x in(-2.3,2.3):w.add(cap((x,y+.12,-2.35),(x,y+.12,2.35),.17),c,0,0,col2=c2,nf=3)
    w.add(box((0,1.5,0),(2.2,1.5,2.0),.02),c2,0,0,col2='#33241a');w.add(lambda p:np.maximum(np.abs(p[:,2])-2.15,np.maximum((p[:,1]-2.9)*.8+np.abs(p[:,0])*.62-1.55,2.8-p[:,1])),c,0,0,col2=c2)
    w.add(box((-.6,1.15,2.25),(.5,1.05,.1),.03),'#6b4426',0,0,col2='#3a2414').add(box((1.25,1.6,2.2),(.48,.45,.16),.03),'#6b4426',0,0,col2='#3a2414').add(box((1.25,1.6,2.35),(.36,.33,.16),.01),'#120c08',0,0,sub=True)
    s=Surf('body',.05,2600,bump=.03,bf=2.5,ao=3,lod=800);s.add(lambda p:np.maximum(np.abs((p[:,1]-3.15)*.8+np.abs(p[:,0])*.62-1.75)-.17,np.maximum(np.abs(p[:,2])-2.65,np.abs(p[:,0])-3.0)),SN,0,.1,col2=SN2,rough=.85).add(ell((0,-.05,0),(3.4,.3,3.1)),SN,0,.1,col2=SN2)
    m=Surf('stone',.04,900);m.add(box((1.4,4.3,-.8),(.35,1.1,.35),.05),'#8a8f94',col2='#565c62');g=Surf('glow',.02,300);g.add(box((1.25,1.6,2.24),(.35,.32,.03),.01),'#ffffff',cf=lambda p:np.where((np.abs(p[:,0:1]-1.25)<.03)|(np.abs(p[:,1:2]-1.6)<.03),A(.15,.07,.02),A(1,.6,.18)))
    return save('cabin',[w,s,m,g],bounds=((-3.6,-.15,-3.4),(3.6,5.6,3.4)))
def lfence():
    s=Surf('bark',.028,1300,bump=.008,bf=7,uv=.9);c,c2='#9a7048','#573a24'
    for x in(-.7,.7):s.add(cap((x,-.05,0),(x,1.35,0),.09,.08),c,col2=c2).add(ell((x,1.42,0),(.14,.09,.14)),SN,0,.02,col2=SN2)
    for y in(.5,1.0):s.add(cap((-1.08,y,.0),(1.08,y+.05,0),.065),c,0,.01,col2=c2).add(lambda p,y=y:np.maximum(cap((-1.0,y+.075,0),(1.0,y+.12,0),.05)(p),-1),SN,0,.02,col2=SN2)
    return save('lfence',[s],bounds=((-1.2,-.08,-.25),(1.2,1.56,.25)))
def spire(v):
    r=np.random.default_rng(60+v);s=Surf('stone',.045,3800,bump=.03,bf=3,lod=900,uv=.5,ao=3);c,c2='#6a5a58','#352c2e'
    for i in range(6+v*2):t=i*2.4;h=(4.3-v) if i==0 else r.uniform(.8,2.4);d=0 if i==0 else r.uniform(.45,.8);s.add(poly((np.cos(t)*d,h*.5-.1,np.sin(t)*d),h*.5,6,.46 if i==0 else .32,1,.06 if i%2==0 else .24),c,0,.03,col2=c2,nf=3)
    return save(f'spire{v}',[s],bounds=((-1.4,-.15,-1.4),(1.4,4.5,1.4)))
def ribs():
    s=Surf('stone',.026,4200,bump=.008,bf=9,lod=1000,ao=2);c,c2='#e2d6b4','#94815c'
    for i in range(5):
        z=(i-2)*.6;q=1-abs(i-2)*.1
        for x in(-1,1):P_=[(x*.12,.12,z),(x*1.0*q,.55,z+.05),(x*1.05*q,1.35*q,z+.12),(x*.45*q,2.05*q,z+.25)];[s.add(cap(P_[j],P_[j+1],.12-.026*j,.1-.027*j),c,0,.06,col2=c2) for j in range(3)]
    [s.add(ell((0,.12,-1.6+i*.32),(.17,.15,.15)),c,0,.02,col2=c2) for i in range(11)];return save('ribs',[s],bounds=((-1.3,-.1,-1.95),(1.3,2.35,1.95)))
def vent():
    s=Surf('stone',.03,2600,bump=.02,bf=5,lod=700,ao=2);s.add(lambda p:np.maximum(poly((0,.4,0),.5,9,1.0,1,.45)(p),-(L(p[:,[0,2]])-.34)),'#4a3f3f',col2='#221c1e')
    [s.add(ell((np.cos(i*1.3)*.9,.08,np.sin(i*1.3)*.9),(.26,.2,.24)),'#4a3f3f',0,.06,col2='#221c1e') for i in range(5)]
    g=Surf('glow',.02,900);lv=lambda p:A(1,.33,.03)+np.clip(noise(p,4,2),0,1)[:,None]*A(0,.5,.15);g.add(cyl((0,.62,0),.36,.12,.03),'#ffffff',cf=lv);[g.add(cap((np.cos(t)*.36,.84,np.sin(t)*.36),(np.cos(t)*.95,.12,np.sin(t)*.95),.075,.1),'#ffffff',0,.05,cf=lv) for t in(.4,2.3,4.4)]
    return save('vent',[s,g],bounds=((-1.35,-.1,-1.35),(1.35,1.05,1.35)))
def mush(v):
    s=Surf('body',.035,4600,bump=.012,bf=5,lod=1100,ao=3);g=Surf('glow',.03,1500);c,c2='#cfc0d8','#7a6a92'
    CC=(('#3a6ad8','#2a2a90'),('#c23a9a','#5a1c70'),('#e07a2a','#8a2c30'))[v];gc=((.15,.75,1),(1,.3,.85),(1,.65,.2))[v];r=np.random.default_rng(80+v)
    L_=[(0,0,3.4,1.75,.3)] if v==0 else [(0,0,1.9,.95,.2),(.75,.35,1.15,.6,.13),(-.6,.5,.8,.45,.1)] if v==1 else [(0,0,2.5,1.3,.34),(.95,-.3,1.0,.55,.14)]
    for x,z,h,R,w in L_:
        lx=.12*h;s.add(cap((x,-.1,z),(x+lx*.5,h*.55,z),w*1.35,w),c,0,.1,col2=c2,rough=.6).add(cap((x+lx*.5,h*.55,z),(x,h,z),w,w*.85),c,0,.05,col2=c2,rough=.6)
        dome=ell((x,h,z),(R,R*.62,R));s.add(lambda p,d=dome,h=h,x=x,z=z,R=R:np.maximum(d(p),h-.02-(L(p[:,[0,2]]-A(x,z))/R)**2*R*.16-p[:,1]),CC[0],0,.03,col2=CC[1],rough=.3,nf=2)
        g.add(lambda p,h=h,x=x,z=z,R=R:np.maximum(L(p[:,[0,2]]-A(x,z))-R*.86,np.abs(p[:,1]-h+.02+(L(p[:,[0,2]]-A(x,z))/R)**2*R*.16)-.035),'#ffffff',cf=lambda p,x=x,z=z,R=R:A(*gc)*(.55+.45*np.cos(np.arctan2(p[:,2:3]-z,p[:,0:1]-x)*28))*np.clip(1.15-L(p[:,[0,2]]-A(x,z))/R*.6,0,1)[:,None]*.9)
        for i in range(9):t=i*2.4;u=.3+.11*i;d=A(np.cos(t)*np.sin(u),np.cos(u)*.62,np.sin(t)*np.sin(u));g.add(ell(tuple(A(x,h,z)+d*R),(R*(.06+.03*(i%3)),)*3),'#ffffff',cf=glowc(*[q*.85 for q in gc]))
    return save(f'mush{v}',[s,g],bounds=((-1.95,-.15,-1.95),(1.95,4.6,1.95)))
def mhouse():
    s=Surf('body',.05,7000,bump=.02,bf=3,lod=1700,ao=4);c,c2='#d8c8b0','#8a7668';s.add(lambda p:np.maximum(L(p[:,[0,2]])-(2.35-.35*np.sin(np.clip(p[:,1]/3,0,1)*3.1)),np.maximum(-.1-p[:,1],p[:,1]-3.1)),c,col2=c2,rough=.7)
    s.add(lambda p:np.maximum(ell((0,2.9,0),(3.7,2.5,3.7))(p),2.85-(L(p[:,[0,2]])/3.7)**2*.6-p[:,1]),'#a82a4a',0,.05,col2='#4a1238',rough=.3,nf=1.2);[s.add(ell(tuple(A(0,2.9,0)+A(np.cos(i*2.4)*np.sin(.3+i*.09),np.cos(.3+i*.09)*.676,np.sin(i*2.4)*np.sin(.3+i*.09))*3.7),(.3+.12*(i%3),)*3),'#f0e0c8',0,.03,col2='#c0a890') for i in range(13)]
    s.add(lambda p:np.minimum(box((0,1.0,2.2),(.6,1.0,.35),.05)(p),cyl((0,2.0,2.2),.6,.35,.05,2)(p)),'#5a3a24',0,.02,col2='#33200f');s.add(cyl((1.35,1.9,1.7),.36,.3,.05,2,rot(0,-.65)),'#5a3a24',0,.02,col2='#33200f')
    g=Surf('glow',.025,900);g.add(cyl((1.45,1.9,1.83),.27,.24,.03,2,rot(0,-.65)),'#ffffff',cf=glowc(1,.65,.2)).add(sph((.38,1.1,2.58),.06),'#ffffff',cf=glowc(1,.7,.2));g.add(lambda p:np.maximum(L(p[:,[0,2]])-3.1,np.maximum(1.9-L(p[:,[0,2]]),np.abs(p[:,1]-2.78+(L(p[:,[0,2]])/3.7)**2*.6)-.05)),'#ffffff',cf=lambda p:A(.6,.25,.9)*(.45+.4*np.cos(np.arctan2(p[:,2:3],p[:,0:1])*46)))
    return save('mhouse',[s,g],bounds=((-3.9,-.15,-3.9),(3.9,5.7,3.9)))
JOBS=dict(walker=walker,walker2=walker2,runner=runner,brute=brute,king=king,troll=troll,spitter=spitter,bat=bat,slime=slime,crypt=crypt,lamp=lamp,fence=fence,pillar=pillar,barrel=barrel,pumpkin=pumpkin,rock=rock,loot=loot,guns=guns,mummy=mummy,skeleton=skeleton,yeti=yeti,golem=golem,scorpion=scorpion,spider=spider,snowman=snowman,shroom=shroom,fskull=fskull,temple=temple,obelisk=obelisk,column=column,cactus=cactus,swall=swall,crystal=crystal,cabin=cabin,lfence=lfence,ribs=ribs,vent=vent,mhouse=mhouse)
for i in range(2):JOBS[f'pine{i}']=(lambda i:lambda:pine(i))(i);JOBS[f'spire{i}']=(lambda i:lambda:spire(i))(i)
for i in range(3):JOBS[f'mush{i}']=(lambda i:lambda:mush(i))(i)
for i in range(5):JOBS[f'tomb{i}']=(lambda i:lambda:tomb(i))(i)
for i in range(3):JOBS[f'tree{i}']=(lambda i:lambda:tree(i))(i)
def run(n):
    try:return JOBS[n]()
    except Exception:
        import traceback;return 'FAIL '+n+'\n'+traceback.format_exc()[-900:]
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    with Pool(4) as p:
        for r in p.imap_unordered(run,sys.argv[1:] or list(JOBS),chunksize=1):print(r,flush=True)

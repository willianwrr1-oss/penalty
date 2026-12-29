"""Animações dos atletas: chute capturado de um jogador real e movimentos do goleiro com apoio dos pés por IK."""
import numpy as np
FPS = 60
def quat(R):
    """matrizes (n,3,3) -> quaternions xyzw"""
    q = np.empty((len(R),4))
    for i,m in enumerate(R):
        t = np.trace(m)
        if t > 0: s=np.sqrt(t+1)*2; q[i]=[(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s,s/4]
        else:
            a=int(np.argmax(np.diag(m))); b,c=(a+1)%3,(a+2)%3; s=np.sqrt(max(1+m[a,a]-m[b,b]-m[c,c],1e-12))*2
            v=np.zeros(4); v[a]=s/4; v[b]=(m[b,a]+m[a,b])/s; v[c]=(m[c,a]+m[a,c])/s; v[3]=(m[c,b]-m[b,c])/s; q[i]=v
        if i and q[i]@q[i-1] < 0: q[i]=-q[i]
    return q
def mat(q):
    x,y,z,w = q/np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])

def build(C):
    bones,bi,par,J0,align,rot = (C[k] for k in ('bones','bi','parent','J0','align','rot'))
    nb = len(bones); X,Y,Z = np.eye(3)
    DROP = 7    # graus que o ombro cede com o braço solto
    def fk(G, root):
        p = np.zeros((nb,3)); p[0] = root
        for i in range(1,nb): p[i] = p[par[i]] + G[par[i]]@(J0[i]-J0[par[i]])
        return p
    def locals_(G): return np.array([G[0]]+[G[par[i]].T@G[i] for i in range(1,nb)])
    def globals_(L):
        G = np.zeros((nb,3,3)); G[0]=L[0]
        for i in range(1,nb): G[i]=G[par[i]]@L[i]
        return G
    def clip(name, Gs, roots, **k):
        L = np.array([locals_(G) for G in Gs])
        return dict(name=name, fps=FPS, root=np.array(roots,float), quat=np.stack([quat(L[:,b]) for b in range(nb)],1), **k)
    toe_tip = {sd: C['toe'][sd]-J0[bi['toe2-1.'+sd]] for sd in 'LR'}
    ankle_h = J0[bi['foot.L'],1]

    # ---------- captura CMU 11_01 ----------
    names,Gs,Ps,dt = C['bvh'].fk(C['H']+'/kick_cmu_11_01.bvh')
    nm,_,off,_,_,_ = C['bvh'].load(C['H']+'/kick_cmu_11_01.bvh'); off = dict(zip(nm,off))
    MAP = {'root':('Hips',None,None),'spine05':('LowerBack',None,None),'spine03':('Spine',None,None),'spine02':('Spine1',None,None),
           'spine01':('Spine1',None,None),'neck01':('Neck',None,None),'head':('Head',None,None)}
    for sd,S in (('L','Left'),('R','Right')):
        MAP.update({'clavicle.'+sd:(S+'Shoulder',S+'Arm','upperarm01.'+sd),'upperarm01.'+sd:(S+'Arm',S+'ForeArm','lowerarm01.'+sd),
            'lowerarm01.'+sd:(S+'ForeArm',S+'Hand','wrist.'+sd),'wrist.'+sd:(S+'Hand',S+'FingerBase',None),
            'upperleg01.'+sd:(S+'UpLeg',S+'Leg','lowerleg01.'+sd),'lowerleg01.'+sd:(S+'Leg',S+'Foot','foot.'+sd),
            'foot.'+sd:(S+'Foot',S+'ToeBase','toe2-1.'+sd),'toe2-1.'+sd:(S+'ToeBase',None,None)})
    fix = {}
    for b,(s,sc,mc) in MAP.items():
        fix[b] = np.eye(3)
        if sc and mc: fix[b] = align(J0[bi[mc]]-J0[bi[b]], off[sc])
    # clavícula: só o giro capturado sobre a postura natural do corpo. Alinhar pela direção do osso da captura,
    # que é quase horizontal, erguia o ombro 9 cm
    for sd in 'LR': fix['clavicle.'+sd]=np.eye(3)
    for sd in 'LR': fix['wrist.'+sd]=fix['lowerarm01.'+sd]; fix['toe2-1.'+sd]=fix['foot.'+sd]
    leg = lambda a,b,c: np.linalg.norm(a-b)+np.linalg.norm(b-c)
    k = leg(*[J0[bi[b+'.L']] for b in ('upperleg01','lowerleg01','foot')])/leg(*[Ps[b][0] for b in ('LeftUpLeg','LeftLeg','LeftFoot')])
    rng = range(188,590,2)      # 120 Hz -> 60 Hz
    G = []
    for f in rng:
        g = np.zeros((nb,3,3))
        for b in bones: g[bi[b]] = Gs[MAP[b][0]][f]@fix[b]
        for sd in 'LR':
            u = g[bi['upperarm01.'+sd]]@(J0[bi['lowerarm01.'+sd]]-J0[bi['upperarm01.'+sd]]); u = g[bi['spine01']].T@u/np.linalg.norm(u)
            g[bi['clavicle.'+sd]] = g[bi['clavicle.'+sd]]@rot(Z,(-1 if sd=='L' else 1)*DROP*max(0,-u[1])+1e-9)
        G.append(g)
    roots = np.array([Ps['Hips'][f]*k for f in rng]); roots[:,[0,2]] -= roots[0,[0,2]]
    # altura: ponto mais baixo dos pés encosta no gramado durante o apoio
    def low(g,r):
        p = fk(g,r); v=[]
        for sd in 'LR':
            t=bi['toe2-1.'+sd]; f=bi['foot.'+sd]
            v += [p[t][1]-J0[t][1]*g[t][1,1], p[f][1]-ankle_h*g[f][1,1], (p[t]+g[t]@toe_tip[sd])[1]-(J0[t][1]+toe_tip[sd][1])]
        return min(v)
    lo = np.array([low(g,r) for g,r in zip(G,roots)])
    ker = np.hanning(25); ker/=ker.sum(); lo = np.convolve(np.pad(lo,12,'edge'),ker,'valid'); roots[:,1] -= lo
    tips = np.array([fk(g,r)[bi['toe2-1.R']] for g,r in zip(G,roots)])
    sp = np.linalg.norm(np.gradient(tips,1/FPS,axis=0),axis=1); hit = list(rng).index(408)  # impacto: a velocidade do pé despenca
    print('batida: quadro',hit,'%.2fs'%(hit/FPS),'pé a %.1f m/s'%sp[hit],'ponto',tips[hit].round(2),'corrida %.2f m'%np.linalg.norm(roots[hit]-roots[0]))
    clips = [clip('kick',G,roots,event=hit/FPS,point=tips[hit])]

    # parado: respiração e olhar sobre a pose inicial da captura
    base = locals_(G[0]); g_=[]; n=4*FPS
    for i in range(n+1):
        a = 2*np.pi*i/n; L = base.copy(); s1,s2 = np.sin(a*2),np.sin(a)
        for b,ax,d in (('spine03',X,1.1*s1),('spine02',X,1.0*s1),('neck01',X,-1.6*s1),('neck01',Y,5*s2),('spine05',Y,1.5*s2),
                       ('upperarm01.L',Z,1.6*s1),('upperarm01.R',Z,-1.6*s1),('lowerarm01.L',X,-3*s2-3),('lowerarm01.R',X,3*s2-3)):
            L[bi[b]] = L[bi[b]]@rot(ax,d)
        g_.append(globals_(L))
    clips.append(clip('idle',g_,[roots[0]]*(n+1)))

    # ---------- poses montadas ----------
    hipY = J0[0][1]
    def make(root, pelvis, chest, arms, legs, look=None):
        """pelvis/chest: matrizes; arms: direções braço/antebraço; legs: dict com 'ik' (tornozelo, joelho aponta) ou 'dir'."""
        g = np.zeros((nb,3,3)); g[0]=pelvis
        qp,qc = quat(np.array([pelvis,chest]))
        for b,u in (('spine05',.25),('spine03',.5),('spine02',.8),('spine01',1)): g[bi[b]]=mat(qp*(1-u)+qc*u)
        hd = chest if look is None else look; ql=quat(np.array([chest,hd]))
        g[bi['neck01']]=mat(ql[0]*.5+ql[1]*.5); g[bi['head']]=hd
        for sd in 'LR':
            cl,ua,la,wr = (bi[b+'.'+sd] for b in ('clavicle','upperarm01','lowerarm01','wrist'))
            u,fo = (np.array(v,float) for v in arms[sd]); u/=np.linalg.norm(u); fo/=np.linalg.norm(fo)
            up = max(0,(chest.T@u)[1]); g[cl]=chest@rot(Z,(1 if sd=='L' else -1)*(28*up-DROP*max(0,-(chest.T@u)[1])))
            g[ua]=align(g[cl]@(J0[la]-J0[ua]),u)@g[cl]; g[la]=align(g[ua]@(J0[wr]-J0[la]),fo)@g[ua]; g[wr]=g[la]
        p = fk(g,root)
        for sd in 'LR':
            h,kn,ft,to = (bi[b+'.'+sd] for b in ('upperleg01','lowerleg01','foot','toe2-1'))
            l1,l2 = np.linalg.norm(J0[kn]-J0[h]),np.linalg.norm(J0[ft]-J0[kn]); H0 = p[0]+pelvis@(J0[h]-J0[0])
            spec = legs[sd]
            if 'ik' in spec:
                tgt,pole = (np.array(v,float) for v in spec['ik']); d=tgt-H0; D=min(np.linalg.norm(d),(l1+l2)*.998); d/=np.linalg.norm(d)
                ca=(l1*l1+D*D-l2*l2)/(2*l1*D); pole=pole-d*(pole@d); pole/=np.linalg.norm(pole)
                th=d*ca+pole*np.sqrt(max(0,1-ca*ca)); sh=(H0+d*D)-(H0+th*l1); foot=rot(Y,spec.get('yaw',0))
                foot=foot@rot(X,spec.get('heel',0))
            else:
                th,sh=(np.array(v,float) for v in spec['dir']); foot=None
            g[h]=align(pelvis@(J0[kn]-J0[h]),th)@pelvis; g[kn]=align(g[h]@(J0[ft]-J0[kn]),sh)@g[h]
            g[ft]=foot if foot is not None else g[kn]@rot(X,spec.get('point',35)); g[to]=g[ft] if foot is None else foot@rot(X,-spec.get('heel',0))
        return g,np.array(root,float)
    def lean(x=0,y=0,z=0): return rot(Y,y+1e-9)@rot(Z,z+1e-9)@rot(X,x+1e-9)
    FOOT = {'L':np.array([.36,ankle_h,.02]),'R':np.array([-.36,ankle_h,.02])}
    def planted(hl=0,hr=0,lift=0):
        up=np.array([0,lift,0])
        return {'L':{'ik':(FOOT['L']+up+[0,.06*hl/20,0],(.55,0,1)),'yaw':18,'heel':hl},'R':{'ik':(FOOT['R']+up+[0,.06*hr/20,0],(-.55,0,1)),'yaw':-18,'heel':hr}}
    def spline(name, keys):
        """keys: (tempo, (g,root)); Catmull-Rom nas rotações locais"""
        T=np.array([a for a,_ in keys]); L=np.array([[locals_(g)] for _,(g,_) in keys])[:,0]
        Q=np.stack([quat(L[:,b]) for b in range(nb)],1); Rt=np.array([r for _,(_,r) in keys])
        def ev(Y_,t):
            i=min(max(np.searchsorted(T,t)-1,0),len(T)-2); h=T[i+1]-T[i]; u=(t-T[i])/h
            m=lambda j: np.zeros_like(Y_[0]) if j in(0,len(T)-1) else (Y_[j+1]-Y_[j-1])/(T[j+1]-T[j-1])
            return (2*u**3-3*u**2+1)*Y_[i]+(u**3-2*u**2+u)*h*m(i)+(-2*u**3+3*u**2)*Y_[i+1]+(u**3-u**2)*h*m(i+1)
        ts=np.arange(0,T[-1]+1e-6,1/FPS); q=np.array([ev(Q,t) for t in ts]); q/=np.linalg.norm(q,axis=2,keepdims=True)
        return dict(name=name,fps=FPS,root=np.array([ev(Rt,t) for t in ts]),quat=q)

    # goleiro à espera: joelhos flexionados, balanço de peso e braços vivos
    g_=[];r_=[]; n=int(1.8*FPS)
    def ready(a):
        s,c2 = np.sin(a),np.cos(2*a)
        root=(.055*s,hipY-.17-.022*c2,-.03); sw=.10*np.sin(2*a+.6)
        arms={'L':((.62,-.75+sw*.4,.32),(.42,-.12+sw,.9)),'R':((-.62,-.75+sw*.4,.32),(-.42,-.12+sw,.9))}
        return make(root,lean(16,0,-2.5*s),lean(27+1.5*c2,3*s,-1.5*s),arms,planted(max(0,-10*s),max(0,10*s)),lean(4,0,0))
    for i in range(n+1): g,r=ready(2*np.pi*i/n); g_.append(g); r_.append(r)
    clips.append(clip('ready',g_,r_))
    R0 = ready(0)

    # mergulho para +x (esquerda do goleiro); a inclinação do corpo e a trajetória vêm do jogo
    A=lambda l1,l2,r1,r2:{'L':(l1,l2),'R':(r1,r2)}
    hp=lambda x=0,dy=0,z=0:(x,hipY+dy,z)
    load=make(hp(.10,-.27,0),lean(20,8,-6),lean(32,14,-10),A((.7,-.7,-.1),(.5,-.5,.7),(-.45,-.85,-.1),(-.1,-.7,.7)),
        {'L':{'ik':(FOOT['L']+[.10,0,.03],(.9,0,.8)),'yaw':40},'R':{'ik':(FOOT['R'],(-.1,0,1)),'yaw':0,'heel':18}},lean(4,10,0))
    push=make(hp(.06,-.06,0),lean(8,8,-4),lean(10,10,-8),A((.75,.15,.5),(.45,.5,.75),(-.35,-.1,.9),(.25,.45,.85)),
        {'L':{'dir':((.10,-1,.12),(.02,-1,-.12)),'point':40},'R':{'dir':((-.18,-.62,.76),(.05,-.95,-.32)),'point':30}},lean(0,8,0))
    fly=make(hp(0,0,0),lean(-4,6,3),lean(-8,8,4),A((.10,1,.12),(.02,1,.10),(.12,1,.30),(.10,1,.16)),
        {'L':{'dir':((.05,-1,.02),(.02,-1,-.18)),'point':52},'R':{'dir':((-.22,-.72,.62),(-.05,-.80,-.60)),'point':45}},lean(-10,6,-4))
    land=make(hp(0,0,0),lean(6,10,2),lean(8,14,0),A((.12,1,.28),(-.05,.9,.45),(.10,.85,.55),(.05,.9,.45)),
        {'L':{'dir':((.04,-.95,.30),(.02,-.90,-.45)),'point':40},'R':{'dir':((-.12,-.62,.78),(-.02,-.72,-.70)),'point':35}},lean(4,10,4))
    rest_=make(hp(0,0,0),lean(14,16,2),lean(24,22,-2),A((.25,.75,.62),(-.25,.55,.80),(-.05,.25,.97),(.15,.80,.60)),
        {'L':{'dir':((.04,-.80,.60),(.02,-.70,-.72)),'point':30},'R':{'dir':((-.08,-.60,.80),(0,-.85,-.52)),'point':25}},lean(12,16,8))
    clips.append(spline('dive_l',[(0,R0),(.12,load),(.27,push),(.50,fly),(.66,fly),(.86,land),(1.35,rest_),(1.9,rest_)]))

    # defesas no meio do gol
    tuck={'L':{'dir':((.14,-1,.18),(.02,-1,-.42)),'point':45},'R':{'dir':((-.14,-.95,.32),(-.02,-.9,-.60)),'point':45}}
    high=make(hp(),lean(-3),lean(-6),A((.22,1,.15),(-.02,1,.18),(-.22,1,.15),(.02,1,.18)),tuck,lean(-14))
    dip=make(hp(0,-.26),lean(24),lean(36),A((.5,-.8,-.35),(.3,-.8,.5),(-.5,-.8,-.35),(-.3,-.8,.5)),planted(8,8),lean(2))
    down=make(hp(0,-.16),lean(14),lean(20),A((.55,.1,.8),(.15,.6,.8),(-.55,.1,.8),(-.15,.6,.8)),planted(),lean(2))
    clips.append(spline('jump',[(0,R0),(.12,dip),(.38,high),(.58,high),(.85,down),(1.3,R0)]))
    kneel=make(hp(0,-.42,.05),lean(26),lean(44),A((.28,-.72,.62),(-.12,-.75,.65),(-.28,-.72,.62),(.12,-.75,.65)),
        {'L':{'ik':(FOOT['L']+[-.06,0,.12],(.4,0,1)),'yaw':20},'R':{'ik':(FOOT['R']+[.1,.05,-.22],(-.35,-.1,1)),'yaw':-15,'heel':32}},lean(20))
    clips.append(spline('low',[(0,R0),(.32,kneel),(.6,kneel),(1.6,kneel)]))

    # reações do batedor (a raiz continua de onde o chute terminou)
    st={'L':{'ik':((.13,ankle_h,.02),(.15,0,1)),'yaw':8},'R':{'ik':((-.13,ankle_h,-.02),(-.15,0,1)),'yaw':-8}}
    def air(y): return {'L':{'dir':((.10,-1,.10),(.02,-.9,-.55)),'point':40},'R':{'dir':((-.10,-.88,.45),(-.02,-.75,-.75)),'point':40}}
    crouch=make(hp(0,-.17),lean(18),lean(24),A((.4,-.85,-.35),(.25,-.4,.7),(-.4,-.85,-.35),(-.25,-.4,.7)),st,lean(2))
    up_=make(hp(0,.30),lean(-4),lean(-8,8),A((.35,.9,.05),(.10,1,.12),(-.45,.55,.45),(-.12,.95,.25)),air(0),lean(-14))
    fist=make(hp(0,-.05),lean(4),lean(-4,-8),A((.70,.62,.10),(.30,.95,.15),(-.70,.62,.10),(-.30,.95,.15)),st,lean(-12))
    fist2=make(hp(0,-.09),lean(8),lean(4,8),A((.78,.35,.25),(.35,.88,.30),(-.78,.35,.25),(-.35,.88,.30)),st,lean(-6))
    stand=make(hp(0,-.01),lean(2),lean(4),A((.22,-1,.05),(.12,-1,.22),(-.22,-1,.05),(-.12,-1,.22)),st,lean(4))
    clips.append(spline('celebrate',[(0,stand),(.25,crouch),(.52,up_),(.80,crouch),(1.1,fist),(1.4,fist2),(1.7,fist),(2.0,fist2),(2.3,fist)]))
    head_=make(hp(0,-.03),lean(6),lean(12),A((.80,.42,.42),(-.62,.62,.10),(-.80,.42,.42),(.62,.62,.10)),st,lean(24))
    head2=make(hp(0,-.05),lean(9),lean(17),A((.78,.36,.50),(-.62,.62,.05),(-.78,.36,.50),(.62,.62,.05)),st,lean(34,8))
    clips.append(spline('regret',[(0,stand),(.5,head_),(1.2,head2),(2.4,head_)]))

    # barreira: mãos à frente do corpo, e o salto
    HANDS=lambda k:A((.34,-1,.16),(-.42,-.62+.03*k,.52),(-.34,-1,.16),(.42,-.62+.03*k,.52))
    g_=[];r_=[]; n=4*FPS
    for i in range(n+1):
        a=2*np.pi*i/n; q,w=np.sin(2*a),np.sin(a)
        g,r=make(hp(.010*w,-.02,0),lean(3,0,.8*w),lean(6+1.0*q,2*w),HANDS(q),st,lean(-2,5*w)); g_.append(g); r_.append(r)
    clips.append(clip('wall',g_,r_)); W0=(g_[0],r_[0])
    dip_=make(hp(0,-.16),lean(16),lean(22),HANDS(0),st,lean(-4))
    leap=make(hp(0,.44),lean(-2),lean(-2),HANDS(0),{'L':{'dir':((.08,-1,.06),(.02,-1,-.20)),'point':42},'R':{'dir':((-.08,-1,.10),(-.02,-1,-.28)),'point':42}},lean(-12))
    clips.append(spline('wall_jump',[(0,W0),(.10,dip_),(.38,leap),(.48,leap),(.74,dip_),(1.05,W0)]))

    # postura de apresentação (tela de times): em pé, respirando
    g_=[];r_=[]; n=4*FPS
    for i in range(n+1):
        a=2*np.pi*i/n; q,w=np.sin(2*a),np.sin(a)
        g,r=make(hp(.012*w,-.012,0),lean(1,0,.8*w),lean(-2+1.2*q,2*w),A((.30,-1,-.04-.02*q),(.10,-1,.26),(-.30,-1,-.04-.02*q),(-.10,-1,.26)),st,lean(-1,7*w))
        g_.append(g); r_.append(r)
    clips.append(clip('pose',g_,r_))

    # cerimônia: ergue a taça e comemora com ela no alto
    CH=A((.42,-.86,.30),(-.55,.18,.82),(-.42,-.86,.30),(.55,.18,.82)); UPA=lambda k:A((.30,.90,.34+k),(-.20,1,.10),(-.30,.90,.34+k),(.20,1,.10))
    low_=make(hp(0,-.02),lean(4),lean(10),CH,st,lean(22)); dip2=make(hp(0,-.14),lean(14),lean(16),CH,st,lean(6)); top_=make(hp(0,.0),lean(-2),lean(-8),UPA(0),st,lean(-16))
    clips.append(spline('lift',[(0,low_),(.7,low_),(1.0,dip2),(1.45,top_),(1.9,top_)]))
    g_=[];r_=[]; n=2*FPS
    for i in range(n+1):
        a=2*np.pi*i/n; q,w=abs(np.sin(a)),np.sin(a)
        g,r=make(hp(.03*w,-.055*q,0),lean(-2+5*q,0,2*w),lean(-8+4*q,5*w,2*w),UPA(.06*q),st,lean(-16+4*q,8*w)); g_.append(g); r_.append(r)
    clips.append(clip('hold',g_,r_))

    # espelhos
    M_=np.diag([-1,1,1.]); sw=[bi[b[:-1]+('R' if b[-1]=='L' else 'L')] if b[-2:] in('.L','.R') else bi[b] for b in bones]
    d=next(c for c in clips if c['name']=='dive_l'); q=d['quat'][:,sw]*[1,-1,-1,1]
    clips.append(dict(name='dive_r',fps=FPS,root=d['root']*[-1,1,1],quat=q))
    return clips

"""Gera assets/player.bin a partir do corpo CC0 do MakeHuman (malha, ossos e pesos)."""
import json, struct, numpy as np, os
H = os.path.dirname(os.path.abspath(__file__))
V, F, g = [], [], None
for l in open(H+'/base.obj'):
    p = l.split()
    if not p: continue
    if p[0]=='v': V.append([float(x) for x in p[1:4]])
    elif p[0]=='g': g = p[1]
    elif p[0]=='f' and g=='body': F.append([int(x.split('/')[0])-1 for x in p[1:]])
V = np.array(V)
S = json.load(open(H+'/default.mhskel')); W = json.load(open(H+'/default_weights.mhw'))['weights']
J = {n: V[i].mean(0) for n,i in S['joints'].items()}
B = S['bones']; names = list(B)
head = {b: J[B[b]['head']] for b in names}; tail = {b: J[B[b]['tail']] for b in names}
order = []
def add(b):
    if b in order: return
    if B[b]['parent']: add(B[b]['parent'])
    order.append(b)
for b in names: add(b)
w = np.zeros((len(V), len(names)))
for b, lst in W.items():
    for i, x in lst: w[i, names.index(b)] = x
w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
def unit(v): v=np.array(v,float); return v/np.linalg.norm(v)
def align(a,b):
    a,b=unit(a),unit(b); v=np.cross(a,b); c=a@b
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]])
    return np.eye(3)+K+K@K/(1+c+1e-9)
def rot(axis,deg):
    x,y,z=unit(axis); K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]]); r=np.radians(deg)
    return np.eye(3)+np.sin(r)*K+(1-np.cos(r))*K@K
END = {'upperarm01':'lowerarm01','lowerarm01':'wrist','upperleg01':'lowerleg01','lowerleg01':'foot'}
def pose(dirs, spin={}):
    G = {}
    for b in order:
        p = B[b]['parent']
        R, t = G[p] if p else (np.eye(3), np.zeros(3))
        Q = None
        if b in dirs:
            base, side = b.split('.'); end = END[base]+'.'+side
            Q = align(R @ (head[end]-head[b]), dirs[b])
        elif b in spin: Q = rot(*spin[b])
        if Q is not None:
            h = R@head[b]+t; R = Q@R; t = h - R@head[b]
        G[b] = (R,t)
    out = np.zeros_like(V)
    for k,b in enumerate(names):
        idx = np.nonzero(w[:,k])[0]; R,t = G[b]
        out[idx] += w[idx,k,None]*(V[idx]@R.T+t)
    return out
def limbs(al, fl, ar, fr, ll, sl, lr, sr):
    return {'upperarm01.L':al,'lowerarm01.L':fl,'upperarm01.R':ar,'lowerarm01.R':fr,
            'upperleg01.L':ll,'lowerleg01.L':sl,'upperleg01.R':lr,'lowerleg01.R':sr}
def lean(d): return {'spine03':((1,0,0),d*0.6),'spine05':((1,0,0),d*0.4),'neck01':((1,0,0),-d*0.5)}
POSES = [
 ('idle',  limbs((.28,-1,0),(.15,-1,.1),(-.28,-1,0),(-.15,-1,.1),(.14,-1,0),(.06,-1,0),(-.14,-1,0),(-.06,-1,0)), {}),
 ('ready', limbs((.8,-.55,.15),(.55,-.2,.75),(-.8,-.55,.15),(-.55,-.2,.75),(.45,-.8,.45),(.02,-.85,-.5),(-.45,-.8,.45),(-.02,-.85,-.5)), lean(22)),
 ('dive',  limbs((.3,1,.15),(.12,1,.2),(-.5,.85,.15),(-.15,1,.2),(.12,-1,0),(.1,-1,-.25),(-.4,-.85,.25),(-.15,-.8,-.6)), lean(-6)),
 ('run_a', limbs((.3,-.8,-.55),(.1,-.3,-.3),(-.3,-.75,.6),(-.1,.2,1),(.08,-.75,.65),(0,-1,-.15),(-.08,-.85,-.5),(0,-.35,-1)), lean(12)),
 ('run_b', limbs((.3,-.75,.6),(.1,.2,1),(-.3,-.8,-.55),(-.1,-.3,-.3),(.08,-.85,-.5),(0,-.35,-1),(-.08,-.75,.65),(0,-1,-.15)), lean(12)),
 ('back',  limbs((.9,-.2,.35),(.8,.1,.55),(-.6,-.5,-.6),(-.5,-.4,-.7),(.1,-1,.18),(0,-1,-.2),(-.1,-.65,-.75),(0,.15,-1)), lean(14)),
 ('kick',  limbs((.9,-.35,-.2),(.7,-.2,.4),(-.7,-.5,-.5),(-.6,-.5,-.6),(.12,-1,-.12),(0,-1,-.2),(.1,-.55,.83),(.08,-.35,.94)), lean(-8)),
]
body = sorted({i for f in F for i in f})
tris = []
for f in F:
    tris.append((f[0],f[1],f[2]))
    if len(f)==4: tris.append((f[0],f[2],f[3]))
tris = np.array(tris)
rest = pose(POSES[0][1])
dom = [names[k].split('.')[0] for k in w.argmax(1)]
hy = tail['head'][1]; chin = head['head'][1]
eyeY = (head['eye.L'][1]); zmid = head['head'][2]
knee = head['lowerleg01.L'][1]; hip = head['upperleg01.L'][1]; elbow=head['lowerarm01.L']; wr=head['wrist.L']
MATS = ['skin','shirt','shorts','socks','boots','hair','hands','arms']
def material(c, b):
    x,y,z = c
    if b.startswith(('finger','metacarpal','wrist')): return 6
    if b.startswith('lowerarm'): return 7
    if b.startswith(('foot','toe')): return 4
    if b.startswith('lowerleg'): return 3 if y < knee-0.45 else 0
    if b.startswith('upperleg'): return 2 if y > knee+1.15 else (3 if y<knee-0.45 else 0)
    if b.startswith(('pelvis','root')) or (b=='spine05' and y<hip+0.9): return 2
    if b.startswith(('spine','clavicle','shoulder','breast','upperarm')):
        if b.startswith('upperarm') and y < elbow[1]+0.35: return 7
        return 1
    if b.startswith('neck'): return 0
    if y > eyeY+0.55 or (z < zmid-0.1 and y > eyeY-0.35): return 5
    return 0
cen = V[tris].mean(1)
tm = np.array([material(cen[i], dom[t[0]]) for i,t in enumerate(tris)])
INFL = {1:.16, 2:.22, 3:.05, 4:.14, 5:.09}
SMOOTH = {1:6, 2:14, 4:14, 5:1, 3:2}
nb = [set() for _ in V]
for a,b,c in tris:
    nb[a]|={b,c}; nb[b]|={a,c}; nb[c]|={a,b}
def normals(P):
    n = np.zeros_like(P); fn = np.cross(P[tris[:,1]]-P[tris[:,0]], P[tris[:,2]]-P[tris[:,0]])
    for k in range(3): np.add.at(n, tris[:,k], fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
vm = {m: np.unique(tris[tm==m]) for m in range(8)}
scale = 1.82/(rest[body,1].max()-rest[body,1].min()); floor = rest[body,1].min()
data = []
sets = {m:set(vm[m].tolist()) for m in range(8)}
infl = np.zeros(len(V)); ITER = np.zeros(len(V),int)
for i in body:
    ms = [m for m in range(8) if i in sets[m]]
    infl[i] = np.mean([INFL.get(m,0) for m in ms]); ITER[i] = max(SMOOTH.get(m,0) for m in ms)
for name, limb, spin in POSES:
    P = pose(limb, spin); n0 = normals(P)
    for it in range(int(ITER.max())):
        new = P.copy()
        for i in np.nonzero(ITER>it)[0]: new[i] = P[i]*0.5 + P[list(nb[i])].mean(0)*0.5
        P = new
    N = normals(P)
    fl = P[body,1].min() if name!='dive' else floor
    surf = []
    for m in range(8):
        Q = (P[vm[m]] + N[vm[m]]*infl[vm[m],None] - [0,fl,0])*scale
        surf.append((Q, N[vm[m]]))
    data.append(surf)
with open(H+'/../assets/player.bin','wb') as f:
    f.write(struct.pack('<II', len(POSES), 8))
    for m in range(8):
        idx = vm[m]; remap = {v:i for i,v in enumerate(idx)}
        I = np.array([[remap[a],remap[c],remap[b]] for a,b,c in tris[tm==m]], dtype='<i4')
        f.write(struct.pack('<II', len(idx), I.size)); f.write(I.tobytes())
        for p in range(len(POSES)):
            f.write(data[p][m][0].astype('<f4').tobytes()); f.write(data[p][m][1].astype('<f4').tobytes())
print([len(vm[m]) for m in range(8)])

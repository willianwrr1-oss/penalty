"""Gera assets/player.bin a partir do corpo CC0 do MakeHuman (malha, ossos e pesos)."""
import json, struct, numpy as np, os
H = os.path.dirname(os.path.abspath(__file__))
V, F, E, g = [], [], [], None
for l in open(H+'/base.obj'):
    p = l.split()
    if not p: continue
    if p[0]=='v': V.append([float(x) for x in p[1:4]])
    elif p[0]=='g': g = p[1]
    elif p[0]=='f' and g=='body': F.append([int(x.split('/')[0])-1 for x in p[1:]])
    elif p[0]=='f' and g in ('helper-l-eye','helper-r-eye'): E.append([int(x.split('/')[0])-1 for x in p[1:]])
V = np.array(V)
# morfologia masculina atlética (alvos CC0 do MakeHuman)
for name, k in (('african-male-young',1.0), ('universal-male-young-maxmuscle-averageweight',0.55)):
    for l in open(H+'/'+name+'.target'):
        q = l.split()
        if len(q)==4 and q[0].isdigit(): V[int(q[0])] += k*np.array([float(x) for x in q[1:]])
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
def split(f): return [(f[0],f[1],f[2])] + ([(f[0],f[2],f[3])] if len(f)==4 else [])
def loop(V, w, T):
    """Uma subdivisão de Loop: silhueta mais lisa, pesos interpolados."""
    edges = {}
    for a,b,c in T:
        for u,v,o in ((a,b,c),(b,c,a),(c,a,b)): edges.setdefault((min(u,v),max(u,v)),[]).append(o)
    n = len(V); nb = {}; border = {}
    for (u,v),o in edges.items():
        nb.setdefault(u,[]).append(v); nb.setdefault(v,[]).append(u)
        if len(o)==1: border.setdefault(u,[]).append(v); border.setdefault(v,[]).append(u)
    newV = V.copy(); ev = []; ew = []; mid = {}
    for i,l in nb.items():
        if i in border: newV[i] = 0.75*V[i] + 0.125*V[border[i][:2]].sum(0)
        else:
            k = len(l); beta = 3/16 if k==3 else 3/(8*k)
            newV[i] = (1-k*beta)*V[i] + beta*V[l].sum(0)
    for (u,v),o in edges.items():
        mid[(u,v)] = n+len(ev)
        ev.append(0.375*(V[u]+V[v]) + 0.125*(V[o[0]]+V[o[1]]) if len(o)==2 else 0.5*(V[u]+V[v]))
        ew.append(0.5*(w[u]+w[v]))
    m = lambda a,b: mid[(min(a,b),max(a,b))]
    out = []
    for a,b,c in T:
        ab,bc,ca = m(a,b),m(b,c),m(c,a)
        out += [(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)]
    return np.vstack([newV,ev]), np.vstack([w,ew]), out
body_tris = [t for f in F for t in split(f)]
eye_tris = [t for f in E for t in split(f)]
V, w, body_tris = loop(V, w, body_tris)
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
body = sorted({i for t in body_tris for i in t})
tris = np.array(body_tris + eye_tris)
NBODY = len(body_tris)
rest = pose(POSES[0][1])
dom = [names[k].split('.')[0] for k in w.argmax(1)]
hy = tail['head'][1]; chin = head['head'][1]
eyeY = (head['eye.L'][1]); zmid = head['head'][2]
knee = head['lowerleg01.L'][1]; hip = head['upperleg01.L'][1]; elbow=head['lowerarm01.L']; wr=head['wrist.L']
MATS = ['skin','shirt','shorts','socks','boots','hair','hands','arms','eyes']
def material(c, b):
    # as divisas de camisa, calção, meião e cabelo são desenhadas no shader, por pixel
    if b.startswith(('finger','metacarpal','wrist')): return 6
    if b.startswith(('lowerarm','upperarm')): return 7
    if b.startswith(('foot','toe')): return 4
    if b.startswith(('lowerleg','upperleg','pelvis','root','spine','clavicle','shoulder','breast')): return 1
    return 0
waist, hem, sock = hip+0.95, knee+1.15, knee-0.5
sleeve = elbow[1]+0.35
cen = V[tris].mean(1)
dom = [names[k].split('.')[0] for k in w.argmax(1)]
tm = np.array([material(cen[i], dom[t[0]]) if i < NBODY else 8 for i,t in enumerate(tris)])
nb = [set() for _ in V]
for a,b,c in tris:
    nb[a]|={b,c}; nb[b]|={a,c}; nb[c]|={a,b}
def normals(P):
    n = np.zeros_like(P); fn = np.cross(P[tris[:,1]]-P[tris[:,0]], P[tris[:,2]]-P[tris[:,0]])
    for k in range(3): np.add.at(n, tris[:,k], fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
vm = {m: np.unique(tris[tm==m]) for m in range(9)}
scale = 1.82/(rest[body,1].max()-rest[body,1].min()); floor = rest[body,1].min()
data = []
sets = {m:set(vm[m].tolist()) for m in range(9)}
def smoothstep(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
eye = head['eye.L']
y = V[:,1]; infl = np.zeros(len(V)); ITER = np.zeros(len(V),int)
for i in body:
    if i in sets[4]: infl[i], ITER[i] = .13, 30
    elif i in sets[1]:
        if y[i] > waist: infl[i], ITER[i] = .14, 16
        elif y[i] > hem-0.3: infl[i], ITER[i] = .2*smoothstep(hem-0.3,hem+0.2,y[i]), 34
        elif y[i] < sock: infl[i], ITER[i] = .04, 4
    elif i in sets[7] and y[i] > sleeve-0.2: infl[i], ITER[i] = .1*smoothstep(sleeve-0.2,sleeve+0.2,y[i]), 6
    elif i in sets[0] and (y[i] > eye[1]+0.6 or (V[i,2] < head['head'][2]-0.1 and y[i] > eye[1]-0.3)): infl[i], ITER[i] = .09, 2
for name, limb, spin in POSES:
    P = pose(limb, spin); n0 = normals(P)
    for it in range(int(ITER.max())):
        new = P.copy()
        for i in np.nonzero(ITER>it)[0]: new[i] = P[i]*0.5 + P[list(nb[i])].mean(0)*0.5
        P = new
    N = normals(P)
    fl = P[body,1].min() if name!='dive' else floor
    surf = []
    for m in range(9):
        Q = (P[vm[m]] + N[vm[m]]*infl[vm[m],None] - [0,fl,0])*scale
        surf.append((Q, N[vm[m]]))
    data.append(surf)
with open(H+'/../assets/player.bin','wb') as f:
    used = [m for m in range(9) if len(vm[m])]
    f.write(struct.pack('<II', len(POSES), len(used)))
    for m in used:
        idx = vm[m]; remap = {v:i for i,v in enumerate(idx)}
        I = np.array([[remap[a],remap[c],remap[b]] for a,b,c in tris[tm==m]], dtype='<i4')
        f.write(struct.pack('<III', m, len(idx), I.size)); f.write(I.tobytes())
        f.write(V[idx][:,:2].astype('<f4').tobytes()); f.write(np.c_[V[idx][:,2], np.zeros(len(idx))].astype('<f4').tobytes())
        for p in range(len(POSES)):
            f.write(data[p][m][0].astype('<f4').tobytes()); f.write(data[p][m][1].astype('<f4').tobytes())
print([len(vm[m]) for m in range(9)])

eye = head['eye.L']
def c(n, v): return f"const float {n} = {v:.4f};\n"
consts = (c('EYE_X',abs(eye[0]))+c('EYE_Y',eye[1])+c('EYE_Z',eye[2])+c('MOUTH_Y',(head['oris05'][1]+head['oris01'][1])/2)
  +c('NECK_Y',head['neck01'][1])+c('CHEST_Y',head['spine02'][1])+c('HIP_Y',hip)+c('KNEE_Y',knee)+c('ELBOW_X',abs(elbow[0]))
  +c('WAIST_Y',waist)+c('HEM_Y',hem)+c('SOCK_Y',sock)+c('SLEEVE_Y',sleeve)+c('HEAD_Z',head['head'][2]))
open(H+'/../shaders/athlete_marks.gdshaderinc','w').write(consts)
print(consts)

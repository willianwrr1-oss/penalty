"""Gera assets/player.bin: corpo CC0 do MakeHuman com esqueleto, chuteiras, cabelo e animações.
Chute: captura de movimento 11_01 de mocap.cs.cmu.edu (NSF EIA-0196217)."""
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
body = sorted({i for t in body_tris for i in t})
tris = np.array(body_tris + eye_tris)
NBODY = len(body_tris)
spin = {}
for side in 'LR':
    across = head['finger5-1.'+side]-head['finger2-1.'+side]; d = tail['finger3-3.'+side]-head['finger3-1.'+side]
    thumb = tail['finger1-3.'+side]-head['finger3-1.'+side]
    if np.cross(across, d)@thumb < 0: across = -across
    for f in '2345':
        for k,deg in (('1',18),('2',30),('3',22)): spin[f'finger{f}-{k}.{side}'] = (across, deg)
def smoothstep_(a,b,x): t=min(max((x-a)/(b-a),0),1); return t*t*(3-2*t)
# expressão tranquila: pálpebras relaxadas e boca fechada
X_ = np.array([1.,0,0])
for side in 'LR':
    spin['orbicularis03.'+side] = (X_, 5.6); spin['orbicularis04.'+side] = (X_, -4.0)
spin['jaw'] = (X_, -3.2)
rest = pose({}, spin)
_eyes = np.array(sorted({i for t in eye_tris for i in t}))
rest[_eyes] = V[_eyes]
# rosto mais fino: bochechas para dentro e para trás, maçãs e queixo preservados
G_ = lambda v,c,s: np.exp(-((v-c)/s)**2)
for i in range(len(rest)):
    x,yy,z = V[i]
    if yy < 7.35 or yy > 9.2 or z < -.1: continue
    front = smoothstep_(-.1,.45,z); side = smoothstep_(.12,.45,abs(x))
    k = G_(yy,8.16,.34)*front*side
    rest[i,0] -= np.sign(x)*k*(.016+.066*min(abs(x),.9)); rest[i,2] -= k*.010*G_(abs(x),.42,.28)
    lips = G_(yy,8.10,.17)*G_(x,0,.34)*(z > 1.0)          # lábios menos projetados e boca mais larga
    rest[i,2] -= .035*lips; rest[i,0] += x*.13*lips
    # órbitas menos fundas: a sombra em volta do olho o fazia parecer enorme de longe
    rest[i,2] += front*(.060*G_(abs(x),.30,.20)*G_(yy,9.06,.075)+.045*G_(abs(x),.12,.07)*G_(yy,8.90,.12)+.035*G_(abs(x),.31,.18)*G_(yy,8.62,.08))
    rest[i,1] -= .018*G_(yy,7.72,.16)*G_(x,0,.35)*front     # queixo um pouco mais longo
for i in range(len(rest)):   # cantos da boca um pouco para cima
    x,yy,z = V[i]
    if z > .9 and abs(yy-8.10) < .3: rest[i,1] += .035*np.exp(-((abs(x)-.27)/.10)**2-((yy-8.10)/.10)**2)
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
# manga: medida ao longo do braço (0 ombro, 1 cotovelo), para a barra sair reta em volta dele
arm0 = head['upperarm01.L']; armv = elbow-arm0; armn = np.linalg.norm(armv); armd = armv/armn; SLEEVE = .66
along = lambda p: (np.abs(p[...,0])-arm0[0])*armd[0]/armn+(p[...,1]-arm0[1])*armd[1]/armn+(p[...,2]-arm0[2])*armd[2]/armn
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
sets = {m:set(vm[m].tolist()) for m in range(9)}
def smoothstep(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
eye = head['eye.L']
y = V[:,1]; infl = np.zeros(len(V)); ITER = np.zeros(len(V),int)
collar = lambda i: head['neck01'][1]-.05-(.25*smoothstep(.6,0,abs(V[i,0])) if V[i,2]>0 else 0)
for i in body:
    if i in sets[4]: infl[i], ITER[i] = 0, 0
    elif (i in sets[1] or i in sets[0]) and y[i] > collar(i)-.9 and y[i] < collar(i)+.5: infl[i], ITER[i] = .15*smoothstep(collar(i)+.08,collar(i)-.10,y[i]), 5
    elif i in sets[1]:
        if y[i] > waist: infl[i], ITER[i] = .15+.1*smoothstep(waist+1.2,waist,y[i]), 16
        elif y[i] > hem-0.12: infl[i], ITER[i] = (.34-.16*smoothstep(hem,waist,y[i]))*smoothstep(hem-0.12,hem+0.02,y[i]), 90 if V[i,2] < .2 else 40
        elif y[i] < sock: infl[i], ITER[i] = .04, 4
    elif i in sets[7] and along(V[i]) < SLEEVE+.05:
        a_ = along(V[i]); infl[i], ITER[i] = (.16+.10*smoothstep(.25,SLEEVE,a_))*smoothstep(SLEEVE+.035,SLEEVE-.005,a_), int(8+16*smoothstep(.2,.5,a_))
    elif i in sets[0] and (y[i] > eye[1]+0.6 or (V[i,2] < head['head'][2]-0.1 and y[i] > eye[1]-0.3)): infl[i], ITER[i] = .09*smoothstep(eye[1]+.30,eye[1]+.75,y[i]), 2 if y[i] > eye[1]+.45 else 0
P = rest.copy()
for it in range(int(ITER.max())):
    q = P.copy()
    for i in np.nonzero(ITER>it)[0]: q[i] = P[i]*0.5 + P[list(nb[i])].mean(0)*0.5
    P = q
N = normals(P)
P = P + N*infl[:,None]; N = normals(P)
for i in sets[0]:   # luz mais uniforme em volta dos olhos e nos cantos da boca
    x,yy,z = V[i]
    if z < .5: continue
    k = max(.72*G_(abs(x),.30,.24)*G_(yy,8.88,.24), .55*G_(abs(x),.27,.12)*G_(yy,8.10,.08))
    n = N[i]*(1-k)+unit((np.sign(x)*.42*min(abs(x)/.3,1.3),.12,1))*k; N[i] = n/np.linalg.norm(n)
M = lambda p: (np.asarray(p)-[0,floor,0])*scale      # unidades do MakeHuman -> metros

# ---------- esqueleto reduzido ----------
KEEP = ['root','spine05','spine03','spine02','spine01','neck01','head']
for sd in 'LR': KEEP += [x+'.'+sd for x in ('clavicle','upperarm01','lowerarm01','wrist','upperleg01','lowerleg01','foot','toe2-1')]
def kept(b):
    if b.startswith('toe'): return 'toe2-1.'+b[-1]
    while b not in KEEP: b = B[b]['parent']
    return b
bones = sorted(KEEP, key=order.index); bi = {b:i for i,b in enumerate(bones)}
parent = [bi[kept(B[b]['parent'])] if B[b]['parent'] else -1 for b in bones]
for sd in 'LR': parent[bi['toe2-1.'+sd]] = bi['foot.'+sd]
J0 = np.array([M(head[b]) for b in bones])
W = np.zeros((len(V), len(bones)))
for k,b in enumerate(names): W[:,bi[kept(b)]] += w[:,k]
for m in (8,): W[vm[m]] = 0; W[vm[m], bi['head']] = 1
def top4(W):
    I = np.argsort(-W,1)[:,:4]; X = np.take_along_axis(W,I,1); return I, X/np.maximum(X.sum(1,keepdims=True),1e-9)

# ---------- superfícies ----------
surfaces = []   # (parte, pos, normal, uv, uv2, pesos, triângulos)
def tri_normals(p, t):
    n = np.zeros_like(p); fn = np.cross(p[t[:,1]]-p[t[:,0]], p[t[:,2]]-p[t[:,0]])
    for k in range(3): np.add.at(n, t[:,k], fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
for m in range(9):
    idx = vm[m]
    if not len(idx): continue
    rm = np.zeros(len(V),int); rm[idx] = np.arange(len(idx))
    surfaces.append((m, M(P[idx]), N[idx], V[idx][:,:2], np.c_[V[idx][:,2],np.zeros(len(idx))], W[idx], rm[tris[tm==m]]))

# cabelo em camadas (shells): UV2.y = altura do fio
hair = np.array([t for t,mm in zip(tris,tm) if mm==0 and all((V[i,1] > eyeY+0.66-0.10*abs(V[i,0])) or (V[i,2] < zmid-0.10 and V[i,1] > eyeY+0.22+.25*max(0,abs(V[i,0])-.5)) for i in t)])
hi = np.unique(hair); rm = np.zeros(len(V),int); rm[hi] = np.arange(len(hi)); LAY = 12
hp=[];hn=[];hu=[];h2=[];hw=[];ht=[]
for l in range(1,LAY+1):
    ht.append(rm[hair]+len(hp)*len(hi)); hp.append(M(P[hi])); hn.append(N[hi]); hu.append(V[hi][:,:2]); h2.append(np.c_[V[hi][:,2], np.full(len(hi), l/LAY)]); hw.append(W[hi])
surfaces.append((5,*map(np.vstack,(hp,hn,hu,h2,hw)),np.vstack(ht)))

# chuteiras: casco em anéis em volta do pé, solado e travas. UV=(lado,altura) UV2=(comprimento,1=solado)
def boot(sd):
    fb = {bi['foot.'+sd], bi['toe2-1.'+sd]}
    ids = [i for i in body if W[i].argmax() in fb]; q = M(P[ids])
    d = M(tail['toe2-3.'+sd])-M(head['foot.'+sd]); d[1]=0; d/=np.linalg.norm(d); sx = np.array([d[2],0,-d[0]])
    a = q@d; c = q@sx; hgt = q[:,1]; a0,a1 = a.min()-.008, a.max()+.014
    S = np.linspace(0,1,26); prof=[]
    for s in S:
        at = a0+(a1-a0)*s; k = np.abs(a-at) < .022
        prof.append((c[k].min(), c[k].max(), min(hgt[k].max(), .098)))
    prof = np.array(prof)
    for _ in range(3): prof[1:-1] = prof[:-2]*.25+prof[1:-1]*.5+prof[2:]*.25
    pos=[];uv=[];uv2=[];T=[];RN=28
    def ring(s, lo, hi, y0, y1, sole):
        mid,hw_ = (lo+hi)/2,(hi-lo)/2
        for j in range(RN):
            t = 2*np.pi*j/RN; cx = np.sign(np.cos(t))*abs(np.cos(t))**.75; cy = np.sign(np.sin(t))*abs(np.sin(t))**(.85 if np.sin(t)>0 else .45)
            pos.append(d*(a0+(a1-a0)*s)+sx*(mid+hw_*cx)+[0,(y0+y1)/2+(y1-y0)/2*cy,0]); uv.append((cx,(cy+1)/2)); uv2.append((s,sole))
    def loft(rows, sole):
        base0 = len(pos)
        for r in rows: ring(*r, sole)
        for i in range(len(rows)-1):
            for j in range(RN):
                A=base0+i*RN+j; Bq=base0+i*RN+(j+1)%RN; T.extend([(A,A+RN,Bq),(Bq,A+RN,Bq+RN)])
    def close(s): return np.sqrt(max(0,1-max(0,(.09-s)/.09)**2))*np.sqrt(max(0,1-max(0,(s-.80)/.20)**2.4))
    rows=[];sole=[]
    for s,(lo,hi,tp) in zip(S,prof):
        k = max(close(s),.02); mid=(lo+hi)/2; hw_=((hi-lo)/2+.006)*k; toph=.012+(tp+.004-.012)*(.35+.65*k if k>.02 else .02)
        rows.append((s,mid-hw_,mid+hw_,.006,toph)); sole.append((s,mid-hw_*1.03-.001,mid+hw_*1.03+.001,-.002,.012))
    loft(rows,0); loft(sole,1)
    for s,x in ((.08,-.5),(.08,.5),(.2,-.55),(.2,.55),(.58,-.7),(.58,.7),(.72,-.72),(.72,.72),(.82,-.35),(.82,.35),(.68,0)):
        i=int(round(s*25)); lo,hi,_=prof[i]; o=d*(a0+(a1-a0)*s)+sx*((lo+hi)/2+(hi-lo)/2*x); b0=len(pos)
        for y,r in ((.0,.007),(-.013,.0045)):
            for j in range(6): t=j*np.pi/3; pos.append(o+d*np.cos(t)*r+sx*np.sin(t)*r+[0,y,0]); uv.append((0,0)); uv2.append((s,1))
        pos.append(o+[0,-.013,0]); uv.append((0,0)); uv2.append((s,1))
        for j in range(6):
            A=b0+j;Bq=b0+(j+1)%6; T.extend([(A,A+6,Bq),(Bq,A+6,Bq+6),(A+6,b0+12,Bq+6)])
    pos=np.array(pos,float); T=np.array(T); n=tri_normals(pos,T)
    ctr=pos.mean(0)
    if ((pos-ctr)*n).sum() < 0: T=T[:,[0,2,1]]; n=-n
    ww=np.zeros((len(pos),len(bones))); f=np.array(uv2)[:,0]
    tw=smoothstep(.66,.8,f); ww[:,bi['toe2-1.'+sd]]=tw; ww[:,bi['foot.'+sd]]=1-tw
    return pos,n,np.array(uv),np.array(uv2),ww,T
L_,R_ = boot('L'),boot('R')
surfaces.append((9,*[np.vstack([x,y]) for x,y in zip(L_[:5],R_[:5])],np.vstack([L_[5],R_[5]+len(L_[0])])))

# ---------- animações ----------
import sys; sys.path.insert(0,H)
import bvh
from anim import build
clips = build(dict(bones=bones,bi=bi,parent=parent,J0=J0,bvh=bvh,H=H,align=align,rot=rot,
    toe={sd:M(tail['toe2-3.'+sd]) for sd in 'LR'}))
def s_(f,x): b=x.encode(); f.write(struct.pack('<I',len(b))+b)
with open(H+'/../assets/player.bin','wb') as f:
    f.write(struct.pack('<III', 3, len(bones), len(surfaces)))
    for b,p,j in zip(bones,parent,J0): s_(f,b); f.write(struct.pack('<i3f',p,*j))
    for m,p,n,u,u2,ww,t in surfaces:
        I,X = top4(ww); t=np.asarray(t)[:,[0,2,1]]
        f.write(struct.pack('<III', m, len(p), t.size))
        for arr,dt in ((t,'<i4'),(p,'<f4'),(n,'<f4'),(u,'<f4'),(u2,'<f4'),(I,'<i4'),(X,'<f4')): f.write(np.ascontiguousarray(arr).astype(dt).tobytes())
    f.write(struct.pack('<I',len(clips)))
    for c in clips:
        s_(f,c['name']); f.write(struct.pack('<If4f',len(c['root']),c['fps'],c.get('event',0),*c.get('point',(0,0,0))))
        f.write(c['root'].astype('<f4').tobytes()); f.write(c['quat'].astype('<f4').tobytes())
print([(m,len(p),len(t)) for m,p,n,u,u2,ww,t in surfaces]); print([(c['name'],len(c['root']),c.get('event')) for c in clips])

eye = head['eye.L']
def c(n, v): return f"const float {n} = {v:.4f};\n"
consts = (c('EYE_X',abs(eye[0]))+c('EYE_Y',eye[1])+c('EYE_Z',eye[2])+c('MOUTH_Y',(head['oris05'][1]+head['oris01'][1])/2)
  +c('NECK_Y',head['neck01'][1])+c('CHEST_Y',head['spine02'][1])+c('HIP_Y',hip)+c('KNEE_Y',knee)+c('ELBOW_X',abs(elbow[0]))
  +c('WAIST_Y',waist)+c('HEM_Y',hem)+c('SOCK_Y',sock)+c('SLEEVE',SLEEVE)+c('ARM_LEN',armn)+'const vec3 ARM_FROM = vec3(%.4f,%.4f,%.4f);\nconst vec3 ARM_DIR = vec3(%.4f,%.4f,%.4f);\n'%(*arm0,*armd)+c('HEAD_Z',head['head'][2]))
open(H+'/../shaders/athlete_marks.gdshaderinc','w').write(consts)
print(consts)

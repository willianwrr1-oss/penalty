import numpy as np
def load(path):
    names,par,off,ch=[],[],[],[]; stack=[]; L=open(path).read().split('\n'); i=0; cur=None
    while True:
        p=L[i].split(); i+=1
        if not p: continue
        if p[0] in('ROOT','JOINT','End'):
            cur=len(names); names.append(p[1] if p[0]!='End' else names[stack[-1]]+'_end'); par.append(stack[-1] if stack else -1); ch.append([]); off.append(None)
        elif p[0]=='{': stack.append(cur)
        elif p[0]=='}': stack.pop()
        elif p[0]=='OFFSET': off[cur]=[float(x) for x in p[1:]]
        elif p[0]=='CHANNELS': ch[cur]=p[2:]
        elif p[0]=='MOTION': break
    n=int(L[i].split()[1]); dt=float(L[i+1].split()[2]); D=np.array([[float(x) for x in l.split()] for l in L[i+2:i+2+n]])
    return names,par,np.array(off),ch,dt,D
def R(ax,a):
    c,s=np.cos(a),np.sin(a); z=np.zeros_like(c); o=np.ones_like(c)
    M={'X':[[o,z,z],[z,c,-s],[z,s,c]],'Y':[[c,z,s],[z,o,z],[-s,z,c]],'Z':[[c,-s,z],[s,c,z],[z,z,o]]}[ax]
    return np.moveaxis(np.array(M),2,0)
def fk(path):
    names,par,off,ch,dt,D=load(path); n=len(D); G=[];P=[];k=0
    for j in range(len(names)):
        r=np.repeat(np.eye(3)[None],n,0); t=np.repeat(off[j][None],n,0).copy()
        for c in ch[j]:
            v=D[:,k];k+=1
            if c.endswith('position'): t[:, 'XYZ'.index(c[0])]=v if j==0 else t[:, 'XYZ'.index(c[0])]+0*v
            else: r=r@R(c[0],np.radians(v))
        if par[j]<0: G.append(r);P.append(t)
        else: G.append(G[par[j]]@r);P.append(P[par[j]]+(G[par[j]]@t[:,:,None])[:,:,0])
    return names,dict(zip(names,G)),dict(zip(names,P)),dt

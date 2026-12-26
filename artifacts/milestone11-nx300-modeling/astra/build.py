"""Blender 3.4+. Run with --background --python build.py. Coordinates in metres."""
import bpy, bmesh, math, sys
from math import sin,cos,pi,sqrt
from mathutils import Vector
from pathlib import Path
from collections import defaultdict
out=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
S=bpy.context.scene
S.world=bpy.data.worlds.new("Studio")
def paint(name,col,m,r):
    a=bpy.data.materials.new(name)
    a.use_nodes=True
    a.diffuse_color=(*col,1)
    p=a.node_tree.nodes['Principled BSDF'].inputs
    p['Base Color'].default_value=a.diffuse_color
    p['Metallic'].default_value=m
    p['Roughness'].default_value=r
    a.use_backface_culling=False
    return a
P=paint('Graphite metallic',(.109,.108,.115),.29,.415)
B=paint('Obsidian',(.008,.011,.016),.07,.49)
G=paint('Smoked glass',(.012,.018,.023),.12,.34)
T=paint('Arch graphite',(.033,.039,.048),.18,.42)
M=paint('Brightwork',(.55,.61,.68),.64,.31)
W=paint('LED',(.84,.94,1),.18,.15)
R=paint('Ruby',(.181,.003,.008),.25,.29)
A=paint('Amber',(.95,.26,.012),.25,.26)
parts=defaultdict(lambda:([],[],[]))
group='Coachwork'
def mesh(mat,vs,fs,smooth=True):
    v,f,m=parts[group]
    n=len(v)
    v.extend(vs)
    for face in fs:
        f.append(tuple(n+i for i in face))
        m.append((mat,smooth))
def grid(mat,n,k,fn,smooth=True):
    mesh(mat,[fn(i/n,j/k) for j in range(k+1) for i in range(n+1)],
         [(a,a+1,a+n+2,a+n+1) for j in range(k) for a in range(j*(n+1),j*(n+1)+n)],smooth)
def mix(a,b,t):return a+(b-a)*t
def interp(x,pts):
    for (a,u),(b,v) in zip(pts,pts[1:]):
        if x<=b:return mix(u,v,max(0,(x-a)/(b-a)))
    return pts[-1][1]
def seq(n):return [i/n for i in range(n+1)]
def line(mat,pts,r,n=6):
    pts=list(map(Vector,pts))
    vs=[]
    axis=min([Vector(x) for x in [(1,0,0),(0,1,0),(0,0,1)]],key=lambda x:abs(x.dot(pts[1]-pts[0])))
    for i,p in enumerate(pts):
        d=(pts[min(i+1,len(pts)-1)]-pts[max(0,i-1)]).normalized()
        axis=(axis-d*axis.dot(d)).normalized()
        vs.extend(p+r*(axis*cos(j*2*pi/n)+d.cross(axis)*sin(j*2*pi/n)) for j in range(n))
    mesh(mat,vs,[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(pts)-1) for j in range(n)])
def path(mat,fn,pts,r,k=4):
    line(mat,[fn(mix(a,c,t),mix(b,d,t)) for (a,b),(c,d) in zip(pts,pts[1:]) for t in seq(k)[:-1]]+[fn(*pts[-1])],r)
def band(mat,fn,sections,k=3,h=2):
    def point(t,v):
        i=min(len(sections)-2,int(t*(len(sections)-1)))
        u=t*(len(sections)-1)-i
        a,b,c=[mix(l,r,u) for l,r in zip(sections[i],sections[i+1])]
        return fn(a,mix(b,c,v))
    grid(mat,k*(len(sections)-1),h,point)
def oval(mat,c,r,n=16,h=8):
    grid(mat,n,h,lambda u,v:(c[0]+r[0]*cos(2*pi*u)*sin(pi*v),c[1]+r[1]*sin(2*pi*u)*sin(pi*v),c[2]-r[2]*cos(pi*v)))
def block(mat,c,r):
    mesh(mat,[(c[0]+i*r[0],c[1]+j*r[1],c[2]+k*r[2]) for k in (-1,1) for j in (-1,1) for i in (-1,1)],
        [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],False)
# Belt and shoulder. Open wheel wells cut into the side panels.
def belt(x):return interp(x,[(-2.05,.902),(-1.63,.99),(-1,1.036),(.5,1.093),(1.4,1.143),(2.05,1.151)])
levels=[(.174,.173),(.205,.226),(.285,.279),(.394,.301),(.43,.298),(.474,.287),
        (.49,.259),(.501,.242),(.524,.244),(.559,.239),(.598,.233),(.621,.231),
        (.814,.224),(.849,.223),(.866,.222),(.899,.218),(.975,.193),
        (1.016,.161),(1.06,.116),(1.107,.057),(1.151,.012)]
def arch(x):
    d=min(abs(x+1.33),abs(x-1.33))
    return .365+.414*sqrt(max(0,1-(d/.427)**2)) if d<=.427 else max(.205,.365-5*(d-.427))
def width(x,z):
    flare=max(0,1-((abs(x)-1.33)/.73)**2)
    # The rocker facet is pressed into the door skin and fades into the rear arch.
    t=max(0,min(1,(x+.87)/1.67))
    crease=.366+.182*t
    relief=interp(z,[(.25,0),(.322,-.007),(.327+.014*t+.161*max(0,(t-.76)/.24),.023),
                     (crease,-.055),(crease+.018,-.043),(.69,.005),(.89,.021),(belt(x)-.068,.016),(belt(x),0)])
    fade=min(1,t*6,(1-t)*10)
    return relief*fade+.883+.039*flare+interp(z,[(.2,-.042),(.32,-.02),(.59,-.007),(.83,0),(belt(x)-.068,.002),(belt(x)-.018,-.023),(belt(x),-.033)])-.025*max(0,(abs(x)-1.74)/.31)**2
def side(x,z,d=0):return (x,s*(width(x,z)+d),z)
def end(u,z,d=0):
    # signed transverse station, continuous sweep into fenders
    return (e*(2.05+(.27-.048*((z-.65)/.53)**2)*(1-abs(u)**3.6)+d),u*width(e*2.05,z),z)
for s in (-1,1):
    group='Body sides'
    xs=sorted(set([-2.05+4.1*t for t in seq(64)]+[c+.427*cos(pi*t) for c in (-1.33,1.33) for t in seq(24)]+[c+d for c in (-1.33,1.33) for d in (-.459,.459)]))
    def flank(u,v):
        x=xs[round(u*(len(xs)-1))]
        a=arch(x)
        t=max(0,min(1,(x+.87)/1.67))
        crease=.366+.182*t
        panel=[a,.322,.327+.014*t+.161*max(0,(t-.76)/.24),crease,crease+.018,.695,.88]
        generic=[mix(a,.88,t) for t in seq(6)]
        w=min(1,max(0,(.868-abs(x))/.075))
        zs=[mix(l,r,w) for l,r in zip(generic,panel)]+[belt(x)-.068,belt(x)-.018,belt(x)]
        return side(x,zs[round(v*9)])
    nx=len(xs)-1
    grid(P,nx-1,9,lambda u,v:flank(u*(nx-1)/nx,v))
    boundary=[flank((nx-1)/nx,t) for t in seq(9)]
    edge=[side(2.05,z) for z,_ in levels[1:]]
    i=j=0
    while i<len(boundary)-1 or j<len(edge)-1:
        if j==len(edge)-1 or (i<len(boundary)-1 and boundary[i+1][2]<edge[j+1][2]):
            mesh(T if j<2 else P,[boundary[i],edge[j],boundary[i+1]],[(0,1,2)])
            i+=1
        else:
            mesh(T if j<2 else P,[boundary[i],edge[j],edge[j+1]],[(0,1,2)])
            j+=1
    for c in (-1.33,1.33):
        def lip(u,v):
            a=pi*u
            return side(c+(.427+.058*v)*cos(a),.365+(.414+.065*v)*sin(a),.012-.008*v)
        grid(T,32,2,lip)
        grid(B,32,1,lambda u,v:(lip(u,0)[0],s*mix(abs(lip(u,0)[1]),.56,v),lip(u,0)[2]))
        grid(B,32,1,lambda u,v:(lip(u,0)[0],s*.56,mix(.205,lip(u,0)[2],v)))
        for j in (-1,1):
            grid(B,1,1,lambda u,v:(c+j*(.427+.025*(1-v)),s*mix(.56,.867,u),.205+.16*v))
            grid(T,3,2,lambda u,v:side(c+j*(.427+.058*u+.025*(1-v)),.205+.16*v,.012))
    band(T,lambda x,z:side(x,z,.008),[(-.88,.185,.28),(0,.18,.294),(.88,.185,.32)],8)
    path(M,lambda x,z:side(x,z,.012),[(-.86,.27),(.83,.31)],.006)
    if s<0:
        # Driver-side fuel flap, just behind the rear arch crown.
        def rounded(a):
            return math.copysign(abs(a)**.58,a)
        line(B,[side(1.498+.123*rounded(cos(t*2*pi)),.966+.084*rounded(sin(t*2*pi)),.003) for t in seq(32)],.0026)
    for a,b in [(-.871,-.843),(.091,.15),(.872,1.109)]:
        path(T,lambda x,z:side(x,z,.004),[(a,.288),(a-.009,.336),(a+.011,.346+.09*(a+.87)),(a+.013,.579),(b-.018,.918),(b,belt(b))],.0028,8)
    for x in (-.102,.86):
        z=belt(x)-.097
        oval(B,side(x,z,.002),(.152,.012,.044),12,6)
        oval(P,side(x,z,.014),(.139,.026,.021),12,6)
        line(M,[side(x-.08,z,.038),side(x+.08,z,.038)],.005)
block(B,(0,0,.217),(2.04,.64,.035))
# Cabin, front and rear glazing share the same perimeter as the pillars.
def cab(x,v):
    z=mix(belt(x),1.585-.042*((x-.58)/1.12)**2,v)
    return x,s*(width(x,belt(x))-.19*v+.014*sin(pi*v)),z
def ends(v):
    return (-1.01+.885*v-.09*sin(pi*v),2.05-.522*v+.013*sin(pi*v))
def roof(x,u):
    _,y,z=cab(x,1)
    return (x,abs(y)*u,z+.042*(1-u*u))
for s in (-1,1):
    group='Pillars'
    grid(P,32,8,lambda u,v:cab(mix(*ends(v),u),v))
    def window(x,v,d=.012):
        a,b,c=cab(x,v)
        return a,b+s*d,c
    win=[(-.86,.061,.07),(-.48,.06,.46),(-.22,.059,.705),(-.08,.058,.812),(.08,.057,.868),(.35,.056,.89),(.94,.056,.88),(1.19,.061,.825),(1.41,.16,.71),(1.76,.455,.461)]
    band(B,window,win,3,5)
    for panes in [[(-.789,.092,.101),(-.44,.092,.451),(-.173,.092,.701),(.017,.092,.81),(.111,.092,.825),(.206,.836,.84)],[(.203,.092,.10),(.278,.092,.844),(.94,.092,.837),(.997,.096,.817),(1.066,.097,.10)],[(1.092,.763,.774),(1.156,.12,.76),(1.393,.229,.67),(1.687,.45,.46)]]:
        band(G,lambda x,v:window(x,v,.017),panes,4,4)
    # Tie the shut lines to the belt and division bars below the bright surround.
    for base,top,finish in [(-.843,.002,.71),(.15,.238,.875),(1.109,1.048,.831)]:
        line(B,[window(mix(base,top,v),v,.004 if v==0 else .016)
                for v in [0,.055,.2,.44,.67,finish]],.003,5)
    for j in (1,2):path(M,lambda x,v:window(x,v,.02),[(p[0],p[j]) for p in win],.009,4)
    group='Mirrors'
    line(B,[side(-.648,1.03),(-.714,s*.945,1.125)],.031)
    oval(P,(-.73,s*.946,1.159),(.117,.119,.065),24)
    oval(B,(-.682,s*.957,1.144),(.089,.115,.051))
    oval(G,(-.615,s*.959,1.15),(.012,.091,.04))
    line(W,[(-.802,s*1.036,1.153),(-.726,s*1.066,1.154),(-.67,s*1.049,1.157)],.006)
    group='Roof rails'
    line(M,[(x,y,z+.015*sin(t*pi)) for t in seq(22) for x,y,z in [roof(mix(.018,1.48,t),s*.858)]],.016)
group='Canopy'
grid(P,18,12,lambda u,v:roof(mix(*ends(1),u),2*v-1))
for e in (-1,1):
    def pane(u,v):
        x=ends(v)[int(e>0)]
        a,b,z=cab(x,v)
        return (x+e*(1-u*u)*((.012 if e>0 else .102)*(1-v)+.056*sin(pi*v)),abs(b)*u,z+(.042*v+.036*(1-v))*(1-u*u))
    grid(B,48 if e>0 else 28,9,lambda u,v:pane(2*u-1,v))
    grid(G,24,8,lambda u,v:Vector(pane((2*u-1)*.94,.062+.886*v))+Vector((e*.005,0,.004)))
    if e<0:
        # Blades follow glass curvature. The link arms return to the cowl.
        for start,stop,lift in [(-.86,-.035,.128),(.01,.82,.111)]:
            def blade(t,h=0):
                return Vector(pane(mix(start,stop,t),lift-.035*t+.012*sin(pi*t)))+Vector((-.013-h,0,.011+h))
            line(B,[blade(t) for t in seq(12)],.010,5)
            line(T,[blade(t,.006) for t in seq(9)],.004,4)
            line(B,[Vector(pane(stop,.027))+Vector((-.01,0,.012)),blade(.77,.007),blade(.48,.011)],.009)
    if e==1:
        line(B,[Vector(pane(t,.12))+Vector((.016,0,0)) for t in [0,.22,.54]],.013)
        grid(P,28,4,lambda u,v:Vector(roof(1.528,2*u-1))+Vector((.18*v,0,-.022*v)))
        line(B,[Vector(roof(1.528,2*u-1))+Vector((.176,0,-.026)) for u in seq(24)],.023)
        line(R,[(1.71,y,1.563) for y in (-.22,.22)],.012)
# Bonnet follows the nose and cowl, with a separate hinge origin.
e=-1
def bonnet(t,u):
    x=mix(-2.05,-1.01,t)
    z=belt(x)
    return (x-(1-abs(u)**3.6)*.259*(1-t)**5-.102*t**5*(1-u*u),
            width(x,z)*u,z+.036*t*(1-u*u)+.031*sin(pi*t)*math.exp(-((abs(u)-.57-.19*t)/.085)**2))
group='Hood'
grid(P,26,36,lambda u,v:bonnet(u,1.64*v-.82))
for s in (-1,1):
    line(T,[bonnet(t,s*.82) for t in seq(24)],.003)
    group='Front wings'
    grid(P,26,6,lambda u,v:bonnet(u,s*(.82+.18*v)))
    group='Hood'
group='Hood'
grid(T,10,14,lambda u,v:Vector(bonnet(.095+.79*u,1.41*v-.705))-Vector((0,0,.016)))
for sign in (-1,1):
    line(P,[Vector(bonnet(t,sign*.77))-Vector((0,0,.014)) for t in seq(20)],.013)
# The badge uses face-local right and up axes so both wheel banks read upright.
def emblem(center,right,normal,r):
    def at(x,y,d):
        return Vector(center)+Vector(right)*(x*r)+Vector((0,0,y*.733*r))+Vector(normal)*(d*r)
    grid(B,24,2,lambda u,v:at(v*cos(2*pi*u),v*sin(2*pi*u),.035*(1-v*v)))
    line(M,[at(.958*cos(t*2*pi),.958*sin(t*2*pi),.027) for t in seq(32)],.061*r)
    # Taper into the upper rim, round the elbow and flare into the right rim.
    rails=[(.045,.966,.255,.939),(-.128,.63,.105,.62),(-.332,.226,-.074,.212),
           (-.47,-.084,-.17,-.048),(-.487,-.24,-.15,-.124),(-.413,-.355,-.07,-.154),
           (-.24,-.39,.086,-.163),(.64,-.39,.676,-.163),(.876,-.382,.93,-.286)]
    def stroke(u,v):
        l,h,x,y=rails[round(u*(len(rails)-1))]
        return at(mix(l,x,v),mix(h,y,v),.057+.038*sin(pi*v))
    grid(M,len(rails)-1,3,stroke)

# Tailgate, quarter panel and valance use one transverse coordinate.
group='Body sides'
def back(u,z,d=0):
    q=abs(u)
    sign=1 if u>=0 else -1
    if q>1:
        x=2.05-(q-1)
        return x,sign*(width(x,z)+d),z
    top=max(0,(z-1.06)/.091)
    recess=interp(z,[(.598,0),(.621,.058),(.814,.093),(.849,.088),(.866,0)])
    depth=interp(z,levels)*(1-mix(.19*q*q+.81*q**8,q*q,top))
    # Ease the shoulder into the bumper around the recessed plate pocket.
    depth+=interp(z,[(.394,0),(.501,.023),(.62,.03),(.81,.024),(.91,.014),(1.06,0)])*sin(pi*q**3)
    depth-=recess*min(1,max(0,(.765-.235*(z-.615)/.25-q)/.146))
    depth-=interp(z,[(.501,0),(.598,.038),(.814,.061),(.849,.056),(.866,0)])*max(0,1-(q/.73)**4)
    angle=1.570796*q**5
    return (2.05+depth+d*cos(angle),u*width(2.05,z)+sign*d*sin(angle),
            z+.036*(1-u*u)*top)
# Increase sampling at the hatch break and use identical rear-glass stations.
for i,mat in [(0,T),(3,P)]:
    rings=levels[i:4] if i==0 else levels[i:]
    grid(mat,48,len(rings)-1,lambda u,v:back(2*u-1,rings[round(v*(len(rings)-1))][0]))
for s in (-1,1):
    def tail(d):return lambda u,z:back(s*u,z,d)
    grid(T,9,3,lambda u,v:side(mix(1.793,2.05,u),mix(.205+.048*v,levels[round(3*v)][0],u),.008*(1-u**6)))
    # Lens returns run uninterrupted around the shoulder to the side point.
    band(B,tail(.005),[(.402,.955,.962),(.46,.895,.972),(.805,.868,1.042),
          (.96,.855,1.048),(1,.848,1.047),(1.055,.973,1.047),(1.31,1.015,1.043),(1.353,1.04,1.042)],4,3)
    band(R,tail(.009),[(.436,.945,.95),(.48,.904,.943),(.808,.891,.988),
         (.849,.892,1.026),(.971,.88,1.029),(1,.901,1.03),(1.057,.997,1.025),(1.221,1.021,1.025)],5,3)
    band(M,tail(.011),[(.52,.892,.895),(.812,.871,.892),(.965,.86,.886),(1,.851,.873)],5)
    band(T,tail(.017),[(.462,.95,.952),(.806,.98,1.014),(.836,.993,1.021)],6)
    path(R,tail(.019),[(.47,.916),(.81,.921),(.942,.938)],.006,6)
    path(B,tail(.019),[(.825,1.03),(.815,.874)],.004)
    path(T,tail(.004),[(.837,1.151),(.824,1.03)],.003)
    path(T,tail(.008),[(.815,.884),(.814,.866),(.812,.849),(.81,.814),(.803,.597),(.786,.539),(.733,.517),(0,.517)],.004,6)
    path(M,tail(.008),[(0,.484),(.59,.484),(.673,.486)],.006,6)
    path(T,tail(.006),[(0,.865),(.41,.865)],.009,6)
    band(B,tail(.009),[(.595,.37,.411),(.823,.361,.404),(.918,.365,.369)],5)
    band(R,tail(.014),[(.64,.381,.401),(.823,.375,.396),(.885,.373,.375)],6)
    band(B,tail(.013),[(.452,.243,.266),(.51,.206,.292),(.787,.209,.29),(.858,.252,.27)],5)
    path(M,tail(.021),[(.462,.26),(.524,.209),(.785,.214),(.849,.26),(.793,.289),(.503,.289),(.462,.26)],.01,4)
    path(B,tail(.009),[(0,.252),(.373,.252),(.492,.19)],.014,7)
    for u in (.43,.925):
        oval(T,tail(.004)(u,.461),(.005,.012,.012),8,4)
block(T,(2.162,0,.737),(.034,.186,.09))
block(B,(2.197,0,.737),(.004,.17,.08))
# Match the badge mounting plane to the upper tailgate slope.
badge_start=len(parts[group][0])
oval(B,(2.261,0,.944),(.012,.068,.049),24,8)
emblem((2.272,0,.944),(0,1,0),(1,0,0),.069)
badge_vertices=parts[group][0]
for i in range(badge_start,len(badge_vertices)):
    x,y,z=badge_vertices[i]
    badge_vertices[i]=(x-.33*(z-.944),y,z)
# Small chrome lettering follows the hatch surface, seen from behind.
glyphs={
    'N':[[(0,0),(0,1),(1,0),(1,1)]],
    'X':[[(0,0),(1,1)],[(0,1),(1,0)]],
    '3':[[(0,1),(.82,1),(1,.8),(.8,.52),(1,.26),(.82,0),(0,0)],[(.8,.52),(.27,.52)]],
    '0':[[ (.22,0),(0,.21),(0,.8),(.22,1),(.78,1),(1,.8),(1,.21),(.78,0),(.22,0)]]}
for i,char in enumerate('NX300'):
    for stroke in glyphs[char]:
        line(M,[back(.546+.042*i+.029*x+.007*y,.559+.027*y,.007) for x,y in stroke],.003,5)
group='Fascia'
e=-1
grid(P,50,15,lambda u,v:end(2*u-1,mix(.205,belt(-2.05),v)))
grid(T,48,3,lambda u,v:end(2*u-1,.173+v*.106,.009))
for s in (-1,1):
    def face(d):return lambda u,z:end(s*u,z,d)
    # Spindle grille chrome perimeter, recessed dark insert and vanes.
    def gwidth(z):return interp(z,[(.258,.718),(.29,.728),(.716,.429),(.902,.54)])
    grid(B,20,16,lambda u,v:end(s*u*gwidth(.258+.644*v),.258+.644*v,.014))
    line(M,[end(s*gwidth(z),z,.023) for z in [.258,.29,.35,.405,.49,.58,.66,.716,.81,.902]],.018)
    for z in [.258,.902]:line(M,[end(s*t*gwidth(z),z,.023) for t in seq(12)],.012)
    for i in range(12):
        z=.29+.05*i
        line(T,[end(s*t*(gwidth(z)-.018),z,.025) for t in seq(9)],.011,5)
    for u in (.13,.27,.399,.51,.62):
        line(B,[end(s*u,z,.02) for z in [.279,.405,.715 if u<.42 else .71-(u-.438)*1.48]],.009)
    # One round projector and a separate tapered perimeter light under the lens.
    band(B,face(.012),[(.568,.758,.763),(.612,.747,.813),(.814,.766,.89),(.945,.78,.9),(1,.794,.899)],6,3)
    band(G,face(.017),[(.604,.768,.771),(.696,.78,.84),(.831,.784,.875),(.949,.8,.886),(.99,.807,.887)],5)
    def optic(t,r,d):
        return face(d)(.821+r*cos(t*2*pi),.829+r*.846*sin(t*2*pi))
    line(M,[optic(t,.052,.025) for t in seq(28)],.0045)
    grid(G,24,4,lambda u,v:optic(u,.047*v,.024+.011*(1-v*v)))
    path(M,face(.023),[(.624,.768),(.796,.78),(.936,.798)],.004)
    band(B,face(.012),[(.536,.594,.598),(.58,.606,.666),(.62,.618,.708),(.634,.622,.661),(.95,.71,.754),(1,.737,.767)],6,2)
    band(M,face(.017),[(.555,.605,.612),(.616,.631,.692),(.628,.635,.656),(.948,.721,.75),(1,.742,.761)],7)
    path(W,face(.02),[(.614,.684),(.577,.618),(.646,.64),(.942,.732),(.999,.752)],.004,8)
    # Roll both lens ends around the corner without a floating strip.
    def wrap(u,v,low,high,d):
        a=pi*u/2
        z=mix(low,high,v)
        return -2.05-d*cos(a),s*(width(-2.05,z)+d*sin(a)),z
    grid(T,3,3,lambda u,v:wrap(u,v,.173,.279,.009))
    grid(M,5,2,lambda u,v:wrap(u,v,.742,.761,.017))
    grid(B,5,3,lambda u,v:wrap(u,v,.794,.899,.012))
    band(M,lambda x,z:side(x,z,interp(x,[(-2.05,.017),(-1.96,.002)])),[(-2.05,.742,.761),(-1.96,.782,.783)])
    band(B,face(.014),[(.735,.284,.293),(.85,.294,.565),(.925,.301,.58),(.955,.321,.483)],6)
    path(M,face(.022),[(.745,.29),(.88,.304),(.943,.322)],.006,5)
    path(T,face(.021),[(.755,.299),(.863,.369),(.87,.446),(.842,.55)],.009,4)
    for z in (.413,.447,.481,.515,.549):
        line(T,[face(.019)(q,z) for q in (.872,.901,.926)],.004,4)
    # Fit the reflector and lens to the intake surface.
    def fog(u,v):
        t=2*pi*u
        return face(.018+.009*(1-v*v))(.9+.038*v*cos(t),.353+.024*v*sin(t))
    grid(M,18,3,fog)
    line(T,[fog(t,1) for t in seq(18)],.004,5)
    path(W,face(.028),[(.879,.352),(.92,.352)],.005,3)
    band(B,lambda x,z:side(x,z,.012),[(-2.05,.794,.899),(-1.92,.868,.922),(-1.74,.942,.949)])
    for edge in (1,2):
        stations=[(-2.05,.794,.899),(-1.92,.868,.922),(-1.74,.942,.949)]
        grid(B,16,1,lambda u,v:side(mix(-2.05,-1.74,u),interp(mix(-2.05,-1.74,u),[(p[0],p[edge]) for p in stations]),.012*v))
    path(A,lambda x,z:side(x,z,.016),[(-2.015,.861),(-1.874,.914)],.007)
    band(T,lambda x,z:side(-x,z,.007),[(1.797,.205,.265),(2.05,.177,.279)],6)
oval(B,(-2.351,0,.714),(.013,.1,.073))
emblem((-2.364,0,.714),(0,-1,0),(-1,0,0),.099)
# 225/60R18 nominal tyre radius and 1580 mm track.
for x in (-1.33,1.33):
    for s in (-1,1):
        group=('Front' if x<0 else 'Rear')+('Left' if s<0 else 'Right')
        def wheel(t,r,d):return (x+r*cos(t),s*(.79+d),.364+r*sin(t))
        def lathe(mat,profile,n=36):
            grid(mat,n,len(profile)-1,lambda u,v:wheel(u*2*pi,*profile[round(v*(len(profile)-1))]))
        lathe(B,[(.224,-.105),(.31,-.11),(.354,-.084),(.364,-.06),(.362,.06),(.354,.084),(.324,.108),(.319,.107),(.316,.109),(.276,.113),(.228,.101),(.224,-.105)],40)
        # Shoulder tread blocks wrap over the crown with staggered sipes.
        for i in range(48):
            t=i*2*pi/48
            def tread(u,v):
                radius,d,slant=[(.361,.015,0),(.361,.061,.026),(.355,.085,.043),(.338,.099,.052)][round(v*3)]
                dr=[0,.003,.003,0][round(u*3)]
                return wheel(t+slant+[0,.009,.098,.11][round(u*3)],radius+dr,d)
            grid(B,3,3,tread,False)
        # Lower detail on the shoulder facing the suspension.
        for i in range(48):
            t=i*2*pi/48
            mesh(T,[wheel(t+dt,r,-d) for dt,r,d in
                        [(0,.363,.066),(.014,.363,.066),(.036,.354,.087),(.033,.337,.101),(.022,.354,.087)]],
                        [(0,1,2,4),(2,3,4)],False)
        lathe(M,[(.205,.057),(.212,.107),(.231,.108),(.235,.097)])
        lathe(T,[(0,.053),(.182,.053),(.182,.04)],24)
        lathe(M,[(0,.118),(.036,.118),(.037,.111)],25)
        emblem((x,s*.911,.364),(-s,0,0),(0,s,0),.033)
        for i in range(5):
            t=i*2*pi/5+pi/2
            # Each sector wraps a recessed lug pocket around a hexagonal nut.
            outer=[(.076,0),(.076,.31),(.076,pi/5),(.037,pi/5),(.037,0),(.037,-pi/5),(.076,-pi/5),(.076,-.31)]
            def lug(j,r,d):
                u=.055+r*cos(j*pi/4)
                v=r*sin(j*pi/4)
                return wheel(t+math.atan2(v,u),math.hypot(u,v),d)
            def ring(mat,a,b):
                mesh(mat,a+b,[(j,(j+1)%8,(j+1)%8+8,j+8) for j in range(8)])
            rim=[lug(j,.016,.105) for j in range(8)]
            ring(M,[wheel(t+a,r,.111) for r,a in outer],rim)
            ring(B,rim,[lug(j,.013,.089) for j in range(8)])
            ring(B,[lug(j,.013,.089) for j in range(8)],[lug(j,.008,.089) for j in range(8)])
            ring(T,[lug(j,.008,.089) for j in range(8)],[lug(j,.007,.101) for j in range(8)])
            mesh(M,[lug(j,.007,.101) for j in range(8)],[tuple(range(8))],False)
            for j in (-1,1):
                # The raised edge fans toward the lip, with a recessed inner channel.
                def spoke(u,v):
                    r,angle,w,d=[(.072,.462,.013,.11),(.102,.414,.014,.115),(.176,.441,.015,.113),(.212,.465,.021,.107),(.222,.467,.022,.103)][round(u*4)]
                    offset,h=[(-1,.046),(-1,d-.007),(-.65,d),(.47,d-.004),(.85,d), (1,.055)][round(v*5)]
                    return wheel(t+j*(angle+offset*w/r),r,h)
                grid(M,4,5,spoke,False)
# Relative placement only, using the front-facing manual diagram p.335.
group='Bay'
block(T,(-1.57,0,.648),(.582,.69,.088))
block(B,(-1.127,0,.81),(.103,.685,.096))
block(B,(-2.083,0,.761),(.07,.659,.04))
block(B,(-1.568,.053,.799),(.248,.298,.065))
block(T,(-1.557,.051,.86),(.199,.221,.02))
for i in range(5):line(M,[(-1.65,-.14+i*.038,.883),(-1.39,-.14+i*.038,.883)],.006)
block(B,(-1.504,-.49,.821),(.152,.122,.087))
block(T,(-1.515,.524,.797),(.157,.112,.055))
for y in (-.37,.376):
    line(T,[(-1.24,y,.802),(-1.75,y,.796),(-1.87,y*.75,.766)],.043)
def cap(name,x,y,z,r,mat):
    global group
    group=name
    grid(mat,24,3,lambda u,v:(x+r*cos(2*pi*u)*[1,1,.9,0][round(3*v)],y+r*sin(2*pi*u)*[1,1,.9,0][round(3*v)],z+[0,.025,.03,.03][round(3*v)]))
cap('C_OilFiller',-1.538,.185,.883,.046,B)
block(T,(-1.538,.185,.918),(.01,.036,.007))
cap('K_Washer',-1.971,.562,.796,.049,G)
line(P,[(-1.971,.562,.734),(-1.971,.562,.797)],.036)
line(W,[(-1.98,.539,.828),(-1.96,.544,.828),(-1.96,.58,.828),(-1.98,.585,.828),(-1.98,.539,.828)],.002)
group='D_Dipstick'
line(A,[(-1.821,.016,.745),(-1.825,.016,.836)],.007)
line(A,[(-1.825,.016+.024*cos(t*pi*2),.852+.024*sin(t*pi*2)) for t in seq(20)],.006)
group='Bay'
for sign in (-1,1):
    block(T,(-1.546,sign*.699,.785),(.477,.067,.054))
    oval(P,(-1.29,sign*.602,.855),(.124,.083,.054))
    oval(B,(-1.29,sign*.602,.902),(.047,.041,.014))
    for j in range(4):
        line(B,[(-1.33,sign*(.265+.023*j),.835),(-1.68,sign*(.269+.023*j),.84),(-1.81,sign*(.32+.023*j),.763)],.009)
for i in range(9):
    block(T,(-1.536+.026*i,-.49,.91),(.006,.097,.005))
for y in [-.57,-.414]:
    oval(R if y<-.5 else T,(-1.608,y,.917),(.03,.03,.015))
for i in range(15):
    block(B,(-2.086,.042*i-.293,.804),(.043,.012,.006))
block(M,(-2.101,0,.822),(.023,.045,.015))
# Compress only overhangs beyond axle centres to fit the measured total length.
def shape(x,y,z):
    # Continuous deformation shared by trim, glass and painted panels.
    a=abs(y)
    if x < -1.36:
        corner=min(1, max(0,(-x-1.36)/.72))
        corner=corner*corner*(3-2*corner)
        f=corner*max(0,min(1,(a-.45)/.385))**2
        z-=corner*.026*max(0,min(1,(z-.7)/.19))
        z+=f*.049*max(0,min(1,(z-.695)/.188))
        x+=f*.025
        # Sweep the top rearward and tuck the lower lip under the bumper.
        x+=corner*(.65*max(0,z-.704)+.66*max(0,.422-z))
        # Round the nose continuously across the lens returns and bumper.
        y*=1-.049*max(0,min(1,(a-.58)/.25))**2*max(0,min(1,(-x-1.84)/.296))
        y*=1-.029*f
    if x > 1.64:
        t=min(1,(x-1.64)/.44)
        # Pinch both hips into the hatch, keeping the bumper proud.
        y*=1-t*t*(.033+.063*max(0,min(1,(z-.975)/.25)))
        x-=.066*t*max(0,min(1,(z-1.023)/.194))
    if z>1.16:
        # Pull the upper rear glass forward with its surround and spoiler.
        x-=.092*max(0,min(1,(x-.83)/.56))*min(1,(z-1.16)/.39)
    return station(x),y,z

def station(x):
    if x < -1.80:
        return -1.80+(x+1.80)*.52/.572901
    if x > 1.80:
        return 1.80+(x-1.80)*.52/.551
    return x
group='Canopy'
mesh(P,[(x,y,z) for y in (-.022,.022) for x,z in [(1.16,1.59),(1.346,1.59),(1.321,1.645)]],
     [(0,1,2),(3,5,4),(0,2,5,3),(2,1,4,5),(1,0,3,4)],False)
for name,(vs,fs,mats) in parts.items():
    if name not in ('FrontLeft','FrontRight','RearLeft','RearRight'):
        # Fit painted panels and cladding independently of track and mirror span.
        span=.9225/.941095412 if name not in ('Mirrors','Bay','C_OilFiller','D_Dipstick','K_Washer') else 1
        vs=[shape(x,y*span,z) for x,y,z in vs]
    pivot=Vector((-.998,0,1.036) if name=='Hood' else (0,0,0))
    meshdata=bpy.data.meshes.new(name)
    meshdata.from_pydata([Vector(v)-pivot for v in vs],[],fs)
    obj=bpy.data.objects.new(name,meshdata)
    S.collection.objects.link(obj)
    obj.location=pivot
    palette=list(dict.fromkeys(m for m,_ in mats))
    for m in palette:meshdata.materials.append(m)
    for p,(m,smooth) in zip(meshdata.polygons,mats):
        p.material_index=palette.index(m)
        p.use_smooth=smooth
    bm=bmesh.new()
    bm.from_mesh(meshdata)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(meshdata)
    bm.free()
    meshdata.update()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'NX300.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'nx300-astra.glb'),export_format='GLB',
    export_copyright='CarPal prototype, CC BY-SA 3.0. Photo references by Mr.choppers (Wikimedia Commons). See NX300_MODEL_LICENSE.md.',
    export_animations=False,export_texcoords=False)
S.render.engine='CYCLES'
S.cycles.samples=16
S.cycles.max_bounces=3
S.cycles.use_denoising=True
S.render.resolution_percentage=100
S.render.resolution_x=900
S.render.resolution_y=522
S.world.color=(.36,.36,.36)
S.view_settings.view_transform='Filmic'
S.view_settings.look='Medium High Contrast'
def aim(o,target=(0,0,.76)):
    o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
# A curved studio floor keeps the horizon out of low camera angles.
bpy.ops.mesh.primitive_uv_sphere_add(segments=96,ring_count=48,radius=20,location=(0,0,3))
bpy.ops.object.shade_smooth()
bpy.context.object.data.materials.append(T)
bpy.ops.mesh.primitive_plane_add(size=50,location=(0,0,-.003))
bpy.context.object.data.materials.append(T)
for pos,power,w in [((-3,-4,6),710,5),((2,4,4),490,5),((4,-2,3),385,4),((-5,1,2),165,3)]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    o=bpy.context.object
    aim(o)
    o.data.energy=power
    o.visible_glossy=False
    o.data.shape='DISK'
    o.data.size=w

bpy.ops.object.camera_add()
cam=S.camera=bpy.context.object
cam.data.lens=55
for name,pos,target in [('owner-angle',(-6.37,-2.05,1.34),(-.63,0,.812)),('face',(-6.88,0,1.43),(-1.57,0,.793)),('tail',(6.85,0,1.44),(1.46,0,.812)),('wheel',(-1.33,-2.96,.406),(-1.33,-.79,.364)),('front',(-6.1,-5.53,2.32),(0,0,.785)),('rear',(5.44,-6.28,2.18),(0,0,.785)),('side',(0,-8.46,1.49),(0,0,.79)),('hood',(-5.36,0,3.83),(-1.46,0,1.157))]:
    if name=='hood':bpy.data.objects['Hood'].rotation_euler.y=1.04
    cam.location=pos
    aim(cam,target)
    S.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)

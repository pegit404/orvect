import bpy as b, math, random, pathlib, sys
from mathutils import Vector
from math import sin,cos,pi
b.ops.wm.read_factory_settings(use_empty=True)
S=b.context.scene
root=pathlib.Path(__file__).parent
random.seed(47)
def group(n):
 global C
 C=b.data.collections.new(n); S.collection.children.link(C)
def mat(n,c,metal=.72,rough=.35,light=0):
 m=b.data.materials.new(n); m.diffuse_color=(*c,1); m.use_nodes=True
 t=m.node_tree; p=t.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*c,1)
 p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
 if light:
  p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=light
 else:
  def noise(scale):
   a=t.nodes.new('ShaderNodeTexNoise');a.inputs['Scale'].default_value=scale;a.inputs['Detail'].default_value=5
   coord=t.nodes.new('ShaderNodeTexCoord'); t.links.new(coord.outputs['Object'],a.inputs[0]);return a.outputs['Fac']
  a=noise(3);r=t.nodes.new('ShaderNodeValToRGB')
  for e,k,pos in zip(r.color_ramp.elements,[.26,1.65],[.29,.71]):
   e.color=(*(i*k for i in c),1);e.position=pos
  t.links.new(a,r.inputs[0]);t.links.new(r.outputs[0],p.inputs['Base Color'])
  bump=t.nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.32;bump.inputs['Distance'].default_value=.012
  t.links.new(noise(48),bump.inputs['Height']);t.links.new(bump.outputs[0],p.inputs['Normal'])
 return m
iron=mat('Forged iron',(.105,.115,.12));black=mat('Carbon',(.023,.03,.037),.55,.47)
steel=mat('Titanium',(.36,.365,.34));rust=mat('Oxidized bronze',(.24,.128,.065))
plates=[mat('Weathered alloy '+str(i),(.21*k,.207*k,.195*k)) for i,k in enumerate([.72,.94,1.15,1.37])]
blue=mat('Ion',(.15,.79,1),0,.3,6);white=mat('Plasma',(.68,.94,1),0,.2,19)
gold=mat('Amber',(1,.39,.065),0,.3,5);hot=mat('Fusion',(1,.7,.29),0,.2,16)
def obj(n,v,f,m,d=0):
 mesh=b.data.meshes.new(n);mesh.from_pydata(v,[],f);mesh.update()
 o=b.data.objects.new(n,mesh);C.objects.link(o);mesh.materials.append(m)
 if d:
  mod=o.modifiers.new('Edge wear','BEVEL');mod.width=d;mod.segments=2;mod.harden_normals=True
 return o
def loft(n,rows,m,d=.018):
 k=len(rows[0]);l=len(rows);v=sum(rows,[])
 f=[tuple(reversed(range(k))),tuple(range(len(v)-k,len(v)))]
 for i in range(l-1):
  for j in range(k):
   a=i*k+j;z=i*k+(j+1)%k;f.append((a,z,z+k,a+k))
 # Orient the closed shell outwards.
 if (Vector(v[1])-Vector(v[0])).cross(Vector(v[2])-Vector(v[1])).dot(Vector(v[k])-Vector(v[0]))<0:f=[a[::-1] for a in f]
 return obj(n,v,f,m,d)
def box(n,x,y,z,w,l,h,m,d=.012):
 return loft(n,[[(x+a*w/2,y+c*l/2,z+q*h/2) for a,c in [(-1,-1),(1,-1),(1,1),(-1,1)]] for q in [-1,1]],m,d)
def tube(n,pts,r,m):
 cu=b.data.curves.new(n,'CURVE');cu.dimensions='3D';cu.bevel_depth=r;cu.bevel_resolution=1
 sp=cu.splines.new('POLY');sp.points.add(len(pts)-1)
 for p,v in zip(sp.points,pts):p.co=(*v,1)
 o=b.data.objects.new(n,cu);C.objects.link(o);cu.materials.append(m)
def ring(x,y,z,r,inner,length,m,axis=0,N=48):
 v=[];f=[]
 for rad,h in [(r,length/2),(r,-length/2),(inner,-length/2),(inner,length/2)]:
  for i in range(N):
   a=i*2*pi/N;u=rad*cos(a);w=rad*sin(a)
   v.append((x+u,y+h,z+w) if not axis else (x+h,y-u,z+w))
 for j in range(4):
  for i in range(N):
   k=(i+1)%N;q=(j+1)%4;f.append((j*N+i,j*N+k,q*N+k,q*N+i))
 return obj('Annular casing',v,f,m,min(.012,length*.12,(r-inner)*.16))
def core(x,y,z,r,L,main=False,cyan=True):
 glow=blue if cyan else gold;fire=white if cyan else hot
 def band(t,a,b,h,m):ring(x,y+t*r,z,r*a,r*b,r*h,m)
 band(.57,1,.82,1.18,black)
 for i in range(7):band(.04+i*.155,1.025,.964,.075,steel if i in (0,5) else iron)
 for i in range(16):
  a=pi*i/8
  def arc(t,rad,w):return [(x+rad*r*cos(a+s*w),y+t*r,z+rad*r*sin(a+s*w)) for s in [-1,1]]
  rows=[]
  for t,rad in [(-.13,1),(.09,1.08),(.65,1.07),(.95,1)]:
   rows.append(arc(t,rad,.174)+arc(t,rad-.095,.174)[::-1])
  loft('Nozzle petal',rows,random.choice([iron,iron,plates[0],black]),.013)
  for t in [.04,.64]:
   o=box('Petal latch',x+1.077*r*cos(a),y+t*r,z+1.077*r*sin(a),.056*r,.12*r,.18*r,steel,.005); # radial orientation
   center=Vector((x+1.077*r*cos(a),y+t*r,z+1.077*r*sin(a)))
   from mathutils import Matrix
   o.data.transform(Matrix.Translation(center)@Matrix.Rotation(-a,4,'Y')@Matrix.Translation(-center))
 band(-.09,.988,.835,.13,steel);band(-.15,.959,.902,.04,iron)
 for i in range(5):
  band(.015+i*.103,.86-i*.055,.785-i*.055,.11,steel if i%2==0 else rust)
  band(.016+i*.103,.8-i*.055,.77-i*.055,.025,glow)
 band(.49,.63,.001,.09,fire)
 for i in range(24):
  a=i*pi/12
  tube('Plasma vane',[(x+cos(a)*k*r,y+r*t,z+sin(a)*k*r) for k,t in [(.825,-.055),(.56,.46)]],r*.012,glow)
 if main:
  for i in range(8):
   a=pi*i/4
   tube('Feed conduit',[(x+cos(a)*k*r,y+r*t,z+sin(a)*k*r) for k,t in [(1.01,-.19),(1.15,.1),(1.16,.85),(1,1.1)]],.055,iron)
group('01 | Keel and split prow')
# Stations: longitudinal position, beam radius, crown height
stations=[(-5.6,2.38,2.33),(-3.5,2.6,2.54),(-.5,2.32,2.32),(2.4,1.97,1.97),(5.8,1.55,1.57),(8.4,1.14,1.1),(11.7,.34,.24)]
def section(y):
 for (a,w,h),(e,v,j) in zip(stations,stations[1:]):
  if y<=e+.001:
   f=(y-a)/(e-a);return w+(v-w)*f,h+(j-h)*f
 return .34,.24
def shell(y,s,t,u,depth=0):
 w,h=section(y)
 return (s*(w*sin(u)+depth*sin(u)),y,t*(.14+h*cos(u)+depth*cos(u)))
for t in [-1,1]:
 rows=[]
 for y,w,h in stations:
  rows.append([(w*.93*sin(i*pi/16),y,t*(.14+h*.91*cos(i*pi/16))) for i in range(-8,9)])
 loft('Split hull',rows,black,.045)
box('Axial spine',0,1,0,1.48,16,.48,iron)
for s in [-1,1]:
 for y in [i*.32-4.5 for i in range(44)]:
  w,h=section(y)
  box('Equatorial heat sink',s*w*.935,y,0,.13,.22,.32,iron if int(y*10)%4 else steel)
 for y in [1,2,4,6.5,7,7.4,7.8,8.2,8.6,9]:
  w,h=section(y);box('Running light',s*w,y,0,.08,.12,.052,blue,.004)
group('02 | Segmented dorsal and ventral shields')
for s in [-1,1]:
 for t in [-1,1]:
  for j in range(5):
   a=j*.307+.006;end=a+.296
   cuts=[-7.42+j*.52,-5.22+j*.36,-3.35+j*.21,-1.3+j*.22,.65+j*.25,2.55+j*.2,4.57+j*.20,6.6+j*.18,8.53+j*.18,10.24+j*.11,11.67]
   for idx,(ya,yb) in enumerate(zip(cuts,cuts[1:])):
    dep=random.uniform(-.022,.045)
    def sheet(y,u,d):
     x,Y,z=shell(y,s,t,u,d+dep)
     if y< -5.6:z+=t*(-5.6-y)*.23
     return (x,Y,z)
    rows=[]
    for q in [ya+.025,(ya+yb)/2,yb-.025]:
     rows.append([sheet(q,u,d) for u,d in [(a,-.13),(a,0),((a+end)/2,.022),(end,0),(end,-.13)]])
    loft('Shield tile',rows,random.choice(plates),.014)
    if idx<9:
     for k in range(2):
      y=ya+.18+k*.095
      tube('Panel scribe',[sheet(y,u,.033) for u in [a+.04,a+.14,end-.04]],.013,black)
     if (idx+j)%3==0:
      for k in range(5):
       y=ya+.57+k*.102
       tube('Louver',[sheet(y,u,.036) for u in [a+.064,a+.15,end-.064]],.032,iron)
     for q in [ya+.11,yb-.12]:
      for u in [a+.032,end-.032]:
       tube('Rivet',[sheet(q,u,.018),sheet(q,u,.037)],.021,steel)
  for y0 in [-2.85,3.25,6.35]:
   pts=[]
   for dy,u in [(-1.12,1.49),(-.1,1.48),(.19,1.29),(.2,1.04),(.52,.94),(.5,.72),(.75,.62),(1.64,.62)]:
    pts.append(shell(y0+dy,s,t,u,.103))
   tube('Recess',pts,.055,black);tube('Circuit',[(x*1.013,y,z*1.013) for x,y,z in pts],.019,gold)
group('03 | Outriggers and swept blades')
for s in [-1,1]:
 def blade(n,profile,m):
  return loft(n,[[(s*x,y,z-h),(s*x,b,z-h*.6),(s*x,b,z+h*.6),(s*x,y,z+h)] for x,y,b,z,h in profile],m,.028)
 blade('Shoulder',[(1.52,-5.18,3.3,.35,.78),(2.68,-5.38,2.2,.32,.68),(3.18,-4.74,.04,.31,.44)],plates[0])
 for i in range(9):
  y=-4.6+i*.54
  box('Shoulder rib',s*3.15,y,.33,.14,.24,.77,iron)
 blade('Wing spar',[(2.65,-4.55,-.7,.32,.22),(3.56,-4.68,-1.39,.27,.19),(7.1,-5.43,-4.6,.03,.07)],black)
 for i in range(4):
  l=2.95+i*1.02
  blade('Wing armor',[(x,-4.62-.237*(x-3),-1.08-0.91*(x-3),.45-.102*(x-3),.11-.02*(x-3)) for x in (l,l+.99)],plates[i])
 tube('Wing edge',[(s*3,-4.64,.33),(s*6.99,-5.6,.02)],.048,steel)
 for y in [-3.24,-.96]:
  pts=[(s*3.27,y-.97,.53),(s*3.27,y,.53),(s*3.16,y+.2,.77),(s*2.7,y+.2,1.04),(s*2.23,y+.51,1.05)]
  tube('Shoulder trim',pts,.049,black);tube('Amber tracer',[(x*1.01,a,z+.023) for x,a,z in pts],.018,gold)
 for r,q,h,m in [(1,2.23,.72,iron),(.86,2.55,.32,steel),(.79,2.76,.16,black),(.69,2.89,.16,iron),(.55,2.96,.11,steel),(.45,3,.07,blue),(.36,3.04,.045,white)]:
  ring(s*q,1.05,.15,r,max(.001,r-.18) if r>.36 else .001,h,m,1)
 for i in range(20):
  a=i*pi/10
  box('Coupling',s*2.74,1.05+.78*cos(a),.15+.78*sin(a),.21,.092,.099,rust if i%4==0 else steel)
 blade('Crown fin',[(.016,-4.4,1.2,2.54,.26),(.45,-4.1,.7,2.69,.141),(.74,-3.48,-.04,2.59,.075)],iron)
group('04 | Main drive and auxiliary thrusters')
core(0,-6.58,.95,1.31,1,True)
for s in [-1,1]:
 core(s*1.47,-6.01,-1.03,.724,1,False,False)
 core(s*2.43,-5.55,.37,.48,1)
core(0,-5.99,-.93,.463,1,False,False)
core(0,-5.57,-1.99,.26,1)
group('05 | Studio')
def aim(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
def light(p,power,size,c):
 l=b.data.lights.new('Softbox','AREA');l.energy=power;l.shape='DISK';l.size=size;l.color=c
 o=b.data.objects.new('Softbox',l);C.objects.link(o);o.location=p;aim(o,(0,0,0))
light((-5,2,12),1450,8,(1,.91,.8));light((5,5,6),3400,7,(.54,.79,1));light((-9,-10,3),1200,7,(.7,.85,1));light((3,-9,-5),900,5,(1,.54,.26))
S.world=b.data.worlds.new('Deep slate');S.world.use_nodes=True;S.world.node_tree.nodes.get('Background').inputs[0].default_value=(.019,.037,.052,1)
cam=b.data.objects.new('Aft three quarter',b.data.cameras.new('Lens'));C.objects.link(cam);S.camera=cam
cam.location=(-21,-17,2.35);aim(cam,(0,-.28,0));cam.data.lens=48
S.render.engine='CYCLES';S.cycles.samples=5;S.cycles.use_denoising=True
S.render.resolution_x=1440;S.render.resolution_y=810;S.render.resolution_percentage=100
S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast'
tree=b.data.node_groups.new('Optics','CompositorNodeTree');S.compositing_node_group=tree
tree.interface.new_socket(name='Image',in_out='OUTPUT',socket_type='NodeSocketColor')
a=tree.nodes.new('CompositorNodeRLayers');g=tree.nodes.new('CompositorNodeGlare')
out=tree.nodes.new('NodeGroupOutput');tree.links.new(a.outputs['Image'],g.inputs['Image']);mix=tree.nodes.new('ShaderNodeMix');mix.data_type='RGBA';mix.inputs[0].default_value=.085
tree.links.new(a.outputs['Image'],mix.inputs[6]);tree.links.new(g.outputs['Image'],mix.inputs[7]);tree.links.new(mix.outputs[2],out.inputs[0])
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  v=area.spaces.active;v.region_3d.view_perspective='CAMERA';v.overlay.show_overlays=False;v.shading.color_type='MATERIAL';v.shading.show_cavity=True
b.context.preferences.filepaths.save_version=0
S.render.filepath=str(root/'Vesper.png')
S.cycles.samples=32
b.ops.wm.save_as_mainfile(filepath=str(root/'Vesper.blend'))
S.cycles.samples=14
b.ops.render.render(write_still=True)


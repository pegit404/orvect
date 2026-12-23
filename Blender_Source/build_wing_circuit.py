"""第七維修機庫左翼電路艙。以 Blender 背景模式建立並輸出 GLB。"""
import bpy as b, math, random, json
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
assert b.app.background and not b.data.filepath
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
base=Path(__file__).parent
plate=json.loads((base.parent/'game/data/prologue.json').read_text(encoding='utf8'))['hull_repair']['plate']
random.seed(43)
def mat(name,rgb,m,r):
 a=b.data.materials.new(name);a.diffuse_color=(*rgb,1);a.metallic=m;a.roughness=r
 a.use_nodes=True
 p=a.node_tree.nodes.get("Principled BSDF")
 p.inputs["Base Color"].default_value=(*rgb,1);p.inputs["Metallic"].default_value=m;p.inputs["Roughness"].default_value=r
 return a
iron=mat('Gunmetal',(.076,.085,.098),.78,.41)
black=mat('Insulator',(.012,.016,.02),.14,.47)
casing=mat('Terminal',(.045,.048,.045),.6,.46)
rim=mat('Worn rim',(.18,.16,.13),.79,.38)
brass=mat('Socket',(.48,.259,.087),.79,.34)
nickel=mat('Clamp',(.34,.32,.28),.82,.33)
rust=mat('Old copper',(.29,.074,.026),.63,.43)
blue=mat('Conduit',(.036,.054,.072),.31,.38)
red=mat('Power',(.19,.035,.012),.25,.4)
fiber=mat('Signal',(.57,.31,.095),.28,.39)
def finish(o,m,w=0):
 o.data.materials.append(m)
 if w:
  v=o.modifiers.new('磨邊','BEVEL');v.width=w;v.segments=2;v.harden_normals=True
 return o
def box(x,y,z,dx,dy,dz,m,w=.012,a=0):
 b.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
 o=b.context.object
 for v in o.data.vertices:
  v.co.x*=dx;v.co.y*=dy;v.co.z*=dz
 o.rotation_euler.z=a
 return finish(o,m,w)
def cyl(p,axis,r,l,m,n=12):
 b.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=l,location=p)
 o=b.context.object;o.rotation_euler=Vector(axis).to_track_quat('Z','Y').to_euler()
 return finish(o,m,min(.005,r*.12))
Z=(0,0,1)
def bolt(x,y,z):
 cyl((x,y,z),Z,.026,.014,nickel,8)
 cyl((x,y,z+.008),Z,.013,.008,black,6)
# 艙體依外板輪廓等比內縮，周圍留出裝配縫。
def contour(scale):
 return [Vector(((x+3.86)*scale,( -z-5.45)*scale)) for x,z in plate['outline']]
def rails(scale,width,z,h,m,screws=False):
 pts=contour(scale)
 for j,(p,q) in enumerate(zip(pts,pts[1:]+pts[:1])):
  v=q-p;c=(p+q)/2
  box(*c,z+.0015*(j%2),v.length+width*.91,width,h,m,.008,math.atan2(v.y,v.x))
  if screws:
   for j in range(max(1,round(v.length/.51))):
    bolt(*p.lerp(q,(j+.5)/max(1,round(v.length/.51))),z+h/2)
pts=contour(.93)
d=b.data.meshes.new('艙底');d.from_pydata([(*p,-.448) for p in pts],[],[list(reversed(range(6)))])
o=b.data.objects.new('艙底',d);sc.collection.objects.link(o);finish(o,black)
rails(.858,.104,-.219,.438,iron)
rails(.856,.16,-.009,.048,casing,True)
rails(.89,.034,.009,.03,rim)
rails(.812,.031,-.052,.044,brass)
rails(.816,.053,-.32,.08,iron)
for p in contour(.856):
 cyl((*p,.016),Z,.087,.015,rim,8);bolt(*p,.024)
for y in [-1.46,-.91,-.44,.05,.51,1.15,1.57]:
 box(0,y,-.395,1.79,.088,.086,iron)
 for x in [-.63,.19,.56]:bolt(x,y,-.348)
for x in [-.59,.48]:
 box(x,0,-.372,.11,3.54,.07,casing)
for x,y in [(-.86,-.89),(-.86,-1.29),(.845,-.51),(.79,1.24),(-.04,-1.54),(-.49,.62)]:
 box(x,y,-.284,.387,.362,.27,iron,.025)
 box(x,y,-.14,.351,.32,.052,rim)
 box(x,y,-.108,.301,.278,.043,casing)
 for k in range(6):box(x-.109+.044*k,y,-.081,.017,.19,.017,iron,.003)
 for s in (-1,1):bolt(x+s*.136,y+.116,-.081)
 for j in range(4):box(x-.105+.069*j,y-.179,-.208,.035,.094,.049,brass,.003)
# 在實際六邊形艙壁上求交，插座背面埋入內壁，線材延伸至插座中心。
def wall_end(point,axis):
 p=Vector(point);d=Vector(axis);outline=contour(.858)
 hits=[]
 for a,q in zip(outline,outline[1:]+outline[:1]):
  v=q-a
  den=d.cross(v)
  if abs(den)<1e-6:continue
  t=(a-p.xy).cross(v)/den
  u=(a-p.xy).cross(d)/den
  if t>=0 and 0<=u<=1:hits.append((t,v.normalized()))
 dist,edge=min(hits,key=lambda hit:hit[0])
 pos=p.xy+d*(dist-.106)
 return (pos.x,pos.y,p.z),edge
def cable(points,r,m,clips=(),ends=((0,1),(0,-1))):
 points=list(points)
 for k,j,direction in [(0,1,ends[0]),(-1,-2,ends[1])]:
  if direction is None:continue
  loc,edge=wall_end(points[k],direction)
  points[k]=loc
  p=Vector(loc)
  v=Vector((*direction,0))
  seat=p+v*.025
  box(*seat,r*2.85,.121,r*3.1,iron,.009,math.atan2(edge.y,edge.x))
  cyl(p-v*.048,v,r*1.52,.068,brass,8)
  cyl(p-v*.092,v,r*1.29,.033,nickel,12)
  cyl(p-v*.121,v,r*1.16,.038,black)
  # 止拉護套與主線同軸，避免彎折處脫開。
  points.insert(1 if k==0 else len(points)-1,tuple(p-v*.163))
 clips=[i+int(ends[0] is not None) for i in clips]
 curve=b.data.curves.new('護套','CURVE');curve.dimensions='3D';curve.resolution_u=9;curve.bevel_depth=r;curve.bevel_resolution=3;curve.use_fill_caps=True
 s=curve.splines.new('BEZIER');s.bezier_points.add(len(points)-1)
 for pt,p in zip(s.bezier_points,points):
  pt.co=p;pt.handle_left_type='AUTO';pt.handle_right_type='AUTO'
 o=b.data.objects.new('線束',curve);sc.collection.objects.link(o);finish(o,m)
 for i in clips:
  v=Vector(points[i+1])-Vector(points[i-1])
  cyl(points[i],v,r*1.14,.071,nickel)
  cyl(points[i],v,r*1.17,.029,casing)
 for k,j,direction in [(0,1,ends[0]),(-1,-2,ends[1])]:
  if direction is not None:continue
  p=Vector(points[k]);v=(Vector(points[j])-p).normalized()
  for off,rad,length,metal in [(0,1.57,.108,iron),(.055,1.36,.108,brass),(.123,1.14,.048,nickel),(.157,1.08,.019,black)]:
   cyl(p+off*v,v,r*rad,length,metal,8 if off==0 else 16)
  box(p.x,p.y,(p.z-.43)/2,r*3.23,r*2.88,.43+p.z,casing)
# 兩端高低錯落的接線排
for i,(x,r,m) in enumerate([(-.484,.073,black),(-.32,.047,red),(-.202,.034,fiber),(-.103,.04,blue),(.105,.077,blue),(.286,.055,black),(.422,.038,rust),(.551,.036,red)]):
 h=-.213-.033*(i%2)
 y=1.748+.26*(x+.48)
 f=-1.52 if x<0 else -1.86
 cable([(x,y,h),(x,y-.31,h),(x+.173,1,h-.025),(x+.18,.52,h),(x-.087,.05,h+.049),(x-.216,-.44,h),(x-.134,-.88,h-.052),(x+.064,f+.295,h),(x+.064,f,h)],r,m,(2,5))
for j in range(3):
 x=-.77-j*.061
 cable([(x,1.36,-.245),(x+.065,.91,-.229),(x+.015,.25,-.301),(x-.174,-.218,-.284),(x-.232,-.603,-.227)],.024,[fiber,rust,blue][j],(2,),((0,1),None))
for j in range(3):
 x=.86-j*.079
 cable([(x,1.04,-.23),(x-.149,.75,-.21),(x-.104,.18,-.221),(x+.03,-.31,-.224)],.032,[rust,black,fiber][j],ends=(None,None))
# 跨越主線的拱形電源線及固定夾
for i,(r,m) in enumerate([(.063,black),(.04,rust),(.029,blue)]):
 y=.77-.147*i
 cable([(-.835,y,-.17),(-.573,y-.09,-.108),(-.19,y-.453,-.099),(.174,y-.598,-.096),(.65,y-.601,-.112),(.935,y-.731,-.154)],r,m,(2,4),((-1,0),(1,0)))
for i in range(3):
 y=-.526-i*.087
 cable([(-1.04,y,-.19),(-.703,y+.147,-.13),(-.317,y-.09,-.09),(.17,y-.186,-.094),(.54,y-.411,-.153),(.881,y-.433,-.21)],.037,[red,blue,black][i],(2,),((-1,0),(1,0)))
for i in range(2):
 x=.67+i*.11
 cable([(x,-1.81,-.18),(x-.094,-1.44,-.149),(x-.16,-1.136,-.17),(x,-.862,-.234)],.036,[fiber,blue][i],ends=((0,-1),None))
for y in [1.209,-1.123]:
 box(-.037,y,-.11,1.24,.076,.044,iron)
 for x in (-.608,.53):bolt(x,y,-.084)
for i in range(12):
 cyl((-.29+i*.051,1.63,-.341),Z,.018,.119,brass)
b.ops.object.select_all(action='SELECT')
b.context.view_layer.objects.active=o
b.ops.object.convert(target='MESH')
b.ops.object.join()
obj=b.context.object;obj.name='WingCircuitBay'
b.ops.object.transform_apply(location=True,rotation=True,scale=True)
print('BAY',obj.dimensions[:],len(obj.data.polygons))
b.ops.export_scene.gltf(filepath=str(base/'exports/wing_circuit_bay.glb'),export_format='GLB',use_selection=True)
def aim(o):o.rotation_euler=(Vector((0,0,-.15))-o.location).to_track_quat('-Z','Y').to_euler()
for location,power,size,tint in [((-3,2,5),570,4,(.78,.87,1)),((2,-3,4),330,3,(1,.79,.57))]:
 b.ops.object.light_add(type='AREA',location=location);l=b.context.object;l.data.energy=power;l.data.size=size;l.data.color=tint;aim(l)
b.ops.object.camera_add(location=(-5,-2.74,7.67));sc.camera=b.context.object;aim(sc.camera);sc.camera.data.lens=52
sc.world=b.data.worlds.new('維修間');sc.world.color=(.035,.04,.05)
sc.render.engine='CYCLES';sc.cycles.samples=10;sc.cycles.use_denoising=True
sc.render.resolution_x=1120;sc.render.resolution_y=740;sc.render.resolution_percentage=100
sc.render.filepath='//wing_circuit_bay.png'
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(base/'wing_circuit_bay.blend'))
b.ops.render.render(write_still=True)

from pathlib import Path
base=Path(__file__).with_name('vesper_bow.py').read_text()
exec(base[:base.index('exec(compile')])
src=src[:src.index(" blade('Wing spar'")]+src[src.index(' for y in [-3.24'):]
src=src.replace('Outriggers and swept blades','Engine shoulders').replace('Vesper_Bow.', 'Vesper_Lift.').replace('Forward quarter','Ventral quarter')
src=src.replace('   a=j*.307','   if t<0 and j<2: continue\n   a=j*.307')
extra="""
group('07 | Recessed ventral spine')
def belly(y):
 return -section(y)[1]-.45
def plate(n,x,y,w,l,z,h,m):
 def row(d,k):
  return [(x+a*w*k/2,y+b*l*k/2,belly(y+b*l*k/2)+z+d) for a,b in [(-1,-.8),(-.69,-1),(.69,-1),(1,-.8),(1,.8),(.69,1),(-.69,1),(-1,.8)]]
 loft(n,[row(0,.91),row(.085,1),row(h,1)],m,.018)
for i in range(10):
 y=-5.66+1.735*i
 plate('Channel backing',0,y,1.5,1.78,-.025,.36,black)
 plate('Service hatch',0,y,.73,1.48,-.105,.16,iron)
 for j in range(6):
  u=y-.51+.2*j
  box('Intake vane',0,u,belly(u)-.13,.54,.075,.074,steel if j==0 else black)
 for s in [-1,1]:
  w=section(y)[0]
  plate('Keel armor',s*(.51+.23*w),y,.48*w,1.68,-.23,.85,random.choice(plates))
  plate('Inset',s*(.51+.23*w),y,.36*w,1.25,-.288,.165,iron)
  for j in range(3):
   u=y-.38+.18*j
   box('Recess',s*(.51+.23*w),u,belly(u)-.296,.3*w,.076,.048,black)
  for k in range(2):
   x=s*(.39+.09*k)
   tube('Fluid line',[(x,u,belly(u)-.13) for u in (y-.88,y,y+.88)],.04,steel if k else rust)
  if i in (2,5,6,7):
   for j in range(4):
    u=y-.51+.29*j
    tube('Guidance strip',[(s*.53,a,belly(a)-.234) for a in (u,u+.21)],.018,blue)
  if i in (1,4,7,9):
   u=y+.68
   tube('Golden seam',[(s*x,u+dy,belly(u)+z) for x,dy,z in [(.58,0,-.25),(.94,0,-.25),(1.13,-.16,-.25),(w*.63,-.16,-.18),(w*.81,-.22,.47),(w*.93,-.25,1.13)]],.021,gold)
group('08 | Four vertical lift engines')
from mathutils import Matrix
def lift(x,y,z,r):
 def band(h,outer,inner,d,m):
  o=ring(0,0,0,r*outer,r*inner,d*r,m)
  o.location=(x,y,z+r*h);o.rotation_euler.x=pi/2
 band(.64,1.19,.01,1.04,black)
 band(.82,1.25,1.12,.23,plates[1])
 band(.39,1.15,.89,.31,iron)
 for i in range(16):
  a=pi*i/8
  o=box('Thermal skirt',0,0,0,r*.19,r*.35,r*.69,random.choice(plates),.024)
  o.location=(x+cos(a)*1.03*r,y+sin(a)*1.03*r,z+.36*r);o.rotation_euler.z=a
 band(.04,1.08,.81,.13,steel)
 band(-.055,1.02,.84,.069,black)
 for i in range(4):
  band(.04+i*.11,.85-.08*i,.755-.08*i,.12,rust if i%2 else steel)
  band(.025+i*.11,.77-.08*i,.734-.08*i,.04,gold)
 band(.41,.56,.001,.11,hot)
 for i in range(12):
  a=pi*i/6
  tube('Igniter',[(x+r*k*cos(a),y+r*k*sin(a),z+r*h) for k,h in [(.82,0),(.52,.39)]],.012,hot)
engines=[]
for s in [-1,1]:
 for y,x,r in [(-3.72,2.08,.61),(3.65,1.86,.73)]:
  z=belly(y)-.44
  plate('Lift housing',s*x,y,r*2.3,2.55,-.05,1.59,iron)
  for dy in [-1,1]:
   plate('Lift brace',s*x,y+dy*1.04,1.21,.34,-.17,1.12,plates[1])
  for i in range(8):
   u=y+(i-3.5)*.18
   box('Housing fins',s*(x+r*1.15),u,belly(u)+.72,.084,.109,.83,black,.018)
   box('Louver blade',s*(x+r*1.15+.05),u,belly(u)+.72,.044,.045,.72,steel,.01)
  for k in [-1,1]:
   tube('Fuel feed',[(s*(x+r*1.16),y+k*.81,z+.78),(s*(x+r*1.16),y+k*.81,z+1.61),(s*x,y+k*.81,z+1.9)],.048,rust)
  lift(s*x,y,z,r);engines.append((s*x,y,z,r))
group('09 | Lift exhaust - optional')
for x,y,z,r in engines:
 m=b.data.materials.get('Exhaust falloff')
 if not m:
  m=b.data.materials.new('Exhaust falloff');m.use_nodes=True;t=m.node_tree
  def node(n):return t.nodes.new('ShaderNode'+n)
  a=node('TexCoord');sep=node('SeparateXYZ');mix=node('MixShader');e=node('Emission');tr=node('BsdfTransparent');power=node('Math');power.operation='POWER';power.inputs[1].default_value=4
  e.inputs[0].default_value=(1,.55,.18,1);e.inputs[1].default_value=7
  for source,out,dest,idx in [(a,0,sep,0),(sep,2,power,0),(power,0,mix,0),(tr,0,mix,1),(e,0,mix,2),(mix,0,t.nodes.get('Material Output'),0)]:t.links.new(source.outputs[out],dest.inputs[idx])
 for width,length in [(.32,2.45),(.55,1.47)]:
  loft('Jet', [[(x+r*cos(i*pi/16)*w,y+r*sin(i*pi/16)*w,z+r*d) for i in range(32)] for d,w in [(-length,width*.52),(-.33,width),(.15,width*.88)]],m,0)
 l=b.data.lights.new('Lift glow','POINT');l.color=(1,.49,.19);l.energy=32;l.shadow_soft_size=.36
 o=b.data.objects.new('Lift glow',l);C.objects.link(o);o.location=(x,y,z-.28)
group('10 | Studio')
"""
src=src.replace("group('07 | Studio')",extra).replace("(-20,23,-4.8);aim(cam,(0,3.1,.49));cam.data.lens=41","(17,20,-14);aim(cam,(0,3,-.24));cam.data.lens=36").replace("S.world=b.","light((7,5,-10),1150,7,(.66,.8,1))\nS.world=b.")
exec(compile(src,'vesper_lift','exec'))


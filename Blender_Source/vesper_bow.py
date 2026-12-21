from pathlib import Path
src=Path(__file__).with_name("vesper.py").read_text()
extra="""
group('05 | Forward service bay')
for s in [-1,1]:
 for t in [-1,1]:
  # Chamfered bow cheeks
  def rim(y,w,h):
   return [(s*x,y,t*z) for x,z in [(0,h),(w*.62,h),(w,h*.53),(w,.42),(w-.25,.42),(w-.25,h*.48),(w*.56,h-.23),(0,h-.23)]]
  loft('Armored lip',[rim(11.4,1.62,1.94),rim(11.94,1.54,1.89),rim(12.04,1.46,1.8)],iron,.038)
  for y in [11.6,11.93]:
   tube('Edge trim',[(s*x,y,t*z) for x,z in [(0,1.93),(.95,1.93),(1.59,1.02),(1.59,.45)]],.047,steel)
  for i in range(3):
   x=s*(.23+i*.37)
   box('Bay lining',x,11.62,t*.91,.33,.15,1.01,black)
   for j in range(6):
    box('Heat grille',x,11.73,t*(.58+j*.135),.3,.12,.058,iron,.006)
  for j in range(2):
   h=t*(.19+j*.29)
   tube('Return manifold',[(s*.12,11.69,h),(s*.48,11.83,h),(s*1.15,11.83,h),(s*1.47,11.51,h),(s*1.68,10.3,h),(s*1.94,7.8,h),(s*2.15,5.6,h)],.069,steel if j else iron)
  for i in range(9):
   y=11.32-i*.69
   w,h=section(y)
   box('Side bracket',s*(w+.025),y,t*.51,.24,.17,.38,plates[i%3])
   box('Tie',s*(w+.134),y,t*.48,.06,.08,.32,rust)
  for y in [4.2,7.18,9.72]:
   w,h=section(y)
   pts=[(s*(w*sin(a)+.11),y,t*(.45+h*cos(a)+.11)) for a in [0,.29,.59,.89,1.18,1.49]]
   tube('Frame',pts,.084,iron)
   tube('Frame seam',[(x,y+.08,z) for x,y,z in pts],.026,steel)
 for j in range(3):
  pts=[]
  for y in [2,4,6,8,10,11.57]:
   w,h=section(y);pts.append((s*(w+.032),y,(j-1)*.22))
  tube('Power bus',pts,.073,iron if j else rust)
 for i in range(19):
  y=2.4+i*.46;w,h=section(y)
  box('Recess',s*(w+.083),y,0,.12,.34,.24,black)
  if i%4!=2:box('Blue indicator',s*(w+.15),y,0,.028,.21 if i%3 else .09,.045,blue,.004)
 for y in (3.05,3.49,8.25):
  w,h=section(y)
  box('Power node',s*(w+.2),y,0,.23,.32,.92,iron)
  for j in [-1,0,1]:box('Status bar',s*(w+.32),y,j*.16,.04,.12,.082,blue,.003)
 tube('Keel signal',[(s*1.56,11.53,-.89),(s*1.68,10.86,-.95),(s*1.65,10.64,-1.21),(s*1.68,10.18,-1.26)],.018,gold)
box('Inner bulkhead',0,11.47,0,2.55,.36,2.83,black)
for j in range(4):
 box('Central conduit',0,11.78,(j-1.5)*.22,.52,.13,.13,iron)
group('06 | Navigation bridge')
def deck(z,w,l,h,m,y=-2):
 def row(k,r):
  return [(a*w*r,y+b*l*r,k) for a,b in [(-1,-.65),(-.7,-1),(.7,-1),(1,-.65),(1,.65),(.7,1),(-.7,1),(-1,.65)]]
 loft('Bridge deck',[row(z,1),row(z+h,.89)],m,.037)
deck(2.39,1.14,1.79,.64,iron)
for i in range(3):
 z=3.0+i*.39;w=.93-.16*i
 deck(z,w,1.16-i*.19,.23,plates[1])
 deck(z+.21,w*.87,1.03-i*.19,.14,black)
 deck(z+.35,w*1.08,1.21-i*.19,.075,steel)
 for s in [-1,1]:
  for j in range(6):
   box('Bridge glass',s*w*.86,-2+(j-2.5)*.135,z+.28,.024,.089,.046,blue if j==2 else steel,.002)
deck(4.15,.4,.51,.21,iron)
for x,y,h in [(0,-2,1.05),(.25,-2.28,.54),(-.25,-2.28,.54)]:
 tube('Aerial',[(x,y,4.3),(x,y,4.3+h)],.021,steel)
 box('Beacon',x,y,4.3+h,.043,.043,.06,gold)
group('07 | Studio')
"""
src=src.replace("group('05 | Studio')",extra).replace('1.97,1.97),(5.8,1.55,1.57),(8.4,1.14,1.1),(11.7,.34,.24','2.23,2.13),(5.8,2.04,1.94),(8.4,1.89,1.78),(11.7,1.54,1.53').replace('.14+h*','.45+h*').replace('1.48,16,.48','2.75,19,.91').replace('(-21,-17,2.35);aim(cam,(0,-.28,0));cam.data.lens=48','(-20,23,-4.8);aim(cam,(0,3.1,.49));cam.data.lens=41').replace("Aft three quarter","Forward quarter").replace("Vesper.","Vesper_Bow.").replace("S.world=b.","light((-8,14,-6),1050,6,(1,.84,.68));light((6,12,5),1550,7,(.6,.82,1))\nS.world=b.").replace('3400,7','1700,7').replace('S.cycles.samples=14','S.cycles.samples=10')
exec(compile(src,'vesper_bow','exec'))


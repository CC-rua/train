extends SceneTree
# Offline pixel rig. Run in the editor workspace only.
const C = preload("res://tools/combat/catalog.gd")

const ROOT = "res://qa/previews/combat/"
const KEYS = {
 "short_melee": {"draw":4,"attack":4},
 "long_melee": {"draw":4,"attack":5},
 "sidearm": {"draw":4,"aim_in":3,"reload":7},
 "long_gun": {"draw":4,"aim_in":3,"reload":7}}
var body: Image
var grip: Image
var master: Image
var far_hand: Vector2i
func read_png(path):
 var img=Image.new()
 assert(img.load("res://"+path+".png")==OK)
 img.convert(Image.FORMAT_RGBA8)
 return img

func blank(w=128,h=144):
 return Image.create_empty(w,h,false,Image.FORMAT_RGBA8)

func box(dst,x,y,w,h,c):
 dst.fill_rect(Rect2i(x,y,w,h),Color(c))

func sleeve(dst,a,b,r,far=false):
 var d=Vector2(b-a)
 var n=d.normalized().orthogonal()
 if n.y>0: n=-n
 for y in range(min(a.y,b.y)-r,max(a.y,b.y)+r+1):
  for x in range(min(a.x,b.x)-r,max(a.x,b.x)+r+1):
   var t=Vector2(Vector2i(x,y)-a)
   var u=clampf(t.dot(d)/d.length_squared(),0,1)
   var dist=(t-u*d).length()
   if dist>r+0.25: continue
   var shade=t.dot(n)
   var c="343e50" if (x+3*y)%9 else "404b5d"
   if shade<-1: c="24293b"
   if shade>r-2: c="515c6e"
   if far: c="282d40" if shade>0 else "1c2030"
   if dist>r-1: c="121421"
   dst.set_pixel(x,y,Color(c))

func arm(dst,s,e,p,far=false):
 var dir=Vector2(p-e).normalized()
 var wrist=p-Vector2i((dir*4).round())
 sleeve(dst,s,e,5,far)
 sleeve(dst,e,wrist,4,far)
 var across=dir.orthogonal()*3.4
 var a=wrist-Vector2i(across.round())
 var b=wrist+Vector2i(across.round())
 sleeve(dst,a,b,2,far)
 box(dst,b.x-1,b.y-1,2,2,"b38a50")
 # Knuckles and thumb above the weapon.
 var x=p.x
 var y=p.y
 box(grip,x-4,y-3,8,7,"12131e")
 box(grip,x-3,y-4,6,9,"141421")
 box(grip,x-3,y-2,6,5,"353441" if !far else "282633")
 for j in [-2,0,2]:
  box(grip,x,y+j,3,1,"514957" if !far else "423944")
 box(grip,x-3,y-3,4,2,"625462")
 box(grip,x-3,y-1,2,2,"4b414c")

func pose(g,k,i):
 var t=C.poses[g][k][i]
 var p=Vector2i(t[0],t[1])
 var angle=deg_to_rad(t[2])
 var attack=k=="attack"
 var aim=k=="aim_in"
 var long_arm=g.begins_with("long")
 var shift=(10 if long_arm else 12) if attack else (3 if aim else -1)
 var down=5 if attack else (0)
 body=blank()
 grip=blank()
 var elbow={"short_melee":Vector2i(56,66),"long_melee":Vector2i(54,65),"sidearm":Vector2i(55,67),"long_gun":Vector2i(54,65)}[g]
 far_hand=Vector2i(78,61)
 var far_elbow=Vector2i(78,73)
 if attack:
  elbow=Vector2i(81,74) if long_arm else Vector2i(88,64)
  far_hand=p+Vector2i(Vector2(14,0).rotated(angle).round()) if long_arm else Vector2i(84,66)
  far_elbow=Vector2i(95,75) if long_arm else Vector2i(80,80)
 elif aim:
  elbow=Vector2i(66,66) if long_arm else Vector2i(82,51)
  far_hand=Vector2i(104,41) if long_arm else Vector2i(79,60)
  far_elbow=Vector2i(90,62) if long_arm else Vector2i(76,75)
 elif k=="reload":
  elbow=Vector2i(54,67)
  var offset=Vector2(6,2) if long_arm else Vector2(0,4)
  far_hand=p+Vector2i(offset.rotated(angle).round())
  far_elbow=Vector2i(90,79)
 else:
  if long_arm:
   far_hand=Vector2i(87,54)
   far_elbow=Vector2i(82,71)
  else: far_hand=Vector2i(79,56)
 arm(body,Vector2i(69+shift,53+down),far_elbow,far_hand,true)
 # Reconstruct the coat beneath the mother frame's hanging sleeve.
 var coat=master.duplicate()
 box(coat,55,49,11,28,"232739")
 box(coat,58,50,8,26,"333c4e")
 box(coat,56,69,12,3,"181927")
 box(coat,56,70,10,1,"57382f")
 box(coat,56,76,11,13,"222536")
 box(coat,62,76,5,13,"343d50")
 box(coat,55,71,6,12,"50352f")
 box(coat,55,72,6,4,"724a3a")
 box(coat,60,72,2,12,"191821")
 box(coat,56,82,5,2,"31202a")
 for j in 19:
  box(coat,68-j/2,49+j,2,1,"916444")
  box(coat,69-j/2,49+j,1,1,"bb885b")
 # Root stays fixed. Lean through the waist and flex the forward knee.
 for y in range(19,132):
  var mix=clampf((95.0-y)/46.0,0,1)
  var dx=roundi(shift*mix)
  var dy=roundi(down*clampf((127.-y)/36.,0,1))
  for x in range(42,83):
   var c=coat.get_pixel(x,y)
   if c.a==0: continue
   var knee=roundi(4*maxf(0,1-absf(y-106.)/14)) if attack and x>64 else 0
   for offset in range(knee+1):
    body.set_pixel(x+dx+offset,y+dy,c)
 arm(body,Vector2i(61+shift,53+down),elbow,p)
 # Preserve the scarf collar in front of the shoulder.
 for y in range(37,49):
  for x in range(53,77):
   var c=master.get_pixel(x,y)
   if c.r>c.b*1.4 and c.a>0: body.set_pixel(x+shift,y+down,c)
 if aim and long_arm:
  # Cheek rests on the stock. Leave the sight line clear.
  for y in range(24,38):
   for x in range(53,78):
    var c=master.get_pixel(x,y)
    if c.a>0 and y<36-maxi(0,x-71)/2:
     grip.set_pixel(x+shift,y,c)
 var prefix=ROOT+g+"/"+k+"_%02d_"%i
 assert(body.save_png(prefix+"body.png")==OK)
 assert(grip.save_png(prefix+"grip.png")==OK)

func _init():
 master=read_png("art_source/characters/hero/frames/idle/idle_00")
 for g in KEYS:
  DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT+g))
  for k in KEYS[g]:
   pose(g,k,KEYS[g][k])
 quit()


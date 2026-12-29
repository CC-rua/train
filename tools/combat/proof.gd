extends Node2D
const C = preload("res://tools/combat/catalog.gd")
const Keys = preload("res://tools/combat/build.gd").KEYS
const NAMES = ["匕首","短剑","刀","长柄锤","燧发枪","手枪","卡宾枪","步枪"]
var index=0
var side=1
var snow=false
var cards=[]
var cache={}
func _ready():
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 for g in Keys:
  for k in Keys[g]:
   for w in C.items:
    if C.items[w].group==g: cards.append([g,k,w])
 queue_redraw()

func _unhandled_key_input(event):
 if !event.pressed or event.echo: return
 match event.keycode:
  KEY_RIGHT: index=(index+1)%cards.size()
  KEY_LEFT: index=posmod(index-1,cards.size())
  KEY_F: side=-side
  KEY_B: snow=!snow
 queue_redraw()

func tex(path):
 if !cache.has(path): cache[path]=load("res://"+path+".png")
 return cache[path]

func _draw():
 var card=cards[index]
 var g=card[0]
 var k=card[1]
 var w=card[2]
 var item=C.items[w]
 var i=Keys[g][k]
 var t=C.poses[g][k][i]
 var prefix="qa/previews/combat/"+g+"/"+k+"_%02d_"%i
 var font=ThemeDB.fallback_font
 if snow:
  draw_texture(tex("art_source/world/redwheat/layers/winter_sky"),Vector2.ZERO)
  draw_texture(tex("art_source/world/redwheat/layers/factory_band"),Vector2(-300,0))
  draw_texture(tex("art_source/world/redwheat/layers/street_base"),Vector2(0,248))
  draw_texture(tex("art_source/world/redwheat/layers/street_snow"),Vector2(0,260))
 else:
  draw_texture(tex("art_source/world/redwheat/layers/office_wall"),Vector2(-240,-120))
  draw_texture(tex("art_source/world/redwheat/layers/office_floor"),Vector2(0,280))
 var scale2=Vector2(side,1)* (1.34 if k=="draw" and g.begins_with("long") else 2.)
 var origin=Vector2(320,292)-Vector2(64,132)*scale2
 var base=Transform2D(0.,scale2,0.,origin)
 draw_set_transform_matrix(base)
 draw_texture(tex(prefix+"body"),Vector2.ZERO)
 draw_set_transform_matrix(base*Transform2D(deg_to_rad(t[2]),Vector2(t[0],t[1])))
 draw_texture(tex("art_source/combat/legacy/weapons/"+w),-Vector2(item.p[0],item.p[1]))
 if k=="reload": draw_rect(Rect2(item.l[0]-item.p[0]-2,item.l[1]-item.p[1],4,7),Color(item.accessory))
 draw_set_transform_matrix(base)
 draw_texture(tex(prefix+"grip"),Vector2.ZERO)
 draw_set_transform_matrix(Transform2D.IDENTITY)
 draw_rect(Rect2(0,0,640,32),Color("101723"))
 draw_rect(Rect2(0,322,640,38),Color("101723"))
 var ammo="—" if !item.capacity else "0 / %d   +%d"%[item.capacity,item.reserve]
 draw_string(font,Vector2(16,22),"%02d / 20     %s    %s    %s_%02d     %s"%[index+1,NAMES[C.items.keys().find(w)],w,k,i,ammo],0,-1,16)
 draw_string(font,Vector2(16,347),"← →   切换姿势与装备          F   镜像          B   办公室 / 雪街",0,-1,15)

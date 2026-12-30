extends Control
signal place_clicked(id: String)
const ART := "res://game/ui/town_map/art/"
const MAP_ORIGIN := Vector2(0,28)
const MAP_SIZE := Vector2(472,306)
const INK := Color("202533")
const CREAM := Color("FFF4DA")
const ROAD := Color("1B4A51")
const GOLD := Color("DC8C0C")
const RED := Color("98291E")
var textures: Dictionary={}
var font := SystemFont.new()
var planning := false
var hovered := ""
var zoom := 1.0
var offset := Vector2.ZERO
var dragging := false
var drag_distance := 0.0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	font.font_weight=800
	mouse_exited.connect(func():hovered="";queue_redraw())
	TownGuide.changed.connect(queue_redraw)

func texture_for(id: String) -> Texture2D:
	if not textures.has(id):textures[id]=load(ART+id+".png")
	return textures[id]

func rect_for(d: Dictionary) -> Rect2:
	return Rect2(d.rect[0],d.rect[1],d.rect[2],d.rect[3])

func plate_rect(d: Dictionary) -> Rect2:
	var w:=ceilf(font.get_string_size(d.name,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+21
	var p:=TownGuide.anchor(d.id)
	return Rect2(p.x-w/2,p.y+4,w,20)

func logical_to_local(p: Vector2) -> Vector2:
	return (p-MAP_ORIGIN)*zoom+offset

func local_to_logical(p: Vector2) -> Vector2:
	return (p-offset)/zoom+MAP_ORIGIN

func reset_view():
	zoom=1.0
	offset=Vector2.ZERO
	dragging=false
	queue_redraw()

func clamp_offset():
	offset.x=clampf(offset.x,MAP_SIZE.x-MAP_SIZE.x*zoom,0)
	offset.y=clampf(offset.y,MAP_SIZE.y-MAP_SIZE.y*zoom,0)
	queue_redraw()

func zoom_at(p: Vector2,factor: float):
	var anchor:=local_to_logical(p)
	zoom=clampf(zoom*factor,1.0,2.5)
	offset=p-(anchor-MAP_ORIGIN)*zoom
	clamp_offset()

func hit_test(pos: Vector2) -> String:
	var p:=local_to_logical(pos)
	for d in TownGuide.places:
		if plate_rect(d).has_point(p):return d.id
	var nearest:=12.0
	var hit: String=""
	for d in TownGuide.places:
		var dist:=p.distance_to(TownGuide.anchor(d.id))
		if dist<nearest:nearest=dist;hit=d.id
	if not hit.is_empty():return hit
	for i in range(TownGuide.places.size()-1,-1,-1):
		var d: Dictionary=TownGuide.places[i]
		if rect_for(d).has_point(p):return d.id
	return ""

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(event.position,1.2 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.2)
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:dragging=true;drag_distance=0
			elif dragging:
				dragging=false
				if drag_distance<5:
					var id:=hit_test(event.position)
					if not id.is_empty():place_clicked.emit(id)
			accept_event()
	elif event is InputEventMouseMotion:
		if dragging and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):dragging=false
		if dragging:
			drag_distance+=event.relative.length()
			offset+=event.relative
			clamp_offset()
		else:
			hovered=hit_test(event.position)
			queue_redraw()
		accept_event()

func points(edge: Dictionary) -> PackedVector2Array:
	var out:=PackedVector2Array()
	for p in edge.points:out.append(Vector2(p[0],p[1]))
	return out

func dashed(line: PackedVector2Array,color: Color,width: float,dash:=6.0,gap:=3.0):
	var phase:=0.0
	for i in range(1,line.size()):
		var a:=line[i-1]
		var b:=line[i]
		var dist:=a.distance_to(b)
		if dist<0.001:continue
		var unit:=(b-a)/dist
		var used:=0.0
		while used<dist-0.001:
			var on:=phase<dash
			var step:=minf(dist-used,(dash if on else dash+gap)-phase)
			if step<=0.001:phase=0 if phase>=dash+gap-0.001 else dash;continue
			if on:draw_line(a+unit*used,a+unit*(used+step),color,width,true)
			used+=step
			phase=fposmod(phase+step,dash+gap)

func midpoint(line: PackedVector2Array) -> Array:
	var total:=0.0
	for i in range(1,line.size()):total+=line[i-1].distance_to(line[i])
	var left:=total*0.5
	for i in range(1,line.size()):
		var delta:=line[i]-line[i-1]
		var n:=delta.length()
		if left<=n and n>0:return [line[i-1]+delta/n*left,delta.angle()]
		left-=n
	return [line[0],0.0]

func apply_map_transform():
	draw_set_transform(offset-MAP_ORIGIN*zoom,0,Vector2.ONE*zoom)

func draw_arrow(line: PackedVector2Array,reverse: bool):
	var middle:=midpoint(line)
	var pos: Vector2=middle[0]
	var angle: float=middle[1]+(PI if reverse else 0.0)
	var rect:=Rect2(-10,-6,20,12)
	# A very short doorway road has only a narrow space between its two plates
	# and the tall location pin. Shift the small direction arrow beside the line.
	if line[0].distance_to(line[-1])<80:
		pos.x-=12
		rect=Rect2(-7,-4.5,14,9)
	draw_set_transform(logical_to_local(pos),angle,Vector2.ONE*zoom)
	draw_texture_rect(texture_for("arrow"),rect,false)
	apply_map_transform()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("162E3E"))
	apply_map_transform()
	draw_texture_rect(texture_for("townbase"),Rect2(MAP_ORIGIN,MAP_SIZE),false)
	var sorted:=TownGuide.places.duplicate()
	sorted.sort_custom(func(a,b):return a.anchor[1]<b.anchor[1])
	for d in sorted:
		var available: bool=d.status in ["已接入","街内窗口"]
		var tint:=Color.WHITE if available or planning else Color(0.67,0.71,0.75,0.78)
		draw_texture_rect(texture_for(d.id),rect_for(d),false,tint)
	var selected_route:=TownGuide.route(planning)
	for e in TownGuide.edges:
		var line:=points(e)
		if line.size()<2:continue
		var opened:=TownGuide.edge_open(e,planning)
		var closed_by_block: bool=TownGuide.live_blocked.get(e.id,false) or (planning and TownGuide.preview_blocked.get(e.id,false))
		draw_polyline(line,CREAM,6,true)
		if opened:draw_polyline(line,ROAD,3.4,true)
		elif closed_by_block:dashed(line,RED,3.0)
		elif e.permission!=null:dashed(line,INK,3.3)
		else:dashed(line,Color("77838B"),3.0)
	for i in range(1,selected_route.size()):
		var e:=TownGuide.edge_between(selected_route[i-1],selected_route[i])
		var line:=points(e)
		draw_polyline(line,CREAM,6,true)
		draw_polyline(line,GOLD,3.4,true)
		draw_arrow(line,e.from!=selected_route[i-1])
	for e in TownGuide.edges:
		var line:=points(e)
		var middle:=midpoint(line)
		var p: Vector2=middle[0]
		if e.permission!=null and not TownGuide.estate_permit:
			draw_texture_rect(texture_for("locked"),Rect2(p.x-7.5,p.y-12,15,18),false)
		if TownGuide.live_blocked.get(e.id,false) or (planning and TownGuide.preview_blocked.get(e.id,false)):
			draw_circle(p,7,CREAM)
			draw_line(p-Vector2(4,4),p+Vector2(4,4),RED,3,true)
			draw_line(p+Vector2(-4,4),p+Vector2(4,-4),RED,3,true)
	var here:=TownGuide.current()
	var target:=TownGuide.target(planning)
	for d in TownGuide.places:
		var p:=TownGuide.anchor(d.id)
		var available: bool=d.status in ["已接入","街内窗口"]
		var tint:=Color.WHITE if available or planning else Color(0.73,0.76,0.78,0.95)
		draw_texture_rect(texture_for("node"),Rect2(p.x-5,p.y-5,10,10),false,tint)
		var plate:=plate_rect(d)
		if d.id==target or d.id==hovered:
			draw_rect(plate.grow(1.5),Color("EDBC62"),false,2,true)
		draw_texture_rect(texture_for("plate"),plate,false,tint)
		var text_color:=RED if here==d.id else INK if available or planning else Color("535B61")
		draw_string(font,Vector2(plate.position.x,plate.position.y+14),d.name,HORIZONTAL_ALIGNMENT_CENTER,plate.size.x,12,text_color)
		if not planning and not available:
			var badge:=("许可" if d.id=="manor" else "规划")
			var w:=font.get_string_size(badge,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x+4
			var badge_rect:=Rect2(plate.end.x-w,plate.end.y-1,w,12)
			draw_rect(badge_rect,Color("304A56"))
			draw_string(font,Vector2(badge_rect.position.x,badge_rect.position.y+9),badge,HORIZONTAL_ALIGNMENT_CENTER,w,8,CREAM)
	if not here.is_empty():
		var p:=TownGuide.anchor(here)
		draw_texture_rect(texture_for("loc_ring"),Rect2(p.x-14,p.y-5,28,10),false)
		draw_texture_rect(texture_for("loc_pin"),Rect2(p.x-10,p.y-29,20,29),false)
	draw_texture_rect(texture_for("compass"),Rect2(4,33,30,30),false)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

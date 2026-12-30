extends Control
signal city_clicked(id: String)
signal route_clicked(id: String)
signal landmark_clicked(id: String)
const TEXTURE := preload("res://game/ui/world_map/art/basin_map.png")
const MAP_SIZE := Vector2(1500,1000)
const GOLD := Color("EFC577")
var zoom := 1.0
var offset := Vector2.ZERO
var drag_start := Vector2.ZERO
var drag_distance := 0.0
var dragging := false
var selected_city := ""
var selected_landmark := ""
var selected_route := ""
var highlighted: Array = []
var hover := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_exited.connect(func(): hover.clear(); queue_redraw())
	resized.connect(clamp_offset)
	reset_view()

func scale_factor() -> float:
	return minf(size.x/MAP_SIZE.x,size.y/MAP_SIZE.y)*zoom

func map_to_local(p: Vector2) -> Vector2:
	return offset + p*scale_factor()

func local_to_map(p: Vector2) -> Vector2:
	return (p-offset)/scale_factor()

func reset_view() -> void:
	zoom = 1.0
	offset = (size-MAP_SIZE*scale_factor())*0.5
	queue_redraw()

func clamp_offset() -> void:
	var extent := MAP_SIZE*scale_factor()
	offset.x = (size.x-extent.x)*0.5 if extent.x<=size.x else clampf(offset.x,size.x-extent.x,0)
	offset.y = (size.y-extent.y)*0.5 if extent.y<=size.y else clampf(offset.y,size.y-extent.y,0)
	queue_redraw()

func zoom_at(p: Vector2, multiplier: float) -> void:
	var anchor := local_to_map(p)
	zoom = clampf(zoom*multiplier,1.0,4.0)
	offset = p-anchor*scale_factor()
	clamp_offset()

func pan_by(delta: Vector2) -> void:
	offset += delta
	clamp_offset()

func route_points(id: String) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in RailMap.route(id).get("points",[]):
		result.append(map_to_local(Vector2(float(p[0]),float(p[1]))))
	return result

func hit_test(pos: Vector2) -> Dictionary:
	var nearest := 13.0
	var hit := {}
	for c in RailMap.cities:
		var d := map_to_local(RailMap.point(c)).distance_to(pos)
		if d < nearest: nearest = d; hit = {"kind":"city","id":c.id}
	for l in RailMap.landmarks:
		var d := map_to_local(RailMap.point(l)).distance_to(pos)
		if d < nearest: nearest = d; hit = {"kind":"landmark","id":l.id}
	if not hit.is_empty(): return hit
	# Text labels are clickable too, using the original SVG label offsets.
	for c in RailMap.cities:
		var center := map_to_local(RailMap.point(c)+Vector2(float(c.get("label_dx",0)),float(c.get("label_dy",0))))
		var text_rect := Rect2(center-Vector2(55,24)*scale_factor(),Vector2(110,56)*scale_factor())
		if text_rect.has_point(pos): return {"kind":"city","id":c.id}
	nearest = 7.0
	for edge in RailMap.routes:
		var points := route_points(edge.id)
		for j in range(1,points.size()):
			var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,points[j-1],points[j]))
			if d<nearest: nearest=d;hit={"kind":"route","id":edge.id}
	return hit

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(event.position,1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8)
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging=true
				drag_start=event.position
				drag_distance=0
			elif dragging:
				dragging=false
				if drag_distance<5.0:
					var hit := hit_test(event.position)
					match hit.get("kind",""):
						"city":city_clicked.emit(hit.id)
						"route":route_clicked.emit(hit.id)
						"landmark":landmark_clicked.emit(hit.id)
			accept_event()
	elif event is InputEventMouseMotion:
		if dragging and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT): dragging=false
		if dragging:
			drag_distance += event.relative.length()
			pan_by(event.relative)
		else:
			hover=hit_test(event.position)
			queue_redraw()
		accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("14252C"))
	draw_texture_rect(TEXTURE,Rect2(offset,MAP_SIZE*scale_factor()),false)
	# The original lines remain visible. Only queried segments receive the live accent.
	for id in highlighted:
		var points := route_points(id)
		if points.size()>1:
			draw_polyline(points,Color("30262B"),5.0,true)
			draw_polyline(points,GOLD,2.8,true)
	for c in RailMap.cities:
		var p := map_to_local(RailMap.point(c))
		var r := maxf(7.0,22.0*scale_factor())
		if c.id==RailMap.current_city_id:
			draw_arc(p,r+2,0,TAU,40,Color("F5DA97"),2,true)
		if c.id==RailMap.candidate_destination_id:
			draw_arc(p,r+4,0,TAU,40,Color("D17739"),2,true)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-4,-r-7),p+Vector2(4,-r-7),p+Vector2(0,-r-2)]),Color("A64225"))
		if c.id==selected_city or (hover.get("kind","")=="city" and hover.get("id","")==c.id):
			draw_arc(p,r+1,0,TAU,40,Color("F6CA65"),2,true)
	if not selected_landmark.is_empty():
		for l in RailMap.landmarks:
			if l.id==selected_landmark: draw_arc(map_to_local(RailMap.point(l)),maxf(8,15*scale_factor()),0,TAU,32,GOLD,2,true)
	draw_scale_bar()

func draw_scale_bar():
	var km:=80 if zoom<1.5 else 40 if zoom<3.0 else 20
	var width:=float(km)*250.0/80.0*scale_factor()
	var p:=Vector2(size.x-13-width,size.y-14)
	draw_rect(Rect2(p-Vector2(7,12),Vector2(width+14,23)),Color(0.07,0.14,0.17,0.82))
	draw_line(p,p+Vector2(width,0),Color("F0E5C8"),1.5)
	for x in [0.0,width*0.5,width]:draw_line(p+Vector2(x,-3),p+Vector2(x,3),Color("F0E5C8"),1)
	draw_string(ThemeDB.fallback_font,p+Vector2(-1,-5),"%d 公里"%km,HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("F0E5C8"))
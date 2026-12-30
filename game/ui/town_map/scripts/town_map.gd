extends CanvasLayer
signal opened
signal closed
signal railway_requested
const ART := "res://game/ui/town_map/art/"
const MAP := preload("res://game/ui/town_map/scripts/town_canvas.gd")
const BLUE := Color("162E3E")
const INK := Color("202533")
const CREAM := Color("FFF4DA")
const COPPER := Color("BF9754")
const RED := Color("98291E")
const GOLD := Color("DC8C0C")
var active:=false
var planning:=false
var previous_pause:=false
var root_ui:=Control.new()
var map_canvas:=MAP.new()
var shortcut:=Label.new()
var font:=SystemFont.new()
var heavy:=SystemFont.new()
var location_label: Label
var preview: TextureRect
var adjacency_title: Label
var rows: Array[Label]=[]
var row_buttons: Array[Button]=[]
var adjacent_ids: Array[String]=[]
var adjacent_offset:=0
var adjacent_key:=""
var prev_button: Button
var next_button: Button
var route_title: Label
var route_status: Label
var route_reason: Label
var mode_label: Label
var mode_button: Button
var demo_button: Button

func binding(action: String="town_map") -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:return OS.get_keycode_string(e.keycode if e.keycode else e.physical_keycode)
	return "M"

func _ready():
	layer=14
	process_mode=Node.PROCESS_MODE_ALWAYS
	font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	font.font_weight=500
	heavy.font_names=font.font_names
	heavy.font_weight=800
	place(self,shortcut,Rect2(338,32,94,18))
	style_label(shortcut,12,Color("E1BE80"))
	shortcut.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	shortcut.add_theme_color_override("font_outline_color",Color("151820"))
	shortcut.add_theme_constant_override("outline_size",3)
	shortcut.text="["+binding()+"] 城区地图"
	place(self,root_ui,Rect2(0,0,640,360))
	root_ui.mouse_filter=Control.MOUSE_FILTER_STOP
	build()
	root_ui.hide()
	TownGuide.changed.connect(func():
		if active:refresh()
	)

func place(parent: Node,item: Control,rect: Rect2) -> Control:
	parent.add_child(item)
	item.position=rect.position
	item.size=rect.size
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return item

func style_label(l: Label,px: int,color: Color,bold:=false):
	l.add_theme_font_override("font",heavy if bold else font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.add_theme_constant_override("line_spacing",0)
	l.clip_text=true
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

func label(value: String,rect: Rect2,px: int,color: Color,bold:=false,center:=false) -> Label:
	var l:=Label.new()
	style_label(l,px,color,bold)
	l.text=value
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	place(root_ui,l,rect)
	return l

func texture(id: String,rect: Rect2,keep_aspect:=false) -> TextureRect:
	var t:=TextureRect.new()
	t.texture=load(ART+id+".png")
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep_aspect else TextureRect.STRETCH_SCALE
	t.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	place(root_ui,t,rect)
	return t

func fill(rect: Rect2,color: Color):
	var c:=ColorRect.new()
	c.color=color
	place(root_ui,c,rect)

func hit(rect: Rect2,callback: Callable) -> Button:
	var b:=Button.new()
	b.flat=true
	for s in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(s,StyleBoxEmpty.new())
	b.focus_mode=Control.FOCUS_NONE
	place(root_ui,b,rect)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	return b

func paper_button(value: String,rect: Rect2,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.add_theme_font_override("font",heavy)
	b.add_theme_font_size_override("font_size",10)
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",RED)
	b.add_theme_color_override("font_pressed_color",RED)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var s:=StyleBoxFlat.new()
		s.bg_color=Color("E7D4AE") if state=="normal" else Color("E1BC77")
		s.border_color=Color("97794C")
		s.set_border_width_all(1)
		s.set_content_margin_all(1)
		b.add_theme_stylebox_override(state,s)
	b.focus_mode=Control.FOCUS_NONE
	place(root_ui,b,rect)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.size=rect.size
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	return b

func build():
	fill(Rect2(0,0,640,360),BLUE)
	fill(Rect2(0,27,640,1),COPPER)
	fill(Rect2(0,334,640,1),COPPER)
	texture("emblem",Rect2(5,2,43,23),true)
	label("红穗城",Rect2(55,1,76,25),18,CREAM,true)
	label("城区导览图",Rect2(136,2,114,24),16,CREAM,true)
	mode_label=label("",Rect2(250,3,220,21),11,Color("E1BE80"),true,true)
	texture("tab_on",Rect2(476,2,75,23))
	label("城区地图",Rect2(476,2,75,23),12,INK,true,true)
	texture("tab_off",Rect2(557,2,75,23))
	label("铁路地图",Rect2(557,2,75,23),12,CREAM,true,true)
	hit(Rect2(557,2,75,23),func():railway_requested.emit())
	var clip:=Control.new()
	place(root_ui,clip,Rect2(0,28,472,306))
	clip.clip_contents=true
	place(clip,map_canvas,Rect2(0,0,472,306))
	map_canvas.mouse_filter=Control.MOUSE_FILTER_STOP
	map_canvas.place_clicked.connect(select_place)
	texture("clipboard",Rect2(477,31,157,299))
	label("当前位置",Rect2(484,74,144,17),13,RED,true,true)
	location_label=label("",Rect2(482,90,147,21),16,INK,true,true)
	preview=texture("street_view",Rect2(504,111,104,66),true)
	adjacency_title=label("相邻出口",Rect2(484,179,144,18),14,INK,true,true)
	prev_button=paper_button("‹",Rect2(486,180,18,16),scroll_neighbors.bind(-1))
	next_button=paper_button("›",Rect2(608,180,18,16),scroll_neighbors.bind(1))
	for i in 3:
		fill(Rect2(492,198+i*19,126,1),Color("C2AB86"))
		var row:=label("",Rect2(488,200+i*19,137,17),12,INK,true,true)
		rows.append(row)
		row_buttons.append(hit(Rect2(488,199+i*19,137,18),select_neighbor.bind(i)))
	fill(Rect2(492,255,126,1),Color("C2AB86"))
	route_title=label("",Rect2(485,258,142,18),13,INK,true,true)
	route_status=label("",Rect2(484,277,144,20),16,RED,true,true)
	route_reason=label("",Rect2(483,297,146,13),10,INK,false,true)
	mode_button=paper_button("规划预览",Rect2(484,311,145,17),toggle_mode)
	demo_button=paper_button("模拟封路",Rect2(558,311,71,17),toggle_demo_block)
	demo_button.hide()
	texture("loc_pin",Rect2(12,338,14,20),true)
	label("当前位置",Rect2(30,337,71,22),11,CREAM,true)
	fill(Rect2(112,344,27,4),CREAM)
	fill(Rect2(112,345,27,2),Color("1B4A51"))
	label("可通行",Rect2(144,337,50,22),11,CREAM,true)
	fill(Rect2(200,344,25,4),CREAM)
	for i in 4:fill(Rect2(201+i*6,345,3,2),Color("77838B"))
	label("规划",Rect2(230,337,37,22),11,CREAM,true)
	texture("locked",Rect2(271,339,13,16),true)
	label("需许可",Rect2(288,337,50,22),11,CREAM,true)
	texture("arrow",Rect2(345,341,24,14),true)
	label("引导路线",Rect2(372,337,61,22),11,CREAM,true)
	label("滚轮缩放 · 拖动",Rect2(437,337,112,22),10,CREAM)
	label("[Esc] 关闭",Rect2(552,337,82,22),12,CREAM,true,true)
	hit(Rect2(552,335,82,25),close)

func open():
	if active:return
	active=true
	previous_pause=get_tree().paused
	opened.emit()
	get_tree().paused=true
	shortcut.hide()
	root_ui.show()
	refresh()

func close():
	if not active:return
	active=false
	map_canvas.dragging=false
	root_ui.hide()
	get_tree().paused=previous_pause
	shortcut.show()
	closed.emit()

func _input(event: InputEvent):
	if not active:return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if Rect2(557,2,75,23).has_point(event.position):
			get_viewport().set_input_as_handled()
			if not event.pressed:railway_requested.emit()
			return
		if Rect2(552,335,82,25).has_point(event.position):
			get_viewport().set_input_as_handled()
			if not event.pressed:close()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and Rect2(484,179,144,76).has_point(event.position) and adjacent_ids.size()>3:
		get_viewport().set_input_as_handled()
		scroll_neighbors(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo:return
		if event.is_action_pressed("town_map") or event.is_action_pressed("ui_cancel"):close()
		elif event.is_action_pressed("world_map"):railway_requested.emit()
		elif event.keycode==KEY_HOME:map_canvas.reset_view()

func select_place(id: String):
	TownGuide.set_target(id,planning)

func select_neighbor(index: int):
	var n:=index+adjacent_offset
	if n<adjacent_ids.size():select_place(adjacent_ids[n])

func scroll_neighbors(amount: int):
	adjacent_offset=clampi(adjacent_offset+amount,0,maxi(0,adjacent_ids.size()-3))
	refresh()

func toggle_mode():
	planning=not planning
	map_canvas.planning=planning
	refresh()

func toggle_demo_block():
	if not planning:return
	TownGuide.set_blocked("street_ration",not TownGuide.preview_blocked.get("street_ration",false),true)

func direction(from: String,to: String) -> String:
	var delta:=TownGuide.anchor(to)-TownGuide.anchor(from)
	if absf(delta.x)>absf(delta.y):return "→" if delta.x>0 else "←"
	return "↓" if delta.y>0 else "↑"

func refresh():
	map_canvas.planning=planning
	mode_label.text="规划预览 · 非实机路线" if planning else "实机导览 · 已开放通路"
	mode_button.text="返回实机" if planning else "规划预览"
	mode_button.size.x=71 if planning else 145
	demo_button.visible=planning
	demo_button.text="解除封路" if TownGuide.preview_blocked.get("street_ration",false) else "模拟封路"
	location_label.text=TownGuide.describe_location()
	location_label.add_theme_font_size_override("font_size",13 if location_label.text.length()>6 else 16)
	var here:=TownGuide.current()
	preview.visible=not here.is_empty()
	if not here.is_empty():preview.texture=load(ART+("street_view" if here=="street" else here)+".png")
	adjacency_title.text="规划相邻地点" if planning else "相邻可达出口"
	adjacent_ids=TownGuide.neighbors(here,planning)
	var key:=here+str(planning)
	if key!=adjacent_key:
		adjacent_key=key
		adjacent_offset=0
	adjacent_offset=clampi(adjacent_offset,0,maxi(0,adjacent_ids.size()-3))
	prev_button.visible=adjacent_ids.size()>3
	next_button.visible=adjacent_ids.size()>3
	prev_button.disabled=adjacent_offset==0
	next_button.disabled=adjacent_offset+3>=adjacent_ids.size()
	for i in rows.size():
		var n:=i+adjacent_offset
		rows[i].visible=n<adjacent_ids.size()
		row_buttons[i].visible=n<adjacent_ids.size()
		if n<adjacent_ids.size():
			var id: String=adjacent_ids[n]
			var d:=TownGuide.place(id)
			rows[i].text=direction(here,id)+"  "+d.name+(" · 进门" if not planning and id=="ration" else "")
	if adjacent_ids.is_empty():
		rows[0].show()
		rows[0].text="暂无相邻出口"
	var target:=TownGuide.target(planning)
	var route:=TownGuide.route(planning)
	route_reason.text=""
	if target.is_empty():
		route_title.text="点选地图地点"
		route_status.text="选择目的地"
		route_status.add_theme_font_size_override("font_size",14)
	elif route.size()==1:
		route_title.text=TownGuide.place(target).name
		route_status.text="已到达"
		route_status.add_theme_font_size_override("font_size",16)
	elif route.is_empty():
		route_title.text="前往 "+str(TownGuide.place(target).get("name",""))
		route_status.text="暂无可达路线"
		route_status.add_theme_font_size_override("font_size",14)
		route_reason.text=TownGuide.unavailable_reason(target,planning)
	else:
		route_title.text="前往 "+TownGuide.place(target).name
		route_status.text=("规划 " if planning else "剩余 ")+"%d 段路"%(route.size()-1)
		route_status.add_theme_font_size_override("font_size",16)
		if not planning and target=="ration":route_reason.text="从雪街配给站侧门进入"
		elif planning:route_reason.text="仅作规划，不会移动玩家"
		else:route_reason.text="按 E 通过实际出口"
	map_canvas.queue_redraw()

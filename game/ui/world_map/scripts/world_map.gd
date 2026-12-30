extends CanvasLayer
signal opened
signal closed
signal town_requested
const INK := Color("172F38")
const GOLD := Color("E1BE80")
const PAPER := Color("F0E5C8")
const MUTED := Color("B8C5C2")
const MAP := preload("res://game/ui/world_map/scripts/map_canvas.gd")
var active := false
var previous_pause := false
var root_ui := Control.new()
var map_canvas := MAP.new()
var shortcut := Label.new()
var font := SystemFont.new()
var heavy := SystemFont.new()
var selector := OptionButton.new()
var title_label: Label
var meta_label: Label
var detail_label: Label
var plan_label: Label
var plan_caption: Label
var candidate_label: Label
var location_label: Label
var direct_button: Button
var bypass_button: Button
var candidate_button: Button
var clear_button: Button
var reset_button: Button
var selected_kind := "city"
var selected_id := ""
var route_mode := "shortest"
var current_plan: Dictionary = {}

func binding() -> String:
	for e in InputMap.action_get_events("world_map"):
		if e is InputEventKey: return OS.get_keycode_string(e.keycode if e.keycode else e.physical_keycode)
	return "G"

func _ready() -> void:
	layer=13
	process_mode=Node.PROCESS_MODE_ALWAYS
	font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	font.font_weight=500
	heavy.font_names=font.font_names
	heavy.font_weight=800
	place(self,shortcut,Rect2(438,32,94,18))
	style_text(shortcut,12,GOLD)
	shortcut.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	shortcut.add_theme_color_override("font_outline_color",Color("151820"))
	shortcut.add_theme_constant_override("outline_size",3)
	shortcut.text="["+binding()+"] 铁路地图"
	place(self,root_ui,Rect2(0,0,640,360))
	root_ui.mouse_filter=Control.MOUSE_FILTER_STOP
	build()
	root_ui.hide()
	RailMap.candidate_changed.connect(func(_plan):
		if active: refresh()
		else: refresh_candidate(); map_canvas.queue_redraw()
	)
	RailMap.location_changed.connect(func(_id):
		if active: refresh()
	)

func place(parent: Node, item: Control, rect: Rect2) -> Control:
	parent.add_child(item)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	item.position=rect.position
	item.size=rect.size
	return item

func style_text(l: Label, px: int, color: Color, bold := false):
	l.add_theme_font_override("font",heavy if bold else font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.add_theme_constant_override("line_spacing",0)

func label(text: String, rect: Rect2, px: int, color := PAPER, bold := false) -> Label:
	var l:=Label.new()
	l.text=text
	style_text(l,px,color,bold)
	place(root_ui,l,rect)
	return l

func panel(rect: Rect2, fill: Color, border:=Color.TRANSPARENT) -> Panel:
	var p:=Panel.new()
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(1 if border.a>0 else 0)
	s.anti_aliasing=false
	p.add_theme_stylebox_override("panel",s)
	place(root_ui,p,rect)
	return p

func style_button(b: BaseButton):
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",11)
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.add_theme_color_override("font_pressed_color",GOLD)
	b.add_theme_color_override("font_disabled_color",Color("84918C"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var s:=StyleBoxFlat.new()
		s.bg_color=Color("25424A") if state!="disabled" else Color("203239")
		s.border_color=GOLD if state in ["hover","pressed","focus"] else Color("8C8068") if state=="normal" else Color("52615D")
		s.set_border_width_all(1)
		s.set_content_margin_all(2)
		s.anti_aliasing=false
		b.add_theme_stylebox_override(state,s)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

func button(text: String, rect: Rect2, callback: Callable) -> Button:
	var b:=Button.new()
	b.text=text
	style_button(b)
	place(root_ui,b,rect)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.size=rect.size
	b.pressed.connect(callback)
	return b

func build() -> void:
	panel(Rect2(0,0,640,360),Color("132A32"))
	panel(Rect2(5,4,630,352),Color("19353E"),GOLD)
	label("冰封盆地",Rect2(13,5,104,28),19,PAPER,true)
	label("联邦铁路行车图",Rect2(122,7,147,23),13,GOLD)
	button("[M] 城区地图",Rect2(274,7,92,23),func():town_requested.emit())
	location_label=label("",Rect2(374,7,202,23),12,PAPER,true)
	location_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button("Esc 关闭",Rect2(577,7,51,23),close)
	panel(Rect2(6,34,442,296),Color("E9DFC6"),GOLD)
	var clip:=Control.new()
	place(root_ui,clip,Rect2(8,36,438,292))
	clip.clip_contents=true
	place(clip,map_canvas,Rect2(0,0,438,292))
	map_canvas.mouse_filter=Control.MOUSE_FILTER_STOP
	map_canvas.reset_view()
	map_canvas.city_clicked.connect(select_city)
	map_canvas.route_clicked.connect(select_route)
	map_canvas.landmark_clicked.connect(select_landmark)
	label("● 枢纽   ◇ 要塞   ━ 干线   ┄ 支线   红色北线",Rect2(10,330,304,22),10,MUTED)
	reset_button=button("全图 / 复位",Rect2(350,332,95,20),map_canvas.reset_view)
	reset_button.action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
	panel(Rect2(453,34,179,319),Color("223D45"),Color("9C8D70"))
	style_button(selector)
	selector.fit_to_longest_item=false
	selector.add_theme_constant_override("arrow_margin",2)
	place(root_ui,selector,Rect2(459,39,167,24))
	selector.mouse_filter=Control.MOUSE_FILTER_STOP
	selector.size=Vector2(167,24)
	for c in RailMap.cities:
		selector.add_item(c.name+("（当前位置）" if c.id==RailMap.current_city_id else ""))
	selector.item_selected.connect(func(i): select_city(RailMap.cities[i].id))
	title_label=label("",Rect2(459,66,167,24),17,GOLD,true)
	meta_label=label("",Rect2(459,89,167,16),11,MUTED)
	detail_label=label("",Rect2(459,106,166,73),11,PAPER)
	detail_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail_label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	panel(Rect2(459,181,166,1),Color("998965"))
	plan_caption=label("预览路线",Rect2(459,183,166,19),13,GOLD,true)
	plan_label=label("",Rect2(459,202,166,51),11,PAPER)
	plan_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	plan_label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	direct_button=button("北线直达",Rect2(459,255,81,21),func():route_mode="shortest";refresh())
	bypass_button=button("东侧绕行",Rect2(545,255,81,21),func():route_mode="east_bypass";refresh())
	candidate_button=button("标记候选目的地",Rect2(459,279,167,24),mark_candidate)
	candidate_label=label("",Rect2(459,306,119,19),11,GOLD)
	clear_button=button("清除",Rect2(581,305,45,20),RailMap.clear_candidate)
	label("滚轮缩放·拖动 ｜ 地名暂定",Rect2(459,329,166,18),10,MUTED)

func open() -> void:
	if active:return
	active=true
	previous_pause=get_tree().paused
	opened.emit()
	get_tree().paused=true
	shortcut.hide()
	root_ui.show()
	map_canvas.reset_view()
	route_mode=RailMap.candidate_mode if RailMap.selected_city_id==RailMap.candidate_destination_id else "shortest"
	selected_kind="city"
	selected_id=RailMap.selected_city_id
	if RailMap.city(selected_id).is_empty(): selected_id=RailMap.current_city_id
	refresh()

func close() -> void:
	if not active:return
	active=false
	selector.get_popup().hide()
	map_canvas.dragging=false
	root_ui.hide()
	get_tree().paused=previous_pause
	shortcut.show()
	closed.emit()

func _input(event: InputEvent) -> void:
	if not active:return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and Rect2(274,7,92,23).has_point(event.position):
		get_viewport().set_input_as_handled()
		if not event.pressed:town_requested.emit()
		return
	# Reset is a view-level control: it must also work immediately after a map drag.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and reset_button.get_global_rect().has_point(event.position):
		get_viewport().set_input_as_handled()
		if event.pressed:
			map_canvas.dragging=false
			map_canvas.reset_view()
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo:return
		if event.is_action_pressed("town_map"):town_requested.emit()
		elif event.is_action_pressed("world_map") or event.is_action_pressed("ui_cancel"):close()
		elif event.keycode in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]:map_canvas.zoom_at(map_canvas.size*0.5,1.25)
		elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]:map_canvas.zoom_at(map_canvas.size*0.5,0.8)
		elif event.keycode==KEY_HOME:map_canvas.reset_view()
		elif event.keycode==KEY_LEFT:map_canvas.pan_by(Vector2(35,0))
		elif event.keycode==KEY_RIGHT:map_canvas.pan_by(Vector2(-35,0))
		elif event.keycode==KEY_UP:map_canvas.pan_by(Vector2(0,35))
		elif event.keycode==KEY_DOWN:map_canvas.pan_by(Vector2(0,-35))

func select_city(id: String) -> void:
	if RailMap.city(id).is_empty():return
	selected_kind="city"
	selected_id=id
	RailMap.selected_city_id=id
	route_mode=RailMap.candidate_mode if id==RailMap.candidate_destination_id else "shortest"
	refresh()

func select_route(id: String) -> void:
	if RailMap.route(id).is_empty():return
	selected_kind="route"
	selected_id=id
	refresh()

func select_landmark(id: String) -> void:
	selected_kind="landmark"
	selected_id=id
	refresh()

func mark_candidate() -> void:
	if selected_kind!="city":return
	if RailMap.set_candidate(selected_id,route_mode):refresh()

func refresh_candidate() -> void:
	var target: Dictionary=RailMap.city(RailMap.candidate_destination_id)
	candidate_label.text="候选：未标记" if target.is_empty() else "候选："+target.name
	clear_button.disabled=target.is_empty()

func refresh() -> void:
	location_label.text="当前位置  "+RailMap.city(RailMap.current_city_id).get("name","未知")
	for i in RailMap.cities.size():
		var c: Dictionary=RailMap.cities[i]
		selector.set_item_text(i,c.name+("（当前位置）" if c.id==RailMap.current_city_id else ""))
		if c.id==selected_id:selector.select(i)
	map_canvas.selected_city=""
	map_canvas.selected_route=""
	map_canvas.selected_landmark=""
	map_canvas.highlighted=[]
	current_plan={}
	direct_button.hide()
	bypass_button.hide()
	candidate_button.disabled=true
	plan_caption.text="预览路线"
	if selected_kind=="city":
		var c: Dictionary=RailMap.city(selected_id)
		if c.is_empty():return
		map_canvas.selected_city=c.id
		title_label.text=c.name
		meta_label.text="%s · %d 人" % [c.category,int(c.population)]
		detail_label.text=c.industry+"\n"+c.description
		if c.id==RailMap.current_city_id:
			plan_label.text="当前所在地。点击其他城市，查看沿铁路的行程。"
		else:
			current_plan=RailMap.find_plan(RailMap.current_city_id,c.id,route_mode)
			if current_plan.is_empty():plan_label.text="无可用铁路路径。"
			else:
				map_canvas.highlighted=current_plan.routes
				var time_text: String="用时待定" if current_plan.days==null else "约 %d 天"%int(current_plan.days)
				var names: String=RailMap.plan_names(current_plan)
				plan_label.text="%d 公里 · %s\n%s" % [int(current_plan.km),time_text,names]
				candidate_button.disabled=false
				if RailMap.current_city_id=="redwheat" and c.id=="north_torch":
					direct_button.show()
					bypass_button.show()
					direct_button.text="● 北线直达" if route_mode=="shortest" else "北线直达"
					bypass_button.text="● 东侧绕行" if route_mode=="east_bypass" else "东侧绕行"
		candidate_button.text="标记候选目的地"
		if not current_plan.is_empty() and selected_id==RailMap.candidate_destination_id and route_mode==RailMap.candidate_mode:
			candidate_button.text="已标记此方案"
			candidate_button.disabled=true
	elif selected_kind=="route":
		var edge: Dictionary=RailMap.route(selected_id)
		map_canvas.selected_route=edge.id
		map_canvas.highlighted=[edge.id]
		title_label.text=RailMap.city(edge.from).name+"—"+RailMap.city(edge.to).name
		title_label.add_theme_font_size_override("font_size",14)
		meta_label.text="%s · %d 公里" % [edge.category,int(edge.km)]
		detail_label.text=edge.description
		plan_caption.text="区间信息"
		plan_label.text="用时待定" if edge.days==null else "区间预计 %d 天"%int(edge.days)
		candidate_button.text="选择城市后可标记"
	else:
		for l in RailMap.landmarks:
			if l.id==selected_id:
				title_label.text=l.name
				meta_label.text="北线 · 途经岗哨"
				detail_label.text=l.description
				plan_caption.text="岗哨信息"
				plan_label.text="当前位置仍为红穗城，只有城市可标记为候选目的地。"
				map_canvas.selected_landmark=l.id
				map_canvas.highlighted=[l.route]
		candidate_button.text="岗哨暂不可设为终点"
	title_label.add_theme_font_size_override("font_size",14 if selected_kind=="route" else 17)
	refresh_candidate()
	map_canvas.queue_redraw()

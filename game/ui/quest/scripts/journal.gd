extends CanvasLayer
signal opened
signal closed
const INK := Color("241F1C")
const GOLD := Color("E5BB72")
const RED := Color("923629")
const MUTED := Color("6B5848")
const ART := "res://game/ui/quest/art/"
var active := false
var root_ui := Control.new()
var pages: Control
var tracker := Label.new()
var shortcut := Label.new()
var note := Label.new()
var selection_scroll := 0
var detail_page := 0
var previous_pause := false
var note_time := 0.0
var page_tween: Tween
var font := SystemFont.new()
var heading_font := SystemFont.new()

func _ready():
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	font.font_weight = 500
	heading_font.font_names = font.font_names
	heading_font.font_weight = 800
	place(self,tracker,Rect2(432,52,200,46))
	place(self,shortcut,Rect2(539,32,94,18))
	shortcut.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shortcut.add_theme_font_override("font",font)
	shortcut.add_theme_font_size_override("font_size",12)
	shortcut.add_theme_color_override("font_color",GOLD)
	shortcut.add_theme_color_override("font_outline_color",Color("151820"))
	shortcut.add_theme_constant_override("outline_size",3)
	tracker.add_theme_font_override("font",font)
	tracker.add_theme_font_size_override("font_size",12)
	tracker.add_theme_color_override("font_color",GOLD)
	tracker.add_theme_color_override("font_outline_color",Color("151820"))
	tracker.add_theme_constant_override("outline_size",3)
	tracker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(self,note,Rect2(160,90,320,32))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_override("font",font)
	note.add_theme_font_size_override("font_size",13)
	note.add_theme_color_override("font_color",GOLD)
	note.add_theme_color_override("font_outline_color",Color("151820"))
	note.add_theme_constant_override("outline_size",3)
	note.hide()
	place(self,root_ui,Rect2(0,0,640,360))
	root_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ui.hide()
	QuestLog.changed.connect(refresh_tracker)
	refresh_tracker()

func place(parent: Node, item: Control, rect: Rect2) -> Control:
	parent.add_child(item)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.position = rect.position
	item.size = rect.size
	return item

func tex(parent: Node, name_: String, rect: Rect2, fit := false, region := Rect2()) -> TextureRect:
	var t := TextureRect.new()
	var source: Texture2D = load(ART + name_ + ".png")
	if region.size != Vector2.ZERO:
		var atlas := AtlasTexture.new()
		atlas.atlas = source
		atlas.region = region
		t.texture = atlas
	else: t.texture = source
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	place(parent,t,rect)
	return t

func box(parent: Node, rect: Rect2, color: Color, border := Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0 else 0)
	s.anti_aliasing = false
	p.add_theme_stylebox_override("panel",s)
	place(parent,p,rect)
	return p

func text_at(parent: Node, value: String, rect: Rect2, px: int, color := INK, centered := false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_override("font",heading_font if px>=14 else font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(parent,l,rect)
	return l

func hit(parent: Node, rect: Rect2, tip: String, callback: Callable):
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = tip
	for mode in ["normal","hover","pressed","focus","disabled"]: btn.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	place(parent,btn,rect)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.pressed.connect(callback)

func line(parent: Node, x: float, y: float, w: float, h: float, c: Color):
	var item := ColorRect.new()
	item.color = c
	place(parent,item,Rect2(x,y,w,h))

func binding(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey: return OS.get_keycode_string(e.keycode if e.keycode else e.physical_keycode)
	return "?"

func refresh_tracker():
	shortcut.text = "["+binding("quest_journal")+"] 任务档案"
	shortcut.visible = not active
	var id: String = QuestLog.tracked
	tracker.visible = not active and not id.is_empty() and not QuestLog.current_target(id).is_empty()
	if tracker.visible:
		var d: Dictionary = QuestLog.definition(id)
		tracker.text = "◆ "+d.title+"\n"+QuestLog.current_target(id)

func announce(message: String):
	note.text = message
	note_time = 3.2
	note.visible = not active

func _process(delta):
	if note_time > 0 and not active and not get_tree().paused:
		note_time -= delta
		if note_time <= 0: note.hide()

func open():
	if active: return
	active = true
	previous_pause = get_tree().paused
	opened.emit()
	get_tree().paused = true
	tracker.hide()
	shortcut.hide()
	note.hide()
	root_ui.show()
	detail_page = default_page()
	ensure_visible()
	rebuild()

func close():
	if not active: return
	active = false
	root_ui.hide()
	get_tree().paused = previous_pause
	closed.emit()
	refresh_tracker()
	note.visible = note_time > 0

func ensure_visible():
	var list: Array = QuestLog.entries()
	for i in list.size():
		if list[i].id == QuestLog.selected:
			if i < selection_scroll: selection_scroll = i
			elif i > selection_scroll + 2: selection_scroll = i - 2
	selection_scroll = clampi(selection_scroll,0,maxi(0,list.size()-3))

func choose(id: String):
	if QuestLog.selected == id: return
	QuestLog.select(id)
	detail_page = default_page()
	ensure_visible()
	rebuild(true)

func choose_offset(offset: int):
	var list: Array = QuestLog.entries()
	if list.is_empty(): return
	var i := 0
	for n in list.size():
		if list[n].id == QuestLog.selected: i = n
	choose(list[clampi(i+offset,0,list.size()-1)].id)

func primary():
	var id: String = QuestLog.selected
	if QuestLog.status(id) == "available":
		QuestLog.accept(id)
	elif QuestLog.status(id) in ["active","ready"]:
		QuestLog.toggle_track(id)
	rebuild()

func _input(event):
	if not active: return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo: return
		if event.is_action_pressed("quest_journal") or event.is_action_pressed("ui_cancel"): close()
		elif event.is_action_pressed("quest_track"): primary()
		elif event.keycode == KEY_UP: choose_offset(-1)
		elif event.keycode == KEY_DOWN: choose_offset(1)
		elif event.keycode == KEY_PAGEUP: flip(-1)
		elif event.keycode == KEY_PAGEDOWN: flip(1)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		if event.position.x < 231: choose_offset(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		else: flip(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)

func default_page() -> int:
	var data: Dictionary = QuestLog.definition(QuestLog.selected)
	if data.is_empty(): return 0
	return mini(maxi(0,data.objectives.size()-1),QuestLog.progress(data.id))/3

func description_lines(data: Dictionary) -> Array[String]:
	var value: String = ("委托人："+data.giver+"   " if data.title.length()>5 else "") + data.description
	var result: Array[String] = []
	for paragraph in value.split("\n"):
		var rest := paragraph
		while not rest.is_empty():
			var n := 1
			while n < rest.length() and font.get_string_size(rest.left(n+1),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x <= 298: n += 1
			if n < rest.length():
				while n>1 and "，。！？、；：）》".contains(rest[n]): n -= 1
			result.append(rest.left(n))
			rest = rest.substr(n)
	return result

func get_pages(data: Dictionary) -> int:
	return maxi(1,maxi(ceili(description_lines(data).size()/2.0),maxi(ceili(data.objectives.size()/3.0),ceili(data.rewards.size()/2.0))))

func flip(direction: int):
	var data: Dictionary = QuestLog.definition(QuestLog.selected)
	if data.is_empty() or not QuestLog.offered: return
	detail_page = clampi(detail_page+direction,0,get_pages(data)-1)
	rebuild(true)

func rebuild(animated := false):
	if page_tween: page_tween.kill()
	for child in root_ui.get_children():
		root_ui.remove_child(child)
		child.queue_free()
	box(root_ui,Rect2(0,0,640,360),Color(0,0,0,0.28))
	# Two canvas sections keep the spine and left pocket aligned to the approved concept.
	tex(root_ui,"folder",Rect2(64,18,181,268),false,Rect2(0,0,244,318))
	tex(root_ui,"folder",Rect2(64,286,181,58),false,Rect2(0,318,244,122))
	tex(root_ui,"folder",Rect2(245,18,331,326),false,Rect2(250,0,344,440))
	tex(root_ui,"folder",Rect2(245,344,33,11),false,Rect2(244,440,36,61))
	tex(root_ui,"rail_badge",Rect2(101,32,92,41),true)
	text_at(root_ui,"任务档案",Rect2(78,75,143,28),21,GOLD,true)
	line(root_ui,86,105,128,1,Color("B58A50"))
	tex(root_ui,"photo_train",Rect2(85,237,129,86),false)
	tex(root_ui,"pocket_overlay",Rect2(64,286,181,58),false,Rect2(0,318,244,122))
	var list: Array = QuestLog.entries()
	for i in mini(3,list.size()-selection_scroll):
		var data: Dictionary = list[i+selection_scroll]
		var y := 114+i*41
		var chosen: bool = data.id == QuestLog.selected
		tex(root_ui,"index_selected" if chosen else "index_plain",Rect2(80,y,142,36))
		tex(root_ui,data.category,Rect2(94,y+10,15,16),true)
		var item := text_at(root_ui,data.title,Rect2(112,y+2,85,24),13)
		item.add_theme_font_override("font",heading_font)
		item.tooltip_text = data.title
		var status: String = QuestLog.status(data.id)
		var tag: String = {"available":"待接","active":"进行中","ready":"待交付","closed":"结案"}.get(status,"")
		if QuestLog.tracked == data.id: text_at(root_ui,"◆",Rect2(192,y+21,14,13),10,RED,true)
		text_at(root_ui,tag,Rect2(112,y+22,86,11),9,RED if status == "ready" or QuestLog.tracked == data.id else MUTED)
		hit(root_ui,Rect2(80,y,142,36),data.title,choose.bind(data.id))
	if list.size()>3: text_at(root_ui,"%d–%d / %d" % [selection_scroll+1,mini(selection_scroll+3,list.size()),list.size()],Rect2(84,231,131,10),9,GOLD,true)
	text_at(root_ui,"联邦币 %d   配给券 %d" % [QuestLog.wallet.coins,QuestLog.wallet.ration],Rect2(84,320,132,14),11,GOLD,true)
	pages = Control.new()
	place(root_ui,pages,Rect2(0,0,640,360))
	tex(pages,"dispatch",Rect2(241,29,324,273))
	if list.is_empty():
		text_at(pages,"暂无委托",Rect2(254,52,290,30),22,INK,true)
		text_at(pages,"前往军团长办公室，与雷蒙交谈。",Rect2(252,106,300,48),13,MUTED,true)
	else:
		var data: Dictionary = QuestLog.definition(QuestLog.selected)
		if data.is_empty(): data = list[0]
		draw_detail(data)
	tex(root_ui,"clip",Rect2(396,17,16,32),true)
	# Rings sit in front of the loose paper edge.
	tex(root_ui,"rings_overlay",Rect2(216,18,34,268))
	var state: String = QuestLog.status(QuestLog.selected)
	if state in ["available","active","ready"]:
		var title := "接取委托" if state == "available" else ("取消追踪" if QuestLog.tracked == QuestLog.selected else "追踪任务")
		hotkey(Rect2(347,309,106,23),"["+binding("quest_track")+"] "+title,GOLD,primary)
	hotkey(Rect2(463,309,90,23),"[Esc] 关闭",Color("F2E2C4"),close)
	if animated:
		pages.modulate.a = 0.72
		page_tween = create_tween()
		page_tween.tween_property(pages,"modulate:a",1.0,0.16)

func hotkey(rect: Rect2, value: String, color: Color, callback: Callable):
	box(root_ui,rect,Color("20231DDD"),color)
	text_at(root_ui,value,rect,12,color,true)
	hit(root_ui,rect,value,callback)

func section(value: String,y: int,width: int):
	tex(pages,"section",Rect2(252,y,width,18))
	text_at(pages,value,Rect2(257,y,width-10,18),14)

func draw_detail(data: Dictionary):
	var state: String = QuestLog.status(data.id)
	var long_title: bool = data.title.length()>5
	var title := text_at(pages,data.title,Rect2(254,41,222 if long_title else 124,31),22)
	if long_title: title.add_theme_font_size_override("font_size",18)
	else:
		line(pages,377,48,1,19,MUTED)
		text_at(pages,"委托人  "+data.giver,Rect2(383,47,94,21),12)
	if state == "closed": tex(pages,"closed",Rect2(482,39,72,34),true)
	elif data.urgent: tex(pages,"urgent",Rect2(482,39,72,34),true)
	line(pages,254,75,298,1,INK)
	line(pages,254,78,298,1,MUTED)
	var lines := description_lines(data)
	var desc_page := mini(detail_page,maxi(0,ceili(lines.size()/2.0)-1))
	for i in mini(2,lines.size()-desc_page*2):
		text_at(pages,lines[desc_page*2+i],Rect2(254,82+i*18,298,19),13)
	var with_map: bool = not data.get("map","").is_empty()
	section("任务目标",128,83)
	line(pages,335,136,217,1,MUTED)
	if with_map:
		tex(pages,data.map,Rect2(396,144,157,91),false)
		if data.map == "map_blank" and data.has("pin"):
			var loc: Vector2 = Vector2(396,144)+data.pin*Vector2(157,91)
			tex(pages,"pin",Rect2(loc.x-3,loc.y-20,15,20),true)
	var offset := detail_page*3
	for i in 3:
		var n := offset+i
		if n>=data.objectives.size(): break
		var y := 152+i*25
		var completed: bool = QuestLog.progress(data.id)>n
		var current: bool = state=="active" and QuestLog.progress(data.id)==n
		box(pages,Rect2(257,y+4,11,11),Color.TRANSPARENT,MUTED)
		if completed:
			var tick := Line2D.new()
			tick.points = PackedVector2Array([Vector2(258,y+8),Vector2(262,y+12),Vector2(270,y+2)])
			tick.width = 2.4
			tick.default_color = MUTED
			pages.add_child(tick)
		var value: String = data.objectives[n][0]
		var width := 123 if with_map else 278
		var item := text_at(pages,value,Rect2(274,y,width-3,20),13,MUTED if completed else INK)
		var measure := minf(width-4,font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x)
		if completed: line(pages,274,y+10,measure,1,MUTED)
		elif current: line(pages,274,y+19,measure,2,RED)
		line(pages,256,y+23,134 if with_map else 294,1,Color(0.40,0.33,0.23,0.35))
	if state == "ready": text_at(pages,"待交付：返回雷蒙处",Rect2(254,224,141,12),10,RED)
	if state == "closed": text_at(pages,"已交付 · 报酬已领取",Rect2(254,224,141,12),10,MUTED)
	section("报酬",236,62)
	line(pages,314,244,238,1,MUTED)
	var start := detail_page*2
	if data.rewards.is_empty(): text_at(pages,"无额外报酬",Rect2(254,258,294,30),13)
	for i in mini(2,maxi(0,data.rewards.size()-start)):
		var reward = data.rewards[start+i]
		var x := 254+i*149
		tex(pages,reward[0],Rect2(x,254,51,36),true)
		text_at(pages,"%d %s" % [reward[1],reward[2]],Rect2(x+54,254,95,36),14)
		if i==0 and data.rewards.size()>start+1: line(pages,401,254,1,35,MUTED)
	if get_pages(data)>1:
		text_at(pages,"%d / %d" % [detail_page+1,get_pages(data)],Rect2(484,288,42,12),9,MUTED,true)
		text_at(pages,"‹",Rect2(468,286,16,14),13,INK,true)
		text_at(pages,"›",Rect2(526,286,16,14),13,INK,true)
		hit(pages,Rect2(464,284,20,18),"上一页",flip.bind(-1))
		hit(pages,Rect2(526,284,20,18),"下一页",flip.bind(1))

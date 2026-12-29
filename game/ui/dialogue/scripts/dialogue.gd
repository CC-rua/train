extends CanvasLayer

signal closed
var ambient := Control.new()
var panel := Control.new()
var prompt := Control.new()
var portrait := TextureRect.new()
var speaker: Label
var role: Label
var divider: ColorRect
var cap: NinePatchRect
var key: Label
var body := []
var subtitles := []
var queue := []
var fade: Tween
var active := false
var pages := []
var count := 0
var shown := 0.0

func place(parent: Node, node: Control, rect: Rect2) -> Control:
	parent.add_child(node)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = rect.position
	node.size = rect.size
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return node

func label(parent, rect, px, color="F4ECDD") -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(color))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	place(parent,l,rect)
	return l

func patch(parent,rect,tex,margin) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = tex
	for side in 4: p.set_patch_margin(side,margin)
	place(parent,p,rect)
	return p

func _ready():
	layer = 9
	ambient.name = "AmbientSubtitle"
	panel.name = "NpcDialogue"
	place(self,ambient,Rect2(0,0,640,360)).hide()
	place(self,panel,Rect2(0,0,640,360)).hide()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color("10131b00"),Color("10131b8c")])
	g.fill_to = Vector2.DOWN
	var shade := TextureRect.new()
	shade.texture = g
	place(ambient,shade,Rect2(0,292,640,68))
	for i in 2:
		var l := label(ambient,Rect2(40,298+i*23,560,23),16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("outline_size",1)
		l.add_theme_color_override("font_outline_color",Color("10131B"))
		subtitles.append(l)
	patch(panel,Rect2(12,240,616,112),preload("res://game/ui/dialogue/art/dialogue_panel.png"),10)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var box := Panel.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("242733")
	bg.set_corner_radius_all(7)
	bg.anti_aliasing = false
	box.add_theme_stylebox_override("panel",bg)
	box.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	place(panel,box,Rect2(20,248,96,96))
	place(box,portrait,Rect2(0,0,96,96))
	var frame := TextureRect.new()
	frame.texture = preload("res://game/ui/dialogue/art/portrait_frame.png")
	place(panel,frame,Rect2(20,248,96,96))
	speaker = label(panel,Rect2(128,248,486,24),18,"E8C17B")
	speaker.add_theme_constant_override("outline_size",1)
	speaker.add_theme_color_override("font_outline_color",Color("E8C17B"))
	divider = place(panel,ColorRect.new(),Rect2(0,252,1,16))
	divider.color = Color("BCB5AD")
	role = label(panel,Rect2(0,250,300,24),12,"BCB5AD")
	role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(panel,ColorRect.new(),Rect2(128,273,486,1)).color = Color("806D55")
	for i in 3: body.append(label(panel,Rect2(128,278+i*22,440,22),16))
	place(panel,prompt,Rect2(0,0,640,360))
	cap = patch(prompt,Rect2(576,324,22,20),preload("res://game/ui/dialogue/art/keycap_blank.png"),4)
	key = label(cap,Rect2(0,0,22,20),12)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var arrow := TextureRect.new()
	arrow.texture = preload("res://game/ui/dialogue/art/continue_down.png")
	place(prompt,arrow,Rect2(604,331,10,6))

func width(l: Label, s: String) -> int:
	return ceili(l.get_theme_font("font").get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x)

func wrap_lines(l: Label, s: String) -> Array:
	var lines := []
	for paragraph in s.split("\n"):
		var rest := paragraph.strip_edges()
		while not rest.is_empty():
			var n := 1
			while n < rest.length() and width(l,rest.left(n+1)) <= l.size.x: n += 1
			if n < rest.length():
				while n>1 and ("，。！？、；：”’）》…,.!?".contains(rest[n]) or "“‘（《".contains(rest[n-1])): n -= 1
			lines.append(rest.left(n))
			rest = rest.substr(n).strip_edges()
	return lines

func say(data: Dictionary):
	if active: return
	var lines := wrap_lines(subtitles[0],data.text)
	for i in range(0,lines.size(),2):
		queue.append([lines.slice(i,i+2),clampf(data.get("duration",3.2),2.5,5)])
	if not ambient.visible: next_subtitle()

func next_subtitle():
	ambient.hide()
	if queue.is_empty(): return
	var entry = queue.pop_front()
	var lines = entry[0]
	subtitles[0].position.y = 318 if lines.size()==1 else 298
	subtitles[0].size.y = 26 if lines.size()==1 else 23
	subtitles[0].text = lines[0]
	subtitles[1].text = lines[1] if lines.size()>1 else ""
	ambient.modulate.a = 0
	ambient.show()
	fade = create_tween()
	fade.tween_property(ambient,"modulate:a",1.0,0.15)
	fade.tween_interval(entry[1])
	fade.tween_property(ambient,"modulate:a",0.0,0.25)
	fade.tween_callback(next_subtitle)

func binding() -> String:
	for event in InputMap.action_get_events("interact"):
		if event is InputEventKey:
			return OS.get_keycode_string(event.keycode if event.keycode else event.physical_keycode)
	return "左键"

func start(entries: Array):
	if active: return
	key.text = binding()
	cap.size.x = clampi(width(key,key.text)+10,22,220)
	cap.position.x = 598-cap.size.x
	key.size.x = cap.size.x
	for l in body: l.size.x = cap.position.x-136
	for data in entries:
		var lines := wrap_lines(body[0],data.text)
		for i in range(0,lines.size(),3): pages.append([data,lines.slice(i,i+3)])
	if pages.is_empty(): return
	queue.clear()
	if fade: fade.kill()
	ambient.hide()
	active = true
	panel.modulate.a = 0
	panel.show()
	create_tween().tween_property(panel,"modulate:a",1.0,0.12)
	advance()

func advance():
	if pages.is_empty():
		active = false
		panel.hide()
		closed.emit()
		return
	var page = pages.pop_front()
	var data = page[0]
	var path = "res://game/ui/dialogue/art/%s_" % data.speaker_id
	var file = path+data.get("expression","neutral")+".png"
	portrait.texture = load(file if ResourceLoader.exists(file) else path+"neutral.png")
	speaker.text = data.display_name
	divider.position.x = 140+width(speaker,speaker.text)
	role.position.x = divider.position.x+13
	role.size.x = maxf(0,614-role.position.x)
	role.text = data.get("title","")
	role.visible = not role.text.is_empty() and role.size.x>=24
	divider.visible = role.visible
	count = 0
	for i in 3:
		body[i].text = page[1][i] if i<page[1].size() else ""
		count += body[i].text.length()
	reveal(0)

func reveal(amount: float):
	shown = minf(amount,count)
	var left := int(shown)
	for l in body:
		l.visible_characters = maxi(0,left)
		left -= l.text.length()
	prompt.visible = shown>=count

func _process(delta):
	if active and shown<count: reveal(shown+delta*24)

func _input(event):
	if not active: return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed):
		if shown<count: reveal(count)
		else: advance()
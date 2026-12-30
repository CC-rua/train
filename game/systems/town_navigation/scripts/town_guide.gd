extends Node
## Redwheat's actual scene location, street landmark, and separate planned topology.
signal changed
const DATA := "res://game/systems/town_navigation/data/redwheat.json"
const STREET_SCENE := "res://game/world/redwheat/scenes/redwheat_street.tscn"
const OFFICE_SCENE := "res://game/world/redwheat/scenes/raymond_office.tscn"
const RATION_SCENE := "res://game/world/redwheat/scenes/ration_courtyard.tscn"
var places: Array = []
var edges: Array = []
var scene_id := ""
var local_poi := ""
var live_target := ""
var preview_target := "yard"
var live_blocked: Dictionary = {}
var preview_blocked: Dictionary = {}
var estate_permit := false

func _ready():
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		push_error("Town map layout could not be loaded")
		return
	places=data.nodes
	edges=data.edges
	get_tree().scene_changed.connect(sync_scene)

func sync_scene():
	var room:=get_tree().current_scene
	enter_scene(room.scene_file_path if room else "")

func enter_scene(path: String):
	var next: String=""
	if path==STREET_SCENE: next="street"
	elif path==OFFICE_SCENE: next="office"
	elif path==RATION_SCENE: next="ration"
	if scene_id!=next or not local_poi.is_empty():
		scene_id=next
		local_poi=""
		changed.emit()

func update_street_poi(near_ration: bool):
	if scene_id!="street":return
	var next: String="ration_entrance" if near_ration else ""
	if next==local_poi:return
	local_poi=next
	changed.emit()

func current() -> String:
	return scene_id

func place(id: String) -> Dictionary:
	for data in places:
		if data.id==id:return data
	return {}

func edge_between(a: String,b: String) -> Dictionary:
	for e in edges:
		if (e.from==a and e.to==b) or (e.bidirectional and e.from==b and e.to==a):
			return e
	return {}

func anchor(id: String) -> Vector2:
	var d:=place(id)
	if d.is_empty():return Vector2.ZERO
	return Vector2(d.anchor[0],d.anchor[1])

func set_target(id: String,planning: bool=false):
	if not id.is_empty() and place(id).is_empty():return
	if planning:preview_target=id
	else:live_target=id
	changed.emit()

func target(planning: bool=false) -> String:
	return preview_target if planning else live_target

func edge_open(e: Dictionary,planning: bool=false) -> bool:
	if e.is_empty():return false
	if live_blocked.get(e.id,false):return false
	if planning and preview_blocked.get(e.id,false):return false
	if e.permission!=null and not estate_permit:return false
	return planning or e.status in ["existing","street_poi"]

func neighbors(id: String,planning: bool=false) -> Array[String]:
	var result: Array[String]=[]
	for e in edges:
		if not edge_open(e,planning):continue
		if e.from==id:result.append(e.to)
		elif e.bidirectional and e.to==id:result.append(e.from)
	return result

func find_route(origin: String,destination: String,planning: bool=false) -> Array[String]:
	if place(origin).is_empty() or place(destination).is_empty():return []
	if origin==destination:return [origin]
	var queue: Array[String]=[origin]
	var visited: Dictionary={origin:""}
	while not queue.is_empty():
		var node: String=queue.pop_front()
		for candidate in neighbors(node,planning):
			if visited.has(candidate):continue
			visited[candidate]=node
			if candidate==destination:
				var result: Array[String]=[destination]
				var cursor: String=destination
				while cursor!=origin:
					cursor=visited[cursor]
					result.push_front(cursor)
				return result
			queue.append(candidate)
	return []

func route(planning: bool=false) -> Array[String]:
	return find_route(current(),target(planning),planning)

func set_blocked(edge_id: String,blocked: bool,planning: bool=false):
	var states: Dictionary=preview_blocked if planning else live_blocked
	if blocked:states[edge_id]=true
	else:states.erase(edge_id)
	changed.emit()

func describe_location() -> String:
	if scene_id.is_empty():return "位置待确认"
	if local_poi=="ration_entrance":return "红穗雪街 · 配给站入口"
	return str(place(scene_id).get("name","位置待确认"))

func unavailable_reason(id: String,planning: bool=false) -> String:
	if scene_id.is_empty():return "当前位置待确认"
	if id=="manor" and not estate_permit:return "需庄园通行许可"
	if not planning and place(id).get("status","") in ["规划","许可"]:return "规划中，暂未开放"
	return "当前通路不可达"

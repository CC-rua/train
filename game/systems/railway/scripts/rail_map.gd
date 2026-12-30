extends Node
## Railway geography from the approved design, independent of train simulation.
signal candidate_changed(plan: Dictionary)
signal location_changed(city_id: String)
const DATA_PATH := "res://game/systems/railway/data/basin.json"
const DEFAULT_CITY := "redwheat"
const NORTH_ROUTE := "r0"
var cities: Array = []
var routes: Array = []
var landmarks: Array = []
var current_city_id := DEFAULT_CITY
var selected_city_id := DEFAULT_CITY
var candidate_destination_id := ""
var candidate_mode := "shortest"

func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not data is Dictionary:
		push_error("Rail map data could not be loaded")
		return
	cities = data.cities
	routes = data.routes
	landmarks = data.landmarks

func city(id: String) -> Dictionary:
	for item in cities:
		if item.id == id: return item
	return {}

func route(id: String) -> Dictionary:
	for item in routes:
		if item.id == id: return item
	return {}

func point(item: Dictionary) -> Vector2:
	return Vector2(float(item.x), float(item.y))

func set_current_city(id: String) -> bool:
	if city(id).is_empty(): return false
	if id == current_city_id: return true
	current_city_id = id
	if candidate_destination_id == id: clear_candidate()
	else: candidate_changed.emit(candidate_plan())
	location_changed.emit(id)
	return true

func set_candidate(id: String, mode := "shortest") -> bool:
	if id == current_city_id or city(id).is_empty(): return false
	var plan := find_plan(current_city_id,id,mode)
	if plan.is_empty(): return false
	candidate_destination_id = id
	candidate_mode = mode
	candidate_changed.emit(plan)
	return true

func clear_candidate() -> void:
	candidate_destination_id = ""
	candidate_mode = "shortest"
	candidate_changed.emit({})

func candidate_plan() -> Dictionary:
	if candidate_destination_id.is_empty(): return {}
	return find_plan(current_city_id,candidate_destination_id,candidate_mode)

func find_plan(origin: String, destination: String, mode := "shortest") -> Dictionary:
	if city(origin).is_empty() or city(destination).is_empty() or origin == destination: return {}
	if mode not in ["shortest","east_bypass"]: return {}
	var distance: Dictionary = {}
	var previous: Dictionary = {}
	var remaining: Array[String] = []
	for item in cities:
		distance[item.id] = 1000000
		remaining.append(item.id)
	distance[origin] = 0
	while not remaining.is_empty():
		var closest := remaining[0]
		for id in remaining:
			if int(distance[id]) < int(distance[closest]): closest = id
		remaining.erase(closest)
		if closest == destination: break
		if int(distance[closest]) == 1000000: break
		for edge in routes:
			if mode == "east_bypass" and edge.id == NORTH_ROUTE: continue
			var other := ""
			if edge.from == closest: other = edge.to
			elif edge.to == closest: other = edge.from
			if other.is_empty() or other not in remaining: continue
			var next_distance := int(distance[closest]) + int(edge.km)
			if next_distance < int(distance[other]):
				distance[other] = next_distance
				previous[other] = {"city":closest,"route":edge.id}
	if not previous.has(destination): return {}
	var city_path: Array[String] = [destination]
	var route_path: Array[String] = []
	var cursor := destination
	var known_days := true
	var days := 0
	while cursor != origin:
		var step: Dictionary = previous[cursor]
		route_path.push_front(step.route)
		cursor = step.city
		city_path.push_front(cursor)
		var edge: Dictionary = route(step.route)
		if edge.days == null: known_days = false
		else: days += int(edge.days)
	return {"origin":origin,"destination":destination,"mode":mode,
		"cities":city_path,"routes":route_path,"km":int(distance[destination]),
		"days":days if known_days else null}

func plan_names(plan: Dictionary) -> String:
	var names: Array[String] = []
	for id in plan.get("cities",[]): names.append(city(id).name)
	return " → ".join(names)

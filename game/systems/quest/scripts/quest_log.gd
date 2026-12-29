extends Node
## Data-driven quest state. World interactions emit objective event IDs.
signal changed
const SAVE := "user://quest_log_v1.cfg"
const DEFINITIONS := [
	{"id":"north", "title":"北线失联", "category":"star", "giver":"雷蒙", "urgent":true,
	"description":"北线巡逻车逾时未归。\n前往三号岗哨，查明失联原因。", "map":"map_north",
	"objectives":[["与雷蒙交谈","briefing"],["抵达三号岗哨","north_arrival"],["搜寻幸存者","north_search"]],
	"rewards":[["coins",80,"联邦币"],["ration",2,"配给券"]]},
	{"id":"grain", "title":"迟到的粮车", "category":"grain", "giver":"雷蒙", "urgent":false,
	"description":"粮车延迟抵达，配给站急需货单。\n前往配给站核对库存，再返回汇报。", "map":"map_blank", "pin":Vector2(0.65,0.62),
	"objectives":[["与雷蒙交谈","briefing"],["核对配给站货单","grain_check"]],
	"rewards":[["coins",40,"联邦币"],["ration",1,"配给券"]]},
	{"id":"boiler", "title":"锅炉检修", "category":"wrench", "giver":"雷蒙", "urgent":false,
	"description":"驻地供暖设备需要例行检查。\n检查街道的供暖管线，记录情况。", "map":"",
	"objectives":[["与雷蒙交谈","briefing"],["检查供暖管线","boiler_check"]],
	"rewards":[["coins",30,"联邦币"]]}
]
var offered := false
var states: Dictionary = {}
var selected := ""
var tracked := ""
var wallet := {"coins":0,"ration":0}
var test_mode := false

func _ready():
	test_mode = OS.get_cmdline_user_args().has("--quest-test") or DisplayServer.get_name() == "headless"
	if not test_mode: restore()

func definition(id: String) -> Dictionary:
	for data in DEFINITIONS:
		if data.id == id: return data
	return {}

func entries() -> Array:
	return DEFINITIONS if offered else []

func status(id: String) -> String:
	if not offered or definition(id).is_empty(): return "locked"
	return states.get(id, {}).get("status","available")

func progress(id: String) -> int:
	return int(states.get(id, {}).get("step",0))

func offer():
	if offered: return
	offered = true
	selected = "north"
	notify()

func accept(id: String) -> bool:
	if status(id) != "available": return false
	states[id] = {"status":"active","step":0}
	tracked = id
	# First objective is the conversation that made the commission available.
	advance(id,"briefing")
	return true

func advance(id: String, event: String) -> bool:
	if status(id) != "active": return false
	var objectives: Array = definition(id).objectives
	var i := progress(id)
	if i >= objectives.size() or objectives[i][1] != event: return false
	states[id].step = i + 1
	if i + 1 == objectives.size(): states[id].status = "ready"
	notify()
	return true

func report(event: String) -> bool:
	var did := false
	for data in DEFINITIONS:
		if advance(data.id,event): did = true
	return did

func deliver() -> Array:
	var delivered := []
	for data in DEFINITIONS:
		if status(data.id) != "ready": continue
		states[data.id].status = "closed"
		for reward in data.rewards:
			wallet[reward[0]] = int(wallet.get(reward[0],0)) + int(reward[1])
		delivered.append(data.title)
		if tracked == data.id: tracked = ""
	if not delivered.is_empty(): notify()
	return delivered

func toggle_track(id: String):
	if status(id) not in ["active","ready"]: return
	tracked = "" if tracked == id else id
	notify()

func select(id: String):
	if status(id) == "locked" or selected == id: return
	selected = id
	notify()

func current_target(id: String) -> String:
	if status(id) == "ready": return "返回雷蒙处交付"
	if status(id) != "active": return ""
	var d := definition(id)
	return d.objectives[progress(id)][0]

func current_event(id: String) -> String:
	if status(id) != "active": return ""
	return definition(id).objectives[progress(id)][1]

func notify():
	changed.emit()
	if not test_mode and save_to(SAVE) != OK: push_warning("Quest save failed")

func save_to(path: String) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("quests","offered",offered)
	cfg.set_value("quests","states",states)
	cfg.set_value("quests","selected",selected)
	cfg.set_value("quests","tracked",tracked)
	cfg.set_value("quests","wallet",wallet)
	return cfg.save(path)

func restore(path := SAVE):
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK: return
	states.clear()
	offered = cfg.get_value("quests","offered",false)
	var saved: Dictionary = cfg.get_value("quests","states",{})
	for data in DEFINITIONS:
		var record: Dictionary = saved.get(data.id,{})
		var s: String = record.get("status","")
		if s not in ["active","ready","closed"]: continue
		var step := clampi(int(record.get("step",0)),0,data.objectives.size())
		if s == "active" and step == data.objectives.size(): s = "ready"
		if s in ["ready","closed"]: step = data.objectives.size()
		states[data.id] = {"status":s,"step":step}
	selected = cfg.get_value("quests","selected","north")
	if definition(selected).is_empty(): selected = "north"
	tracked = cfg.get_value("quests","tracked","")
	if status(tracked) not in ["active","ready"]: tracked = ""
	var saved_wallet: Dictionary = cfg.get_value("quests","wallet",{})
	for key in wallet: wallet[key] = maxi(0,int(saved_wallet.get(key,0)))

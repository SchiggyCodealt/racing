class_name PausePage
extends UiPage
## pause_page.gd (v7.1.0): Esc (or Menu on the pad) in a race: it stands still, and this says what you can
## do: go on, start again, back to the last checkpoint, the settings, or leave. On the right are the keys
## that drive the car and how the race stands. Esc again goes on.
##   state   {number, text: the stamp; rows: [{id, text, codes: [key, pad], hint}]: what can be done;
##           facts: [rows of ui/kit/tower.gd]: how the race stands; pick: the row lit at first (its id)}
##   signal chosen(id)

signal chosen(id: String)

const ROW_H := 50.0
const LIST_W := 420.0
const TABLE_W := 470.0

var state: Dictionary = {}
var list: UiPickList
var hint_l: Label
var facts: UiTower
var stamp: UiStamp


func _init() -> void:
	super()
	name = "PausePage"
	var scrim := ColorRect.new()
	scrim.color = Color(UiStyle.BG_0, 0.74)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	UiStyle.place(stamp, [0, 0, 0, 0], [UiStyle.EDGE, 52, UiStyle.EDGE, 82]) # (as wide as it needs)
	add_child(stamp)
	var head := UiStyle.label("Paused", "display_bold", 96, UiStyle.TEXT, 0.0, true, false, false, 96)
	UiStyle.place(head, [0, 0, 0, 0], [UiStyle.EDGE - 3, 96, UiStyle.EDGE + 700, 192])
	add_child(head)
	list = UiPickList.new()
	list.commands = true
	list.row_h = ROW_H
	list.font_size = 23
	list.pad_x = 18.0
	list.chosen.connect(func(i: int) -> void: _choose(i))
	list.picked.connect(func(_i: int) -> void: _show_hint())
	UiStyle.place(list, [0, 0, 0, 0], [UiStyle.EDGE, 214, UiStyle.EDGE + LIST_W, 214])
	add_child(list)
	hint_l = body_text(LIST_W)
	add_child(hint_l)
	var right := UiStyle.vbox(20)
	UiStyle.place(right, [1, 0, 1, 0], [-UiStyle.EDGE - TABLE_W, 52, -UiStyle.EDGE, 52])
	facts = UiTower.new()
	facts.least_w = TABLE_W
	right.add_child(facts)
	var keys_ := UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [16, 12, 16, 8]))
	keys_.add_child(SettingsPage.keys_table("Keys", SettingsPage.DRIVING, TABLE_W - 32.0))
	right.add_child(keys_)
	add_child(right)
	add_stop(list)


func show_state(s: Dictionary) -> void:
	state = s
	stamp.number = String(s.get("number", ""))
	stamp.text = String(s.get("text", ""))
	facts.rows = s.get("facts", [])
	facts.visible = not facts.rows.is_empty()
	list.rows = (s.get("rows", []) as Array).map(func(r: Dictionary) -> Dictionary: return {"text": r.text, "codes": r.get("codes", []), "me": true})
	list.at = maxi(0, index_of(String(s.get("pick", ""))))
	hint_l.position = Vector2(UiStyle.EDGE, 214 + list.rows.size() * ROW_H + 16)
	hint_l.size.x = LIST_W
	at = list
	_show_hint()


## Where row `id` is (-1: it isn't there).
func index_of(id: String) -> int:
	var rows: Array = state.get("rows", [])
	for k in rows.size():
		if String(rows[k].id) == id:
			return k
	return -1


## The id of the lit row.
var picked: String:
	get:
		var rows: Array = state.get("rows", [])
		return String(rows[list.at].id) if list.at >= 0 and list.at < rows.size() else ""


func _show_hint() -> void:
	var rows: Array = state.get("rows", [])
	hint_l.text = String(rows[list.at].get("hint", "")) if list.at < rows.size() else ""


func _choose(i: int) -> void:
	var rows: Array = state.get("rows", [])
	if i < 0 or i >= rows.size():
		return
	UiSound.play("ui_confirm")
	chosen.emit(String(rows[i].id))


## Start again and to the last checkpoint keep their own keys here.
func keys(inp: Object) -> bool:
	for l: Array in [["restart", ["KeyR", "PadBack"]], ["resume", ["PadStart"]]]:
		if index_of(l[0]) >= 0 and inp.consume(l[1]):
			_choose(index_of(l[0]))
			return true
	return false


func prompts() -> Array:
	var rows: Array = state.get("rows", [])
	var out := [{"keys": ["ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Move"}]
	if list.at < rows.size():
		out.append({"keys": ["Enter"], "pad": ["PadA"], "text": String(rows[list.at].text)})
	if picked != "resume":
		out.append({"keys": ["Escape"], "pad": ["PadB"], "text": "Resume"})
	return out

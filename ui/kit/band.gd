class_name UiBand
extends Control
## band.gd (v7.0.0): what the game says, asks or wants done now, over whatever was on the screen: a dark band
## across its whole width with a big heading, a sentence, and buttons that show their keys. Its kinds:
## game/message_screen.gd (a message or a question) and ui/trial_screen.gd (fitting a tuned part); each
## fills `body`, the column under the sentence, and `foot`, what runs along the band's lower edge.
##   signal closed

signal closed

const COL_W := 760.0

var band: PanelContainer
var title_l: Label
var text_l: Label
var body: VBoxContainer
var foot: VBoxContainer
var _pad := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	visible = false
	z_index = 10 # (over the picked tiles, which stand out over the ones beside them)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scrim := ColorRect.new()
	scrim.color = Color(UiStyle.BG_0, 0.66)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var sb := UiStyle.box(UiStyle.BG_0, false, [0, 32, 0, 0])
	sb.border_color = UiStyle.BG_3
	sb.border_width_top = 2
	band = UiStyle.panel(sb)
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(band, [0, 0.5, 1, 0.5], [0, 0, 0, 0])
	band.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(band)
	var all := UiStyle.vbox(0)
	band.add_child(all)
	var mid := CenterContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(mid)
	var col := UiStyle.vbox(0)
	col.custom_minimum_size.x = COL_W
	mid.add_child(col)
	title_l = UiStyle.label("", "display_bold", UiStyle.T_HEAD, UiStyle.TEXT, 0.02, true, false, false, 46)
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_l.custom_minimum_size.x = COL_W
	col.add_child(title_l)
	col.add_child(UiStyle.gap(0, 10))
	text_l = UiPage.body_text(COL_W, 18)
	col.add_child(text_l)
	body = UiStyle.vbox(0)
	col.add_child(body)
	col.add_child(UiStyle.gap(0, 34))
	foot = UiStyle.vbox(0)
	all.add_child(foot)
	var edge := ColorRect.new()
	edge.color = UiStyle.BG_3
	edge.custom_minimum_size.y = 2
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(edge)


func set_texts(title: String, words: String) -> void:
	title_l.text = title
	text_l.text = words


func open() -> void:
	visible = true
	# (as high as what is in it now)
	band.offset_top = 0.0
	band.offset_bottom = 0.0
	modulate.a = 0.0
	var tw := create_tween() if is_inside_tree() else null
	if tw == null:
		modulate.a = 1.0
	else:
		tw.tween_property(self, "modulate:a", 1.0, 0.1)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


var is_open: bool:
	get:
		return visible


## The buttons show the keyboard's keys or the pad's, whichever was used last.
func follow_pad(inp: Object, buttons: Array) -> void:
	var pad := bool(inp.get("pad_active"))
	if pad == _pad:
		return
	_pad = pad
	for b: UiSlab in buttons:
		b.show_pad(pad)

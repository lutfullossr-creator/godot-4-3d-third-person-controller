extends RefCounted
# PLAGIN (2-akkaunt): Android "Orqaga" tugmasi (avto-sifat OLIB TASHLANDI: u jang ichida grafikani oʻzgartirardi).
# Oʻyin ichida: pauza. Pauzada: davom. Sozlamalar/panellar: yopish. Lobbida: 2 marta bosilsa chiqish.
# Oldin "Orqaga" (yoki chetdan surish) bosilsa oʻyin darrov yopilib ketardi (SceneTree.quit_on_go_back = true edi).

const LIVE := 2  # enum S { MENU, PICK, LIVE, END, EDIT }

var g
var last_back: int = -10000


func setup(game) -> void:
	g = game
	var tr: SceneTree = g.get_tree()
	if tr == null:
		return
	tr.quit_on_go_back = false
	if tr.root.has_signal("go_back_requested"):
		tr.root.connect("go_back_requested", _on_back)


# ---------- Orqaga tugmasi ----------
func _on_back() -> void:
	if g == null:
		return
	var st: int = int(g.state)
	if st == LIVE:
		g._show_menu("PAUZA")
		return
	if st != 0:
		return
	if g.settings_panel != null and g.settings_panel.visible:
		g._close_settings()
		return
	var closed: bool = false
	for n in g.get_tree().get_nodes_in_group("zona_modal"):
		if n.visible:
			n.visible = false
			closed = true
	if closed:
		return
	if g.menu_panel != null and g.menu_panel.visible:
		g._resume()
		return
	var now: int = Time.get_ticks_msec()
	if now - last_back < 2000:
		g.get_tree().quit()
		return
	last_back = now
	_toast("Chiqish uchun yana bir marta bosing")


func _toast(txt: String) -> void:
	if g == null or not ("ui" in g) or g.ui == null:
		return
	var vs: Vector2 = g.get_viewport().get_visible_rect().size
	var k: float = vs.y / 720.0
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", int(24.0 * k))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0.0, vs.y - 110.0 * k)
	l.custom_minimum_size = Vector2(vs.x, 0.0)
	l.size = Vector2(vs.x, 0.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(l)
	g.get_tree().create_timer(2.2).timeout.connect(l.queue_free)

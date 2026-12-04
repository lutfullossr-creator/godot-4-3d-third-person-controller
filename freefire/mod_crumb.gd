extends RefCounted
# PLAGIN (2-akkaunt): "QORA QUTI" — oʻyin sozlamalarda/menyuda yopilib qolsa, SABABINI topish uchun.
# Oxirgi harakatlar izini user://zona_crumbs.txt ga yozadi (har hodisada darhol saqlanadi: yopilish izni oʻchirmaydi).
# Keyingi ishga tushirishda oldingi sessiya "tugamagan" boʻlsa (oxirgi satr FOCUS_OUT/CLOSE_REQ/QUIT emas),
# lobbida oxirgi qatorlarni 30 soniya koʻrsatadi va user://zona_crash_last.txt ga saqlaydi. Skrinshot yuboring.
# Sozlamalardagi har tugma BOSILGANDA (button_down, yadro ishlovidan OLDIN) yoziladi, shuning uchun
# yopilish yadro ishlovi ichida boʻlsa ham oxirgi satr aynan oʻsha tugmani koʻrsatadi.

const LOG := "user://zona_crumbs.txt"
const KEEP_FILE := "user://zona_crash_last.txt"
const KEEP := 80
const CLEAN: Array = ["CLOSE_REQ", "QUIT", "FOCUS_OUT"]

var g
var lines: Array = []
var prev: Array = []
var t0: int = 0
var last_state: int = -1
var last_set: bool = false
var last_cfg: String = ""
var beat: float = 0.0


func setup(game) -> void:
	g = game
	t0 = Time.get_ticks_msec()
	if FileAccess.file_exists(LOG):
		var f := FileAccess.open(LOG, FileAccess.READ)
		if f != null:
			for ln in f.get_as_text().split("\n"):
				if str(ln).strip_edges() != "":
					prev.append(str(ln))
	if not _clean(prev) and not prev.is_empty():
		var kf := FileAccess.open(KEEP_FILE, FileAccess.WRITE)
		if kf != null:
			kf.store_string("\n".join(PackedStringArray(prev)) + "\n")
			kf.close()
	_w("START")
	var tr: SceneTree = g.get_tree()
	if tr == null:
		return
	var root: Window = tr.root
	root.focus_exited.connect(_w.bind("FOCUS_OUT"))
	root.focus_entered.connect(_w.bind("FOCUS_IN"))
	root.close_requested.connect(_w.bind("CLOSE_REQ"))
	if root.has_signal("go_back_requested"):
		root.connect("go_back_requested", _w.bind("BACK"))
	var tm := Timer.new()
	tm.wait_time = 0.5
	tm.autostart = true
	tm.timeout.connect(_tick)
	g.add_child.call_deferred(tm)


func _clean(a: Array) -> bool:
	if a.is_empty():
		return true
	var last: String = str(a[a.size() - 1])
	for c in CLEAN:
		if last.contains(str(c)):
			return true
	return false


func _w(msg: String) -> void:
	var s: float = float(Time.get_ticks_msec() - t0) / 1000.0
	lines.append("%6.1f %s" % [s, msg])
	while lines.size() > KEEP:
		lines.pop_front()
	var f := FileAccess.open(LOG, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(PackedStringArray(lines)) + "\n")
		f.close()


func _stats() -> String:
	return " fps=%d mem=%dMB vmem=%dMB obj=%d nodes=%d" % [int(Engine.get_frames_per_second()),
		int(OS.get_static_memory_usage() / 1048576), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))]


func _cfgs() -> String:
	if g == null or not ("cfg" in g):
		return ""
	var vp: Viewport = g.get_viewport()
	return "q=%s fps=%s maxfps=%d s3d=%.2f msaa=%d" % [str(g.cfg.get("quality", "?")), str(g.cfg.get("fps", "?")),
		Engine.max_fps, vp.scaling_3d_scale, int(vp.msaa_3d)]


func _tick() -> void:
	if g == null:
		return
	var st: int = int(g.state)
	var sp: bool = ("settings_panel" in g) and g.settings_panel != null and g.settings_panel.visible
	if st != last_state:
		last_state = st
		_w("STATE %d" % st)
	if sp != last_set:
		last_set = sp
		_w("SETTINGS " + ("OPEN" if sp else "CLOSE") + _stats())
	var cs: String = _cfgs()
	if cs != last_cfg:
		last_cfg = cs
		_w("CFG " + cs)
	if sp or st == 0:
		beat += 0.5
		if beat >= 5.0:
			beat = 0.0
			_w(("BEAT_SETTINGS" if sp else "BEAT_MENU") + _stats())


# ---------- hooklar ----------
func on_lobby() -> void:
	_w("LOBBY" + _stats())
	if g != null and ("lobby" in g) and g.lobby != null:
		_hook(g.lobby)


func on_match_start(n) -> void:
	_w("MATCH_START n=%d map=%d" % [int(n), int(g.sel_map)])


func on_match_end(win) -> void:
	_w("MATCH_END win=%s" % str(win))


func on_settings_build(vbox) -> void:
	_w("SETTINGS_BUILD")
	_hook(vbox)


func _hook(n: Node) -> void:
	for c in n.get_children():
		if c is Slider and not c.has_meta("crumb"):
			c.set_meta("crumb", true)
			(c as Slider).drag_started.connect(_w.bind("SLIDER_DRAG"))
		elif c is LineEdit and not c.has_meta("crumb"):
			c.set_meta("crumb", true)
			(c as LineEdit).focus_entered.connect(_w.bind("TEXT_FOCUS"))
		elif c is BaseButton and not c.has_meta("crumb"):
			c.set_meta("crumb", true)
			(c as BaseButton).button_down.connect(_down.bind(c))
		_hook(c)


func _down(b: BaseButton) -> void:
	_w("DOWN " + str(b.get("text")))


func on_lobby_build(lobby, k) -> void:
	if _clean(prev):
		return
	var vs: Vector2 = lobby.get_viewport().get_visible_rect().size
	var kk: float = float(k)
	var tail: Array = prev.slice(maxi(prev.size() - 8, 0))
	var l := Label.new()
	l.text = "OLDINGI SESSIYA TUGAMAGAN (yopilib qolgan). Oxirgi izlar (skrinshot yuboring):\n" + "\n".join(PackedStringArray(tail))
	l.position = Vector2(14.0 * kk, vs.y - 250.0 * kk)
	l.add_theme_font_size_override("font_size", int(13.0 * kk))
	l.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby.add_child(l)
	var tm := Timer.new()
	tm.wait_time = 30.0
	tm.one_shot = true
	tm.autostart = true
	tm.timeout.connect(l.queue_free)
	lobby.add_child(tm)

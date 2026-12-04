extends RefCounted
# PLAGIN (2-akkaunt): QUROL PANELI (Free Fire uslubi): tepada USHLAB TURILGAN narsa (1), pastda qolgan 3 katak (2, 3, 4).
# Katakni bosish (yoki 2/3/4 tugmasi) = shu qurolni qoʻlga olish; avvalgi qurol katakchalarga qaytadi. Lobbi "QUROLLAR".
# TEZKOR ALMASHTIRISH: oxirgi qurolga bir bosishda qaytish (tugma "slot_quick", tepadagi joriy qurol paneliga bosish, Q tugmasi).
#   Almashtirish zaryadni bekor qiladi va qoʻlga olish kechikishi 0.12 s (yadro 0.3 s edi).
# YADRO (akk1, fighter.gd) 4 uyani oʻzi boshqaradi: slot_wid/slot_mag/slot_res uzunligi 4;
#   0-1 = katta qurollar, 2 = toponcha, 3 = sovuq qurol (cat == "melee"); select_slot(i), pick_up(w), -1 = boʻsh uya.
# Bu plagin yadroga TEGMAYDI va yadro 2 uyali boʻlsa jim turadi.
# mod_wpanel.gd (akk3) yuklangan boʻlsa panelni va bosishni u boshqaradi, bu plagin faqat lobbi tanlovini beradi.
# Maʼlumot: user://mod_slots4.json

const LIVE := 2  # ultimatum.gd: enum S { MENU, PICK, LIVE, END, EDIT }
const SAVE := "user://mod_slots4.json"
const GOLD := Color(1.0, 0.8, 0.25)
const RED := Color(0.92, 0.2, 0.2)
const CLASS_COL: Dictionary = {
	"ar": Color(0.82, 0.22, 0.22), "smg": Color(0.25, 0.55, 0.92), "shotgun": Color(0.92, 0.52, 0.15),
	"sniper": Color(0.95, 0.76, 0.15), "lmg": Color(0.3, 0.76, 0.42), "pistol": Color(0.55, 0.57, 0.64),
	"melee": Color(0.42, 0.42, 0.48),
}

var g
var wl: Array = []
var cfg: Dictionary = {"prim2": -1, "pistol": -1, "melee": -1}
var round_key: String = ""
var cur_slot: int = -1
var prev_slot: int = -1
var ov_hdr: Button = null
var hdr_rect: Rect2 = Rect2()
var tiles: Array = []
var ov: Control = null
var ov_btns: Array = []
var kk: float = 1.0
var lobby_ref: Control
var panel: Panel = null
var row_vals: Array = []


func setup(game) -> void:
	g = game
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		if f != null:
			var p = JSON.parse_string(f.get_as_text())
			if p is Dictionary:
				for k in cfg:
					if p.has(k):
						cfg[k] = int(p[k])


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg))


func _weapons() -> bool:
	if not wl.is_empty():
		return true
	var sc = load("res://freefire/weapons.gd")
	if sc == null:
		return false
	var cm: Dictionary = sc.get_script_constant_map()
	if cm.has("W") and cm["W"] is Array:
		wl = cm["W"]
	return not wl.is_empty()


func _pl():
	if g == null:
		return null
	var p = g.player
	if p == null or not is_instance_valid(p):
		return null
	return p


func _core4(p) -> bool:
	return p != null and p.has_method("select_slot") and p.slot_wid.size() >= 4


func _wpanel() -> bool:
	var mv = g.get("mods")
	if not (mv is Array):
		return false
	for m in mv:
		var s = m.get_script() if m != null else null
		if s is Script and (s as Script).resource_path.get_file() == "mod_wpanel.gd":
			return true
	return false


func _cat(w: int) -> String:
	if w < 0 or w >= wl.size():
		return ""
	return str(wl[w].get("cat", ""))


func _cls(w: int) -> String:
	if w < 0 or w >= wl.size():
		return "ar"
	return str(wl[w]["s"])


func _wname(w: int) -> String:
	if w < 0 or w >= wl.size():
		return ""
	return str(wl[w]["n"])


# ======================= uyani tanlash =======================
func _select(i: int) -> void:
	var p = _pl()
	if p == null or not p.alive or not _weapons() or not _core4(p) or int(g.state) != LIVE:
		return
	if g.has_method("_ui_click"):
		g._ui_click()
	if int(p.slot_wid[i]) < 0:
		if g.has_method("_msg"):
			g._msg("Bu uya boʻsh: yerdan qurol oling", 1.3)
		return
	if float(p.rl) > 0.0:
		p.rl = 0.0  # zaryadni bekor qilib, tezkor almashtirish
	p.select_slot(i)
	p.cd = minf(float(p.cd), 0.12)


func _others(p) -> Array:
	# ushlab turilgan uyadan boshqa 3 uya (tartib bilan): ular 2/3/4 kataklarda koʻrinadi
	var out: Array = []
	for i in range(4):
		if i != int(p.slot):
			out.append(i)
	return out


func _select_tile(pos: int) -> void:
	var p = _pl()
	if p == null or not _core4(p):
		return
	var o: Array = _others(p)
	if pos >= 0 and pos < o.size():
		_select(int(o[pos]))


func _quick() -> void:
	# oxirgi (avvalgi) qurolga qaytish; yoʻq boʻlsa — keyingi bosh boʻlmagan uya
	var p = _pl()
	if p == null or not p.alive or not _core4(p) or int(g.state) != LIVE:
		return
	var tgt: int = prev_slot
	if tgt < 0 or tgt == int(p.slot) or int(p.slot_wid[tgt]) < 0:
		tgt = -1
		for i in _others(p):
			if int(p.slot_wid[int(i)]) >= 0:
				tgt = int(i)
				break
	if tgt >= 0:
		_select(tgt)


func buttons() -> Dictionary:
	return {"slot_quick": {"x": 0.935, "y": 0.535, "r": 38.0}}


func draw_icon(n: String, hud: Control, c: Vector2, r: float, col: Color) -> bool:
	if n != "slot_quick":
		return false
	var u: float = r * 0.5
	var w: float = maxf(3.0, r * 0.09)
	hud.draw_line(c + Vector2(-u * 0.8, -u * 0.32), c + Vector2(u * 0.55, -u * 0.32), col, w)
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(u * 0.9, -u * 0.32), c + Vector2(u * 0.4, -u * 0.72), c + Vector2(u * 0.4, u * 0.08)]), col)
	hud.draw_line(c + Vector2(u * 0.8, u * 0.38), c + Vector2(-u * 0.55, u * 0.38), col, w)
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.9, u * 0.38), c + Vector2(-u * 0.4, u * 0.0), c + Vector2(-u * 0.4, u * 0.78)]), col)
	return true


func on_btn(n: String) -> bool:
	if n == "slot_quick":
		_quick()
		return true
	return false


func on_key(code) -> bool:
	if int(code) == KEY_Q and _core4(_pl()):
		_quick()
		return true

	var c: int = int(code)
	if c >= KEY_2 and c <= KEY_4 and _core4(_pl()) and not _wpanel():
		_select_tile(c - KEY_2)
		return true
	return false


# ======================= oʻyin hooklari =======================
func on_match_start(_n) -> void:
	round_key = ""
	cur_slot = -1
	prev_slot = -1


func on_lobby() -> void:
	round_key = ""
	if ov != null and is_instance_valid(ov):
		ov.visible = false


func on_update(_delta) -> void:
	var p = _pl()
	if p == null or g == null or int(g.state) != LIVE or not _weapons() or not _core4(p):
		return
	var key: String = "%d:%d" % [int(g.round_i), int(p.get_instance_id())]
	if key != round_key:
		round_key = key
		cur_slot = int(p.slot)
		prev_slot = -1
		_apply_loadout(p)
	var sl: int = int(p.slot)
	if sl != cur_slot:
		if cur_slot >= 0:
			prev_slot = cur_slot
		cur_slot = sl


func _apply_loadout(p) -> void:
	# lobbida tanlangan 2-asosiy / toponcha / sovuq qurol. BR da qurol yerdan topiladi.
	if int(g.sel_map) == 2:
		return
	var pi: int = int(cfg["prim2"])
	if pi >= 0 and pi < wl.size() and (_cat(pi) == "rapid" or _cat(pi) == "long"):
		var m1: int = int(wl[pi]["mag"])
		p.slot_wid[1] = pi
		p.slot_mag[1] = m1
		p.slot_res[1] = m1 * 5
	var pw: int = int(cfg["pistol"])
	if pw >= 0 and pw < wl.size() and _cat(pw) == "small":
		var m2: int = int(wl[pw]["mag"])
		p.slot_wid[2] = pw
		p.slot_mag[2] = m2
		p.slot_res[2] = m2 * 5
	var mw: int = int(cfg["melee"])
	if mw >= 0 and mw < wl.size() and _cat(mw) == "melee":
		p.slot_wid[3] = mw
		p.slot_mag[3] = 1
		p.slot_res[3] = 0


# ======================= HUD =======================
func _gicon(h: Control, kind: String, r: Rect2, col: Color) -> void:
	if g != null and g.has_method("_gun_icon"):
		g._gun_icon(kind, r, col, h)


func _melee_icon(h: Control, r: Rect2, nm: String, col: Color) -> void:
	if nm == "MUSHT" or nm == "KASTET":
		var c: Vector2 = r.position + r.size * 0.5
		var u: float = minf(r.size.x, r.size.y) * 0.5
		h.draw_rect(Rect2(c + Vector2(-u * 0.7, -u * 0.3), Vector2(u * 1.4, u * 0.85)), col)
		for i in range(4):
			var kc: Vector2 = c + Vector2(-u * 0.52 + float(i) * u * 0.35, -u * 0.36)
			h.draw_circle(kc, u * 0.21, col)
			if nm == "KASTET":
				h.draw_circle(kc, u * 0.1, Color(0.03, 0.035, 0.05))
		h.draw_rect(Rect2(c + Vector2(-u * 0.45, u * 0.55), Vector2(u * 0.9, u * 0.3)), Color(col.r, col.g, col.b, col.a * 0.65))
		return
	var a: Vector2 = r.position + Vector2(r.size.x * 0.12, r.size.y * 0.88)
	var b: Vector2 = r.position + Vector2(r.size.x * 0.88, r.size.y * 0.12)
	var dv: Vector2 = (b - a).normalized()
	var nv: Vector2 = Vector2(-dv.y, dv.x)
	var L: float = a.distance_to(b)
	var dark: Color = Color(col.r * 0.7, col.g * 0.7, col.b * 0.7, col.a)
	if nm == "BALTA":
		var e: Vector2 = a + dv * L * 0.95
		h.draw_line(a, e, dark, maxf(3.0, r.size.y * 0.09))
		var p1: Vector2 = a + dv * L * 0.62
		h.draw_colored_polygon(PackedVector2Array([p1 - nv * r.size.y * 0.30, p1 + dv * L * 0.30 - nv * r.size.y * 0.34, p1 + dv * L * 0.34 + nv * r.size.y * 0.06, p1 + nv * r.size.y * 0.06]), col)
		return
	var wd: float = r.size.y * (0.11 if nm == "PICHOQ" else 0.07)
	var hl: Vector2 = a + dv * L * 0.26
	h.draw_line(a, hl, dark, maxf(3.0, wd))
	h.draw_line(hl - nv * wd * 0.9, hl + nv * wd * 0.9, col, 3.0)
	var s: Vector2 = a + dv * L * 0.28
	h.draw_colored_polygon(PackedVector2Array([s - nv * wd * 0.5, s + nv * wd * 0.5, b + nv * wd * 0.15, b]), col)


func draw_hud(hud, vs, k) -> void:
	var p = _pl()
	if p == null or not p.alive or g == null or not _weapons() or not _core4(p) or _wpanel():
		return
	_ensure_overlay()
	var h: Control = hud
	var v: Vector2 = vs
	var kf: float = float(k)
	var font: Font = ThemeDB.fallback_font
	var w: float = 300.0 * kf
	var o: Vector2 = Vector2(v.x - w - 50.0 * kf, 92.0 * kf)  # chetdan 50 px: Android "orqaga" imo-ishorasi chekkasidan uzoqroq
	# yadroning eski panelini toʻliq yopamiz (u shu joyda, shu oʻlchamda chiziladi)
	var cx0: float = minf(o.x, v.x - 314.0 * kf) - 5.0 * kf
	var cx1: float = v.x - 9.0 * kf
	h.draw_rect(Rect2(Vector2(cx0, o.y - 5.0 * kf), Vector2(cx1 - cx0, 156.0 * kf)), Color(0.03, 0.035, 0.05, 1.0))
	# ---- sarlavha: joriy qurol
	var cw: int = int(p.wid)
	var cur: Dictionary = wl[clampi(cw, 0, wl.size() - 1)]
	var is_m: bool = _cat(cw) == "melee"
	var cls: String = "melee" if is_m else str(cur["s"])
	var title: String = str(cur["n"])
	var mag_txt: String = "∞" if is_m else str(int(p.mag))
	var res_txt: String = "" if is_m else "/" + str(int(p.slot_res[int(p.slot)]))
	var reloading: bool = (not is_m) and float(p.rl) > 0.0
	var status: String = "ZARYADLANMOQDA" if reloading else title
	var frac: float = 1.0
	if is_m:
		frac = 1.0 - clampf(float(p.cd) / maxf(float(cur["rate"]), 0.05), 0.0, 1.0)
	elif reloading:
		frac = 1.0 - clampf(float(p.rl) / float(cur["rl"]), 0.0, 1.0)
	else:
		frac = clampf(float(p.mag) / float(cur["mag"]), 0.0, 1.0)
	var cc: Color = CLASS_COL.get(cls, CLASS_COL["ar"])
	var hr: Rect2 = Rect2(o, Vector2(w, 86.0 * kf))
	hdr_rect = hr
	h.draw_polygon(PackedVector2Array([hr.position, hr.position + Vector2(hr.size.x, 0.0), hr.end, hr.position + Vector2(0.0, hr.size.y)]),
		PackedColorArray([Color(0.08, 0.09, 0.11), Color(cc.r * 0.75, cc.g * 0.75, cc.b * 0.75), Color(cc.r * 0.6, cc.g * 0.6, cc.b * 0.6), Color(0.08, 0.09, 0.11)]))
	h.draw_rect(hr, Color(cc.r, cc.g, cc.b, 0.9), false, 2.0)
	h.draw_string(font, o + Vector2(12.0, 46.0) * kf, mag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(44.0 * kf), Color.WHITE)
	if res_txt != "":
		var rx: float = 14.0 * kf + float(mag_txt.length()) * 25.0 * kf
		h.draw_string(font, o + Vector2(rx, 46.0 * kf), res_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * kf), Color(1, 1, 1, 0.7))
	h.draw_string(font, o + Vector2(12.0, 69.0) * kf, status, HORIZONTAL_ALIGNMENT_LEFT, w * 0.55, int(17.0 * kf), GOLD if reloading else Color.WHITE)
	var ir: Rect2 = Rect2(o + Vector2(w * 0.5, 6.0 * kf), Vector2(w * 0.46, 56.0 * kf))
	if is_m:
		_melee_icon(h, ir, title, Color(1, 1, 1, 0.95))
	else:
		_gicon(h, cls, ir, Color(1, 1, 1, 0.95))
	h.draw_rect(Rect2(o + Vector2(12.0, 76.0) * kf, Vector2(w - 24.0 * kf, 6.0 * kf)), Color(1, 1, 1, 0.2))
	h.draw_rect(Rect2(o + Vector2(12.0, 76.0) * kf, Vector2((w - 24.0 * kf) * frac, 6.0 * kf)), GOLD if reloading else Color(1, 1, 1, 0.95))
	# ---- qolgan 3 katak (2, 3, 4): ushlab turilgan uya bu yerda koʻrinmaydi, u tepada
	var gap: float = 6.0 * kf
	var tw: float = (w - gap * 2.0) / 3.0
	var th: float = 54.0 * kf
	var y0: float = o.y + 94.0 * kf
	var oth: Array = _others(p)
	tiles = []
	for pos in range(oth.size()):
		var si: int = int(oth[pos])
		var rc: Rect2 = Rect2(Vector2(o.x + float(pos) * (tw + gap), y0), Vector2(tw, th))
		tiles.append(rc)
		var sw: int = int(p.slot_wid[si])
		var empty: bool = sw < 0
		var tm: bool = _cat(sw) == "melee"
		var tc: Color = CLASS_COL["melee"] if tm else CLASS_COL.get(_cls(sw), CLASS_COL["ar"])
		var bg: Color = Color(0.09, 0.1, 0.12)
		if not empty:
			bg = Color(0.1 + tc.r * 0.28, 0.1 + tc.g * 0.28, 0.1 + tc.b * 0.28)
		h.draw_rect(rc, bg)
		h.draw_rect(rc, Color(1, 1, 1, 0.22), false, 1.5)
		var icr: Rect2 = Rect2(rc.position + Vector2(8.0, 3.0) * kf, Vector2(tw - 16.0 * kf, th - 22.0 * kf))
		if empty:
			h.draw_string(font, rc.position + Vector2(0.0, th * 0.62), "+", HORIZONTAL_ALIGNMENT_CENTER, tw, int(30.0 * kf), Color(1, 1, 1, 0.3))
		elif tm:
			_melee_icon(h, icr, _wname(sw), Color(1, 1, 1, 0.85))
			h.draw_string(font, rc.position + Vector2(7.0, th - 6.0 * kf), "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * kf), Color(1, 1, 1, 0.85))
		else:
			_gicon(h, _cls(sw), icr, Color(1, 1, 1, 0.85))
			h.draw_string(font, rc.position + Vector2(7.0, th - 6.0 * kf), str(int(p.slot_res[si])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * kf), Color(1, 1, 1, 0.85))
		h.draw_string(font, rc.position + Vector2(tw - 16.0 * kf, 13.0 * kf), str(pos + 2), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * kf), Color(1, 1, 1, 0.5))
	_sync_overlay()


# ======================= bosish (touch) =======================
func _ensure_overlay() -> void:
	if ov != null and is_instance_valid(ov):
		return
	if g == null or not ("ui" in g) or g.ui == null:
		return
	ov = Control.new()
	ov.name = "ZSlots4Overlay"
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.ui.add_child(ov)
	ov_btns = []
	for i in range(3):
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.pressed.connect(_select_tile.bind(i))
		ov.add_child(b)
		ov_btns.append(b)
	ov_hdr = Button.new()
	ov_hdr.flat = true
	ov_hdr.focus_mode = Control.FOCUS_NONE
	ov_hdr.mouse_filter = Control.MOUSE_FILTER_STOP
	ov_hdr.pressed.connect(_quick)  # tepadagi joriy qurol paneliga bosish = oxirgi qurolga qaytish
	ov.add_child(ov_hdr)
	var tm := Timer.new()
	tm.wait_time = 0.25
	tm.autostart = true
	tm.timeout.connect(_tick)
	ov.add_child(tm)


func _tick() -> void:
	if ov == null or not is_instance_valid(ov):
		return
	var p = _pl()
	ov.visible = p != null and p.alive and g != null and int(g.state) == LIVE and not _wpanel()


func _sync_overlay() -> void:
	if ov == null or not is_instance_valid(ov):
		return
	for i in range(ov_btns.size()):
		var b: Button = ov_btns[i]
		b.visible = i < tiles.size()
		if i < tiles.size():
			var rc: Rect2 = tiles[i]
			b.position = rc.position
			b.size = rc.size
	if ov_hdr != null and is_instance_valid(ov_hdr):
		ov_hdr.position = hdr_rect.position
		ov_hdr.size = hdr_rect.size


# ======================= lobbi: QUROLLAR =======================
func _sb(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	return s


func _lab(txt: String, sz: int, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(text: String, sz: int, pos: Vector2, size: Vector2, gold: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", sz)
	if g != null and g.has_method("_style_btn"):
		g._style_btn(b, gold)
	if g != null and g.has_method("_ui_click"):
		b.pressed.connect(g._ui_click)
	b.pressed.connect(cb)
	return b


func on_lobby_build(lobby, k) -> void:
	kk = float(k)
	lobby_ref = lobby
	lobby.add_child(_btn("QUROLLAR", int(24.0 * kk), Vector2(46.0, 442.0) * kk, Vector2(250.0, 56.0) * kk, false, _open))


func _list(which: int) -> Array:
	var out: Array = []
	if which != 2:
		out.append(-1)
	for i in range(wl.size()):
		var c: String = _cat(i)
		if which == 0 and (c == "rapid" or c == "long"):
			out.append(i)
		elif which == 1 and c == "small":
			out.append(i)
		elif which == 2 and c == "melee":
			out.append(i)
	if which == 2:
		out.push_front(-1)  # -1 = standart (MUSHT)
	return out


func _val_name(which: int, v: int) -> String:
	if v < 0:
		return ["YOʻQ", "STANDART", "MUSHT (standart)"][which]
	return _wname(v)


func _key_of(which: int) -> String:
	return ["prim2", "pistol", "melee"][which]


func _cycle(which: int, dir: int) -> void:
	var lst: Array = _list(which)
	var cur: int = int(cfg[_key_of(which)])
	var idx: int = lst.find(cur)
	if idx < 0:
		idx = 0
	idx = (idx + dir + lst.size()) % lst.size()
	cfg[_key_of(which)] = int(lst[idx])
	_save()
	_fill()


func _open() -> void:
	if lobby_ref == null or not is_instance_valid(lobby_ref) or not _weapons():
		return
	if panel == null or not is_instance_valid(panel):
		_build_panel()
	for n in lobby_ref.get_tree().get_nodes_in_group("zona_modal"):
		n.visible = false
	_fill()
	panel.visible = true


func _build_panel() -> void:
	var vs: Vector2 = lobby_ref.get_viewport().get_visible_rect().size
	panel = Panel.new()
	panel.position = Vector2(vs.x * 0.5 - 330.0 * kk, 60.0 * kk)
	panel.size = Vector2(660.0 * kk, 470.0 * kk)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.04, 0.1, 0.97), Color(0.75, 0.6, 0.2, 0.95)))
	panel.add_to_group("zona_modal")
	lobby_ref.add_child(panel)
	var t: Label = _lab("QUROLLAR", int(28.0 * kk), GOLD)
	t.position = Vector2(16.0, 8.0) * kk
	panel.add_child(t)
	panel.add_child(_btn("YOPISH", int(20.0 * kk), Vector2(524.0, 8.0) * kk, Vector2(130.0, 46.0) * kk, false, _close))
	var titles: Array = ["IKKINCHI ASOSIY QUROL", "TOPONCHA", "SOVUQ QUROL"]
	row_vals = []
	for i in range(3):
		var y: float = (78.0 + float(i) * 84.0) * kk
		var tl: Label = _lab(str(titles[i]), int(22.0 * kk), GOLD)
		tl.position = Vector2(20.0 * kk, y)
		panel.add_child(tl)
		var lv: Label = _lab("", int(26.0 * kk))
		lv.position = Vector2(150.0 * kk, y + 34.0 * kk)
		lv.custom_minimum_size = Vector2(360.0 * kk, 0.0)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(lv)
		row_vals.append(lv)
		panel.add_child(_btn("<", int(26.0 * kk), Vector2(20.0, 66.0 + float(i) * 84.0 + 20.0) * kk, Vector2(110.0, 52.0) * kk, false, _cycle.bind(i, -1)))
		panel.add_child(_btn(">", int(26.0 * kk), Vector2(530.0, 66.0 + float(i) * 84.0 + 20.0) * kk, Vector2(110.0, 52.0) * kk, false, _cycle.bind(i, 1)))
	var hint: Label = _lab("Birinchi asosiy qurol — oʻyin boshidagi tanlovingiz. Qolganlari har raund beriladi.\nJangda tepada ushlab turilgan qurol, pastda 3 katak (2, 3, 4): bosing yoki 2/3/4 tugmasi. Tezkor: tepadagi panelga yoki ikki strelkali tugmaga bosing (oxirgi qurol). BR rejimida qurol yerdan topiladi.", int(15.0 * kk), Color(1, 1, 1, 0.65))
	hint.position = Vector2(20.0, 340.0) * kk
	hint.custom_minimum_size = Vector2(620.0 * kk, 0.0)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(hint)


func _fill() -> void:
	for i in range(row_vals.size()):
		(row_vals[i] as Label).text = _val_name(i, int(cfg[_key_of(i)]))


func _close() -> void:
	if panel != null and is_instance_valid(panel):
		panel.visible = false

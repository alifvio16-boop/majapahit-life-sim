extends Node2D
# Desa Sawahan. Semua gambar pixel art dibuat lewat _draw() sehingga tak perlu file aset.

const SAVE := "user://save.json"
const WORLD := Rect2(0, 0, 960, 640)
const HOUSES := {"Rumahmu": Rect2(80, 80, 96, 64), "Balai Desa": Rect2(400, 64, 128, 80), "Rumah Sari": Rect2(240, 80, 80, 64)}
const RIVER := Rect2(760, 0, 64, 640)
const BRIDGE := Rect2(760, 300, 64, 48)
const ROOM := Rect2(160, 60, 320, 220)

var s := {}
var npcs := [
	{"n": "Mpu Darma", "job": "Kepala desa", "home": Vector2(460, 170), "work": Vector2(480, 230), "c": Color("#6b3fa0")},
	{"n": "Nyi Ratri", "job": "Pedagang", "home": Vector2(600, 170), "work": Vector2(560, 300), "c": Color("#b8462f")},
	{"n": "Sari", "job": "Penenun", "home": Vector2(280, 170), "work": Vector2(360, 280), "c": Color("#2f7f6f")}]
var pos := Vector2(130, 180)
var inside := false
var step := 0.0
var joy := Vector2.ZERO
var joy_id := -1
var joy_at := Vector2.ZERO
var cam := Camera2D.new()
var ui := CanvasLayer.new()
var hud := Label.new()
var pad := Control.new()
var box := PanelContainer.new()
var list := VBoxContainer.new()

func _ready() -> void:
	add_child(cam)
	add_child(ui)
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	ui.add_child(pad)
	hud.position = Vector2(8, 4)
	hud.add_theme_font_size_override("font_size", 13)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 4)
	ui.add_child(hud)
	ui.add_child(box)
	box.add_child(list)
	box.position = Vector2(120, 70)
	box.hide()
	cam.make_current()
	new_game()
	load_game()

func new_game() -> void:
	s = {"day": 1, "min": 360.0, "money": 50, "energy": 100, "rep": 0, "age": 16.0,
		"inv": {"bibit": 3, "padi": 0, "kayu": 0, "nasi": 1},
		"plots": [], "friend": [0, 0, 0], "talked": [], "quest": false, "trees": []}
	for i in 12:
		s.plots.append({"state": 0, "wet": false})

func save_game() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(s))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE):
		say("Kamu pemuda desa berumur 16 tahun. Tanam padi di sawah (barat daya), berdagang di pasar, dan temui warga.")
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary:
		s.merge(d, true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()

func say(text: String, choices: Array = []) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	list.add_child(l)
	for ch in choices + [["Tutup", Callable()]]:
		var b := Button.new()
		b.text = ch[0]
		b.custom_minimum_size.y = 34
		b.pressed.connect(_choose.bind(ch[1]))
		list.add_child(b)
	joy = Vector2.ZERO
	joy_id = -1
	box.show()
	box.reset_size()

func _choose(fn: Callable) -> void:
	box.hide()
	if fn.is_valid():
		fn.call()

func action_center() -> Vector2:
	return pad.size - Vector2(70, 70)

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_accept") and not box.visible:
		act()
	if box.visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.distance_to(action_center()) < 48:
				act()
			elif e.position.x < pad.size.x / 2:
				joy_id = e.index
				joy_at = e.position
		elif e.index == joy_id:
			joy_id = -1
			joy = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == joy_id:
		joy = ((e.position - joy_at) / 40.0).limit_length(1.0)

func blocked(p: Vector2) -> bool:
	if inside:
		return not ROOM.grow(-8).has_point(p)
	if not WORLD.grow(-8).has_point(p):
		return true
	if RIVER.has_point(p) and not BRIDGE.has_point(p):
		return true
	for r in HOUSES.values():
		if r.has_point(p):
			return true
	return false

func _process(delta: float) -> void:
	if not box.visible:
		var v := joy if joy != Vector2.ZERO else Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		var m := v * 110.0 * delta
		if not blocked(pos + Vector2(m.x, 0)):
			pos.x += m.x
		if not blocked(pos + Vector2(0, m.y)):
			pos.y += m.y
		if v != Vector2.ZERO:
			step += delta * 10.0
		s.min += delta * 2.0
		if s.min >= 1320:
			sleep("Malam larut, kamu tertidur.")
		for n in npcs:
			var goal: Vector2 = n.work if s.min < 1020 else n.home
			n.pos = n.get("pos", n.home).move_toward(goal + Vector2(sin(s.min / 15.0) * 24, 0), 30 * delta)
	cam.position = ROOM.get_center() if inside else pos
	var d := int(s.day) - 1
	hud.text = "Hari %d Bulan %d Tahun %d  %02d:%02d\nKepeng %d  Tenaga %d  Nama baik %d  Umur %d\nBibit %d  Padi %d  Kayu %d  Nasi %d" % [d % 30 + 1, d / 30 % 12 + 1, 1350 + d / 360, int(s.min) / 60, int(s.min) % 60, s.money, s.energy, s.rep, int(s.age), s.inv.bibit, s.inv.padi, s.inv.kayu, s.inv.nasi]
	queue_redraw()
	pad.queue_redraw()

func plot_rect(i: int) -> Rect2:
	return Rect2(80 + (i % 4) * 40, 400 + (i / 4) * 40, 34, 34)

func tree_pos(i: int) -> Vector2:
	return Vector2(850 + (i % 2) * 56, 80 + (i / 2) * 110)

func spend(n: int) -> bool:
	if s.energy < n:
		say("Tenagamu habis. Makan atau tidur dulu.")
		return false
	s.energy -= n
	return true

func act() -> void:
	if inside:
		say("Rumahmu yang sederhana.", [["Tidur sampai pagi", sleep.bind("Kamu tidur nyenyak.")], ["Makan nasi", eat], ["Keluar", leave]])
		return
	for i in npcs.size():
		if pos.distance_to(npcs[i].get("pos", npcs[i].home)) < 34:
			talk(i)
			return
	if pos.distance_to(Vector2(128, 150)) < 28:
		inside = true
		pos = ROOM.get_center()
		return
	for i in 12:
		if plot_rect(i).grow(3).has_point(pos):
			farm(s.plots[i])
			return
	for i in 10:
		if pos.distance_to(tree_pos(i)) < 34:
			if float(i) in s.trees or i in s.trees:
				say("Pohon ini sudah ditebang hari ini.")
			elif spend(10):
				s.trees.append(i)
				s.inv.kayu += 1
			return

func leave() -> void:
	inside = false
	pos = Vector2(128, 166)

func farm(p: Dictionary) -> void:
	if p.state == 0:
		if s.inv.bibit < 1:
			say("Bibit habis. Beli di pasar.")
		elif spend(5):
			s.inv.bibit -= 1
			p.state = 1
	elif p.state >= 4:
		if spend(5):
			s.inv.padi += 3
			p.state = 0
	elif not p.wet and spend(3):
		p.wet = true

func talk(i: int) -> void:
	var n = npcs[i]
	if not i in s.talked and not float(i) in s.talked:
		s.talked.append(i)
		s.friend[i] += 1
	var text := "%s (%s), kedekatan %d.\n" % [n.n, n.job, s.friend[i]]
	var c := []
	if i == 0:
		text += "Balai desa butuh 5 kayu dari hutan di seberang sungai."
		if not s.quest:
			c.append(["Terima pekerjaan", func(): s.quest = true])
		else:
			c.append(["Serahkan 5 kayu", deliver])
	elif i == 1:
		text += "Mari, lihat daganganku."
		c = [["Beli bibit (5)", buy.bind("bibit", 5)], ["Beli nasi (8)", buy.bind("nasi", 8)], ["Jual 1 padi (+6)", sell]]
	else:
		text += "Panenmu bagus?" if s.friend[i] < 5 else "Aku senang kamu mampir."
		c.append(["Beri 1 padi", gift])
	say(text, c)

func buy(item: String, cost: int) -> void:
	if s.money >= cost:
		s.money -= cost
		s.inv[item] += 1
	talk(1)

func sell() -> void:
	if s.inv.padi > 0:
		s.inv.padi -= 1
		s.money += 6
	talk(1)

func gift() -> void:
	if s.inv.padi > 0:
		s.inv.padi -= 1
		s.friend[2] += 2
		say("Sari tersenyum menerima pemberianmu.")

func deliver() -> void:
	if s.inv.kayu < 5:
		say("Kayumu belum cukup.")
		return
	s.inv.kayu -= 5
	s.money += 40
	s.rep += 5
	s.quest = false
	say("Mpu Darma memberimu 40 kepeng. Nama baikmu naik.")

func eat() -> void:
	if s.inv.nasi > 0:
		s.inv.nasi -= 1
		s.energy = min(100, s.energy + 35)

func sleep(msg: String) -> void:
	s.day += 1
	s.min = 360.0
	s.age += 1.0 / 360.0
	s.energy = 100
	s.talked = []
	s.trees = []
	for p in s.plots:
		if p.state > 0 and p.wet:
			p.state += 1
		p.wet = false
	var r := randf()
	if r < 0.1:
		var lost: int = s.money / 5
		s.money -= lost
		msg += "\nPencuri mengambil %d kepeng." % lost
	elif r < 0.2:
		s.inv.bibit += 2
		msg += "\nTetangga menghadiahkan 2 bibit."
	inside = true
	pos = ROOM.get_center()
	save_game()
	say(msg)

func box_at(r: Rect2, c: Color) -> void:
	draw_rect(r, c)

func person(p: Vector2, c: Color, walk: float) -> void:
	var leg := sin(walk) * 3.0
	box_at(Rect2(p.x - 5, p.y + 3, 4, 8 + leg), Color("#8a5a35"))
	box_at(Rect2(p.x + 1, p.y + 3, 4, 8 - leg), Color("#8a5a35"))
	box_at(Rect2(p.x - 6, p.y - 7, 12, 8), Color("#c98d5e"))
	box_at(Rect2(p.x - 6, p.y + 1, 12, 6), c)
	box_at(Rect2(p.x - 5, p.y - 17, 10, 10), Color("#d9a374"))
	box_at(Rect2(p.x - 5, p.y - 19, 10, 4), Color("#221612"))
	box_at(Rect2(p.x - 2, p.y - 22, 5, 3), Color("#221612"))

func words(p: Vector2, t: String) -> void:
	draw_string(ThemeDB.fallback_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

func _draw() -> void:
	if inside:
		box_at(ROOM.grow(12), Color("#8f3b22"))
		box_at(ROOM, Color("#a9835a"))
		box_at(Rect2(180, 80, 70, 40), Color("#d8c9a3"))
		box_at(Rect2(390, 80, 60, 30), Color("#5a3b24"))
		words(Vector2(182, 135), "Tekan AKSI")
		person(pos, Color("#2d4f8a"), step)
		return
	box_at(WORLD, Color("#5f8a3c"))
	for i in 300:
		box_at(Rect2((i * 137) % 956, (i * 89) % 636, 3, 3), Color("#4d7531"))
	box_at(Rect2(0, 310, 960, 28), Color("#b99a6b"))
	box_at(RIVER, Color("#3f7f9a"))
	box_at(BRIDGE, Color("#7a5230"))
	for i in 12:
		var p = s.plots[i]
		var r := plot_rect(i)
		box_at(r, Color("#4a3020") if p.wet else Color("#8a6038"))
		for k in int(min(p.state, 4)) * 3:
			box_at(Rect2(r.position.x + 4 + (k % 4) * 8, r.position.y + 6 + (k / 4) * 10, 3, 7), Color("#e8c547") if p.state >= 4 else Color("#8fd05a"))
	for name in HOUSES:
		var h: Rect2 = HOUSES[name]
		box_at(h, Color("#a8492c"))
		for k in 3:
			box_at(Rect2(h.position.x - 10 + k * 14, h.position.y - 8 - k * 10, h.size.x + 20 - k * 28, 12), Color("#4a2a1c"))
		box_at(Rect2(h.position.x + h.size.x / 2 - 9, h.end.y - 26, 18, 26), Color("#2b1a10"))
		words(h.position + Vector2(4, 30), name)
	box_at(Rect2(540, 262, 90, 14), Color("#d8a93a"))
	words(Vector2(565, 258), "Pasar")
	for i in 10:
		var t := tree_pos(i)
		box_at(Rect2(t.x - 4, t.y - 4, 8, 18), Color("#5a3b24"))
		if not (float(i) in s.trees or i in s.trees):
			box_at(Rect2(t.x - 18, t.y - 30, 36, 28), Color("#2f5e2a"))
	for n in npcs:
		var p: Vector2 = n.get("pos", n.home)
		person(p, n.c, s.min / 3.0)
		words(p + Vector2(-20, -26), n.n)
	person(pos, Color("#2d4f8a"), step)

func _draw_pad() -> void:
	var base := joy_at if joy_id >= 0 else Vector2(80, pad.size.y - 80)
	pad.draw_circle(base, 44, Color(1, 1, 1, 0.2))
	pad.draw_circle(base + joy * 30, 18, Color(1, 1, 1, 0.5))
	pad.draw_circle(action_center(), 38, Color(0.6, 0.2, 0.1, 0.8))
	pad.draw_string(ThemeDB.fallback_font, action_center() + Vector2(-18, 5), "AKSI", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)

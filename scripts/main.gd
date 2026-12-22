extends Node3D
## StrOnkLine v0.3.0 — FPS arena orisinal Strada (Godot 4.4).
## Mode: Team Death Match 5v5 melawan bot tim, Death Match bebas,
## dan LAN bersama teman (satu Wi-Fi). Semua aset/nama orisinal;
## game lain hanya referensi kelas fitur, bukan salinan.

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const TARGET_SCRIPT := preload("res://scripts/training_target.gd")
const BOT_SCRIPT := preload("res://scripts/bot_enemy.gd")
const PICKUP_SCRIPT := preload("res://scripts/pickup.gd")
const NETWORK_SCRIPT := preload("res://scripts/network_manager.gd")

const BOT_NAMES := ["Raka", "Dimas", "Sari", "Bimo", "Tara", "Joko", "Rina", "Agus", "Maya", "Fajar", "Lala", "Rudi", "Eko", "Nina"]
const TDM_TARGET := 30
const DM_TARGET := 20
const MATCH_SECONDS := 300.0
const RESPAWN_SECONDS := 3.0
const BLUE_SPAWNS := [Vector3(-12, 0.1, 40), Vector3(-6, 0.1, 42), Vector3(0, 0.1, 40), Vector3(6, 0.1, 42), Vector3(12, 0.1, 40)]
const RED_SPAWNS := [Vector3(-12, 0.1, -40), Vector3(-6, 0.1, -42), Vector3(0, 0.1, -40), Vector3(6, 0.1, -42), Vector3(12, 0.1, -40)]

enum State { MENU, PLAYING, PAUSED, ENDED }
enum Mode { TDM, DM, LAN }

var state: State = State.MENU
var mode: Mode = Mode.TDM
var player: CharacterBody3D
var network: Node
var bots: Array = []
var pickups: Array = []
var score_blue := 0
var score_red := 0
var player_kills := 0
var player_deaths := 0
var match_seconds := 0.0
var pickup_timer := 6.0
var respawn_countdown := 0.0
var feed_lines: Array = []

var hud_layer: CanvasLayer
var menu_layer: CanvasLayer
var pause_layer: CanvasLayer
var end_layer: CanvasLayer
var status_label: Label
var score_label: Label
var hp_label: Label
var armor_label: Label
var ammo_label: Label
var weapon_label: Label
var timer_label: Label
var feed_label: Label
var center_label: Label
var hit_marker: Label
var damage_flash: ColorRect
var scope_overlay: Control
var minimap: Control
var minimap_dots: Array = []
var ip_edit: LineEdit
var network_status: Label
var menu_weapon_label: Label
var end_title: Label
var end_detail: Label


func _ready() -> void:
	randomize()
	_build_arena()
	_build_player()
	_build_training_target()
	network = Node.new()
	network.set_script(NETWORK_SCRIPT)
	add_child(network)
	network.setup(player)
	network.status_changed.connect(func(text: String) -> void:
		if is_instance_valid(network_status):
			network_status.text = text
		_feed(text)
	)
	_build_hud()
	_build_mobile_controls()
	_build_menu()
	_build_pause()
	_build_end_screen()
	_show_menu()


# ---------------------------------------------------------------- arena
func _material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, collide: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _material(color)
	body.add_child(mesh_instance)
	if collide:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
	parent.add_child(body)
	return body


func _barrel(pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, 0.55, 0)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.42
	mesh.bottom_radius = 0.42
	mesh.height = 1.1
	mesh.radial_segments = 12
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _material(color, 0.7)
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.1
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


func _build_arena() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	ground_mesh.mesh = plane
	ground_mesh.material_override = _material(Color(0.30, 0.33, 0.28), 1.0)
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(100, 0.2, 100)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.1
	ground.add_child(ground_collision)

	# Jalan silang + marka tengah.
	_box(self, Vector3(100, 0.04, 8), Vector3(0, 0.02, 0), Color(0.26, 0.26, 0.28), false)
	_box(self, Vector3(8, 0.04, 100), Vector3(0, 0.02, 0), Color(0.26, 0.26, 0.28), false)
	_box(self, Vector3(10, 0.05, 10), Vector3(0, 0.03, 0), Color(0.75, 0.60, 0.18), false)

	# Zona spawn tim: biru selatan, merah utara.
	_box(self, Vector3(34, 0.05, 10), Vector3(0, 0.03, 41), Color(0.12, 0.30, 0.70), false)
	_box(self, Vector3(34, 0.05, 10), Vector3(0, 0.03, -41), Color(0.70, 0.14, 0.10), false)
	_box(self, Vector3(34, 3.4, 0.5), Vector3(0, 1.7, 47), Color(0.15, 0.35, 0.80))
	_box(self, Vector3(34, 3.4, 0.5), Vector3(0, 1.7, -47), Color(0.80, 0.18, 0.12))

	# Bangunan tengah dua lantai sederhana: dinding, pintu, platform atas.
	_build_center_building()
	# Rumah cover di empat kuadran.
	_build_house(Vector3(-20, 0, -18), Color(0.55, 0.42, 0.30))
	_build_house(Vector3(20, 0, -18), Color(0.45, 0.48, 0.52))
	_build_house(Vector3(-20, 0, 18), Color(0.50, 0.38, 0.34))
	_build_house(Vector3(20, 0, 18), Color(0.42, 0.50, 0.40))

	# Kontainer warna-warni (cover tinggi, bisa jadi posisi sniper rendah).
	var containers := [
		[Vector3(-13, 1.3, -6), Color(0.75, 0.35, 0.12)],
		[Vector3(13, 1.3, 6), Color(0.12, 0.55, 0.60)],
		[Vector3(-13, 1.3, 24), Color(0.20, 0.45, 0.75)],
		[Vector3(13, 1.3, -24), Color(0.70, 0.20, 0.25)],
		[Vector3(-30, 1.3, 0), Color(0.35, 0.55, 0.25)],
		[Vector3(30, 1.3, 0), Color(0.65, 0.50, 0.15)],
	]
	for entry in containers:
		_box(self, Vector3(6.0, 2.6, 2.6), entry[0], entry[1])

	# Kotak cover + dinding rendah tersebar deterministik.
	var covers := [
		Vector3(-8, 1, -12), Vector3(8, 1, -12), Vector3(-8, 1, 12), Vector3(8, 1, 12),
		Vector3(0, 1, -26), Vector3(0, 1, 26), Vector3(-26, 1, -26), Vector3(26, 1, 26),
		Vector3(-26, 1, 26), Vector3(26, 1, -26), Vector3(-36, 1, -12), Vector3(36, 1, 12),
	]
	for i in covers.size():
		var tall := i % 3 == 0
		_box(self, Vector3(2.4, 3.0 if tall else 1.4, 2.4),
			Vector3(covers[i].x, (3.0 if tall else 1.4) / 2.0, covers[i].z), Color(0.42, 0.40, 0.34))
	for pos in [Vector3(-16, 0.55, -30), Vector3(16, 0.55, 30), Vector3(-16, 0.55, 30),
			Vector3(16, 0.55, -30), Vector3(-38, 0.55, 18), Vector3(38, 0.55, -18)]:
		_box(self, Vector3(7, 1.1, 0.5), pos, Color(0.48, 0.46, 0.42))

	# Drum/barrel sebagai cover kecil.
	for pos in [Vector3(-5, 0, -18), Vector3(5, 0, 18), Vector3(-24, 0, 8), Vector3(24, 0, -8),
			Vector3(-34, 0, -34), Vector3(34, 0, 34)]:
		_barrel(pos, Color(0.65, 0.30, 0.12))
		_barrel(pos + Vector3(0.95, 0, 0.3), Color(0.20, 0.40, 0.65))

	# Menara sniper di dua sisi dengan tangga kotak.
	_build_tower(Vector3(-38, 0, 0))
	_build_tower(Vector3(38, 0, 0))

	# Pohon peneduh tepi arena.
	for pos in [Vector3(-44, 0, -30), Vector3(44, 0, -34), Vector3(-44, 0, 30), Vector3(44, 0, 32)]:
		_box(self, Vector3(0.5, 2.6, 0.5), pos + Vector3(0, 1.3, 0), Color(0.35, 0.24, 0.15))
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.9
		sphere.height = 3.4
		crown.mesh = sphere
		crown.position = pos + Vector3(0, 4.0, 0)
		crown.material_override = _material(Color(0.16, 0.42, 0.20))
		add_child(crown)


func _build_house(origin: Vector3, wall_color: Color) -> void:
	_box(self, Vector3(8, 3.2, 0.4), origin + Vector3(0, 1.6, -3), wall_color)
	_box(self, Vector3(0.4, 3.2, 6), origin + Vector3(-4, 1.6, 0), wall_color)
	_box(self, Vector3(0.4, 3.2, 6), origin + Vector3(4, 1.6, 0), wall_color)
	_box(self, Vector3(3, 3.2, 0.4), origin + Vector3(-2.5, 1.6, 3), wall_color)
	_box(self, Vector3(3, 3.2, 0.4), origin + Vector3(2.5, 1.6, 3), wall_color)
	_box(self, Vector3(8.8, 0.35, 6.8), origin + Vector3(0, 3.4, 0), Color(0.45, 0.22, 0.16))


func _build_center_building() -> void:
	var wall := Color(0.52, 0.50, 0.46)
	# Dinding dengan pintu di empat sisi (celah tengah 2,4 m).
	for side in [-1, 1]:
		_box(self, Vector3(4.8, 3.4, 0.4), Vector3(-3.6, 1.7, side * 6), wall)
		_box(self, Vector3(4.8, 3.4, 0.4), Vector3(3.6, 1.7, side * 6), wall)
		_box(self, Vector3(0.4, 3.4, 4.8), Vector3(side * 6, 1.7, -3.6), wall)
		_box(self, Vector3(0.4, 3.4, 4.8), Vector3(side * 6, 1.7, 3.6), wall)
	# Platform atap + pagar rendah + tangga kotak dari dalam.
	_box(self, Vector3(12.6, 0.35, 12.6), Vector3(0, 3.55, 0), Color(0.38, 0.36, 0.34))
	_box(self, Vector3(12.6, 0.8, 0.3), Vector3(0, 4.1, -6.15), wall)
	_box(self, Vector3(12.6, 0.8, 0.3), Vector3(0, 4.1, 6.15), wall)
	for i in 5:
		_box(self, Vector3(2.0, 0.35, 0.9), Vector3(-4.4, 0.35 + i * 0.68, 3.4 - i * 0.95), Color(0.45, 0.42, 0.38))
	# Kotak di dalam sebagai cover.
	_box(self, Vector3(2.2, 1.4, 2.2), Vector3(2.5, 0.7, -2.5), Color(0.55, 0.42, 0.25))
	_box(self, Vector3(2.2, 1.4, 2.2), Vector3(-2.5, 0.7, 2.8), Color(0.55, 0.42, 0.25))


func _build_tower(origin: Vector3) -> void:
	var wood := Color(0.45, 0.33, 0.20)
	for offset in [Vector3(-1.6, 0, -1.6), Vector3(1.6, 0, -1.6), Vector3(-1.6, 0, 1.6), Vector3(1.6, 0, 1.6)]:
		_box(self, Vector3(0.35, 4.6, 0.35), origin + offset + Vector3(0, 2.3, 0), wood)
	_box(self, Vector3(4.2, 0.3, 4.2), origin + Vector3(0, 4.7, 0), wood)
	_box(self, Vector3(4.2, 0.9, 0.25), origin + Vector3(0, 5.3, -2.0), wood)
	_box(self, Vector3(4.2, 0.9, 0.25), origin + Vector3(0, 5.3, 2.0), wood)
	for i in 6:
		_box(self, Vector3(1.8, 0.3, 0.8), origin + Vector3(0, 0.4 + i * 0.75, 3.6 - i * 0.62), wood)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 0.1, 40)
	add_child(player)
	player.ammo_changed.connect(func(current: int, reserve: int) -> void:
		if is_instance_valid(ammo_label):
			ammo_label.text = "%02d / %03d" % [current, reserve]
	)
	player.weapon_changed.connect(func(display: String) -> void:
		if is_instance_valid(weapon_label):
			weapon_label.text = display
		if is_instance_valid(menu_weapon_label):
			menu_weapon_label.text = "Senjata: %s" % display
	)
	player.scope_changed.connect(func(active_scope: bool) -> void:
		if is_instance_valid(scope_overlay):
			scope_overlay.visible = active_scope
	)
	player.vitals_changed.connect(func(hp: int, armor: int) -> void:
		if is_instance_valid(hp_label):
			hp_label.text = "HP  %03d" % hp
		if is_instance_valid(armor_label):
			armor_label.text = "ARMOR  %03d" % armor
	)
	player.hit_confirmed.connect(func(headshot: bool) -> void:
		_show_hit_marker("X", Color(1.0, 0.85, 0.2) if headshot else Color(1.0, 0.3, 0.2))
		if headshot:
			_feed("HEADSHOT!")
	)
	player.shot_missed.connect(func() -> void: _show_hit_marker(".", Color(1.0, 0.85, 0.35)))
	player.damaged.connect(func(_amount: int) -> void:
		if is_instance_valid(damage_flash):
			damage_flash.visible = true
			var tween := create_tween()
			damage_flash.modulate.a = 0.45
			tween.tween_property(damage_flash, "modulate:a", 0.0, 0.35)
			tween.tween_callback(func() -> void: damage_flash.visible = false)
	)
	player.player_defeated.connect(_on_player_defeated)


func _build_training_target() -> void:
	var target := StaticBody3D.new()
	target.set_script(TARGET_SCRIPT)
	target.position = Vector3(3.5, 0, 34)
	add_child(target)


# ---------------------------------------------------------------- alur main
func _show_menu() -> void:
	state = State.MENU
	player.set_active(false)
	menu_layer.visible = true
	pause_layer.visible = false
	end_layer.visible = false
	hud_layer.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func start_tdm() -> void:
	mode = Mode.TDM
	_begin_match()


func start_dm() -> void:
	mode = Mode.DM
	_begin_match()


func start_host() -> void:
	if network.host_game() == OK:
		mode = Mode.LAN
		_begin_match()


func start_join() -> void:
	var ip := ip_edit.text.strip_edges()
	if ip.is_empty():
		network_status.text = "Isi dulu alamat IP host (contoh 192.168.1.5)."
		return
	if network.join_game(ip) == OK:
		mode = Mode.LAN
		_begin_match()


func _begin_match() -> void:
	state = State.PLAYING
	menu_layer.visible = false
	end_layer.visible = false
	pause_layer.visible = false
	hud_layer.visible = true
	score_blue = 0
	score_red = 0
	player_kills = 0
	player_deaths = 0
	match_seconds = 0.0
	respawn_countdown = 0.0
	feed_lines.clear()
	player.team = 2 if mode == Mode.DM else 0
	player.respawn(Vector3(0, 0.1, 40), 0.0)
	player.set_active(true)
	_spawn_pickup("health", Vector3(-4, 0, 32))
	_spawn_pickup("armor", Vector3(4, 0, 32))
	_spawn_pickup("ammo", Vector3(0, 0, 0))
	_spawn_pickup("health", Vector3(0, 0, -32))
	_spawn_pickup("ammo", Vector3(-20, 0, 0))
	_spawn_pickup("armor", Vector3(20, 0, 0))

	var names := BOT_NAMES.duplicate()
	names.shuffle()
	if mode == Mode.TDM:
		status_label.text = "TEAM DEATH MATCH — pertama %d kill" % TDM_TARGET
		for i in 4:
			_spawn_bot(names[i], 0, BLUE_SPAWNS[i + 1])
		for i in 5:
			_spawn_bot(names[4 + i], 1, RED_SPAWNS[i])
		_feed("Tim Biru vs Tim Merah. Skor pertama %d menang!" % TDM_TARGET)
	elif mode == Mode.DM:
		status_label.text = "DEATH MATCH — pertama %d kill" % DM_TARGET
		var spots := [Vector3(-30, 0.1, -30), Vector3(30, 0.1, -30), Vector3(-30, 0.1, 30),
			Vector3(30, 0.1, 30), Vector3(0, 0.1, -34), Vector3(-34, 0.1, 0), Vector3(34, 0.1, 0)]
		for i in spots.size():
			_spawn_bot(names[i], 2, spots[i])
		_feed("Semua melawan semua. Skor pertama %d menang!" % DM_TARGET)
	else:
		status_label.text = "MODE LAN — BERSAMA TEMAN"
		_feed("Mode LAN: jelajahi arena bersama teman satu Wi-Fi.")
	_update_score_label()


func _spawn_bot(bot_name: String, bot_team: int, pos: Vector3) -> void:
	var bot := CharacterBody3D.new()
	bot.set_script(BOT_SCRIPT)
	bot.position = pos
	add_child(bot)
	bot.setup(bot_name, bot_team, 100, randf_range(3.6, 4.3), 12,
		randi_range(6, 9), randf_range(0.85, 1.15), randf_range(0.40, 0.55))
	bot.set_player(player)
	bot.enemy_defeated.connect(_on_bot_defeated)
	bots.append(bot)


func _team_spawn(bot_team: int) -> Vector3:
	if mode == Mode.DM:
		var spots := [Vector3(-30, 0.1, -30), Vector3(30, 0.1, -30), Vector3(-30, 0.1, 30),
			Vector3(30, 0.1, 30), Vector3(0, 0.1, -34), Vector3(0, 0.1, 34)]
		return spots[randi() % spots.size()]
	var list: Array = BLUE_SPAWNS if bot_team == 0 else RED_SPAWNS
	return list[randi() % list.size()]


func _on_bot_defeated(bot: CharacterBody3D) -> void:
	var killer: String = bot.last_attacker if bot.last_attacker != "" else "Arena"
	_feed("%s ▸ %s" % [killer, bot.bot_name])
	if killer == player.display_name:
		player_kills += 1
	if mode == Mode.TDM:
		if bot.team == 1:
			score_blue += 1
		elif bot.team == 0:
			score_red += 1
	elif mode == Mode.DM and killer == player.display_name:
		score_blue += 1
	_update_score_label()
	# Loot jatuh dari yang kalah.
	var kinds := ["health", "armor", "ammo"]
	_spawn_pickup(kinds[randi() % kinds.size()], bot.global_position)
	if _check_match_end():
		return
	var timer := get_tree().create_timer(RESPAWN_SECONDS)
	timer.timeout.connect(func() -> void:
		if state == State.PLAYING and is_instance_valid(bot):
			bot.revive(_team_spawn(bot.team))
	)


func _on_player_defeated() -> void:
	if state != State.PLAYING:
		return
	player_deaths += 1
	var killer: String = player.last_attacker if player.last_attacker != "" else "Arena"
	_feed("%s ▸ %s (kamu)" % [killer, player.display_name])
	if mode == Mode.TDM:
		score_red += 1
	_update_score_label()
	if _check_match_end():
		return
	respawn_countdown = RESPAWN_SECONDS
	center_label.text = "KAMU TERELIMINASI\nHidup lagi dalam %d..." % int(ceil(respawn_countdown))
	center_label.visible = true


func _check_match_end() -> bool:
	if mode == Mode.LAN or state != State.PLAYING:
		return false
	var target := TDM_TARGET if mode == Mode.TDM else DM_TARGET
	if score_blue >= target or score_red >= target:
		_end_match(score_blue > score_red)
		return true
	return false


func _end_match(player_won: bool) -> void:
	if state == State.ENDED:
		return
	state = State.ENDED
	player.set_active(false)
	center_label.visible = false
	if mode == Mode.TDM:
		end_title.text = "🏆 TIM BIRU MENANG!" if player_won else "TIM MERAH MENANG"
	else:
		end_title.text = "🏆 KAMU JUARA!" if player_won else "PERTANDINGAN SELESAI"
	end_title.add_theme_color_override("font_color",
		Color(0.45, 0.80, 1.0) if player_won else Color(1.0, 0.45, 0.35))
	end_detail.text = "Skor  Biru %d — %d Merah\nKill kamu: %d   Mati: %d   Waktu: %s" % [
		score_blue, score_red, player_kills, player_deaths, _format_time(match_seconds)]
	end_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [total / 60, total % 60]


func _update_score_label() -> void:
	if not is_instance_valid(score_label):
		return
	if mode == Mode.TDM:
		score_label.text = "🔵 BIRU %d  —  %d MERAH 🔴" % [score_blue, score_red]
	elif mode == Mode.DM:
		score_label.text = "SKOR KAMU %d / %d   KILL %d" % [score_blue, DM_TARGET, player_kills]
	else:
		score_label.text = "LAN — satu Wi-Fi"


func _spawn_pickup(kind: String, pos: Vector3) -> void:
	var pickup := Area3D.new()
	pickup.set_script(PICKUP_SCRIPT)
	pickup.setup(kind)
	pickup.position = Vector3(clampf(pos.x, -46, 46), 0, clampf(pos.z, -46, 46))
	add_child(pickup)
	pickups.append(pickup)
	pickup.collected.connect(func(collected_kind: String) -> void:
		pickups.erase(pickup)
		_feed("Loot diambil: %s" % collected_kind.to_upper())
	)


func _process(delta: float) -> void:
	if state != State.PLAYING:
		return
	match_seconds += delta
	if is_instance_valid(timer_label):
		var left := MATCH_SECONDS - match_seconds
		timer_label.text = _format_time(maxf(left, 0.0)) if mode != Mode.LAN else _format_time(match_seconds)
	if mode != Mode.LAN and match_seconds >= MATCH_SECONDS:
		_end_match(score_blue > score_red)
		return

	if respawn_countdown > 0.0:
		respawn_countdown -= delta
		if respawn_countdown <= 0.0:
			center_label.visible = false
			player.respawn(_team_spawn(0), 0.0)
			player.set_active(true)
			_feed("Kamu hidup lagi. Balas dendam!")
		else:
			center_label.text = "KAMU TERELIMINASI\nHidup lagi dalam %d..." % int(ceil(respawn_countdown))

	pickup_timer -= delta
	if pickup_timer <= 0.0:
		pickup_timer = 16.0
		if pickups.size() < 8:
			var kinds := ["health", "armor", "ammo"]
			_spawn_pickup(kinds[randi() % kinds.size()], Vector3(randf_range(-32, 32), 0, randf_range(-32, 32)))

	_update_minimap()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if state == State.PLAYING:
			_pause()
		elif state == State.PAUSED:
			_resume()


func _pause() -> void:
	state = State.PAUSED
	get_tree().paused = true
	pause_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume() -> void:
	state = State.PLAYING
	get_tree().paused = false
	pause_layer.visible = false


func _restart() -> void:
	get_tree().paused = false
	network.leave_game()
	get_tree().reload_current_scene()


func _feed(text: String) -> void:
	if not is_instance_valid(feed_label):
		return
	feed_lines.append(text)
	while feed_lines.size() > 4:
		feed_lines.pop_front()
	feed_label.text = "\n".join(feed_lines)
	feed_label.modulate.a = 1.0


func _show_hit_marker(symbol: String, color: Color) -> void:
	if not is_instance_valid(hit_marker):
		return
	hit_marker.text = symbol
	hit_marker.add_theme_color_override("font_color", color)
	hit_marker.visible = true
	get_tree().create_timer(0.22).timeout.connect(func() -> void:
		if is_instance_valid(hit_marker):
			hit_marker.visible = false
	)

# ---------------------------------------------------------------- UI
func _label(parent: Node, text: String, pos: Vector2, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, rect: Rect2, action: Callable, font_size: int = 22) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.custom_minimum_size = rect.size
	button.add_theme_font_size_override("font_size", font_size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.35, 0.33, 0.92)
	normal.corner_radius_top_left = 12
	normal.corner_radius_top_right = 12
	normal.corner_radius_bottom_left = 12
	normal.corner_radius_bottom_right = 12
	normal.border_color = Color(0.95, 0.60, 0.18)
	normal.set_border_width_all(2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.12, 0.50, 0.46, 0.97)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", Color.WHITE)
	parent.add_child(button)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _centered(control: Control, offset: Vector2, size: Vector2) -> void:
	control.anchor_left = 0.5
	control.anchor_top = 0.5
	control.anchor_right = 0.5
	control.anchor_bottom = 0.5
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + size.x
	control.offset_bottom = offset.y + size.y
	control.size = size


func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.10, 0.10, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(shade)

	var title := _label(menu_layer, "STRONKLINE", Vector2.ZERO, 64, Color(0.45, 0.95, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(title, Vector2(-320, -292), Vector2(640, 80))
	var subtitle := _label(menu_layer, "FPS Arena — Team Death Match • Death Match • LAN", Vector2.ZERO, 20, Color(1.0, 0.80, 0.45))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(subtitle, Vector2(-340, -210), Vector2(680, 32))

	var tdm := _button(menu_layer, "🔵🔴  TEAM DEATH MATCH 5v5", Rect2(), start_tdm, 24)
	_centered(tdm, Vector2(-230, -162), Vector2(460, 60))
	var dm := _button(menu_layer, "💀  DEATH MATCH (SEMUA vs SEMUA)", Rect2(), start_dm, 22)
	_centered(dm, Vector2(-230, -92), Vector2(460, 56))

	menu_weapon_label = _label(menu_layer, "Senjata: %s" % player.weapon_display(), Vector2.ZERO, 19, Color(0.92, 0.95, 0.90))
	menu_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(menu_weapon_label, Vector2(-300, -24), Vector2(600, 30))
	var weapon_btn := _button(menu_layer, "🔫 GANTI SENJATA", Rect2(), player.cycle_weapon, 19)
	_centered(weapon_btn, Vector2(-230, 10), Vector2(222, 50))
	var skin_btn := _button(menu_layer, "🎨 GANTI SKIN", Rect2(), player.cycle_skin, 19)
	_centered(skin_btn, Vector2(8, 10), Vector2(222, 50))

	var host := _button(menu_layer, "📡 HOST LAN", Rect2(), start_host, 20)
	_centered(host, Vector2(-230, 72), Vector2(222, 52))
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "IP host"
	ip_edit.add_theme_font_size_override("font_size", 19)
	menu_layer.add_child(ip_edit)
	_centered(ip_edit, Vector2(8, 72), Vector2(130, 52))
	var join := _button(menu_layer, "GABUNG", Rect2(), start_join, 18)
	_centered(join, Vector2(146, 72), Vector2(84, 52))

	network_status = _label(menu_layer, "LAN: satu HP jadi Host, teman Gabung dengan IP host di Wi-Fi yang sama.", Vector2.ZERO, 15, Color(0.85, 0.90, 0.88))
	network_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	network_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_centered(network_status, Vector2(-320, 132), Vector2(640, 28))

	var help := _label(menu_layer, "Sentuh: tombol arah + geser layar kanan kamera, TEMBAK, BIDIK, GANTI senjata/skin.\nDesktop: WASD, mouse kamera (klik), klik kiri tembak, klik kanan bidik, 1-4/Q senjata, C skin, Shift lari, R reload, Esc jeda.\nHeadshot 2×. Sniper SR-88 Elang: bidik untuk teropong. Mati? Hidup lagi 3 detik.", Vector2.ZERO, 15, Color(0.75, 0.82, 0.80))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(help, Vector2(-380, 168), Vector2(760, 76))


func _build_pause() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 11
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(shade)
	var title := _label(pause_layer, "JEDA", Vector2.ZERO, 44, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(title, Vector2(-200, -170), Vector2(400, 60))
	var resume := _button(pause_layer, "LANJUT MAIN", Rect2(), _resume)
	_centered(resume, Vector2(-160, -80), Vector2(320, 58))
	var restart := _button(pause_layer, "MULAI ULANG", Rect2(), _restart)
	_centered(restart, Vector2(-160, -8), Vector2(320, 58))
	var menu := _button(pause_layer, "MENU UTAMA", Rect2(), _restart)
	_centered(menu, Vector2(-160, 64), Vector2(320, 58))
	pause_layer.visible = false


func _build_end_screen() -> void:
	end_layer = CanvasLayer.new()
	end_layer.layer = 12
	add_child(end_layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_layer.add_child(shade)
	end_title = _label(end_layer, "", Vector2.ZERO, 46, Color.WHITE)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(end_title, Vector2(-360, -180), Vector2(720, 64))
	end_detail = _label(end_layer, "", Vector2.ZERO, 24, Color(0.92, 0.94, 0.90))
	end_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(end_detail, Vector2(-320, -100), Vector2(640, 80))
	var again := _button(end_layer, "MAIN LAGI", Rect2(), _restart, 26)
	_centered(again, Vector2(-160, 10), Vector2(320, 64))
	end_layer.visible = false


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)

	damage_flash = ColorRect.new()
	damage_flash.color = Color(0.9, 0.1, 0.08, 1.0)
	damage_flash.modulate.a = 0.0
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_flash.visible = false
	hud_layer.add_child(damage_flash)

	_label(hud_layer, "STRONKLINE FPS", Vector2(22, 14), 24, Color(0.65, 0.95, 0.85))
	status_label = _label(hud_layer, "SIAP", Vector2(22, 46), 15, Color(1.0, 0.85, 0.5))
	hp_label = _label(hud_layer, "HP  100", Vector2(22, 74), 24, Color(0.4, 0.95, 0.5))
	armor_label = _label(hud_layer, "ARMOR  100", Vector2(22, 106), 19, Color(0.45, 0.78, 1.0))

	score_label = _label(hud_layer, "", Vector2.ZERO, 26, Color.WHITE)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.anchor_left = 0.5
	score_label.anchor_right = 0.5
	score_label.offset_left = -300
	score_label.offset_right = 300
	score_label.offset_top = 12
	score_label.offset_bottom = 48
	timer_label = _label(hud_layer, "5:00", Vector2.ZERO, 20, Color(0.92, 0.94, 0.90))
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.anchor_left = 0.5
	timer_label.anchor_right = 0.5
	timer_label.offset_left = -80
	timer_label.offset_right = 80
	timer_label.offset_top = 48
	timer_label.offset_bottom = 78

	weapon_label = _label(hud_layer, player.weapon_display(), Vector2.ZERO, 20, Color(0.92, 0.95, 0.90))
	weapon_label.anchor_left = 1.0
	weapon_label.anchor_right = 1.0
	weapon_label.offset_left = -380
	weapon_label.offset_right = -22
	weapon_label.offset_top = 14
	weapon_label.offset_bottom = 44
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label = _label(hud_layer, "30 / 180", Vector2.ZERO, 34, Color(1.0, 0.85, 0.45))
	ammo_label.anchor_left = 1.0
	ammo_label.anchor_right = 1.0
	ammo_label.offset_left = -280
	ammo_label.offset_right = -22
	ammo_label.offset_top = 44
	ammo_label.offset_bottom = 88
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var pause_button := _button(hud_layer, "⏸", Rect2(), func() -> void:
		if state == State.PLAYING:
			_pause()
	, 22)
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -78
	pause_button.offset_right = -22
	pause_button.offset_top = 92
	pause_button.offset_bottom = 142

	feed_label = _label(hud_layer, "", Vector2(22, 140), 17, Color(1.0, 0.92, 0.65))

	center_label = _label(hud_layer, "", Vector2.ZERO, 34, Color(1.0, 0.45, 0.35))
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(center_label, Vector2(-320, -90), Vector2(640, 100))
	center_label.visible = false

	var crosshair := _label(hud_layer, "+", Vector2.ZERO, 30, Color(0.92, 0.97, 0.88))
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_centered(crosshair, Vector2(-16, -22), Vector2(32, 44))
	hit_marker = _label(hud_layer, "X", Vector2.ZERO, 34, Color(1.0, 0.3, 0.2))
	hit_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hit_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_centered(hit_marker, Vector2(-18, -24), Vector2(36, 48))
	hit_marker.visible = false

	# Overlay teropong sniper: lingkaran gelap + garis bidik.
	scope_overlay = Control.new()
	scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope_overlay.visible = false
	hud_layer.add_child(scope_overlay)
	for rect in [Rect2(0, 0, 0.32, 1), Rect2(0.68, 0, 0.32, 1)]:
		var side := ColorRect.new()
		side.color = Color(0, 0, 0, 0.92)
		side.anchor_left = rect.position.x
		side.anchor_right = rect.position.x + rect.size.x
		side.anchor_top = 0.0
		side.anchor_bottom = 1.0
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scope_overlay.add_child(side)
	var scope_cross := _label(scope_overlay, "＋", Vector2.ZERO, 44, Color(0.1, 0.1, 0.1))
	scope_cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scope_cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_centered(scope_cross, Vector2(-30, -34), Vector2(60, 68))

	# Minimap kanan di bawah tombol jeda.
	minimap = Control.new()
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -172
	minimap.offset_right = -22
	minimap.offset_top = 152
	minimap.offset_bottom = 302
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(minimap)
	var panel := ColorRect.new()
	panel.color = Color(0.05, 0.12, 0.10, 0.72)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.add_child(panel)


func _update_minimap() -> void:
	if not is_instance_valid(minimap):
		return
	for dot in minimap_dots:
		if is_instance_valid(dot):
			dot.queue_free()
	minimap_dots.clear()
	var size := minimap.size
	if size.x < 10.0:
		size = Vector2(150, 150)
	_add_minimap_dot(player.global_position, Color(0.3, 1.0, 0.9), 9.0, size)
	for bot in bots:
		if is_instance_valid(bot) and not bot.defeated:
			var color := Color(0.35, 0.65, 1.0) if bot.team == 0 else Color(1.0, 0.3, 0.25)
			if mode == Mode.DM:
				color = Color(1.0, 0.3, 0.25)
			_add_minimap_dot(bot.global_position, color, 7.0, size)
	for pickup in pickups:
		if is_instance_valid(pickup):
			_add_minimap_dot(pickup.global_position, Color(1.0, 0.85, 0.3), 5.0, size)


func _add_minimap_dot(world_pos: Vector3, color: Color, dot_size: float, map_size: Vector2) -> void:
	var dot := ColorRect.new()
	dot.color = color
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := (clampf(world_pos.x, -50.0, 50.0) + 50.0) / 100.0 * map_size.x
	var y := (clampf(world_pos.z, -50.0, 50.0) + 50.0) / 100.0 * map_size.y
	dot.position = Vector2(x - dot_size / 2.0, y - dot_size / 2.0)
	dot.size = Vector2(dot_size, dot_size)
	minimap.add_child(dot)
	minimap_dots.append(dot)


func _build_mobile_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MobileControls"
	layer.layer = 1
	add_child(layer)
	_touch_button(layer, "↑", Vector2(92, -178), Vector2(72, 72), Vector2(0, -1))
	_touch_button(layer, "↓", Vector2(92, -34), Vector2(72, 72), Vector2(0, 1))
	_touch_button(layer, "←", Vector2(18, -106), Vector2(72, 72), Vector2(-1, 0))
	_touch_button(layer, "→", Vector2(166, -106), Vector2(72, 72), Vector2(1, 0))
	_action_button(layer, "LOMPAT", Vector2(-232, -112), Vector2(98, 66), player.request_jump)
	_hold_button(layer, "LARI", Vector2(-118, -196), Vector2(88, 60), player.set_running)
	var aim := _action_button(layer, "BIDIK", Vector2(-232, -196), Vector2(98, 66), Callable())
	aim.toggle_mode = true
	aim.toggled.connect(player.set_aim)
	_hold_button(layer, "TEMBAK", Vector2(-118, -112), Vector2(98, 66), player.set_fire_held)
	_action_button(layer, "RELOAD", Vector2(-232, -278), Vector2(98, 60), player.reload_weapon)
	_action_button(layer, "SENJATA", Vector2(-118, -278), Vector2(98, 60), player.cycle_weapon)
	_action_button(layer, "SKIN", Vector2(-118, -352), Vector2(98, 56), player.cycle_skin)


func _touch_button(layer: CanvasLayer, text: String, offset: Vector2, size: Vector2, direction: Vector2) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = size
	button.add_theme_font_size_override("font_size", 28)
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + size.x
	button.offset_bottom = offset.y + size.y
	layer.add_child(button)
	button.button_down.connect(player.set_direction.bind(direction, true))
	button.button_up.connect(player.set_direction.bind(direction, false))


func _bottom_right(button: Button, offset: Vector2, size: Vector2) -> void:
	button.custom_minimum_size = size
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + size.x
	button.offset_bottom = offset.y + size.y


func _action_button(layer: CanvasLayer, text: String, offset: Vector2, size: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 18)
	_bottom_right(button, offset, size)
	layer.add_child(button)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _hold_button(layer: CanvasLayer, text: String, offset: Vector2, size: Vector2, action: Callable) -> void:
	var button := _action_button(layer, text, offset, size, Callable())
	button.button_down.connect(action.bind(true))
	button.button_up.connect(action.bind(false))

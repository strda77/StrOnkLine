extends Node3D
## StrOnkLine — arena battle royale melawan bot (solo) + LAN bersama teman.
## Menu utama, gelombang musuh, zona menyusut, loot, minimap, jeda,
## dan layar kemenangan/kekalahan. Godot 4.4.

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const TARGET_SCRIPT := preload("res://scripts/training_target.gd")
const BOT_SCRIPT := preload("res://scripts/bot_enemy.gd")
const PICKUP_SCRIPT := preload("res://scripts/pickup.gd")
const NETWORK_SCRIPT := preload("res://scripts/network_manager.gd")

const MAX_WAVE := 5
const BOT_NAMES := ["Raka", "Dimas", "Sari", "Bimo", "Tara", "Joko", "Rina", "Agus", "Maya", "Fajar", "Lala", "Rudi"]
const ZONE_START_RADIUS := 46.0
const ZONE_END_RADIUS := 11.0
const ZONE_SHRINK_SECONDS := 150.0
const ZONE_DAMAGE_PER_SECOND := 3

enum State { MENU, PLAYING, PAUSED, ENDED }

var state: State = State.MENU
var player: CharacterBody3D
var network: Node
var bots: Array = []
var pickups: Array = []
var wave := 0
var kills := 0
var match_seconds := 0.0
var zone_radius := ZONE_START_RADIUS
var zone_ring: MeshInstance3D
var zone_tick := 0.0
var pickup_timer := 6.0
var lan_mode := false

var hud_layer: CanvasLayer
var menu_layer: CanvasLayer
var pause_layer: CanvasLayer
var end_layer: CanvasLayer
var status_label: Label
var hp_label: Label
var armor_label: Label
var ammo_label: Label
var wave_label: Label
var kill_label: Label
var timer_label: Label
var feed_label: Label
var hit_marker: Label
var damage_flash: ColorRect
var minimap: Control
var minimap_dots: Array = []
var ip_edit: LineEdit
var network_status: Label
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


func _build_arena() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	ground_mesh.mesh = plane
	ground_mesh.material_override = _material(Color(0.23, 0.32, 0.20), 1.0)
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(100, 0.2, 100)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.1
	ground.add_child(ground_collision)

	# Petak jalan silang di tengah arena.
	_box(self, Vector3(100, 0.04, 7), Vector3(0, 0.02, 0), Color(0.32, 0.32, 0.34), false)
	_box(self, Vector3(7, 0.04, 100), Vector3(0, 0.02, 0), Color(0.32, 0.32, 0.34), false)

	# Rumah-rumahan sederhana sebagai cover utama.
	_build_house(Vector3(-18, 0, -16), Color(0.55, 0.42, 0.30))
	_build_house(Vector3(19, 0, -20), Color(0.45, 0.48, 0.52))
	_build_house(Vector3(-20, 0, 18), Color(0.50, 0.38, 0.34))
	_build_house(Vector3(18, 0, 17), Color(0.42, 0.50, 0.40))

	# Kotak dan dinding cover tersebar tetap (deterministik).
	var covers := [
		Vector3(-8, 1, -8), Vector3(8, 1, -10), Vector3(-10, 1, 6), Vector3(11, 1, 7),
		Vector3(0, 1, -24), Vector3(-26, 1, -2), Vector3(26, 1, 2), Vector3(0, 1, 26),
		Vector3(-14, 1, -28), Vector3(15, 1, 28), Vector3(-30, 1, 26), Vector3(30, 1, -28),
	]
	for i in covers.size():
		var tall := i % 3 == 0
		_box(self, Vector3(2.4, 3.2 if tall else 1.6, 2.4), Vector3(covers[i].x, (3.2 if tall else 1.6) / 2.0, covers[i].z), Color(0.36, 0.40, 0.34))

	# Pohon: batang + tajuk bola.
	for pos in [Vector3(-34, 0, -30), Vector3(34, 0, -34), Vector3(-36, 0, 30), Vector3(36, 0, 32), Vector3(-6, 0, 36), Vector3(7, 0, -37)]:
		_box(self, Vector3(0.5, 2.6, 0.5), pos + Vector3(0, 1.3, 0), Color(0.35, 0.24, 0.15))
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.9
		sphere.height = 3.4
		crown.mesh = sphere
		crown.position = pos + Vector3(0, 4.0, 0)
		crown.material_override = _material(Color(0.16, 0.42, 0.20))
		add_child(crown)

	# Cincin zona aman (merah transparan, menyusut selama pertandingan).
	zone_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.985
	torus.outer_radius = 1.0
	torus.rings = 64
	torus.ring_segments = 6
	zone_ring.mesh = torus
	var zone_material := StandardMaterial3D.new()
	zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zone_material.albedo_color = Color(1.0, 0.25, 0.15, 0.75)
	zone_ring.material_override = zone_material
	zone_ring.position.y = 0.35
	zone_ring.scale = Vector3(zone_radius, 1.0, zone_radius)
	add_child(zone_ring)


func _build_house(origin: Vector3, wall_color: Color) -> void:
	# Empat dinding dengan celah pintu di sisi selatan + atap datar.
	_box(self, Vector3(8, 3.2, 0.4), origin + Vector3(0, 1.6, -3), wall_color)
	_box(self, Vector3(0.4, 3.2, 6), origin + Vector3(-4, 1.6, 0), wall_color)
	_box(self, Vector3(0.4, 3.2, 6), origin + Vector3(4, 1.6, 0), wall_color)
	_box(self, Vector3(3, 3.2, 0.4), origin + Vector3(-2.5, 1.6, 3), wall_color)
	_box(self, Vector3(3, 3.2, 0.4), origin + Vector3(2.5, 1.6, 3), wall_color)
	_box(self, Vector3(8.8, 0.35, 6.8), origin + Vector3(0, 3.4, 0), Color(0.45, 0.22, 0.16))


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 0.1, 14)
	add_child(player)
	player.ammo_changed.connect(func(current: int, reserve: int) -> void:
		if is_instance_valid(ammo_label):
			ammo_label.text = "AMMO  %02d / %03d" % [current, reserve]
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
	target.position = Vector3(0.7, 0, 4)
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


func start_solo() -> void:
	lan_mode = false
	_begin_match()


func start_host() -> void:
	if network.host_game() == OK:
		lan_mode = true
		_begin_match()


func start_join() -> void:
	var ip := ip_edit.text.strip_edges()
	if ip.is_empty():
		network_status.text = "Isi dulu alamat IP host (contoh 192.168.1.5)."
		return
	if network.join_game(ip) == OK:
		lan_mode = true
		_begin_match()


func _begin_match() -> void:
	state = State.PLAYING
	menu_layer.visible = false
	end_layer.visible = false
	pause_layer.visible = false
	hud_layer.visible = true
	player.set_active(true)
	wave = 0
	kills = 0
	match_seconds = 0.0
	zone_radius = ZONE_START_RADIUS
	_update_zone_ring()
	_spawn_pickup("health", Vector3(-4, 0, 10))
	_spawn_pickup("armor", Vector3(4, 0, 10))
	_spawn_pickup("ammo", Vector3(0, 0, -6))
	if lan_mode:
		_feed("Mode LAN: jelajahi arena bersama teman. Bot gelombang nonaktif.")
		status_label.text = "MODE LAN — BERSAMA TEMAN"
	else:
		_next_wave()


func _next_wave() -> void:
	wave += 1
	if wave > MAX_WAVE:
		_win_match()
		return
	var count := mini(2 + wave, 8)
	status_label.text = "GELOMBANG %d / %d" % [wave, MAX_WAVE]
	_feed("Gelombang %d datang: %d musuh!" % [wave, count])
	for i in count:
		var angle := TAU * float(i) / float(count) + randf_range(-0.3, 0.3)
		var dist := randf_range(26.0, 38.0)
		var pos := Vector3(sin(angle) * dist, 0.1, cos(angle) * dist)
		_spawn_bot(pos)
	_update_wave_label()


func _spawn_bot(pos: Vector3) -> void:
	var bot := CharacterBody3D.new()
	bot.set_script(BOT_SCRIPT)
	bot.position = pos
	add_child(bot)
	var bot_name: String = BOT_NAMES[randi() % BOT_NAMES.size()]
	bot.setup(
		bot_name,
		80 + wave * 20,
		3.3 + wave * 0.25,
		8 + wave * 2,
		4 + wave,
		maxf(0.65, 1.25 - wave * 0.1),
		minf(0.72, 0.38 + wave * 0.06)
	)
	bot.set_player(player)
	bot.set_zone(Vector3.ZERO, zone_radius)
	bot.enemy_defeated.connect(_on_bot_defeated)
	bots.append(bot)


func _on_bot_defeated(bot: CharacterBody3D) -> void:
	kills += 1
	kill_label.text = "KILLS  %d" % kills
	_feed("%s tereliminasi! (%d kill)" % [bot.bot_name, kills])
	bots.erase(bot)
	# Loot jatuh dari musuh yang kalah.
	var kinds := ["health", "armor", "ammo"]
	_spawn_pickup(kinds[randi() % kinds.size()], bot.global_position)
	var corpse_timer := get_tree().create_timer(2.5)
	corpse_timer.timeout.connect(func() -> void:
		if is_instance_valid(bot):
			bot.queue_free()
	)
	_update_wave_label()
	if state == State.PLAYING and not lan_mode and bots.is_empty():
		if wave >= MAX_WAVE:
			_win_match()
		else:
			_feed("Gelombang bersih! Bonus HP + amunisi.")
			player.heal(30)
			player.add_ammo(60)
			var timer := get_tree().create_timer(3.0)
			timer.timeout.connect(func() -> void:
				if state == State.PLAYING:
					_next_wave()
			)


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


func _on_player_defeated() -> void:
	if state == State.ENDED:
		return
	state = State.ENDED
	player.set_active(false)
	end_title.text = "KAMU TERELIMINASI"
	end_title.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	end_detail.text = "Bertahan sampai gelombang %d\nKill: %d   Waktu: %s" % [maxi(wave, 1), kills, _format_time(match_seconds)]
	end_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _win_match() -> void:
	if state == State.ENDED:
		return
	state = State.ENDED
	player.set_active(false)
	end_title.text = "🏆 BOOYAH! KAMU JUARA"
	end_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	end_detail.text = "Semua %d gelombang dibersihkan!\nKill: %d   Waktu: %s   HP tersisa: %d" % [MAX_WAVE, kills, _format_time(match_seconds), player.health]
	end_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [total / 60, total % 60]


func _update_wave_label() -> void:
	if is_instance_valid(wave_label):
		wave_label.text = "GELOMBANG %d/%d   MUSUH %d" % [maxi(wave, 1), MAX_WAVE, bots.size()]


func _update_zone_ring() -> void:
	if is_instance_valid(zone_ring):
		zone_ring.scale = Vector3(zone_radius, 1.0, zone_radius)
	for bot in bots:
		if is_instance_valid(bot):
			bot.set_zone(Vector3.ZERO, zone_radius)


func _process(delta: float) -> void:
	if state != State.PLAYING:
		return
	match_seconds += delta
	if is_instance_valid(timer_label):
		timer_label.text = _format_time(match_seconds)

	# Zona menyusut perlahan; di luar zona HP berkurang.
	if not lan_mode and zone_radius > ZONE_END_RADIUS:
		zone_radius = maxf(ZONE_END_RADIUS, zone_radius - (ZONE_START_RADIUS - ZONE_END_RADIUS) / ZONE_SHRINK_SECONDS * delta)
		_update_zone_ring()
	zone_tick += delta
	if zone_tick >= 1.0:
		zone_tick = 0.0
		var player_dist := Vector2(player.global_position.x, player.global_position.z).length()
		if player_dist > zone_radius and not player.defeated:
			player.take_damage(ZONE_DAMAGE_PER_SECOND)
			_feed("Di luar zona! Masuk ke lingkaran aman!")

	# Loot berkala supaya arena tidak kosong.
	pickup_timer -= delta
	if pickup_timer <= 0.0:
		pickup_timer = 18.0
		if pickups.size() < 6:
			var kinds := ["health", "armor", "ammo"]
			_spawn_pickup(kinds[randi() % kinds.size()], Vector3(randf_range(-30, 30), 0, randf_range(-30, 30)))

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
	feed_label.text = text
	feed_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.6)
	tween.tween_property(feed_label, "modulate:a", 0.0, 0.8)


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
	_centered(title, Vector2(-320, -250), Vector2(640, 80))
	var subtitle := _label(menu_layer, "Battle Royale Arena — Solo vs Bot & LAN bersama teman", Vector2.ZERO, 20, Color(1.0, 0.80, 0.45))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(subtitle, Vector2(-320, -168), Vector2(640, 32))

	var solo := _button(menu_layer, "▶  MAIN SOLO (5 GELOMBANG BOT)", Rect2(), start_solo, 24)
	_centered(solo, Vector2(-210, -110), Vector2(420, 62))
	var host := _button(menu_layer, "📡  HOST LAN (WI-FI SAMA)", Rect2(), start_host, 22)
	_centered(host, Vector2(-210, -36), Vector2(420, 56))

	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "IP host, contoh 192.168.1.5"
	ip_edit.add_theme_font_size_override("font_size", 20)
	menu_layer.add_child(ip_edit)
	_centered(ip_edit, Vector2(-210, 32), Vector2(270, 52))
	var join := _button(menu_layer, "GABUNG", Rect2(), start_join, 20)
	_centered(join, Vector2(72, 32), Vector2(138, 52))

	network_status = _label(menu_layer, "Mode LAN: satu HP jadi Host, teman Gabung dengan IP host di Wi-Fi yang sama.", Vector2.ZERO, 16, Color(0.85, 0.90, 0.88))
	network_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	network_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_centered(network_status, Vector2(-320, 96), Vector2(640, 48))

	var help := _label(menu_layer, "Sentuh: tombol arah + geser layar kanan untuk kamera, FIRE untuk menembak.\nDesktop: WASD gerak, mouse kamera (klik dulu), klik tahan menembak, Shift lari, R reload, Esc jeda.\nBertahan di dalam zona, ambil loot, bersihkan 5 gelombang untuk juara!", Vector2.ZERO, 16, Color(0.75, 0.82, 0.80))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centered(help, Vector2(-360, 156), Vector2(720, 84))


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

	_label(hud_layer, "STRONKLINE", Vector2(22, 14), 26, Color(0.65, 0.95, 0.85))
	status_label = _label(hud_layer, "SIAP", Vector2(22, 48), 16, Color(1.0, 0.85, 0.5))
	hp_label = _label(hud_layer, "HP  100", Vector2(22, 78), 22, Color(0.4, 0.95, 0.5))
	armor_label = _label(hud_layer, "ARMOR  100", Vector2(22, 108), 19, Color(0.45, 0.78, 1.0))
	kill_label = _label(hud_layer, "KILLS  0", Vector2(22, 136), 20, Color(1.0, 0.68, 0.3))
	wave_label = _label(hud_layer, "", Vector2(22, 164), 17, Color(0.92, 0.94, 0.90))
	timer_label = _label(hud_layer, "0:00", Vector2(22, 190), 17, Color(0.85, 0.88, 0.86))

	ammo_label = _label(hud_layer, "AMMO  30 / 120", Vector2.ZERO, 24, Color(1.0, 0.85, 0.45))
	ammo_label.anchor_left = 1.0
	ammo_label.anchor_right = 1.0
	ammo_label.offset_left = -280
	ammo_label.offset_right = -22
	ammo_label.offset_top = 18
	ammo_label.offset_bottom = 54
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var pause_button := _button(hud_layer, "⏸", Rect2(), func() -> void:
		if state == State.PLAYING:
			_pause()
	, 22)
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -78
	pause_button.offset_right = -22
	pause_button.offset_top = 62
	pause_button.offset_bottom = 112

	feed_label = _label(hud_layer, "", Vector2.ZERO, 21, Color(1.0, 0.92, 0.65))
	feed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feed_label.anchor_left = 0.5
	feed_label.anchor_right = 0.5
	feed_label.offset_left = -380
	feed_label.offset_right = 380
	feed_label.offset_top = 84
	feed_label.offset_bottom = 118
	feed_label.modulate.a = 0.0

	var crosshair := _label(hud_layer, "+", Vector2.ZERO, 32, Color(0.92, 0.97, 0.88))
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_centered(crosshair, Vector2(-16, -22), Vector2(32, 44))
	hit_marker = _label(hud_layer, "X", Vector2.ZERO, 34, Color(1.0, 0.3, 0.2))
	hit_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hit_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_centered(hit_marker, Vector2(-18, -24), Vector2(36, 48))
	hit_marker.visible = false

	# Minimap kanan-atas di bawah tombol jeda: panel + titik pemain/bot/loot.
	minimap = Control.new()
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -172
	minimap.offset_right = -22
	minimap.offset_top = 122
	minimap.offset_bottom = 272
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
			_add_minimap_dot(bot.global_position, Color(1.0, 0.3, 0.25), 7.0, size)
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
	# Tombol arah kiri-bawah.
	_touch_button(layer, "↑", Vector2(92, -178), Vector2(72, 72), Vector2(0, -1))
	_touch_button(layer, "↓", Vector2(92, -34), Vector2(72, 72), Vector2(0, 1))
	_touch_button(layer, "←", Vector2(18, -106), Vector2(72, 72), Vector2(-1, 0))
	_touch_button(layer, "→", Vector2(166, -106), Vector2(72, 72), Vector2(1, 0))
	# Aksi kanan-bawah.
	_action_button(layer, "LOMPAT", Vector2(-232, -112), Vector2(98, 66), player.request_jump)
	_hold_button(layer, "LARI", Vector2(-118, -196), Vector2(88, 60), player.set_running)
	var aim := _action_button(layer, "BIDIK", Vector2(-232, -196), Vector2(98, 66), Callable())
	aim.toggle_mode = true
	aim.toggled.connect(player.set_aim)
	_hold_button(layer, "TEMBAK", Vector2(-118, -112), Vector2(98, 66), player.set_fire_held)
	_action_button(layer, "RELOAD", Vector2(-232, -278), Vector2(98, 60), player.reload_weapon)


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
	button.add_theme_font_size_override("font_size", 19)
	_bottom_right(button, offset, size)
	layer.add_child(button)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _hold_button(layer: CanvasLayer, text: String, offset: Vector2, size: Vector2, action: Callable) -> void:
	var button := _action_button(layer, text, offset, size, Callable())
	button.button_down.connect(action.bind(true))
	button.button_up.connect(action.bind(false))

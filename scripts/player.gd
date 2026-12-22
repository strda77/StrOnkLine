extends CharacterBody3D
## Pemain StrOnkLine v0.3.0: FPS first-person, 4 senjata orisinal yang bisa
## diganti + skin warna, kontrol sentuh dan keyboard/mouse. Godot 4.4.
## Semua nama senjata/skin orisinal Strada.

signal ammo_changed(current: int, reserve: int)
signal aim_changed(active: bool)
signal scope_changed(active: bool)
signal weapon_changed(display_name: String)
signal weapon_fired
signal hit_confirmed(headshot: bool)
signal shot_missed
signal vitals_changed(health: int, armor: int)
signal player_defeated
signal damaged(amount: int)

const WALK_SPEED := 5.4
const RUN_SPEED := 8.4
const AIM_SPEED := 3.1
const JUMP_VELOCITY := 5.4
const GRAVITY := 18.0
const TOUCH_SENSITIVITY := 0.12
const MOUSE_SENSITIVITY := 0.0022
const MAX_HEALTH := 100
const MAX_ARMOR := 100
const NORMAL_FOV := 78.0
const HEADSHOT_MULTIPLIER := 2

# Statistik tiap senjata berbeda terasa: damage, laju, mag, sebaran, zoom.
const WEAPONS := [
	{"name": "AR-77 Garuda", "kind": "Senapan Serbu", "damage": 22, "interval": 0.11,
		"mag": 30, "reserve": 180, "reserve_max": 360, "reload": 1.6, "spread": 0.011,
		"pellets": 1, "auto": true, "aim_fov": 50.0, "recoil": 1.7, "scope": false,
		"falloff": 55.0, "speed_mult": 1.0},
	{"name": "SMG-9 Kancil", "kind": "SMG", "damage": 13, "interval": 0.065,
		"mag": 40, "reserve": 240, "reserve_max": 480, "reload": 1.3, "spread": 0.02,
		"pellets": 1, "auto": true, "aim_fov": 56.0, "recoil": 1.0, "scope": false,
		"falloff": 30.0, "speed_mult": 1.08},
	{"name": "SR-88 Elang", "kind": "Sniper", "damage": 95, "interval": 1.45,
		"mag": 5, "reserve": 30, "reserve_max": 60, "reload": 2.6, "spread": 0.035,
		"pellets": 1, "auto": false, "aim_fov": 24.0, "recoil": 5.0, "scope": true,
		"falloff": 999.0, "speed_mult": 0.94},
	{"name": "SG-12 Badak", "kind": "Shotgun", "damage": 10, "interval": 0.95,
		"mag": 6, "reserve": 36, "reserve_max": 72, "reload": 2.4, "spread": 0.045,
		"pellets": 8, "auto": false, "aim_fov": 58.0, "recoil": 4.2, "scope": false,
		"falloff": 16.0, "speed_mult": 0.97},
]

const SKINS := [
	{"name": "Standar", "color": Color(0.16, 0.18, 0.16), "glow": 0.0},
	{"name": "Emas Sultan", "color": Color(0.95, 0.72, 0.18), "glow": 0.25},
	{"name": "Toska Strada", "color": Color(0.05, 0.72, 0.66), "glow": 0.35},
	{"name": "Api Merah", "color": Color(0.88, 0.20, 0.10), "glow": 0.3},
	{"name": "Ungu Neon", "color": Color(0.62, 0.25, 0.95), "glow": 0.55},
]

var team := 0  # 0 = Biru (tim pemain), 1 = Merah, 2 = bebas (Death Match)
var display_name := "Strada"
var last_attacker := ""
var active := false
var move_direction := Vector2.ZERO
var pressed_directions: Dictionary = {}
var jump_requested := false
var running := false
var fire_held := false

var camera_pivot: Node3D
var camera: Camera3D
var camera_pitch := 0.0
var camera_touch_index := -1

var weapon_root: Node3D
var accent_materials: Array = []
var muzzle_flash: MeshInstance3D
var muzzle_light: OmniLight3D
var muzzle_timer := 0.0
var viewmodel_kick := 0.0
var bob_time := 0.0

var recoil_pitch := 0.0
var recoil_yaw := 0.0
var health := MAX_HEALTH
var armor := MAX_ARMOR
var defeated := false
var aiming := false
var aim_toggle := false
var reloading := false
var weapon_index := 0
var skin_index := 0
var mag_ammo: Array = []
var reserve_ammo_list: Array = []
var fire_cooldown := 0.0


func _ready() -> void:
	name = "Player"
	add_to_group("combatants")
	for w in WEAPONS:
		mag_ammo.append(int(w["mag"]))
		reserve_ammo_list.append(int(w["reserve"]))
	_build_body()
	_build_camera()
	_build_viewmodel()


func weapon_data() -> Dictionary:
	return WEAPONS[weapon_index]


func current_ammo() -> int:
	return int(mag_ammo[weapon_index])


func reserve_ammo() -> int:
	return int(reserve_ammo_list[weapon_index])


func weapon_display() -> String:
	return "%s • %s" % [weapon_data()["name"], SKINS[skin_index]["name"]]


func set_active(value: bool) -> void:
	active = value
	if not active:
		fire_held = false
		pressed_directions.clear()
		move_direction = Vector2.ZERO
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)
	# Badan sendiri disembunyikan (first-person); pemain LAN lain tampil
	# sebagai karakter berwarna lewat network_manager.


func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.62
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.fov = NORMAL_FOV
	camera.near = 0.05
	camera.current = true
	camera_pivot.add_child(camera)


func _part(parent: Node3D, pos: Vector3, size: Vector3, color: Color, accent: bool = false) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.35
	material.roughness = 0.6
	part.material_override = material
	if accent:
		accent_materials.append(material)
	parent.add_child(part)


func _limb_part(pos: Vector3, size: Vector3, color: Color, rot: Vector3) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = pos
	part.rotation_degrees = rot
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	part.material_override = material
	weapon_root.add_child(part)


func _build_viewmodel() -> void:
	if is_instance_valid(weapon_root):
		weapon_root.queue_free()
	accent_materials.clear()
	weapon_root = Node3D.new()
	weapon_root.name = "Viewmodel"
	camera.add_child(weapon_root)
	var dark := Color(0.10, 0.11, 0.10)
	var mid := Color(0.20, 0.22, 0.20)
	match weapon_index:
		0:  # AR-77 Garuda: senapan serbu seimbang.
			_part(weapon_root, Vector3(0, 0, -0.18), Vector3(0.075, 0.11, 0.52), mid, true)
			_part(weapon_root, Vector3(0, 0.01, -0.58), Vector3(0.035, 0.035, 0.34), dark)
			_part(weapon_root, Vector3(0, -0.13, -0.10), Vector3(0.055, 0.20, 0.10), dark, true)
			_part(weapon_root, Vector3(0, 0.09, -0.16), Vector3(0.04, 0.06, 0.20), dark)
			_part(weapon_root, Vector3(0, -0.03, 0.16), Vector3(0.06, 0.09, 0.22), mid, true)
		1:  # SMG-9 Kancil: pendek, mag panjang.
			_part(weapon_root, Vector3(0, 0, -0.12), Vector3(0.07, 0.10, 0.38), mid, true)
			_part(weapon_root, Vector3(0, 0.01, -0.42), Vector3(0.05, 0.05, 0.22), dark, true)
			_part(weapon_root, Vector3(0, -0.17, -0.14), Vector3(0.045, 0.26, 0.07), dark)
			_part(weapon_root, Vector3(0, 0.08, -0.10), Vector3(0.035, 0.05, 0.12), dark)
		2:  # SR-88 Elang: laras panjang + teropong.
			_part(weapon_root, Vector3(0, 0, -0.22), Vector3(0.07, 0.10, 0.62), mid, true)
			_part(weapon_root, Vector3(0, 0.01, -0.78), Vector3(0.028, 0.028, 0.55), dark)
			_part(weapon_root, Vector3(0, 0.11, -0.20), Vector3(0.055, 0.055, 0.26), dark, true)
			_part(weapon_root, Vector3(0, -0.11, -0.12), Vector3(0.05, 0.16, 0.09), dark)
			_part(weapon_root, Vector3(0, -0.02, 0.20), Vector3(0.065, 0.11, 0.26), mid, true)
		3:  # SG-12 Badak: laras gemuk + pompa.
			_part(weapon_root, Vector3(0, 0, -0.20), Vector3(0.085, 0.11, 0.55), mid, true)
			_part(weapon_root, Vector3(0, 0.02, -0.62), Vector3(0.055, 0.055, 0.36), dark)
			_part(weapon_root, Vector3(0, -0.06, -0.48), Vector3(0.075, 0.075, 0.20), dark, true)
			_part(weapon_root, Vector3(0, -0.04, 0.18), Vector3(0.07, 0.10, 0.26), mid, true)
	# Lengan pemain terlihat memegang senjata: lengan baju biru tim + sarung tangan.
	var sleeve := Color(0.15, 0.40, 0.85)
	var glove := Color(0.09, 0.09, 0.10)
	_limb_part(Vector3(0.10, -0.30, 0.10), Vector3(0.09, 0.34, 0.09), sleeve, Vector3(38, 0, -18))  # lengan kanan
	_limb_part(Vector3(0.015, -0.13, -0.02), Vector3(0.085, 0.10, 0.10), glove, Vector3(0, 0, 0))  # tangan kanan di gagang
	_limb_part(Vector3(-0.16, -0.32, -0.22), Vector3(0.09, 0.38, 0.09), sleeve, Vector3(52, 0, 24))  # lengan kiri
	_limb_part(Vector3(-0.02, -0.10, -0.38), Vector3(0.085, 0.09, 0.12), glove, Vector3(0, 0, 0))  # tangan kiri di pelindung laras
	_apply_skin()
	_place_viewmodel(0.0)

	muzzle_flash = MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.07
	flash_mesh.height = 0.14
	muzzle_flash.mesh = flash_mesh
	muzzle_flash.position = Vector3(0, 0.01, -0.85 if weapon_index == 2 else -0.72)
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.albedo_color = Color(1.0, 0.65, 0.12)
	flash_material.emission_enabled = true
	flash_material.emission = Color(1.0, 0.35, 0.05)
	muzzle_flash.material_override = flash_material
	weapon_root.add_child(muzzle_flash)
	muzzle_flash.visible = false

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = muzzle_flash.position
	muzzle_light.light_color = Color(1.0, 0.55, 0.18)
	muzzle_light.light_energy = 2.0
	muzzle_light.omni_range = 3.0
	muzzle_light.shadow_enabled = false
	weapon_root.add_child(muzzle_light)
	muzzle_light.visible = false


func _apply_skin() -> void:
	var skin: Dictionary = SKINS[skin_index]
	for material in accent_materials:
		material.albedo_color = skin["color"]
		var glow := float(skin["glow"])
		material.emission_enabled = glow > 0.0
		if glow > 0.0:
			material.emission = skin["color"]
			material.emission_energy_multiplier = glow


func _place_viewmodel(delta: float) -> void:
	if not is_instance_valid(weapon_root):
		return
	var target := Vector3(0.0, -0.185, -0.55) if aiming else Vector3(0.24, -0.24, -0.55)
	var bob := Vector3.ZERO
	if is_on_floor() and velocity.length() > 0.5 and not aiming:
		bob = Vector3(sin(bob_time) * 0.012, -absf(cos(bob_time)) * 0.014, 0)
	target += bob + Vector3(0, viewmodel_kick * 0.35, viewmodel_kick)
	if reloading:
		target += Vector3(0.03, -0.07, 0.05)  # senjata turun saat reload
	weapon_root.rotation_degrees.x = -22.0 if reloading else viewmodel_kick * 55.0
	if delta > 0.0:
		weapon_root.position = weapon_root.position.lerp(target, minf(1.0, delta * 14.0))
	else:
		weapon_root.position = target


func switch_weapon(index: int) -> void:
	if index < 0 or index >= WEAPONS.size() or index == weapon_index or defeated:
		return
	weapon_index = index
	reloading = false
	fire_cooldown = maxf(fire_cooldown, 0.25)
	_build_viewmodel()
	_update_aim_visuals()
	weapon_changed.emit(weapon_display())
	ammo_changed.emit(current_ammo(), reserve_ammo())


func cycle_weapon() -> void:
	switch_weapon((weapon_index + 1) % WEAPONS.size())


func cycle_skin() -> void:
	skin_index = (skin_index + 1) % SKINS.size()
	_apply_skin()
	weapon_changed.emit(weapon_display())


func _input(event: InputEvent) -> void:
	if defeated or not active:
		camera_touch_index = -1
		return
	var screen_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x > screen_size.x * 0.45 and event.position.y < screen_size.y - 220:
				camera_touch_index = event.index
		elif event.index == camera_touch_index:
			camera_touch_index = -1
	elif event is InputEventScreenDrag:
		if event.index == camera_touch_index:
			rotate_camera(event.screen_relative)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera_pitch = clampf(camera_pitch - event.relative.y * MOUSE_SENSITIVITY * 57.2958, -80.0, 80.0)
		camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not OS.has_feature("android") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: switch_weapon(0)
			KEY_2: switch_weapon(1)
			KEY_3: switch_weapon(2)
			KEY_4: switch_weapon(3)
			KEY_Q: cycle_weapon()
			KEY_C: cycle_skin()


func rotate_camera(delta_position: Vector2) -> void:
	rotate_y(-delta_position.x * TOUCH_SENSITIVITY * 0.01)
	camera_pitch = clampf(camera_pitch - delta_position.y * TOUCH_SENSITIVITY, -80.0, 80.0)
	camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch


func set_direction(direction: Vector2, pressed: bool) -> void:
	if defeated:
		pressed_directions.clear()
		move_direction = Vector2.ZERO
		return
	if pressed:
		pressed_directions[direction] = true
	else:
		pressed_directions.erase(direction)
	var combined := Vector2.ZERO
	for key in pressed_directions:
		combined += key
	move_direction = combined.normalized() if combined.length() > 0.01 else Vector2.ZERO


func request_jump() -> void:
	if active and not defeated:
		jump_requested = true


func set_running(value: bool) -> void:
	running = value and not defeated


func set_fire_held(value: bool) -> void:
	fire_held = value and active and not defeated
	if fire_held:
		fire_weapon()


func set_aim(value: bool) -> void:
	aim_toggle = value and not defeated
	_update_aim_visuals()


func _update_aim_visuals() -> void:
	var want := aim_toggle and not defeated
	if not OS.has_feature("android") and active:
		want = want or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if aiming != want:
		aiming = want
		aim_changed.emit(aiming)
	camera.fov = float(weapon_data()["aim_fov"]) if aiming else NORMAL_FOV
	scope_changed.emit(aiming and bool(weapon_data()["scope"]))


func heal(amount: int) -> bool:
	if defeated or health >= MAX_HEALTH:
		return false
	health = mini(MAX_HEALTH, health + amount)
	vitals_changed.emit(health, armor)
	return true


func add_armor(amount: int) -> bool:
	if defeated or armor >= MAX_ARMOR:
		return false
	armor = mini(MAX_ARMOR, armor + amount)
	vitals_changed.emit(health, armor)
	return true


func add_ammo(amount: int) -> bool:
	if defeated:
		return false
	var cap := int(weapon_data()["reserve_max"])
	if reserve_ammo() >= cap:
		return false
	reserve_ammo_list[weapon_index] = mini(cap, reserve_ammo() + amount)
	ammo_changed.emit(current_ammo(), reserve_ammo())
	return true


func respawn(pos: Vector3, yaw_degrees: float) -> void:
	global_position = pos
	rotation_degrees.y = yaw_degrees
	velocity = Vector3.ZERO
	health = MAX_HEALTH
	armor = MAX_ARMOR
	defeated = false
	last_attacker = ""
	for i in WEAPONS.size():
		mag_ammo[i] = int(WEAPONS[i]["mag"])
		reserve_ammo_list[i] = maxi(int(reserve_ammo_list[i]), int(WEAPONS[i]["reserve"]) / 2)
	vitals_changed.emit(health, armor)
	ammo_changed.emit(current_ammo(), reserve_ammo())
	if is_instance_valid(weapon_root):
		weapon_root.visible = true


func fire_weapon() -> void:
	if not active or defeated or reloading or fire_cooldown > 0.0:
		return
	var w := weapon_data()
	if current_ammo() <= 0:
		reload_weapon()
		return
	mag_ammo[weapon_index] = current_ammo() - 1
	fire_cooldown = float(w["interval"])
	ammo_changed.emit(current_ammo(), reserve_ammo())
	weapon_fired.emit()
	var recoil := float(w["recoil"]) * (0.65 if aiming else 1.0)
	recoil_pitch = minf(recoil_pitch + recoil, 9.0)
	recoil_yaw = clampf(recoil_yaw + randf_range(-0.3, 0.3), -2.0, 2.0)
	camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch
	camera_pivot.rotation_degrees.y = recoil_yaw
	viewmodel_kick = minf(viewmodel_kick + 0.035 * recoil, 0.16)
	muzzle_timer = 0.06
	muzzle_flash.visible = true
	muzzle_light.visible = true
	if OS.has_feature("android"):
		Input.vibrate_handheld(25)

	var center := get_viewport().get_visible_rect().size / 2.0
	var origin := camera.project_ray_origin(center)
	var base_direction := camera.project_ray_normal(center)
	# Teman satu tim tidak menghalangi dan tidak kena tembakan sendiri.
	var exclude: Array[RID] = [get_rid()]
	for node in get_tree().get_nodes_in_group("combatants"):
		if node != self and int(node.get("team")) == team and team != 2:
			exclude.append((node as CollisionObject3D).get_rid())
	var spread := float(w["spread"]) * (0.15 if aiming else 1.0)
	var any_hit := false
	var any_headshot := false
	for pellet in int(w["pellets"]):
		var direction := (base_direction + Vector3(
			randf_range(-spread, spread), randf_range(-spread, spread), 0)).normalized()
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 220.0)
		query.exclude = exclude
		query.collision_mask = 1
		var result := get_world_3d().direct_space_state.intersect_ray(query)
		if result.is_empty():
			continue
		var hit_object: Object = result.get("collider")
		if hit_object != null and hit_object.has_method("take_damage"):
			var hit_position: Vector3 = result.get("position")
			var headshot := hit_object is Node3D and hit_position.y - (hit_object as Node3D).global_position.y > 1.35
			var damage := float(w["damage"])
			var dist := origin.distance_to(hit_position)
			var falloff := float(w["falloff"])
			if dist > falloff:
				damage *= clampf(1.0 - (dist - falloff) / falloff, 0.25, 1.0)
			var final_damage := int(round(damage)) * (HEADSHOT_MULTIPLIER if headshot else 1)
			hit_object.take_damage(final_damage, display_name)
			any_hit = true
			any_headshot = any_headshot or headshot
	if any_hit:
		hit_confirmed.emit(any_headshot)
	else:
		shot_missed.emit()


func take_damage(amount: int, attacker_name: String = "") -> void:
	if defeated or amount <= 0:
		return
	if attacker_name != "":
		last_attacker = attacker_name
	var remaining := amount
	if armor > 0:
		var absorbed := mini(armor, remaining)
		armor -= absorbed
		remaining -= absorbed
	if remaining > 0:
		health = maxi(0, health - remaining)
	vitals_changed.emit(health, armor)
	damaged.emit(amount)
	if health <= 0:
		defeated = true
		fire_held = false
		velocity = Vector3.ZERO
		move_direction = Vector2.ZERO
		pressed_directions.clear()
		jump_requested = false
		running = false
		aim_toggle = false
		_update_aim_visuals()
		muzzle_timer = 0.0
		muzzle_flash.visible = false
		muzzle_light.visible = false
		if is_instance_valid(weapon_root):
			weapon_root.visible = false
		player_defeated.emit()


func reload_weapon() -> void:
	var w := weapon_data()
	if defeated or reloading or current_ammo() >= int(w["mag"]) or reserve_ammo() <= 0:
		return
	reloading = true
	var reloading_index := weapon_index
	await get_tree().create_timer(float(w["reload"])).timeout
	if not is_inside_tree():
		return
	reloading = false
	if defeated or weapon_index != reloading_index:
		return
	var loaded := mini(int(w["mag"]) - current_ammo(), reserve_ammo())
	mag_ammo[weapon_index] = current_ammo() + loaded
	reserve_ammo_list[weapon_index] = reserve_ammo() - loaded
	ammo_changed.emit(current_ammo(), reserve_ammo())


func _process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if fire_held and bool(weapon_data()["auto"]) and fire_cooldown <= 0.0:
		fire_weapon()
	if active and not OS.has_feature("android"):
		_update_aim_visuals()
	recoil_pitch = move_toward(recoil_pitch, 0.0, 9.0 * delta)
	recoil_yaw = move_toward(recoil_yaw, 0.0, 9.0 * delta)
	camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch
	camera_pivot.rotation_degrees.y = recoil_yaw
	viewmodel_kick = move_toward(viewmodel_kick, 0.0, 0.55 * delta)
	if is_on_floor() and velocity.length() > 0.5:
		bob_time += delta * velocity.length() * 1.6
	_place_viewmodel(delta)
	if muzzle_timer > 0.0:
		muzzle_timer -= delta
		if muzzle_timer <= 0.0:
			muzzle_flash.visible = false
			muzzle_light.visible = false


func _physics_process(delta: float) -> void:
	if defeated or not active:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	var keyboard := Vector2.ZERO
	if Input.is_action_pressed("move_forward"):
		keyboard.y -= 1.0
	if Input.is_action_pressed("move_back"):
		keyboard.y += 1.0
	if Input.is_action_pressed("move_left"):
		keyboard.x -= 1.0
	if Input.is_action_pressed("move_right"):
		keyboard.x += 1.0
	var input_vector := move_direction
	if keyboard.length() > 0.01:
		input_vector = keyboard.normalized()
	if Input.is_action_just_pressed("jump"):
		jump_requested = true
	if Input.is_action_just_pressed("reload"):
		reload_weapon()
	set_running(Input.is_action_pressed("run") or running and pressed_directions.size() > 0)
	if Input.is_action_just_pressed("fire"):
		fire_held = true
		fire_weapon()
	elif Input.is_action_pressed("fire"):
		fire_held = true
	elif not OS.has_feature("android"):
		fire_held = false

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump_requested:
		velocity.y = JUMP_VELOCITY
	jump_requested = false

	var direction := global_transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.01 else Vector3.ZERO
	var speed := AIM_SPEED if aiming else (RUN_SPEED if running else WALK_SPEED)
	speed *= float(weapon_data()["speed_mult"])
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()
	global_position.x = clampf(global_position.x, -48.0, 48.0)
	global_position.z = clampf(global_position.z, -48.0, 48.0)

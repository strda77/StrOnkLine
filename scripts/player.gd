extends CharacterBody3D
## Pemain StrOnkLine: gerak third-person (sentuh + keyboard/mouse),
## senjata hitscan, HP/armor, dan pickup. Ditulis untuk Godot 4.4.

signal ammo_changed(current: int, reserve: int)
signal aim_changed(active: bool)
signal weapon_fired
signal hit_confirmed(headshot: bool)
signal shot_missed
signal vitals_changed(health: int, armor: int)
signal player_defeated
signal damaged(amount: int)

const WALK_SPEED := 5.2
const RUN_SPEED := 8.2
const AIM_SPEED := 3.2
const JUMP_VELOCITY := 5.2
const GRAVITY := 18.0
const TOUCH_SENSITIVITY := 0.12
const MOUSE_SENSITIVITY := 0.0022

const MAX_HEALTH := 100
const MAX_ARMOR := 100
const MAGAZINE_SIZE := 30
const MAX_RESERVE := 300
const RELOAD_TIME := 1.6
const FIRE_INTERVAL := 0.12
const NORMAL_FOV := 75.0
const AIM_FOV := 48.0
const BASE_DAMAGE := 25
const HEADSHOT_MULTIPLIER := 2

const HIP_RECOIL := 2.0
const AIM_RECOIL := 1.2
const RECOIL_RECOVERY := 8.0

var active := false
var move_direction := Vector2.ZERO
var pressed_directions: Dictionary = {}
var jump_requested := false
var running := false
var fire_held := false

var camera_pivot: Node3D
var camera: Camera3D
var camera_pitch := -12.0
var camera_touch_index := -1

var weapon: Node3D
var muzzle_flash: MeshInstance3D
var muzzle_light: OmniLight3D
var muzzle_timer := 0.0

var recoil_pitch := 0.0
var recoil_yaw := 0.0

var health := MAX_HEALTH
var armor := MAX_ARMOR
var defeated := false
var aiming := false
var reloading := false
var current_ammo := MAGAZINE_SIZE
var reserve_ammo := 120
var fire_cooldown := 0.0


func _ready() -> void:
	name = "Player"
	_build_body()
	_build_camera()
	_build_weapon()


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

	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.38
	mesh.height = 1.8
	body.mesh = mesh
	body.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.45, 0.42)
	material.roughness = 0.85
	body.material_override = material
	add_child(body)

	# Pita kepala oranye supaya pemain mudah dikenali dari jauh (LAN).
	var band := MeshInstance3D.new()
	var band_mesh := BoxMesh.new()
	band_mesh.size = Vector3(0.62, 0.12, 0.62)
	band.mesh = band_mesh
	band.position.y = 1.62
	var band_material := StandardMaterial3D.new()
	band_material.albedo_color = Color(0.95, 0.55, 0.15)
	band.material_override = band_material
	add_child(band)


func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.5
	camera_pivot.rotation_degrees.x = camera_pitch
	add_child(camera_pivot)

	var arm := SpringArm3D.new()
	arm.spring_length = 5.0
	camera_pivot.add_child(arm)

	camera = Camera3D.new()
	camera.position = Vector3(0.7, 0.3, 0.5)
	camera.fov = NORMAL_FOV
	camera.current = true
	arm.add_child(camera)


func _build_weapon() -> void:
	weapon = Node3D.new()
	weapon.name = "AssaultRifle"
	weapon.position = Vector3(0.42, -0.32, -0.75)
	camera.add_child(weapon)
	_add_weapon_part(Vector3.ZERO, Vector3(0.12, 0.13, 0.55), Color(0.12, 0.14, 0.12))
	_add_weapon_part(Vector3(0, -0.02, -0.36), Vector3(0.055, 0.055, 0.42), Color(0.07, 0.08, 0.07))
	_add_weapon_part(Vector3(0, -0.15, 0.08), Vector3(0.09, 0.22, 0.12), Color(0.16, 0.17, 0.14))
	_add_weapon_part(Vector3(0, 0.11, 0.03), Vector3(0.07, 0.07, 0.22), Color(0.08, 0.09, 0.08))

	muzzle_flash = MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.09
	flash_mesh.height = 0.18
	muzzle_flash.mesh = flash_mesh
	muzzle_flash.position = Vector3(0, -0.02, -0.67)
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.albedo_color = Color(1.0, 0.65, 0.12)
	flash_material.emission_enabled = true
	flash_material.emission = Color(1.0, 0.35, 0.05)
	muzzle_flash.material_override = flash_material
	weapon.add_child(muzzle_flash)
	muzzle_flash.visible = false

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0, -0.02, -0.7)
	muzzle_light.light_color = Color(1.0, 0.55, 0.18)
	muzzle_light.light_energy = 2.0
	muzzle_light.omni_range = 2.5
	muzzle_light.shadow_enabled = false
	weapon.add_child(muzzle_light)
	muzzle_light.visible = false


func _add_weapon_part(part_position: Vector3, part_size: Vector3, part_color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = part_size
	part.mesh = mesh
	part.position = part_position
	var material := StandardMaterial3D.new()
	material.albedo_color = part_color
	material.metallic = 0.35
	material.roughness = 0.65
	part.material_override = material
	weapon.add_child(part)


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
		camera_pitch = clampf(camera_pitch - event.relative.y * MOUSE_SENSITIVITY * 57.2958, -55.0, 65.0)
		camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not OS.has_feature("android") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func rotate_camera(delta_position: Vector2) -> void:
	rotate_y(-delta_position.x * TOUCH_SENSITIVITY * 0.01)
	camera_pitch = clampf(camera_pitch - delta_position.y * TOUCH_SENSITIVITY, -55.0, 65.0)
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
	if defeated or aiming == value:
		return
	aiming = value
	camera.fov = AIM_FOV if aiming else NORMAL_FOV
	weapon.position.x = 0.25 if aiming else 0.42
	weapon.position.y = -0.28 if aiming else -0.32
	aim_changed.emit(aiming)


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
	if defeated or reserve_ammo >= MAX_RESERVE:
		return false
	reserve_ammo = mini(MAX_RESERVE, reserve_ammo + amount)
	ammo_changed.emit(current_ammo, reserve_ammo)
	return true


func apply_recoil() -> void:
	var amount := AIM_RECOIL if aiming else HIP_RECOIL
	recoil_pitch = minf(recoil_pitch + amount, 8.0)
	recoil_yaw = clampf(recoil_yaw + randf_range(-0.35, 0.35), -2.0, 2.0)
	camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch
	camera_pivot.rotation_degrees.y = recoil_yaw


func fire_weapon() -> void:
	if not active or defeated or reloading or fire_cooldown > 0.0:
		return
	if current_ammo <= 0:
		reload_weapon()
		return
	current_ammo -= 1
	fire_cooldown = FIRE_INTERVAL
	ammo_changed.emit(current_ammo, reserve_ammo)
	weapon_fired.emit()
	apply_recoil()
	muzzle_timer = 0.07
	muzzle_flash.visible = true
	muzzle_light.visible = true
	if OS.has_feature("android"):
		Input.vibrate_handheld(25)

	var center := get_viewport().get_visible_rect().size / 2.0
	var origin := camera.project_ray_origin(center)
	var direction := camera.project_ray_normal(center)
	if not aiming:
		# Sebaran tembakan dari pinggul; membidik membuatnya lurus.
		direction = (direction + Vector3(randf_range(-0.012, 0.012), randf_range(-0.012, 0.012), 0)).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 200.0)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		shot_missed.emit()
		return
	var hit_object: Object = result.get("collider")
	if hit_object != null and hit_object.has_method("take_damage"):
		var hit_position: Vector3 = result.get("position")
		var headshot := hit_object is Node3D and hit_position.y - (hit_object as Node3D).global_position.y > 1.35
		hit_object.take_damage(BASE_DAMAGE * HEADSHOT_MULTIPLIER if headshot else BASE_DAMAGE)
		hit_confirmed.emit(headshot)
	else:
		shot_missed.emit()


func take_damage(amount: int) -> void:
	if defeated or amount <= 0:
		return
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
		if aiming:
			set_aim(false)
		muzzle_timer = 0.0
		muzzle_flash.visible = false
		muzzle_light.visible = false
		player_defeated.emit()


func reload_weapon() -> void:
	if defeated or reloading or current_ammo >= MAGAZINE_SIZE or reserve_ammo <= 0:
		return
	reloading = true
	await get_tree().create_timer(RELOAD_TIME).timeout
	if not is_inside_tree():
		return
	reloading = false
	if defeated:
		return
	var loaded := mini(MAGAZINE_SIZE - current_ammo, reserve_ammo)
	current_ammo += loaded
	reserve_ammo -= loaded
	ammo_changed.emit(current_ammo, reserve_ammo)


func _process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if fire_held and fire_cooldown <= 0.0:
		fire_weapon()
	recoil_pitch = move_toward(recoil_pitch, 0.0, RECOIL_RECOVERY * delta)
	recoil_yaw = move_toward(recoil_yaw, 0.0, RECOIL_RECOVERY * delta)
	camera_pivot.rotation_degrees.x = camera_pitch - recoil_pitch
	camera_pivot.rotation_degrees.y = recoil_yaw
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

	# Keyboard (desktop) digabung dengan tombol sentuh.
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
	if Input.is_action_pressed("fire"):
		fire_held = true
	elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		# Tombol FIRE sentuh mengatur fire_held lewat set_fire_held;
		# di desktop, lepas klik = berhenti menembak.
		if not OS.has_feature("android"):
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
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()
	# Arena dibatasi pagar tak terlihat di tepi tanah 100x100.
	global_position.x = clampf(global_position.x, -48.0, 48.0)
	global_position.z = clampf(global_position.z, -48.0, 48.0)

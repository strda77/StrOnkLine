extends CharacterBody3D
## Bot StrOnkLine v0.3.0: bertarung dalam tim (Team Death Match) atau
## bebas (Death Match). Mencari musuh terdekat (pemain atau bot lawan),
## menembak dari jarak menengah, memukul dari dekat, menghindar rintangan,
## dan hidup lagi (respawn) setelah kalah. Godot 4.4.

signal enemy_defeated(bot: CharacterBody3D)

const GRAVITY := 18.0
const DETECTION_RANGE := 55.0
const MELEE_RANGE := 2.1
const SHOOT_RANGE := 30.0
const TEAM_COLORS := [Color(0.15, 0.40, 0.85), Color(0.80, 0.16, 0.12), Color(0.75, 0.55, 0.15)]

var bot_name := "Bot"
var display_name := "Bot"
var team := 1  # 0 Biru, 1 Merah, 2 bebas (semua musuh)
var max_health := 100
var health := 100
var move_speed := 3.8
var melee_damage := 12
var shot_damage := 7
var shot_interval := 1.0
var accuracy := 0.45
var last_attacker := ""
var kills := 0
var deaths := 0

var player: Node3D
var target: Node3D
var defeated := false
var attack_timer := 0.0
var strafe_direction := 1.0
var strafe_timer := 0.0
var retarget_timer := 0.0
var wander_target := Vector3.ZERO
var wander_timer := 0.0

var stuck_check_timer := 0.0
var stuck_time := 0.0
var last_position := Vector3.ZERO
var escape_timer := 0.0
var escape_direction := Vector3.ZERO
var recovery_cooldown := 0.0

var body_mesh: MeshInstance3D
var body_material: StandardMaterial3D
var health_label: Label3D
var tracer: MeshInstance3D
var tracer_timer := 0.0
var collision_shape: CollisionShape3D


func _ready() -> void:
	name = "BotEnemy"
	add_to_group("combatants")
	_build_body()
	last_position = global_position
	strafe_direction = 1.0 if randf() < 0.5 else -1.0
	wander_target = global_position


func setup(p_name: String, p_team: int, hp: int, speed: float, melee: int, shot: int, interval: float, acc: float) -> void:
	bot_name = p_name
	display_name = p_name
	team = p_team
	max_health = hp
	health = hp
	move_speed = speed
	melee_damage = melee
	shot_damage = shot
	shot_interval = interval
	accuracy = acc
	if is_instance_valid(body_material):
		body_material.albedo_color = TEAM_COLORS[clampi(team, 0, 2)]
	_refresh_label()


func set_player(p: Node3D) -> void:
	player = p


func set_zone(_center: Vector3, _radius: float) -> void:
	pass  # Mode FPS v0.3.0 tidak memakai zona; dipertahankan untuk kompatibilitas.


func _build_body() -> void:
	collision_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	collision_shape.shape = capsule
	collision_shape.position.y = 0.9
	add_child(collision_shape)

	body_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.8
	body_mesh.mesh = mesh
	body_mesh.position.y = 0.9
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = TEAM_COLORS[clampi(team, 0, 2)]
	body_material.roughness = 0.85
	body_mesh.material_override = body_material
	add_child(body_mesh)

	# Rompi gelap + senjata sederhana supaya siluetnya seperti prajurit.
	var vest := MeshInstance3D.new()
	var vest_mesh := BoxMesh.new()
	vest_mesh.size = Vector3(0.62, 0.7, 0.5)
	vest.mesh = vest_mesh
	vest.position.y = 1.15
	var vest_material := StandardMaterial3D.new()
	vest_material.albedo_color = Color(0.13, 0.15, 0.13)
	vest.material_override = vest_material
	add_child(vest)

	var gun := MeshInstance3D.new()
	var gun_mesh := BoxMesh.new()
	gun_mesh.size = Vector3(0.09, 0.11, 0.68)
	gun.mesh = gun_mesh
	gun.position = Vector3(0.42, 1.22, -0.38)
	var gun_material := StandardMaterial3D.new()
	gun_material.albedo_color = Color(0.10, 0.10, 0.10)
	gun.material_override = gun_material
	add_child(gun)

	health_label = Label3D.new()
	health_label.position.y = 2.15
	health_label.font_size = 36
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(health_label)
	_refresh_label()

	tracer = MeshInstance3D.new()
	var tracer_mesh := BoxMesh.new()
	tracer_mesh.size = Vector3(0.03, 0.03, 1.0)
	tracer.mesh = tracer_mesh
	var tracer_material := StandardMaterial3D.new()
	tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer_material.albedo_color = Color(1.0, 0.75, 0.25)
	tracer.material_override = tracer_material
	tracer.visible = false
	add_child(tracer)


func _refresh_label() -> void:
	if is_instance_valid(health_label):
		health_label.text = "%s  %d HP" % [bot_name, health]
		health_label.modulate = TEAM_COLORS[clampi(team, 0, 2)].lightened(0.45)


func take_damage(amount: int, attacker_name: String = "") -> void:
	if defeated or amount <= 0:
		return
	if attacker_name != "":
		last_attacker = attacker_name
	health = maxi(0, health - amount)
	_refresh_label()
	if health <= 0:
		defeated = true
		deaths += 1
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		body_mesh.visible = false
		tracer.visible = false
		health_label.text = "%s ELIMINASI" % bot_name
		if is_instance_valid(collision_shape):
			collision_shape.set_deferred("disabled", true)
		enemy_defeated.emit(self)


func revive(pos: Vector3) -> void:
	global_position = pos
	health = max_health
	defeated = false
	last_attacker = ""
	target = null
	velocity = Vector3.ZERO
	collision_layer = 1
	collision_mask = 1
	body_mesh.visible = true
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", false)
	_refresh_label()


func _is_enemy(node: Node) -> bool:
	if node == self or not is_instance_valid(node):
		return false
	if bool(node.get("defeated")):
		return false
	if team == 2:
		return true
	return int(node.get("team")) != team


func _acquire_target() -> void:
	var best: Node3D = null
	var best_dist := DETECTION_RANGE
	for node in get_tree().get_nodes_in_group("combatants"):
		if not _is_enemy(node):
			continue
		var dist := global_position.distance_to((node as Node3D).global_position)
		if dist < best_dist:
			best_dist = dist
			best = node
	target = best


func _can_see(node: Node3D) -> bool:
	if not is_instance_valid(node):
		return false
	var origin := global_position + Vector3.UP * 1.35
	var dest := node.global_position + Vector3.UP * 1.1
	var query := PhysicsRayQueryParameters3D.create(origin, dest)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return not result.is_empty() and result.get("collider") == node


func _shoot_at(node: Node3D) -> void:
	var from := global_position + Vector3(0.42, 1.22, 0)
	var to := node.global_position + Vector3.UP * 1.1
	var length := from.distance_to(to)
	tracer.visible = true
	tracer_timer = 0.06
	tracer.global_position = (from + to) / 2.0
	tracer.scale = Vector3(1, 1, length)
	if length > 0.01:
		tracer.look_at(to, Vector3.UP)
	if randf() < accuracy and node.has_method("take_damage"):
		node.take_damage(shot_damage, bot_name)


func _avoid(direction: Vector3) -> Vector3:
	var origin := global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.5)
	query.exclude = [get_rid()]
	if is_instance_valid(target):
		query.exclude.append(target.get_rid())
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	var result := space.intersect_ray(query)
	if result.is_empty():
		return direction
	var side := Vector3(-direction.z, 0.0, direction.x)
	for candidate in [(direction + side).normalized(), (direction - side).normalized()]:
		var side_query := PhysicsRayQueryParameters3D.create(origin, origin + candidate * 2.5)
		side_query.exclude = query.exclude
		side_query.collision_mask = 1
		if space.intersect_ray(side_query).is_empty():
			return candidate
	var normal: Vector3 = result.get("normal")
	var avoidance := direction + normal * 1.5
	avoidance.y = 0.0
	return avoidance.normalized() if avoidance.length() > 0.01 else direction


func _recover(delta: float, direction: Vector3) -> Vector3:
	escape_timer = maxf(0.0, escape_timer - delta)
	recovery_cooldown = maxf(0.0, recovery_cooldown - delta)
	if escape_timer > 0.0:
		return escape_direction
	if recovery_cooldown > 0.0 or direction.length() < 0.01:
		return direction
	stuck_check_timer += delta
	if stuck_check_timer >= 0.6:
		var moved := global_position.distance_to(last_position)
		last_position = global_position
		stuck_time = stuck_time + stuck_check_timer if moved < 0.2 else 0.0
		stuck_check_timer = 0.0
	if stuck_time >= 1.5:
		stuck_time = 0.0
		escape_timer = 1.0
		recovery_cooldown = 2.5
		var side := Vector3(-direction.z, 0.0, direction.x)
		escape_direction = (direction * 0.5 + side * (1.0 if randf() < 0.5 else -1.0)).normalized()
		return escape_direction
	return direction


func _physics_process(delta: float) -> void:
	if tracer_timer > 0.0:
		tracer_timer -= delta
		if tracer_timer <= 0.0:
			tracer.visible = false
	if defeated:
		return
	attack_timer = maxf(0.0, attack_timer - delta)
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_timer = randf_range(1.2, 2.4)
		strafe_direction = -strafe_direction
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	retarget_timer -= delta
	if retarget_timer <= 0.0 or not is_instance_valid(target) or bool(target.get("defeated")):
		retarget_timer = 0.7
		_acquire_target()

	if not is_instance_valid(target):
		# Tidak ada musuh terlihat: patroli ke titik acak arena.
		wander_timer -= delta
		if wander_timer <= 0.0 or global_position.distance_to(wander_target) < 2.0:
			wander_timer = randf_range(4.0, 8.0)
			wander_target = Vector3(randf_range(-34, 34), 0, randf_range(-34, 34))
		var to_wander := wander_target - global_position
		to_wander.y = 0.0
		var wdir := to_wander.normalized() if to_wander.length() > 0.5 else Vector3.ZERO
		wdir = _avoid(_recover(delta, wdir))
		velocity.x = wdir.x * move_speed * 0.8
		velocity.z = wdir.z * move_speed * 0.8
		if wdir.length() > 0.1:
			_face(global_position + wdir)
		move_and_slide()
		_clamp_arena()
		return

	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	var direction := to_target.normalized() if distance > 0.01 else Vector3.ZERO
	_face(target.global_position)

	if distance <= MELEE_RANGE:
		velocity.x = 0.0
		velocity.z = 0.0
		if attack_timer <= 0.0 and _can_see(target):
			attack_timer = 1.0
			if target.has_method("take_damage"):
				target.take_damage(melee_damage, bot_name)
	elif distance <= SHOOT_RANGE and _can_see(target):
		var side := Vector3(-direction.z, 0.0, direction.x) * strafe_direction
		var move := (side * 0.8 + direction * 0.35).normalized()
		move = _avoid(_recover(delta, move))
		velocity.x = move.x * move_speed * 0.75
		velocity.z = move.z * move_speed * 0.75
		if attack_timer <= 0.0:
			attack_timer = shot_interval * randf_range(0.85, 1.2)
			_shoot_at(target)
	else:
		direction = _avoid(_recover(delta, direction))
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	move_and_slide()
	_clamp_arena()


func _clamp_arena() -> void:
	global_position.x = clampf(global_position.x, -48.0, 48.0)
	global_position.z = clampf(global_position.z, -48.0, 48.0)


func _face(dest: Vector3) -> void:
	var flat := Vector3(dest.x, global_position.y, dest.z)
	if global_position.distance_to(flat) > 0.05:
		look_at(flat, Vector3.UP)

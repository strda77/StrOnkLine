extends CharacterBody3D
## Bot musuh StrOnkLine: mengejar, menembak dari jarak menengah,
## memukul dari dekat, menghindar rintangan, dan masuk ke zona aman.

signal enemy_defeated(bot: CharacterBody3D)

const GRAVITY := 18.0
const DETECTION_RANGE := 42.0
const MELEE_RANGE := 2.1
const SHOOT_RANGE := 24.0

var bot_name := "Bot"
var max_health := 100
var health := 100
var move_speed := 3.6
var melee_damage := 10
var shot_damage := 6
var shot_interval := 1.1
var accuracy := 0.45

var player: Node3D
var defeated := false
var attack_timer := 0.0
var strafe_direction := 1.0
var strafe_timer := 0.0
var zone_center := Vector3.ZERO
var zone_radius := 999.0

var stuck_check_timer := 0.0
var stuck_time := 0.0
var last_position := Vector3.ZERO
var escape_timer := 0.0
var escape_direction := Vector3.ZERO
var recovery_cooldown := 0.0

var body_mesh: MeshInstance3D
var health_label: Label3D
var tracer: MeshInstance3D
var tracer_timer := 0.0


func _ready() -> void:
	name = "BotEnemy"
	_build_body()
	last_position = global_position
	strafe_direction = 1.0 if randf() < 0.5 else -1.0


func setup(display_name: String, hp: int, speed: float, melee: int, shot: int, interval: float, acc: float) -> void:
	bot_name = display_name
	max_health = hp
	health = hp
	move_speed = speed
	melee_damage = melee
	shot_damage = shot
	shot_interval = interval
	accuracy = acc
	if is_instance_valid(health_label):
		_refresh_label()


func set_player(target: Node3D) -> void:
	player = target


func set_zone(center: Vector3, radius: float) -> void:
	zone_center = center
	zone_radius = radius


func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)

	body_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.8
	body_mesh.mesh = mesh
	body_mesh.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.65, 0.14, 0.10)
	material.roughness = 0.85
	body_mesh.material_override = material
	add_child(body_mesh)

	# Senjata sederhana di tangan kanan.
	var gun := MeshInstance3D.new()
	var gun_mesh := BoxMesh.new()
	gun_mesh.size = Vector3(0.09, 0.11, 0.62)
	gun.mesh = gun_mesh
	gun.position = Vector3(0.42, 1.15, -0.35)
	var gun_material := StandardMaterial3D.new()
	gun_material.albedo_color = Color(0.10, 0.10, 0.10)
	gun.material_override = gun_material
	add_child(gun)

	health_label = Label3D.new()
	health_label.position.y = 2.15
	health_label.font_size = 36
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_label.modulate = Color(1.0, 0.75, 0.65)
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


func take_damage(amount: int) -> void:
	if defeated or amount <= 0:
		return
	health = maxi(0, health - amount)
	_refresh_label()
	if health <= 0:
		defeated = true
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		body_mesh.visible = false
		tracer.visible = false
		health_label.text = "%s ELIMINASI" % bot_name
		var collision := get_node_or_null("CollisionShape3D")
		if collision:
			collision.set_deferred("disabled", true)
		enemy_defeated.emit(self)


func _can_see_player() -> bool:
	if not is_instance_valid(player):
		return false
	var origin := global_position + Vector3.UP * 1.2
	var target := player.global_position + Vector3.UP * 1.1
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return not result.is_empty() and result.get("collider") == player


func _shoot_at_player() -> void:
	# Garis tembak sesaat dari bot ke arah pemain.
	var from := global_position + Vector3(0.42, 1.15, 0)
	var to := player.global_position + Vector3.UP * 1.1
	var length := from.distance_to(to)
	tracer.visible = true
	tracer_timer = 0.06
	tracer.global_position = (from + to) / 2.0
	tracer.scale = Vector3(1, 1, length)
	if length > 0.01:
		tracer.look_at(to, Vector3.UP)
	if randf() < accuracy and player.has_method("take_damage"):
		player.take_damage(shot_damage)


func _avoid(direction: Vector3) -> Vector3:
	var origin := global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.5)
	query.exclude = [get_rid()]
	if is_instance_valid(player):
		query.exclude.append(player.get_rid())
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

	var outside_zone := Vector2(global_position.x - zone_center.x, global_position.z - zone_center.z).length() > zone_radius
	if not is_instance_valid(player) or player.get("defeated") == true:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	var direction := to_player.normalized() if distance > 0.01 else Vector3.ZERO

	# Di luar zona: utamakan masuk zona aman.
	if outside_zone:
		var to_center := zone_center - global_position
		to_center.y = 0.0
		direction = to_center.normalized()
		direction = _avoid(_recover(delta, direction))
		velocity.x = direction.x * move_speed * 1.15
		velocity.z = direction.z * move_speed * 1.15
		_face(player.global_position)
		move_and_slide()
		return

	if distance > DETECTION_RANGE:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_face(player.global_position)
	if distance <= MELEE_RANGE:
		velocity.x = 0.0
		velocity.z = 0.0
		if attack_timer <= 0.0 and _can_see_player():
			attack_timer = 1.0
			if player.has_method("take_damage"):
				player.take_damage(melee_damage)
	elif distance <= SHOOT_RANGE and _can_see_player():
		# Menembak sambil bergerak menyamping, sesekali mendekat.
		var side := Vector3(-direction.z, 0.0, direction.x) * strafe_direction
		var move := (side * 0.8 + direction * 0.35).normalized()
		move = _avoid(_recover(delta, move))
		velocity.x = move.x * move_speed * 0.75
		velocity.z = move.z * move_speed * 0.75
		if attack_timer <= 0.0:
			attack_timer = shot_interval * randf_range(0.85, 1.2)
			_shoot_at_player()
	else:
		direction = _avoid(_recover(delta, direction))
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	move_and_slide()
	global_position.x = clampf(global_position.x, -48.0, 48.0)
	global_position.z = clampf(global_position.z, -48.0, 48.0)


func _face(target: Vector3) -> void:
	var flat := Vector3(target.x, global_position.y, target.z)
	if global_position.distance_to(flat) > 0.05:
		look_at(flat, Vector3.UP)

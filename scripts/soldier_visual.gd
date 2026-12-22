extends Node3D
## Visual prajurit StrOnkLine v0.3.1: karakter 3D berartikulasi prosedural
## (kepala+helm, torso+rompi, lengan atas/bawah, kaki atas/bawah, senjata
## di tangan) dibangun dari geometri sederhana orisinal, tanpa aset
## eksternal, ringan untuk HP lemah. Animasi prosedural: jalan/lari
## (ayunan lengan-kaki + tekukan lutut/siku), membidik, menembak
## (recoil), memukul, kena tembak (tersentak), mati (jatuh), respawn.
## Ini bukan model rigged/skinned sungguhan; sendi diputar dari kode.

var moving_speed := 0.0
var aiming := false
var airborne := false

var _phase := 0.0
var _aim_blend := 0.0
var _recoil := 0.0
var _flinch := 0.0
var _melee := 0.0
var _dead := false
var _death_t := 0.0
var _spawn_pop := 0.0
var _time := 0.0

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _shoulder_l: Node3D
var _shoulder_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _gun: Node3D
var _team_materials: Array[StandardMaterial3D] = []
var _team_dark_materials: Array[StandardMaterial3D] = []


func _mat(color: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = pos
	part.material_override = material
	parent.add_child(part)
	return part


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


func _ready() -> void:
	_build()


func set_team_color(color: Color) -> void:
	for m in _team_materials:
		m.albedo_color = color
	for m in _team_dark_materials:
		m.albedo_color = color.darkened(0.45)


func _build() -> void:
	var uniform := _mat(Color(0.15, 0.40, 0.85))
	var uniform_dark := _mat(Color(0.08, 0.22, 0.47))
	_team_materials = [uniform]
	_team_dark_materials = [uniform_dark]
	var vest := _mat(Color(0.13, 0.15, 0.13))
	var pants := _mat(Color(0.16, 0.17, 0.19))
	var skin := _mat(Color(0.80, 0.60, 0.44), 0.7)
	var dark := _mat(Color(0.09, 0.09, 0.10), 0.6)
	var boot := _mat(Color(0.07, 0.07, 0.07))

	_hips = _pivot(self, Vector3(0, 0.95, 0))
	_box(_hips, Vector3(0, 0.02, 0), Vector3(0.40, 0.20, 0.26), pants)  # pinggul
	_box(_hips, Vector3(0, 0.13, 0), Vector3(0.42, 0.07, 0.28), dark)  # ikat pinggang

	_torso = _pivot(_hips, Vector3(0, 0.10, 0))
	_box(_torso, Vector3(0, 0.24, 0), Vector3(0.48, 0.50, 0.30), uniform)  # dada
	_box(_torso, Vector3(0, 0.22, -0.03), Vector3(0.52, 0.42, 0.36), vest)  # rompi
	_box(_torso, Vector3(0, 0.30, -0.23), Vector3(0.36, 0.22, 0.06), dark)  # plat dada
	_box(_torso, Vector3(-0.13, 0.10, -0.23), Vector3(0.11, 0.14, 0.06), vest)  # kantong mag
	_box(_torso, Vector3(0.13, 0.10, -0.23), Vector3(0.11, 0.14, 0.06), vest)
	_box(_torso, Vector3(0, 0.24, 0.21), Vector3(0.38, 0.40, 0.12), vest)  # ransel

	_head = _pivot(_torso, Vector3(0, 0.55, 0))
	_box(_head, Vector3(0, 0.13, 0), Vector3(0.27, 0.30, 0.27), skin)  # kepala
	_box(_head, Vector3(0, 0.24, 0.01), Vector3(0.34, 0.18, 0.34), uniform_dark)  # helm
	_box(_head, Vector3(0, 0.16, -0.16), Vector3(0.34, 0.05, 0.10), uniform_dark)  # pinggiran helm
	_box(_head, Vector3(0, 0.13, -0.145), Vector3(0.24, 0.09, 0.03), dark)  # visor/kacamata
	_box(_head, Vector3(0, 0.02, -0.12), Vector3(0.22, 0.10, 0.08), vest)  # penutup wajah bawah

	# Lengan: bahu -> lengan atas -> siku -> lengan bawah + sarung tangan.
	_shoulder_l = _pivot(_torso, Vector3(-0.32, 0.42, 0))
	_shoulder_r = _pivot(_torso, Vector3(0.32, 0.42, 0))
	for shoulder in [_shoulder_l, _shoulder_r]:
		_box(shoulder, Vector3(0, 0.02, 0), Vector3(0.19, 0.16, 0.19), uniform_dark)  # bantalan bahu
		_box(shoulder, Vector3(0, -0.17, 0), Vector3(0.15, 0.34, 0.15), uniform)
	_elbow_l = _pivot(_shoulder_l, Vector3(0, -0.34, 0))
	_elbow_r = _pivot(_shoulder_r, Vector3(0, -0.34, 0))
	for elbow in [_elbow_l, _elbow_r]:
		_box(elbow, Vector3(0, -0.14, 0), Vector3(0.13, 0.28, 0.13), uniform_dark)
		_box(elbow, Vector3(0, -0.32, 0), Vector3(0.12, 0.12, 0.12), dark)  # sarung tangan

	# Senjata di tangan kanan (mengikuti ayunan lengan).
	_gun = _pivot(_elbow_r, Vector3(0, -0.34, -0.06))
	_box(_gun, Vector3(0, 0, -0.16), Vector3(0.07, 0.10, 0.52), dark)  # badan
	_box(_gun, Vector3(0, 0.01, -0.55), Vector3(0.035, 0.035, 0.30), dark)  # laras
	_box(_gun, Vector3(0, -0.12, -0.12), Vector3(0.05, 0.18, 0.09), dark)  # magasin
	_box(_gun, Vector3(0, 0.08, -0.14), Vector3(0.04, 0.05, 0.16), dark)  # bidikan
	_box(_gun, Vector3(0, -0.02, 0.16), Vector3(0.06, 0.09, 0.20), dark)  # popor
	_box(_gun, Vector3(0, 0.045, -0.30), Vector3(0.075, 0.03, 0.20), uniform)  # aksen warna tim

	# Kaki: pinggul -> paha -> lutut -> betis + sepatu bot.
	_hip_l = _pivot(_hips, Vector3(-0.16, -0.05, 0))
	_hip_r = _pivot(_hips, Vector3(0.16, -0.05, 0))
	for hip in [_hip_l, _hip_r]:
		_box(hip, Vector3(0, -0.22, 0), Vector3(0.18, 0.45, 0.19), pants)
	_knee_l = _pivot(_hip_l, Vector3(0, -0.45, 0))
	_knee_r = _pivot(_hip_r, Vector3(0, -0.45, 0))
	for knee in [_knee_l, _knee_r]:
		_box(knee, Vector3(0, -0.02, -0.09), Vector3(0.17, 0.16, 0.06), vest)  # pelindung lutut
		_box(knee, Vector3(0, -0.21, 0), Vector3(0.15, 0.42, 0.16), pants)
		_box(knee, Vector3(0, -0.44, -0.06), Vector3(0.16, 0.10, 0.30), boot)  # bot


func play_shoot() -> void:
	_recoil = 1.0


func play_melee() -> void:
	_melee = 1.0


func play_hit() -> void:
	_flinch = 1.0


func play_death() -> void:
	_dead = true
	_death_t = 0.0


func reset_pose() -> void:
	_dead = false
	_death_t = 0.0
	_recoil = 0.0
	_flinch = 0.0
	_melee = 0.0
	_spawn_pop = 1.0
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	scale = Vector3.ONE


func _process(delta: float) -> void:
	_time += delta
	_recoil = maxf(0.0, _recoil - delta * 7.0)
	_flinch = maxf(0.0, _flinch - delta * 4.5)
	_melee = maxf(0.0, _melee - delta * 3.2)
	_spawn_pop = maxf(0.0, _spawn_pop - delta * 3.0)
	_aim_blend = move_toward(_aim_blend, 1.0 if aiming and not _dead else 0.0, delta * 6.0)

	if _dead:
		_death_t = minf(1.0, _death_t + delta * 2.2)
		var fall := _death_t * _death_t * (3.0 - 2.0 * _death_t)  # smoothstep
		rotation.x = -fall * PI * 0.5  # jatuh telentang
		position.y = fall * 0.22
		_shoulder_l.rotation.z = fall * 0.9
		_shoulder_r.rotation.z = -fall * 0.7
		_shoulder_l.rotation.x = -fall * 0.4
		_shoulder_r.rotation.x = fall * 0.3
		_hip_l.rotation.x = fall * 0.25
		_hip_r.rotation.x = -fall * 0.15
		_knee_l.rotation.x = fall * 0.5
		_knee_r.rotation.x = fall * 0.2
		return

	rotation.x = 0.0
	var pop := 1.0 - _spawn_pop * 0.25
	scale = Vector3.ONE * pop

	var speed_ratio := clampf(moving_speed / 5.0, 0.0, 1.4)
	if moving_speed > 0.3 and not airborne:
		_phase += delta * (4.0 + moving_speed * 1.7)
	var swing := sin(_phase) * 0.75 * speed_ratio
	var swing2 := sin(_phase + PI) * 0.75 * speed_ratio
	var bob := absf(cos(_phase)) * 0.06 * speed_ratio if moving_speed > 0.3 else sin(_time * 1.8) * 0.012
	position.y = bob

	# Kaki: ayunan berlawanan + lutut menekuk saat kaki mengayun ke depan.
	if airborne:
		_hip_l.rotation.x = -0.55
		_hip_r.rotation.x = 0.35
		_knee_l.rotation.x = 0.85
		_knee_r.rotation.x = 0.45
	else:
		_hip_l.rotation.x = swing
		_hip_r.rotation.x = swing2
		_knee_l.rotation.x = maxf(0.0, -cos(_phase)) * 0.9 * speed_ratio
		_knee_r.rotation.x = maxf(0.0, cos(_phase)) * 0.9 * speed_ratio

	# Lengan: ayun berlawanan kaki saat jalan; terangkat membidik saat aiming.
	var arm_swing_l := swing2 * 0.8
	var arm_swing_r := swing * 0.45  # tangan kanan memegang senjata, ayunan lebih kecil
	_shoulder_l.rotation.x = lerpf(arm_swing_l, -1.25, _aim_blend)
	_shoulder_r.rotation.x = lerpf(arm_swing_r - 0.25, -1.35, _aim_blend)
	_shoulder_l.rotation.z = lerpf(0.10, 0.35, _aim_blend)
	_shoulder_r.rotation.z = lerpf(-0.10, -0.08, _aim_blend)
	_elbow_l.rotation.x = lerpf(-0.35 - maxf(0.0, swing2) * 0.4, -0.55, _aim_blend)
	_elbow_r.rotation.x = lerpf(-0.55, -0.25, _aim_blend)

	# Pukulan jarak dekat: lengan kanan menghantam ke depan.
	if _melee > 0.0:
		var hit := sin((1.0 - _melee) * PI)
		_shoulder_r.rotation.x -= hit * 1.5
		_torso.rotation.y = -hit * 0.45
	else:
		_torso.rotation.y = sin(_phase) * 0.08 * speed_ratio * (1.0 - _aim_blend)

	# Recoil tembakan + tersentak kena tembak.
	_gun.rotation.x = _aim_blend * 1.35 + _recoil * 0.18
	_gun.position.z = -0.06 + _recoil * 0.07
	_torso.rotation.x = _aim_blend * 0.10 + _recoil * 0.07 - _flinch * 0.28
	_head.rotation.x = -_aim_blend * 0.06 - _recoil * 0.05 - _flinch * 0.35
	_head.rotation.z = _flinch * 0.22
	_hips.rotation.z = sin(_phase) * 0.05 * speed_ratio + _flinch * 0.10

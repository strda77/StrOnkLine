extends Node
## Multiplayer LAN StrOnkLine (prototipe jujur, bukan server online publik).
##
## Yang sudah jalan: satu pemain menjadi Host di jaringan Wi-Fi yang sama,
## pemain lain Gabung memakai alamat IP host. Posisi dan arah hadap tiap
## pemain disinkronkan dan ditampilkan sebagai karakter berwarna.
##
## Yang BELUM ada: server khusus (dedicated server), matchmaking,
## akun/login, anti-cheat, dan sinkronisasi damage/HP antar pemain.
## Itu butuh server yang disewa dan dioperasikan — lihat docs/PUBLIKASI.md.

signal status_changed(text: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

const PORT := 7777
const MAX_PLAYERS := 16
const SYNC_INTERVAL := 0.1

var local_player: Node3D
var puppets: Dictionary = {}
var sync_timer := 0.0
var is_online := false


func setup(player_node: Node3D) -> void:
	local_player = player_node
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void:
		status_changed.emit("Terhubung ke host. Selamat bermain!")
	)
	multiplayer.connection_failed.connect(func() -> void:
		is_online = false
		status_changed.emit("Gagal terhubung. Periksa IP host dan Wi-Fi yang sama.")
	)
	multiplayer.server_disconnected.connect(func() -> void:
		is_online = false
		_clear_puppets()
		status_changed.emit("Host terputus.")
	)


func host_game() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS)
	if error != OK:
		status_changed.emit("Gagal membuat host (port %d mungkin dipakai)." % PORT)
		return error
	multiplayer.multiplayer_peer = peer
	is_online = true
	status_changed.emit("Host aktif di port %d. Bagikan IP lokalmu ke teman satu Wi-Fi." % PORT)
	return OK


func join_game(ip_address: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(ip_address.strip_edges(), PORT)
	if error != OK:
		status_changed.emit("Alamat IP tidak valid.")
		return error
	multiplayer.multiplayer_peer = peer
	is_online = true
	status_changed.emit("Menghubungi host %s..." % ip_address.strip_edges())
	return OK


func leave_game() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_online = false
	_clear_puppets()


func _process(delta: float) -> void:
	if not is_online or not is_instance_valid(local_player):
		return
	sync_timer -= delta
	if sync_timer > 0.0:
		return
	sync_timer = SYNC_INTERVAL
	_sync_transform.rpc(local_player.global_position, local_player.rotation.y)


@rpc("any_peer", "unreliable")
func _sync_transform(pos: Vector3, yaw: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender == multiplayer.get_unique_id():
		return
	var puppet := _ensure_puppet(sender)
	puppet.global_position = pos
	puppet.rotation.y = yaw


func _on_peer_connected(peer_id: int) -> void:
	_ensure_puppet(peer_id)
	peer_joined.emit(peer_id)
	status_changed.emit("Pemain %d bergabung." % peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if puppets.has(peer_id):
		(puppets[peer_id] as Node).queue_free()
		puppets.erase(peer_id)
	peer_left.emit(peer_id)
	status_changed.emit("Pemain %d keluar." % peer_id)


func _ensure_puppet(peer_id: int) -> Node3D:
	if puppets.has(peer_id) and is_instance_valid(puppets[peer_id]):
		return puppets[peer_id]
	var puppet := Node3D.new()
	puppet.name = "Peer_%d" % peer_id

	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.38
	mesh.height = 1.8
	body.mesh = mesh
	body.position.y = 0.9
	var material := StandardMaterial3D.new()
	# Warna berbeda tiap pemain, ditentukan dari id-nya.
	material.albedo_color = Color.from_hsv(fmod(float(peer_id) * 0.37, 1.0), 0.65, 0.85)
	body.material_override = material
	puppet.add_child(body)

	var label := Label3D.new()
	label.text = "Pemain %d" % peer_id
	label.position.y = 2.15
	label.font_size = 36
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	puppet.add_child(label)

	get_parent().add_child(puppet)
	puppets[peer_id] = puppet
	return puppet


func _clear_puppets() -> void:
	for peer_id in puppets:
		if is_instance_valid(puppets[peer_id]):
			(puppets[peer_id] as Node).queue_free()
	puppets.clear()

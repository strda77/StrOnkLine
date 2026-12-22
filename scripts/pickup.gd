extends Area3D
## Loot di arena: kotak obat (HP), armor, atau amunisi.
## Berputar dan melayang supaya terlihat dari jauh.

signal collected(kind: String)

const KINDS := {
	"health": {"color": Color(0.25, 0.9, 0.35), "label": "+ HP", "amount": 40},
	"armor": {"color": Color(0.30, 0.65, 1.0), "label": "+ ARMOR", "amount": 50},
	"ammo": {"color": Color(1.0, 0.75, 0.25), "label": "+ AMMO", "amount": 60},
}

var kind := "health"
var taken := false
var base_y := 0.7
var spin := 0.0
var box: MeshInstance3D


func setup(pickup_kind: String) -> void:
	kind = pickup_kind if KINDS.has(pickup_kind) else "health"


func _ready() -> void:
	name = "Pickup_" + kind
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.1
	collision.shape = shape
	collision.position.y = base_y
	add_child(collision)

	box = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.55, 0.55, 0.55)
	box.mesh = mesh
	box.position.y = base_y
	var material := StandardMaterial3D.new()
	material.albedo_color = KINDS[kind]["color"]
	material.emission_enabled = true
	material.emission = KINDS[kind]["color"]
	material.emission_energy_multiplier = 0.55
	box.material_override = material
	add_child(box)

	var label := Label3D.new()
	label.text = KINDS[kind]["label"]
	label.position.y = base_y + 0.65
	label.font_size = 40
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = KINDS[kind]["color"]
	add_child(label)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	spin += delta * 2.2
	if is_instance_valid(box):
		box.rotation.y = spin
		box.position.y = base_y + sin(spin * 1.6) * 0.12


func _on_body_entered(body: Node3D) -> void:
	if taken or not body.has_method("heal"):
		return
	var amount: int = KINDS[kind]["amount"]
	var used := false
	match kind:
		"health":
			used = body.heal(amount)
		"armor":
			used = body.add_armor(amount)
		"ammo":
			used = body.add_ammo(amount)
	if used:
		taken = true
		collected.emit(kind)
		queue_free()

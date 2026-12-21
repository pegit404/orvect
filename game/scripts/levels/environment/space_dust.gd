extends MultiMeshInstance3D
# 掛載於 MultiMeshInstance3D。不需要子節點；MultiMesh 於執行時建立。

@export var count: int = 350
@export var half_size: float = 45.0
@export var dust_material: ShaderMaterial


func _ready() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var speck: BoxMesh = BoxMesh.new()
	speck.size = Vector3.ONE * 0.06
	speck.material = dust_material
	dust_material.set_shader_parameter("half_size", half_size)
	var dust: MultiMesh = MultiMesh.new()
	dust.transform_format = MultiMesh.TRANSFORM_3D
	dust.mesh = speck
	dust.instance_count = count
	for index: int in range(count):
		var point: Vector3 = Vector3(random.randf(), random.randf(), random.randf()) * 2.0 - Vector3.ONE
		dust.set_instance_transform(index, Transform3D(Basis.IDENTITY, point * half_size))
	multimesh = dust
	# 位置由著色器決定，因此放大範圍，避免以原始位置剔除。
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)

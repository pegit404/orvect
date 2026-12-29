extends Node
## 掛在機庫的 Surfaces（Node），不需子節點。同層 StarterShip（Node3D）含整合模型。
## 只調整這個場景的材質副本，保留發光面與維修機構。
const DECK: Shader = preload("res://assets/shaders/hangar_deck.gdshader")
const WET: Shader = preload("res://assets/shaders/hangar_wet.gdshader")
const WEAR: Texture2D = preload("res://assets/textures/hangar_roughness.png")
const RELIEF: Texture2D = preload("res://assets/textures/hangar_normal.png")


const SHADOW_FILTER: String = "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"
var _previous_taa: bool


func _exit_tree() -> void:
	get_viewport().use_taa = _previous_taa
	var quality: int = ProjectSettings.get_setting_with_override(SHADOW_FILTER)
	RenderingServer.directional_soft_shadow_filter_set_quality(quality as RenderingServer.ShadowQuality)


func _ready() -> void:
	_previous_taa = get_viewport().use_taa
	get_viewport().use_taa = true
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var dock: Node3D = $"../StarterShip"
	var finishes: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}
	for node: Node in dock.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var floor_mesh: bool = mesh.name == &"Apron" or mesh.name == &"Hydraulic foundation"
		var equipment: bool = mesh.name in [&"Freight", &"Cradles", &"Turntable", &"Bridge cranes", &"Gallery"]
		if not floor_mesh and not equipment:
			continue
		for index: int in range(mesh.get_surface_override_material_count()):
			var source: StandardMaterial3D = mesh.get_active_material(index) as StandardMaterial3D
			if source == null or source.emission_enabled or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if floor_mesh and source.albedo_texture != null and source.roughness_texture != null:
				var wet: ShaderMaterial = ShaderMaterial.new()
				wet.shader = WET
				wet.set_shader_parameter("base", source.albedo_texture)
				wet.set_shader_parameter("tint", source.albedo_color)
				wet.set_shader_parameter("orm", source.roughness_texture)
				wet.set_shader_parameter("wear", WEAR)
				wet.set_shader_parameter("relief", RELIEF)
				mesh.set_surface_override_material(index, wet)
			elif floor_mesh and source.albedo_texture == null:
				# 無底色貼圖的舊版甲板沿用三向投影磨損效果。
				var deck: ShaderMaterial = ShaderMaterial.new()
				deck.shader = DECK
				deck.set_shader_parameter("paint", source.albedo_color)
				deck.set_shader_parameter("metal", source.metallic)
				deck.set_shader_parameter("finish", source.roughness)
				deck.set_shader_parameter("wear", WEAR)
				deck.set_shader_parameter("relief", RELIEF)
				mesh.set_surface_override_material(index, deck)
			elif equipment and source.metallic > 0.1 and source.albedo_texture == null:
				if not finishes.has(source):
					var metal: StandardMaterial3D = source.duplicate() as StandardMaterial3D
					metal.uv1_triplanar = true
					metal.uv1_scale = Vector3.ONE * 0.19
					metal.normal_enabled = true
					metal.normal_texture = RELIEF
					metal.normal_scale = 0.28
					metal.roughness_texture = WEAR
					metal.roughness = 0.9
					finishes[source] = metal
				mesh.set_surface_override_material(index, finishes[source])

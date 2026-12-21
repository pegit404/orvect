class_name FleetStyle
extends RefCounted
# 不掛載於節點。依 GLB 內的材質名稱替換為「失落文明 × 寫實工業科幻」材質。

const SHARED: Dictionary[String, Material] = {
	"Porcelain": preload("res://assets/materials/fleet_paint.tres"),
	"Titanium": preload("res://assets/materials/fleet_metal.tres"),
	"Graphite": preload("res://assets/materials/fleet_dark.tres"),
	"Carbon": preload("res://assets/materials/fleet_dark.tres"),
	"Kestrel": preload("res://assets/materials/fleet_accent_kestrel.tres"),
	"Manta": preload("res://assets/materials/fleet_accent_manta.tres"),
	"Bastion": preload("res://assets/materials/fleet_accent_bastion.tres"),
	"Halo": preload("res://assets/materials/fleet_accent_halo.tres"),
	"Viper": preload("res://assets/materials/fleet_accent_viper.tres"),
}
const ENGINE_COLOR: Color = Color(1.0, 0.5, 0.2)
# 研究艦 Halo 使用失落文明的能源，因此是冷光。
const ANCIENT_COLOR: Color = Color(0.45, 0.9, 0.85)


static func apply(model: Node3D) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var visual: MeshInstance3D = node as MeshInstance3D
		for surface: int in range(visual.mesh.get_surface_count()):
			var source: BaseMaterial3D = visual.mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var material_name: String = source.resource_name
			if SHARED.has(material_name):
				visual.set_surface_override_material(surface, SHARED[material_name])
			elif material_name.begins_with("Ion") or material_name == "Glass":
				visual.set_surface_override_material(surface, _adapt(source, material_name))
			else:
				visual.set_surface_override_material(surface, source)


static func _adapt(source: BaseMaterial3D, material_name: String) -> BaseMaterial3D:
	var result: BaseMaterial3D = source.duplicate() as BaseMaterial3D
	if material_name == "Glass":
		result.albedo_color = Color(0.03, 0.035, 0.04)
		result.metallic = 0.5
		result.roughness = 0.12
	else:
		var glow: Color = ANCIENT_COLOR if material_name == "IonHalo" else ENGINE_COLOR
		result.albedo_color = glow * 0.3
		result.emission = glow
		result.emission_energy_multiplier = 1.8
	return result

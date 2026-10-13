class_name VehicleAppearance
extends RefCounted

static func apply(node: Node, color: Color) -> void:
	if node is MeshInstance3D and node.mesh and node.material_override == null:
		for surface in range(node.mesh.get_surface_count()):
			# Authored materials and textures take precedence over CAD fallbacks.
			var source: Material = node.get_active_material(surface)
			if source is BaseMaterial3D:
				# Godot creates an unnamed white material for glTF primitives with no material.
				if not source.resource_name.is_empty() or source.albedo_texture != null or source.normal_enabled or source.roughness_texture != null or source.emission_enabled or source.albedo_color != Color.WHITE or source.metallic > 0.0:
					continue
			elif source != null:
				continue
			var name_hint: String = (str(node.name) + node.mesh.resource_name).to_lower()
			var mat := StandardMaterial3D.new()
			if "chrome" in name_hint or "rim" in name_hint or "logo" in name_hint:
				mat.albedo_color = Color(0.65, 0.67, 0.7)
				mat.metallic = 0.9
				mat.roughness = 0.22
			elif "tire" in name_hint or "tyre" in name_hint or "wheel" in name_hint:
				mat.albedo_color = Color(0.025, 0.028, 0.03)
				mat.roughness = 0.82
			elif "glass" in name_hint or "window" in name_hint:
				mat.albedo_color = Color(0.055, 0.09, 0.12)
				mat.metallic = 0.25
				mat.roughness = 0.12
			else:
				mat.albedo_color = color
				mat.metallic = 0.5
				mat.roughness = 0.3
				mat.clearcoat_enabled = true
				mat.clearcoat = 0.65
				mat.clearcoat_roughness = 0.18
			node.set_surface_override_material(surface, mat)
	for child in node.get_children():
		apply(child, color)

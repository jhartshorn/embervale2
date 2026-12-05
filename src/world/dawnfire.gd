extends Node3D


func _ready() -> void:
	name = "Dawnfire"
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffbb58")
	gold.emission_enabled = true
	gold.emission = Color("ff8529")
	gold.emission_energy_multiplier = 1.4
	var ember := CylinderMesh.new()
	ember.radial_segments = 6
	ember.rings = 1
	ember.top_radius = 0.01
	ember.bottom_radius = 0.24
	ember.height = 0.74
	for index in 3:
		var tongue := MeshInstance3D.new()
		tongue.mesh = ember
		tongue.material_override = gold
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tongue.rotation.z = (index - 1) * 0.48
		tongue.position.x = (index - 1) * 0.14
		tongue.scale = Vector3.ONE * (1.0 if index == 1 else 0.72)
		add_child(tongue)
	var light := OmniLight3D.new()
	light.light_color = Color("ffb349")
	light.light_energy = 1.1
	light.omni_range = 5.0
	add_child(light)

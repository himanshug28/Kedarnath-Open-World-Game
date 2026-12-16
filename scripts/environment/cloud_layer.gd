extends MeshInstance3D
## One large scrolling cloud plane above the valley (single draw call).

const CLOUD_SHADER = preload("res://shaders/clouds.gdshader")


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	mesh = plane
	var material := ShaderMaterial.new()
	material.shader = CLOUD_SHADER
	material_override = material
	position = Vector3(0, 420, 0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

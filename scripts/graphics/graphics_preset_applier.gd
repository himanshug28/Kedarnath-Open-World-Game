extends WorldEnvironment
## Applies the active GraphicsSettings preset to this environment and the
## sibling Sun light. Renderer choice itself stays static per platform.

func _ready() -> void:
	var env := environment
	if env == null:
		return
	env.ssao_enabled = GraphicsSettings.ssao
	env.ssil_enabled = GraphicsSettings.ssil
	env.ssr_enabled = GraphicsSettings.ssr
	env.volumetric_fog_enabled = GraphicsSettings.volumetric_fog
	env.glow_enabled = GraphicsSettings.glow

	var sun := get_parent().get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_max_distance = GraphicsSettings.shadow_distance

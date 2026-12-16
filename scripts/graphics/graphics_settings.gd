extends Node
## Scalable graphics presets shared by PC and Android.
## Autoloaded as `GraphicsSettings`.
##
## Renderer choice is static per platform (project.godot: Forward+ on PC,
## Mobile on Android). This node scales what CAN change at runtime:
## vegetation density, shadow distance, SSAO/SSIL/SSR, volumetric fog, glow.
##
## Launch override for testing: `--preset=pc_ultra`, `--preset=mobile_medium`...

var PRESETS := {
	"mobile_low": {
		"vegetation": 0.20, "shadows": 45.0, "ssao": false, "ssil": false,
		"ssr": false, "volumetric_fog": false, "glow": true, "far": 1300.0, "npc": 0.15,
	},
	"mobile_medium": {
		"vegetation": 0.35, "shadows": 70.0, "ssao": false, "ssil": false,
		"ssr": false, "volumetric_fog": false, "glow": true, "far": 1800.0, "npc": 0.3,
	},
	"mobile_high": {
		"vegetation": 0.55, "shadows": 100.0, "ssao": false, "ssil": false,
		"ssr": false, "volumetric_fog": false, "glow": true, "far": 2200.0, "npc": 0.5,
	},
	"pc_high": {
		"vegetation": 0.75, "shadows": 160.0, "ssao": true, "ssil": false,
		"ssr": false, "volumetric_fog": true, "glow": true, "far": 3200.0, "npc": 1.0,
	},
	"pc_ultra": {
		"vegetation": 1.0, "shadows": 220.0, "ssao": true, "ssil": true,
		"ssr": true, "volumetric_fog": true, "glow": true, "far": 4000.0, "npc": 1.3,
	},
}

var preset_name := "pc_high"
var vegetation_density := 0.75
var npc_density := 1.0
var shadow_distance := 160.0
var ssao := true
var ssil := false
var ssr := false
var volumetric_fog := true
var glow := true
var view_distance := 3200.0


func _ready() -> void:
	var chosen := "mobile_medium" if OS.has_feature("mobile") else "pc_high"
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	for arg in args:
		if arg.begins_with("--preset="):
			chosen = arg.substr("--preset=".length())
	apply_preset(chosen)


func apply_preset(name: String) -> void:
	if not PRESETS.has(name):
		push_warning("Unknown graphics preset: %s" % name)
		return
	preset_name = name
	var preset: Dictionary = PRESETS[name]
	vegetation_density = float(preset["vegetation"])
	npc_density = float(preset["npc"])
	shadow_distance = float(preset["shadows"])
	ssao = bool(preset["ssao"])
	ssil = bool(preset["ssil"])
	ssr = bool(preset["ssr"])
	volumetric_fog = bool(preset["volumetric_fog"])
	glow = bool(preset["glow"])
	view_distance = float(preset["far"])
	print("[GRAPHICS] Preset: %s (vegetation %.2f, shadows %.0f m)" % [preset_name, vegetation_density, shadow_distance])

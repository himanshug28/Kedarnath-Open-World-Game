extends StaticBody3D
## Simple interactable signpost. Demonstrates the interaction contract used by
## all interactables: be in group "interactable", expose get_interact_prompt()
## and interact(player).

@export_multiline var message := "Gaurikund -> Kedarnath\n16 km trek. Stay warm, stay hydrated."


func get_interact_prompt() -> String:
	return "Read signpost"


func interact(player: Node) -> void:
	if player.has_method("notify"):
		player.notify(message)

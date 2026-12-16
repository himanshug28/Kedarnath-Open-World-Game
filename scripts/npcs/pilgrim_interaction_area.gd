extends Area3D
## Interaction forwarder attached to each pilgrim so the player's interaction
## ray (layer 4 = Interactables) can start a conversation.

var npc: Node3D


func _ready() -> void:
	add_to_group("interactable")


func get_interact_prompt() -> String:
	if npc != null and npc.has_method("is_talking") and npc.is_talking():
		return ""
	return "Press E to Talk"


func interact(_player: Node) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	if npc.has_method("is_talking") and npc.is_talking():
		return
	DialogueManager.open_conversation(npc)

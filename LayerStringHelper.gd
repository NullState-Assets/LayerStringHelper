class_name LayerStringHelper
extends Node

## Translates human-readable layer name arrays into bitmask integers for
## RayCast2D (and any other physics object) at runtime. Eliminates the
## manual 1+2+4+8 arithmetic that wastes time on every project.

# LITE VERSION — Full version adds bitmask_to_names(): given a raw integer
# bitmask, returns the array of layer names that are currently active. Essential
# for reading live collision state, debugging physics interactions, and building
# save/load systems that serialize collision configuration by name.
# Full version: https://nullstateassets.itch.io

@export_category("Layer String Helper")

@export_group("Target Node")
@export var target_node: Node = null
## If left empty, this node itself is used as the target. Assign any
## CollisionObject2D, RayCast2D, or PhysicsBody2D here to drive it remotely.

@export_group("Layer Name Mappings")
@export var layer_names: Array[String] = [
	"Layer 1",
	"Layer 2",
	"Layer 3",
	"Layer 4",
	"Layer 5",
	"Layer 6",
	"Layer 7",
	"Layer 8",
	"Layer 9",
	"Layer 10",
	"Layer 11",
	"Layer 12",
	"Layer 13",
	"Layer 14",
	"Layer 15",
	"Layer 16",
	"Layer 17",
	"Layer 18",
	"Layer 19",
	"Layer 20",
]
## Maps index position to a layer name. Index 0 = bit 1, index 1 = bit 2, etc.
## Rename these to match your project's Physics Layer names exactly
## (Project > Project Settings > Layer Names > 2D Physics).

@export_group("Collision Layer")
@export var set_collision_layer: bool = true
## When true, the computed bitmask is written to target_node.collision_layer.
@export var collision_layer_names: Array[String] = ["Layer 1"]
## Layer names that should compose the collision_layer bitmask.
## Example: ["Player", "Projectile"] — must match entries in layer_names above.

@export_group("Collision Mask")
@export var set_collision_mask: bool = true
## When true, the computed bitmask is written to target_node.collision_mask.
@export var collision_mask_names: Array[String] = ["Layer 1"]
## Layer names that should compose the collision_mask bitmask.
## Example: ["Enemy", "World"] — must match entries in layer_names above.

@export_group("Apply Timing")
@export var apply_on_ready: bool = true
## Applies the computed masks immediately in _ready(). Disable if you need
## to defer the call until after your own initialization logic runs.
@export var apply_on_process: bool = false
## Re-applies every frame. Useful only if layer_names arrays change at runtime;
## leave false in production to avoid pointless per-frame bitmask writes.

@export_group("Debug")
@export var print_debug_info: bool = false
## Prints the resolved bitmask values to the Output panel at apply time.
## Flip on when diagnosing a mismatch between expected and actual masks.


func _ready() -> void:
	if apply_on_ready:
		apply_masks()


func _process(_delta: float) -> void:
	if apply_on_process:
		apply_masks()


## Primary public API. Call this from any external script to force an
## immediate mask recalculation and write cycle without waiting for _ready().
func apply_masks() -> void:
	var resolved_target: Node = _resolve_target()
	if resolved_target == null:
		push_warning("LayerStringHelper: No valid target node found. Assign 'target_node' or attach this script directly to a physics node.")
		return

	if set_collision_layer:
		var layer_mask: int = names_to_bitmask(collision_layer_names)
		_write_property(resolved_target, "collision_layer", layer_mask)
		if print_debug_info:
			print("LayerStringHelper [%s] collision_layer → %d (binary: %s)" % [
				resolved_target.name, layer_mask, _int_to_binary_string(layer_mask)
			])

	if set_collision_mask:
		var collision_mask: int = names_to_bitmask(collision_mask_names)
		_write_property(resolved_target, "collision_mask", collision_mask)
		if print_debug_info:
			print("LayerStringHelper [%s] collision_mask → %d (binary: %s)" % [
				resolved_target.name, collision_mask, _int_to_binary_string(collision_mask)
			])


## Converts an array of layer name strings into a combined bitmask integer.
## Public so external scripts can call names_to_bitmask(["Enemy","World"])
## and use the result directly without touching this node's target at all.
func names_to_bitmask(names: Array[String]) -> int:
	var bitmask: int = 0
	for layer_name in names:
		var bit_index: int = _name_to_bit_index(layer_name)
		if bit_index == -1:
			push_warning("LayerStringHelper: Layer name '%s' not found in layer_names mapping. Check spelling and ensure it exists in the layer_names array." % layer_name)
			continue
		# Bit shift is safer than pow() here — avoids float precision loss on
		# large bit indices that would corrupt the bitmask silently.
		bitmask |= (1 << bit_index)
	return bitmask


## Returns the zero-based bit index for a given layer name string, or -1
## if the name is absent. Case-sensitive to match Godot's own layer naming.
func _name_to_bit_index(layer_name: String) -> int:
	for i in range(layer_names.size()):
		if layer_names[i] == layer_name:
			return i
	return -1


## Walks up the owner chain to find the first node that actually carries
## collision_layer / collision_mask properties when target_node is unset.
## This lets the helper work when attached directly to a RayCast2D or
## CollisionObject2D without requiring an explicit assignment.
func _resolve_target() -> Node:
	if target_node != null:
		return target_node
	# Check self first — covers the case where this script is attached directly
	# to the physics node rather than used as a child helper.
	if _node_has_collision_properties(self):
		return self
	# Walk up to the parent as a convenience fallback so the helper can sit
	# as a child of the physics node without needing an explicit assignment.
	if get_parent() != null and _node_has_collision_properties(get_parent()):
		return get_parent()
	return null


## Duck-typing check rather than is CollisionObject2D to remain compatible
## with RayCast2D, which is not a CollisionObject2D but still exposes these
## properties. Avoids a hard type dependency that would break the zero-dep policy.
func _node_has_collision_properties(node: Node) -> bool:
	return node.get_property_list().any(func(p: Dictionary) -> bool:
		return p["name"] == "collision_layer"
	)


## Writes a property only if the target actually owns it, preventing a silent
## crash when a misconfigured target node lacks the expected physics properties.
func _write_property(node: Node, property_name: String, value: int) -> void:
	if node.get(property_name) != null:
		node.set(property_name, value)
	else:
		push_warning("LayerStringHelper: Target node '%s' does not have property '%s'. Ensure the target is a physics-capable node." % [node.name, property_name])


## Formats an integer as a zero-padded 20-bit binary string so the debug
## output aligns with Godot's 20-layer physics system for easy visual scanning.
func _int_to_binary_string(value: int) -> String:
	var bits: String = ""
	# 20 bits matches Godot 4's maximum physics layer count exactly.
	for i in range(19, -1, -1):
		bits += "1" if value & (1 << i) else "0"
	return bits

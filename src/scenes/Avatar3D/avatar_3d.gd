@tool
extends Node3D
class_name GDTAvatar3D

const MATERIAL: StandardMaterial3D = preload("material.tres")

@onready var model = $model
@onready var ui = $ui.duplicate()
@onready var text_ui = ui.get_node("txt")

var id := -1
var main: GodotTogether
var user_ref: WeakRef
var received_update := false

func _ready() -> void:
	if not main: return
	$ui.visible = false
	ui.visible = true
	EditorInterface.get_editor_viewport_3d().add_child(ui)
	
	$xmasHat.visible = main.extras and main.extras.is_christmas()
	
func _exit_tree() -> void:
	if not ui: return
	ui.queue_free()

func receive_transform(pos: Vector3, rot: Vector3) -> void:
	position = pos
	rotation = rot
	received_update = true

func _process(_delta) -> void:
	if not main: return
	
	_update_visibility()
	_update_ui()

func _update_visibility() -> void:
	var user = get_user()
	if not user: return
	
	receive_transform(user.position_3d, user.rotation_3d)
	
	var scene = EditorInterface.get_edited_scene_root()
	if not scene: return
	if scene.is_queued_for_deletion(): return
	
	visible = user.current_scene == scene.scene_file_path
	
	if visible:
		ui.modulate.a = 1
	else:
		ui.modulate.a = 0

func _update_ui() -> void:
	# Nothing to show yet (avatar still sitting at its default Vector3.ZERO),
	# and unproject_position() below is not safe to call for a point that
	# happens to line up with the camera.
	if not received_update:
		ui.visible = false
		return

	var cam = EditorInterface.get_editor_viewport_3d().get_camera_3d()
	
	if not cam:
		ui.visible = false
		return

	var dist = cam.position.distance_to(position)

	# Fix the "Condition p.d == 0 is true" error. 
	if dist < 0.1 or cam.is_position_behind(position):
		ui.visible = false
		return

	dist += 0.05 # Extra distance to prevent division by 0

	ui.visible = cam.is_position_in_frustum(position)
	ui.position = cam.unproject_position(position) - ui.size / 2 - (Vector2(0, 150) / dist)


func set_user(user: GDTUser) -> void:
	while not ui: await get_tree().physics_frame

	text_ui.get_node("name").text = user.name
	text_ui.get_node("class").text = user.get_type_as_string()
	
	user_ref = weakref(user)
	id = user.id

	for i in model.get_children():
		if i is MeshInstance3D:
			var mat = MATERIAL.duplicate(true)
			
			mat.albedo_color = Color(
				user.color.r, 
				user.color.g, 
				user.color.b, 
				mat.albedo_color.a
			)
			
			i.set_surface_override_material(0, mat)

func get_user() -> GDTUser:
	if not user_ref:
		return
	
	return user_ref.get_ref() as GDTUser

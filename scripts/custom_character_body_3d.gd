extends CharacterBody3D


var forward_axis: float
var strafe_axis: float
var jump_requested: bool

@onready var outer_head: Node3D = %OuterHead
@onready var inner_head: Node3D = %InnerHead


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	forward_axis = Input.get_axis(&'move_back', &'move_forward')
	strafe_axis = Input.get_axis(&'move_left', &'move_right')


func _physics_process(_delta: float) -> void:
	velocity += get_gravity() * _delta

	if jump_requested and is_on_floor():
		velocity = velocity.slide(global_basis.y)
		velocity += global_basis.y * 4

	jump_requested = false

	var move := Vector3.ZERO

	move += -outer_head.global_basis.z * forward_axis
	move += outer_head.global_basis.x * strafe_axis
	move = move.normalized()

	if is_on_floor():
		velocity += move
		_step_move(_delta)
	else:
		move_and_slide()

	if is_on_floor():
		velocity = velocity.lerp(velocity.project(global_basis.y), _delta * 10)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&'jump'):
		jump_requested = true
	elif event is InputEventKey:
		if event.is_pressed() and event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var scaled_relative: Vector2 = event.relative / 400.0

			outer_head.rotate_y(-scaled_relative.x)
			inner_head.rotate_x(-scaled_relative.y)
			inner_head.rotation_degrees.x = clampf(inner_head.rotation_degrees.x, -90, 90)


func _step_move(_delta: float) -> void:
	var lateral_velocity: Vector3 = velocity.slide(global_basis.y)
	var vertical_velocity: Vector3 = velocity.project(global_basis.y)
	var old_pos: Vector3 = global_position
	var shouldnt_step: bool = false

	#
	# step up, forward, then down
	#

	move_and_collide(global_basis.y * floor_snap_length)

	move_and_collide(lateral_velocity * _delta)

	var down_col: KinematicCollision3D = move_and_collide(-global_basis.y * floor_snap_length)

	if down_col:
		for i in down_col.get_collision_count():
			if down_col.get_normal(i).angle_to(global_basis.y) > floor_max_angle:
				shouldnt_step = true

	var position_after_stepping: Vector3 = global_position

	global_position = old_pos

	# if the downstep from earlier didn't report that we tried stepping on
	# something we can't stand on, try stepping just forward then comparing the
	# distance travelled between (up, forward, down) and just plain forward. then
	# take the move that went furthest.

	if not shouldnt_step:
		move_and_collide(lateral_velocity * _delta)

		var position_after_regular: Vector3 = global_position

		global_position = old_pos

		if old_pos.distance_squared_to(position_after_stepping) > old_pos.distance_squared_to(position_after_regular):
			# adjust only the vertical position by the distance we stepped upwards by
			global_position += global_basis.y * (position_after_stepping - position_after_regular).length()
			# we don't want the velocity passed to move_and_slide to have any vertical movement at all
			# because the upward step might be clipped while falling, for instance
			velocity = velocity.slide(global_basis.y)

	var was_on_floor: bool = is_on_floor()

	move_and_slide()

	vertical_velocity = velocity.project(global_basis.y)

	var can_snap: bool = is_zero_approx(vertical_velocity.dot(global_basis.y))

	if was_on_floor and not is_on_floor() and can_snap:
		apply_floor_snap()

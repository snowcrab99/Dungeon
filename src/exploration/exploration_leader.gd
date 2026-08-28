class_name ExplorationLeader
extends Node2D
## 타일 중심 사이를 이동하며 입력 교체를 현재 이동이 끝난 뒤 적용하는 리더 표현.


signal cell_changed(current_cell: Vector2i)
signal step_started(origin_cell: Vector2i, target_cell: Vector2i)
signal route_state_changed(destination_cell: Vector2i, remaining_steps: int)


@export_range(0.01, 1.0, 0.01) var seconds_per_cell: float = 0.1
@export var cell_size: Vector2i = Vector2i(32, 32)

var current_cell: Vector2i = Vector2i.ZERO

var _active_target_cell: Vector2i = Vector2i.ZERO
var _queued_cells: Array[Vector2i] = []
var _replacement_cells: Array[Vector2i] = []
var _has_active_step: bool = false
var _has_replacement_request: bool = false


func _process(delta: float) -> void:
	if not _has_active_step:
		return

	var target_position: Vector2 = _cell_center_position(_active_target_cell)
	var pixels_per_second: float = float(cell_size.x) / maxf(seconds_per_cell, 0.01)
	position = position.move_toward(target_position, pixels_per_second * delta)

	if not position.is_equal_approx(target_position):
		return

	position = target_position
	current_cell = _active_target_cell
	_has_active_step = false
	cell_changed.emit(current_cell)

	if _has_replacement_request:
		_queued_cells.clear()
		for replacement_cell: Vector2i in _replacement_cells:
			_queued_cells.append(replacement_cell)
		_replacement_cells.clear()
		_has_replacement_request = false

	_begin_next_step()


func place_at_cell(cell: Vector2i) -> void:
	current_cell = cell
	_active_target_cell = cell
	_queued_cells.clear()
	_replacement_cells.clear()
	_has_active_step = false
	_has_replacement_request = false
	position = _cell_center_position(cell)
	cell_changed.emit(current_cell)
	_emit_route_state()


func follow_cell_path(cell_path: Array[Vector2i]) -> void:
	var anchor_cell: Vector2i = planned_anchor_cell()
	var next_cells: Array[Vector2i] = _copy_steps_after_anchor(cell_path, anchor_cell)

	if _has_active_step:
		_replace_route_after_active_step(next_cells)
		return

	_queued_cells.clear()
	for next_cell: Vector2i in next_cells:
		_queued_cells.append(next_cell)
	_begin_next_step()


func request_single_cell_step(target_cell: Vector2i) -> void:
	var next_cells: Array[Vector2i] = [target_cell]
	if _has_active_step:
		_replace_route_after_active_step(next_cells)
		return

	_queued_cells = next_cells
	_begin_next_step()


func stop_after_current_cell() -> void:
	if _has_active_step:
		_replace_route_after_active_step([])
		return

	_queued_cells.clear()
	_emit_route_state()


func planned_anchor_cell() -> Vector2i:
	if _has_active_step:
		return _active_target_cell
	return current_cell


func planned_destination_cell() -> Vector2i:
	if _has_replacement_request and not _replacement_cells.is_empty():
		return _replacement_cells.back()
	if not _queued_cells.is_empty():
		return _queued_cells.back()
	if _has_active_step:
		return _active_target_cell
	return current_cell


func remaining_route_steps() -> int:
	if _has_replacement_request:
		return int(_has_active_step) + _replacement_cells.size()
	return int(_has_active_step) + _queued_cells.size()


func _replace_route_after_active_step(next_cells: Array[Vector2i]) -> void:
	_replacement_cells.clear()
	for next_cell: Vector2i in next_cells:
		_replacement_cells.append(next_cell)
	_has_replacement_request = true
	_emit_route_state()


func _begin_next_step() -> void:
	if _queued_cells.is_empty():
		_has_active_step = false
		_emit_route_state()
		return

	var origin_cell: Vector2i = current_cell
	_active_target_cell = _queued_cells.pop_front()
	_has_active_step = true
	step_started.emit(origin_cell, _active_target_cell)
	_emit_route_state()


func _copy_steps_after_anchor(
	cell_path: Array[Vector2i],
	anchor_cell: Vector2i,
) -> Array[Vector2i]:
	var next_cells: Array[Vector2i] = []
	var start_index: int = 0
	if not cell_path.is_empty() and cell_path.front() == anchor_cell:
		start_index = 1

	for index: int in range(start_index, cell_path.size()):
		next_cells.append(cell_path[index])
	return next_cells


func _cell_center_position(cell: Vector2i) -> Vector2:
	return Vector2(
		float(cell.x * cell_size.x) + float(cell_size.x) * 0.5,
		float(cell.y * cell_size.y) + float(cell_size.y) * 0.5,
	)


func _emit_route_state() -> void:
	route_state_changed.emit(planned_destination_cell(), remaining_route_steps())

class_name GridMapData
extends RefCounted
## SceneTree와 독립적인 사각 그리드 이동 가능 데이터.


var _map_size: Vector2i = Vector2i.ZERO
var _blocked_cells: Dictionary[Vector2i, bool] = {}
var _room_id_by_cell: Dictionary[Vector2i, StringName] = {}


func configure_cells(configured_size: Vector2i, blocked_cells: Array[Vector2i]) -> void:
	assert(configured_size.x > 0 and configured_size.y > 0, "Grid size must be positive.")

	_map_size = configured_size
	_blocked_cells.clear()
	_room_id_by_cell.clear()
	for blocked_cell: Vector2i in blocked_cells:
		if contains_cell(blocked_cell):
			_blocked_cells[blocked_cell] = true


func map_dimensions() -> Vector2i:
	return _map_size


func contains_cell(cell: Vector2i) -> bool:
	return (
		cell.x >= 0
		and cell.y >= 0
		and cell.x < _map_size.x
		and cell.y < _map_size.y
	)


func is_cell_walkable(cell: Vector2i) -> bool:
	return contains_cell(cell) and not _blocked_cells.has(cell)


func list_blocked_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for blocked_cell: Vector2i in _blocked_cells:
		result.append(blocked_cell)
	return result


func assign_room_cells(room_id: StringName, room_cells: Array[Vector2i]) -> void:
	assert(not room_id.is_empty(), "Room ID must not be empty.")
	for room_cell: Vector2i in room_cells:
		if is_cell_walkable(room_cell):
			_room_id_by_cell[room_cell] = room_id


func room_id_for_cell(cell: Vector2i) -> StringName:
	if not _room_id_by_cell.has(cell):
		return &""
	return _room_id_by_cell[cell]


func list_room_cells(room_id: StringName) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for room_cell: Vector2i in _room_id_by_cell:
		if _room_id_by_cell[room_cell] == room_id:
			result.append(room_cell)
	return result

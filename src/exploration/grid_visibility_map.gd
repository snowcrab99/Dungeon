class_name GridVisibilityMap
extends RefCounted
## 파티 관찰자들의 그리드 시야 합집합과 영구 발견 상태를 관리한다.


const ORTHOGONAL_DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.RIGHT,
	Vector2i.DOWN,
	Vector2i.LEFT,
]

var _map_data: GridMapData
var _sight_radius: int = 0
var _visible_cells: Dictionary[Vector2i, bool] = {}
var _discovered_cells: Dictionary[Vector2i, bool] = {}


func configure_visibility(map_data: GridMapData, sight_radius: int) -> void:
	assert(sight_radius > 0, "Sight radius must be positive.")
	_map_data = map_data
	_sight_radius = sight_radius
	_visible_cells.clear()
	_discovered_cells.clear()


func refresh_party_visibility(observer_cells: Array[Vector2i]) -> void:
	if _map_data == null:
		push_error("GridVisibilityMap must be configured before refreshing visibility.")
		return

	_visible_cells.clear()
	for observer_cell: Vector2i in observer_cells:
		_collect_observer_visibility(observer_cell)
		_collect_observer_room_visibility(observer_cell)

	for visible_cell: Vector2i in _visible_cells:
		_discovered_cells[visible_cell] = true


func is_cell_currently_visible(cell: Vector2i) -> bool:
	return _visible_cells.has(cell)


func is_cell_discovered(cell: Vector2i) -> bool:
	return _discovered_cells.has(cell)


func visible_cell_count() -> int:
	return _visible_cells.size()


func discovered_cell_count() -> int:
	return _discovered_cells.size()


func list_undiscovered_walkable_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var map_size: Vector2i = _map_data.map_dimensions()
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var cell := Vector2i(x, y)
			if _map_data.is_cell_walkable(cell) and not is_cell_discovered(cell):
				result.append(cell)
	return result


func _collect_observer_visibility(observer_cell: Vector2i) -> void:
	if not _map_data.contains_cell(observer_cell):
		return

	var radius_squared: int = _sight_radius * _sight_radius
	for y: int in range(observer_cell.y - _sight_radius, observer_cell.y + _sight_radius + 1):
		for x: int in range(observer_cell.x - _sight_radius, observer_cell.x + _sight_radius + 1):
			var candidate_cell := Vector2i(x, y)
			var offset: Vector2i = candidate_cell - observer_cell
			if offset.length_squared() > radius_squared:
				continue
			if not _map_data.contains_cell(candidate_cell):
				continue
			if _has_clear_grid_line(observer_cell, candidate_cell):
				_visible_cells[candidate_cell] = true


func _collect_observer_room_visibility(observer_cell: Vector2i) -> void:
	var room_id: StringName = _map_data.room_id_for_cell(observer_cell)
	if room_id.is_empty():
		return

	for room_cell: Vector2i in _map_data.list_room_cells(room_id):
		_visible_cells[room_cell] = true
		for direction: Vector2i in ORTHOGONAL_DIRECTIONS:
			var boundary_cell: Vector2i = room_cell + direction
			if (
				_map_data.contains_cell(boundary_cell)
				and not _map_data.is_cell_walkable(boundary_cell)
			):
				_visible_cells[boundary_cell] = true


func _has_clear_grid_line(origin_cell: Vector2i, target_cell: Vector2i) -> bool:
	var current_x: int = origin_cell.x
	var current_y: int = origin_cell.y
	var horizontal_distance: int = absi(target_cell.x - origin_cell.x)
	var horizontal_step: int = 1 if origin_cell.x < target_cell.x else -1
	var vertical_distance: int = -absi(target_cell.y - origin_cell.y)
	var vertical_step: int = 1 if origin_cell.y < target_cell.y else -1
	var line_error: int = horizontal_distance + vertical_distance

	while true:
		var current_cell := Vector2i(current_x, current_y)
		if current_cell == target_cell:
			return true
		if current_cell != origin_cell and not _map_data.is_cell_walkable(current_cell):
			return false

		var doubled_error: int = line_error * 2
		if doubled_error >= vertical_distance:
			line_error += vertical_distance
			current_x += horizontal_step
		if doubled_error <= horizontal_distance:
			line_error += horizontal_distance
			current_y += vertical_step

	return false

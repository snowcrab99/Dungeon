class_name GridRoutePlanner
extends RefCounted
## GridMapData를 Godot AStarGrid2D에 연결하는 4방향 경로 계획기.


var _astar_grid: AStarGrid2D = AStarGrid2D.new()
var _map_data: GridMapData


func configure_for_map(map_data: GridMapData) -> void:
	_map_data = map_data
	_astar_grid.region = Rect2i(Vector2i.ZERO, map_data.map_dimensions())
	_astar_grid.cell_size = Vector2.ONE
	_astar_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar_grid.update()

	for blocked_cell: Vector2i in map_data.list_blocked_cells():
		_astar_grid.set_point_solid(blocked_cell, true)


func find_cell_path(start_cell: Vector2i, target_cell: Vector2i) -> Array[Vector2i]:
	if _map_data == null:
		push_error("GridRoutePlanner must be configured before finding a path.")
		return []
	if not _map_data.is_cell_walkable(start_cell):
		return []
	if not _map_data.is_cell_walkable(target_cell):
		return []

	return _astar_grid.get_id_path(start_cell, target_cell)


func find_cell_path_excluding(
	start_cell: Vector2i,
	target_cell: Vector2i,
	excluded_cells: Array[Vector2i],
) -> Array[Vector2i]:
	if _map_data == null:
		push_error("GridRoutePlanner must be configured before finding a path.")
		return []

	var temporarily_solid_cells: Array[Vector2i] = []
	for excluded_cell: Vector2i in excluded_cells:
		if excluded_cell == start_cell or excluded_cell == target_cell:
			continue
		if not _map_data.is_cell_walkable(excluded_cell):
			continue
		if _astar_grid.is_point_solid(excluded_cell):
			continue
		_astar_grid.set_point_solid(excluded_cell, true)
		temporarily_solid_cells.append(excluded_cell)

	var cell_path: Array[Vector2i] = find_cell_path(start_cell, target_cell)
	for temporarily_solid_cell: Vector2i in temporarily_solid_cells:
		_astar_grid.set_point_solid(temporarily_solid_cell, false)
	return cell_path

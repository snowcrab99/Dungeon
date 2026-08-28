class_name ExplorationController
extends Node2D
## 탐색 입력, 논리 그리드, TileMapLayer와 리더 표현을 조정한다.


const TILE_SIZE := Vector2i(32, 32)
const MAP_SIZE := Vector2i(30, 18)
const START_CELL := Vector2i(2, 2)
const FOLLOWER_START_CELL := Vector2i(1, 2)
const PARTY_SIGHT_RADIUS := 5

const FLOOR_ATLAS_CELL := Vector2i(0, 0)
const WALL_ATLAS_CELL := Vector2i(1, 0)
const TARGET_ATLAS_CELL := Vector2i(2, 0)
const TILE_SOURCE_ID := 0

@onready var _floor_layer: TileMapLayer = %FloorLayer
@onready var _wall_layer: TileMapLayer = %WallLayer
@onready var _decoration_layer: TileMapLayer = %DecorationLayer
@onready var _memory_fog_layer: TileMapLayer = %MemoryFogLayer
@onready var _hidden_fog_layer: TileMapLayer = %HiddenFogLayer
@onready var _leader: ExplorationLeader = %Leader
@onready var _follower: ExplorationLeader = %Follower
@onready var _current_cell_label: Label = %CurrentCellLabel
@onready var _follower_cell_label: Label = %FollowerCellLabel
@onready var _visibility_label: Label = %VisibilityLabel
@onready var _room_label: Label = %RoomLabel
@onready var _destination_label: Label = %DestinationLabel
@onready var _route_label: Label = %RouteLabel
@onready var _status_label: Label = %StatusLabel

var _map_data: GridMapData = GridMapData.new()
var _route_planner: GridRoutePlanner = GridRoutePlanner.new()
var _visibility_map: GridVisibilityMap = GridVisibilityMap.new()
var _marked_destination: Vector2i = Vector2i(-1, -1)
var _party_visibility_ready: bool = false


func _ready() -> void:
	var blocked_cells: Array[Vector2i] = _build_blocked_cells()
	_map_data.configure_cells(MAP_SIZE, blocked_cells)
	_configure_test_rooms()
	_route_planner.configure_for_map(_map_data)
	_visibility_map.configure_visibility(_map_data, PARTY_SIGHT_RADIUS)
	_paint_test_map()

	_leader.cell_size = TILE_SIZE
	_follower.cell_size = TILE_SIZE
	_leader.cell_changed.connect(_on_leader_cell_changed)
	_leader.step_started.connect(_on_leader_step_started)
	_leader.route_state_changed.connect(_on_route_state_changed)
	_follower.cell_changed.connect(_on_follower_cell_changed)
	_follower.place_at_cell(FOLLOWER_START_CELL)
	_leader.place_at_cell(START_CELL)
	_party_visibility_ready = true
	_refresh_party_visibility()
	_status_label.text = "준비됨 — 바닥을 클릭하거나 WASD를 사용하세요."


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			var target_cell: Vector2i = _floor_layer.local_to_map(
				_floor_layer.get_local_mouse_position()
			)
			request_leader_route(target_cell)
			get_viewport().set_input_as_handled()
			return

	var step_direction: Vector2i = Vector2i.ZERO
	if event.is_action_pressed("move_up"):
		step_direction = Vector2i.UP
	elif event.is_action_pressed("move_down"):
		step_direction = Vector2i.DOWN
	elif event.is_action_pressed("move_left"):
		step_direction = Vector2i.LEFT
	elif event.is_action_pressed("move_right"):
		step_direction = Vector2i.RIGHT

	if step_direction != Vector2i.ZERO:
		request_leader_step(step_direction)
		get_viewport().set_input_as_handled()


func request_leader_route(target_cell: Vector2i) -> void:
	if not _map_data.is_cell_walkable(target_cell):
		_status_label.text = "이동 불가: 맵 밖이거나 막힌 타일입니다."
		return
	if not _visibility_map.is_cell_discovered(target_cell):
		_status_label.text = "이동 불가: 아직 발견하지 않은 타일입니다."
		return

	var start_cell: Vector2i = _leader.planned_anchor_cell()
	var cell_path: Array[Vector2i] = _route_planner.find_cell_path_excluding(
		start_cell,
		target_cell,
		_visibility_map.list_undiscovered_walkable_cells(),
	)
	if cell_path.is_empty():
		_status_label.text = "이동 불가: 목적지로 이어지는 경로가 없습니다."
		return

	_mark_destination(target_cell)
	_leader.follow_cell_path(cell_path)
	_status_label.text = "클릭 경로를 따라 이동합니다."


func request_leader_step(step_direction: Vector2i) -> void:
	if absi(step_direction.x) + absi(step_direction.y) != 1:
		push_error("Exploration step direction must be one orthogonal cell.")
		return

	var target_cell: Vector2i = _leader.planned_anchor_cell() + step_direction
	if not _map_data.is_cell_walkable(target_cell):
		_leader.stop_after_current_cell()
		_status_label.text = "이동 불가: 현재 이동이 끝난 뒤 멈춥니다."
		return

	_mark_destination(target_cell)
	_leader.request_single_cell_step(target_cell)
	_status_label.text = "WASD 입력을 현재 칸 도착 후 적용합니다."


func leader_cell() -> Vector2i:
	return _leader.current_cell


func follower_cell() -> Vector2i:
	return _follower.current_cell


func is_cell_visible_to_party(cell: Vector2i) -> bool:
	return _visibility_map.is_cell_currently_visible(cell)


func is_cell_discovered_by_party(cell: Vector2i) -> bool:
	return _visibility_map.is_cell_discovered(cell)


func _build_blocked_cells() -> Array[Vector2i]:
	var blocked_cells: Array[Vector2i] = []

	for x: int in range(MAP_SIZE.x):
		blocked_cells.append(Vector2i(x, 0))
		blocked_cells.append(Vector2i(x, MAP_SIZE.y - 1))
	for y: int in range(1, MAP_SIZE.y - 1):
		blocked_cells.append(Vector2i(0, y))
		blocked_cells.append(Vector2i(MAP_SIZE.x - 1, y))

	for y: int in range(1, 8):
		if y != 4:
			blocked_cells.append(Vector2i(8, y))
	for x: int in range(1, 9):
		if x != 4:
			blocked_cells.append(Vector2i(x, 8))

	for y: int in range(1, 8):
		if y != 4:
			blocked_cells.append(Vector2i(9, y))
	for y: int in range(1, 8):
		blocked_cells.append(Vector2i(18, y))
	for x: int in range(10, 19):
		if x != 14:
			blocked_cells.append(Vector2i(x, 8))

	for y: int in range(9, 17):
		if y != 12:
			blocked_cells.append(Vector2i(9, y))
	for y: int in range(9, 17):
		if y != 10:
			blocked_cells.append(Vector2i(18, y))

	return blocked_cells


func _configure_test_rooms() -> void:
	_map_data.assign_room_cells(&"room_a", _list_cells_in_rect(Rect2i(1, 1, 7, 7)))
	_map_data.assign_room_cells(&"room_b", _list_cells_in_rect(Rect2i(10, 1, 8, 7)))
	_map_data.assign_room_cells(&"room_c", _list_cells_in_rect(Rect2i(10, 9, 8, 8)))
	_map_data.assign_room_cells(&"room_d", _list_cells_in_rect(Rect2i(1, 9, 8, 8)))
	_map_data.assign_room_cells(&"room_e", _list_cells_in_rect(Rect2i(19, 1, 10, 16)))


func _list_cells_in_rect(region: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x):
			cells.append(Vector2i(x, y))
	return cells


func _paint_test_map() -> void:
	for y: int in range(MAP_SIZE.y):
		for x: int in range(MAP_SIZE.x):
			_floor_layer.set_cell(Vector2i(x, y), TILE_SOURCE_ID, FLOOR_ATLAS_CELL)

	for blocked_cell: Vector2i in _map_data.list_blocked_cells():
		_wall_layer.set_cell(blocked_cell, TILE_SOURCE_ID, WALL_ATLAS_CELL)


func _mark_destination(target_cell: Vector2i) -> void:
	if _map_data.contains_cell(_marked_destination):
		_decoration_layer.erase_cell(_marked_destination)
	_marked_destination = target_cell
	_decoration_layer.set_cell(target_cell, TILE_SOURCE_ID, TARGET_ATLAS_CELL)


func _on_leader_cell_changed(current_cell: Vector2i) -> void:
	_current_cell_label.text = "현재 셀: (%d, %d)" % [current_cell.x, current_cell.y]
	if _party_visibility_ready:
		_refresh_party_visibility()


func _on_leader_step_started(origin_cell: Vector2i, _target_cell: Vector2i) -> void:
	_follower.request_single_cell_step(origin_cell)


func _on_follower_cell_changed(current_cell: Vector2i) -> void:
	_follower_cell_label.text = "동료 셀: (%d, %d)" % [current_cell.x, current_cell.y]
	if _party_visibility_ready:
		_refresh_party_visibility()


func _refresh_party_visibility() -> void:
	_visibility_map.refresh_party_visibility([_leader.current_cell, _follower.current_cell])

	for y: int in range(MAP_SIZE.y):
		for x: int in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			if _visibility_map.is_cell_currently_visible(cell):
				_memory_fog_layer.erase_cell(cell)
				_hidden_fog_layer.erase_cell(cell)
			elif _visibility_map.is_cell_discovered(cell):
				_memory_fog_layer.set_cell(cell, TILE_SOURCE_ID, FLOOR_ATLAS_CELL)
				_hidden_fog_layer.erase_cell(cell)
			else:
				_memory_fog_layer.erase_cell(cell)
				_hidden_fog_layer.set_cell(cell, TILE_SOURCE_ID, FLOOR_ATLAS_CELL)

	_visibility_label.text = "현재 시야: %d칸   발견: %d칸" % [
		_visibility_map.visible_cell_count(),
		_visibility_map.discovered_cell_count(),
	]
	var leader_room_id: StringName = _map_data.room_id_for_cell(_leader.current_cell)
	_room_label.text = (
		"현재 구역: 복도"
		if leader_room_id.is_empty()
		else "현재 구역: 방 (%s)" % leader_room_id
	)


func _on_route_state_changed(destination_cell: Vector2i, remaining_steps: int) -> void:
	_destination_label.text = "목적 셀: (%d, %d)" % [destination_cell.x, destination_cell.y]
	_route_label.text = "남은 이동: %d칸" % remaining_steps
	if remaining_steps == 0 and _status_label != null:
		_status_label.text = "이동 완료."

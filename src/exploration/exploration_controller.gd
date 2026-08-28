class_name ExplorationController
extends Node2D
## 탐색 입력, 논리 그리드, TileMapLayer와 리더 표현을 조정한다.


const TILE_SIZE := Vector2i(32, 32)
const MAP_SIZE := Vector2i(30, 18)
const START_CELL := Vector2i(2, 2)
const FOLLOWER_START_CELL := Vector2i(1, 2)

const FLOOR_ATLAS_CELL := Vector2i(0, 0)
const WALL_ATLAS_CELL := Vector2i(1, 0)
const TARGET_ATLAS_CELL := Vector2i(2, 0)
const TILE_SOURCE_ID := 0

@onready var _floor_layer: TileMapLayer = %FloorLayer
@onready var _wall_layer: TileMapLayer = %WallLayer
@onready var _decoration_layer: TileMapLayer = %DecorationLayer
@onready var _leader: ExplorationLeader = %Leader
@onready var _follower: ExplorationLeader = %Follower
@onready var _current_cell_label: Label = %CurrentCellLabel
@onready var _follower_cell_label: Label = %FollowerCellLabel
@onready var _destination_label: Label = %DestinationLabel
@onready var _route_label: Label = %RouteLabel
@onready var _status_label: Label = %StatusLabel

var _map_data: GridMapData = GridMapData.new()
var _route_planner: GridRoutePlanner = GridRoutePlanner.new()
var _marked_destination: Vector2i = Vector2i(-1, -1)
var _last_confirmed_leader_cell: Vector2i = START_CELL
var _follower_target_cells: Array[Vector2i] = []


func _ready() -> void:
	var blocked_cells: Array[Vector2i] = _build_blocked_cells()
	_map_data.configure_cells(MAP_SIZE, blocked_cells)
	_route_planner.configure_for_map(_map_data)
	_paint_test_map()

	_leader.cell_size = TILE_SIZE
	_follower.cell_size = TILE_SIZE
	_leader.cell_changed.connect(_on_leader_cell_changed)
	_leader.route_state_changed.connect(_on_route_state_changed)
	_follower.cell_changed.connect(_on_follower_cell_changed)
	_follower.place_at_cell(FOLLOWER_START_CELL)
	_last_confirmed_leader_cell = START_CELL
	_leader.place_at_cell(START_CELL)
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

	var start_cell: Vector2i = _leader.planned_anchor_cell()
	var cell_path: Array[Vector2i] = _route_planner.find_cell_path(start_cell, target_cell)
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


func _build_blocked_cells() -> Array[Vector2i]:
	var blocked_cells: Array[Vector2i] = []

	for x: int in range(MAP_SIZE.x):
		blocked_cells.append(Vector2i(x, 0))
		blocked_cells.append(Vector2i(x, MAP_SIZE.y - 1))
	for y: int in range(1, MAP_SIZE.y - 1):
		blocked_cells.append(Vector2i(0, y))
		blocked_cells.append(Vector2i(MAP_SIZE.x - 1, y))

	for y: int in range(2, 14):
		if y != 7:
			blocked_cells.append(Vector2i(8, y))
	for y: int in range(4, 17):
		if y != 10:
			blocked_cells.append(Vector2i(18, y))
	for x: int in range(10, 18):
		if x != 14:
			blocked_cells.append(Vector2i(x, 8))

	return blocked_cells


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
	if current_cell == _last_confirmed_leader_cell:
		return

	_follower_target_cells.append(_last_confirmed_leader_cell)
	_last_confirmed_leader_cell = current_cell
	_dispatch_next_follower_target()


func _on_follower_cell_changed(current_cell: Vector2i) -> void:
	_follower_cell_label.text = "동료 셀: (%d, %d)" % [current_cell.x, current_cell.y]
	_dispatch_next_follower_target()


func _dispatch_next_follower_target() -> void:
	if _follower.remaining_route_steps() > 0 or _follower_target_cells.is_empty():
		return

	var target_cell: Vector2i = _follower_target_cells.pop_front()
	_follower.request_single_cell_step(target_cell)


func _on_route_state_changed(destination_cell: Vector2i, remaining_steps: int) -> void:
	_destination_label.text = "목적 셀: (%d, %d)" % [destination_cell.x, destination_cell.y]
	_route_label.text = "남은 이동: %d칸" % remaining_steps
	if remaining_steps == 0 and _status_label != null:
		_status_label.text = "이동 완료."

extends SceneTree
## `godot --headless --path <project> --script res://tests/run_grid_tests.gd`로 실행한다.


var _failure_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	_test_grid_bounds_and_walkability()
	_test_four_direction_pathfinding()
	_test_invalid_and_same_cell_paths()
	_test_party_visibility_and_discovery()
	await _test_exploration_scene_movement()

	if _failure_count == 0:
		print("PASS: all grid exploration tests")
		quit(0)
		return

	push_error("FAIL: %d grid exploration test(s) failed" % _failure_count)
	quit(1)


func _test_grid_bounds_and_walkability() -> void:
	var map_data: GridMapData = GridMapData.new()
	map_data.configure_cells(Vector2i(5, 5), [Vector2i(2, 2)])

	_expect(map_data.contains_cell(Vector2i(0, 0)), "origin is inside the map")
	_expect(map_data.contains_cell(Vector2i(4, 4)), "last cell is inside the map")
	_expect(not map_data.contains_cell(Vector2i(-1, 0)), "negative cell is outside")
	_expect(not map_data.contains_cell(Vector2i(5, 4)), "cell past width is outside")
	_expect(not map_data.is_cell_walkable(Vector2i(2, 2)), "blocked cell is not walkable")
	_expect(map_data.is_cell_walkable(Vector2i(1, 2)), "open cell is walkable")


func _test_four_direction_pathfinding() -> void:
	var map_data: GridMapData = GridMapData.new()
	map_data.configure_cells(Vector2i(5, 5), [Vector2i(2, 2)])
	var route_planner: GridRoutePlanner = GridRoutePlanner.new()
	route_planner.configure_for_map(map_data)

	var cell_path: Array[Vector2i] = route_planner.find_cell_path(
		Vector2i(0, 0),
		Vector2i(4, 4),
	)
	_expect(not cell_path.is_empty(), "reachable target returns a path")
	_expect(cell_path[0] == Vector2i(0, 0), "path starts at requested cell")
	_expect(cell_path[cell_path.size() - 1] == Vector2i(4, 4), "path ends at requested cell")

	for index: int in range(1, cell_path.size()):
		var difference: Vector2i = cell_path[index] - cell_path[index - 1]
		_expect(
			absi(difference.x) + absi(difference.y) == 1,
			"path uses orthogonal one-cell steps",
		)
		_expect(cell_path[index] != Vector2i(2, 2), "path avoids blocked cells")

	var path_with_exclusion: Array[Vector2i] = route_planner.find_cell_path_excluding(
		Vector2i(0, 0),
		Vector2i(4, 0),
		[Vector2i(1, 0)],
	)
	_expect(not path_with_exclusion.is_empty(), "pathfinder routes around an excluded cell")
	_expect(not path_with_exclusion.has(Vector2i(1, 0)), "excluded cell is not used by the path")
	var excluded_barrier: Array[Vector2i] = []
	for y: int in range(5):
		excluded_barrier.append(Vector2i(2, y))
	_expect(
		route_planner.find_cell_path_excluding(
			Vector2i(0, 0),
			Vector2i(4, 0),
			excluded_barrier,
		).is_empty(),
		"excluded cells can prevent every route",
	)


func _test_invalid_and_same_cell_paths() -> void:
	var map_data: GridMapData = GridMapData.new()
	map_data.configure_cells(Vector2i(5, 5), [Vector2i(2, 2)])
	var route_planner: GridRoutePlanner = GridRoutePlanner.new()
	route_planner.configure_for_map(map_data)

	_expect(
		route_planner.find_cell_path(Vector2i(0, 0), Vector2i(2, 2)).is_empty(),
		"blocked target returns no path",
	)
	_expect(
		route_planner.find_cell_path(Vector2i(0, 0), Vector2i(8, 8)).is_empty(),
		"out-of-bounds target returns no path",
	)
	var same_cell_path: Array[Vector2i] = route_planner.find_cell_path(
		Vector2i(1, 1),
		Vector2i(1, 1),
	)
	_expect(same_cell_path == [Vector2i(1, 1)], "same-cell path contains its origin")


func _test_party_visibility_and_discovery() -> void:
	var map_data: GridMapData = GridMapData.new()
	map_data.configure_cells(Vector2i(7, 7), [Vector2i(2, 1)])
	map_data.assign_room_cells(
		&"test_room",
		[Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4)],
	)
	var visibility_map: GridVisibilityMap = GridVisibilityMap.new()
	visibility_map.configure_visibility(map_data, 2)
	visibility_map.refresh_party_visibility([Vector2i(1, 1), Vector2i(5, 5)])

	_expect(visibility_map.is_cell_currently_visible(Vector2i(1, 1)), "first observer is visible")
	_expect(visibility_map.is_cell_currently_visible(Vector2i(5, 5)), "party vision includes second observer")
	_expect(visibility_map.is_cell_currently_visible(Vector2i(2, 1)), "blocking wall is visible")
	_expect(not visibility_map.is_cell_currently_visible(Vector2i(3, 1)), "wall blocks cells behind it")
	_expect(not visibility_map.is_cell_currently_visible(Vector2i(4, 1)), "cell outside radius stays hidden")
	_expect(
		visibility_map.is_cell_currently_visible(Vector2i(1, 4)),
		"room membership reveals a room cell outside normal radius",
	)
	_expect(map_data.room_id_for_cell(Vector2i(1, 4)) == &"test_room", "room ID is mapped to its cells")

	visibility_map.refresh_party_visibility([Vector2i(5, 1)])
	_expect(not visibility_map.is_cell_currently_visible(Vector2i(1, 1)), "old observer cell leaves current sight")
	_expect(visibility_map.is_cell_discovered(Vector2i(1, 1)), "previously seen cell remains discovered")


func _test_exploration_scene_movement() -> void:
	var world_scene: PackedScene = load("res://src/exploration/exploration_world.tscn")
	var world: ExplorationController = world_scene.instantiate() as ExplorationController
	root.add_child(world)
	await process_frame

	var leader: ExplorationLeader = world.get_node("%Leader") as ExplorationLeader
	var follower: ExplorationLeader = world.get_node("%Follower") as ExplorationLeader
	leader.seconds_per_cell = 0.01
	follower.seconds_per_cell = 0.01
	_expect(world.leader_cell() == Vector2i(2, 2), "leader starts at configured cell")
	_expect(world.follower_cell() == Vector2i(1, 2), "follower starts one cell behind")
	_expect(leader.position == Vector2(80.0, 80.0), "leader starts at tile center")
	_expect(follower.position == Vector2(48.0, 80.0), "follower starts at tile center")
	_expect(world.is_cell_visible_to_party(Vector2i(2, 2)), "leader cell starts visible")
	_expect(world.is_cell_visible_to_party(Vector2i(1, 2)), "follower cell contributes party sight")
	_expect(world.is_cell_visible_to_party(Vector2i(7, 7)), "entire occupied room starts visible")
	_expect(not world.is_cell_visible_to_party(Vector2i(10, 1)), "unoccupied adjacent room stays hidden")
	_expect(not world.is_cell_discovered_by_party(Vector2i(28, 16)), "far cell starts undiscovered")
	var hidden_fog_layer: TileMapLayer = world.get_node("%HiddenFogLayer") as TileMapLayer
	_expect(hidden_fog_layer.get_cell_source_id(Vector2i(2, 2)) == -1, "visible cell has no hidden fog")
	_expect(hidden_fog_layer.get_cell_source_id(Vector2i(28, 16)) == 0, "undiscovered cell has hidden fog")
	world.request_leader_route(Vector2i(28, 16))
	_expect(leader.remaining_route_steps() == 0, "click route rejects an undiscovered destination")

	world.request_leader_step(Vector2i.RIGHT)
	_expect(leader.remaining_route_steps() == 1, "leader reserves its next cell immediately")
	_expect(follower.remaining_route_steps() == 1, "follower starts in the same movement segment")
	_expect(
		leader.planned_destination_cell() == Vector2i(3, 2),
		"leader reserves the requested destination",
	)
	_expect(
		follower.planned_destination_cell() == Vector2i(2, 2),
		"follower reserves the cell vacated by the leader",
	)
	await create_timer(0.06).timeout
	_expect(world.leader_cell() == Vector2i(3, 2), "single-cell input moves the leader")
	_expect(world.follower_cell() == Vector2i(2, 2), "follower enters the leader's previous cell")

	world.request_leader_route(Vector2i(6, 4))
	world.request_leader_step(Vector2i.DOWN)
	await create_timer(0.14).timeout
	_expect(world.leader_cell() == Vector2i(4, 3), "new input replaces route after active step")
	_expect(world.follower_cell() == Vector2i(4, 2), "follower follows the confirmed route change")
	_expect(
		world.follower_cell() != world.leader_cell(),
		"follower keeps one-cell party spacing",
	)

	var cell_before_invalid_request: Vector2i = world.leader_cell()
	world.request_leader_route(Vector2i(0, 0))
	await create_timer(0.03).timeout
	_expect(
		world.leader_cell() == cell_before_invalid_request,
		"blocked destination does not move the leader",
	)

	world.request_leader_route(Vector2i(4, 7))
	await create_timer(0.1).timeout
	world.request_leader_step(Vector2i.DOWN)
	await create_timer(0.03).timeout
	world.request_leader_step(Vector2i.DOWN)
	await create_timer(0.03).timeout
	_expect(world.leader_cell() == Vector2i(4, 9), "keyboard exploration enters the lower room")
	_expect(world.is_cell_visible_to_party(Vector2i(8, 16)), "newly occupied large room is fully visible")

	world.queue_free()
	await process_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		return
	_failure_count += 1
	push_error("FAILED: %s" % description)

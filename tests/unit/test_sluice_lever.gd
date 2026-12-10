extends GutTest


func before_each() -> void:
	GameState.reset()


func test_target_is_gate_side_torque() -> void:
	assert_eq(SluiceLever.TARGET, SluiceLever.GATE_WEIGHT * SluiceLever.GATE_DISTANCE)
	assert_eq(SluiceLever.TARGET, 12)


func test_torque_of_initial_and_solution() -> void:
	assert_eq(SluiceLever.torque(PackedInt32Array([0, 1, 2])), 14)
	assert_eq(SluiceLever.torque(PackedInt32Array([3, 0, 1])), 12)


func test_solution_is_unique() -> void:
	var hits := 0
	for a: int in 4:
		for b: int in 4:
			for c: int in 4:
				if a == b or b == c or a == c:
					continue
				if SluiceLever.torque(PackedInt32Array([a, b, c])) == SluiceLever.TARGET:
					hits += 1
	assert_eq(hits, 1)


func test_gate_open_scales_with_torque() -> void:
	assert_almost_eq(SluiceLever.gate_open(12), 1.0, 1e-6)
	assert_almost_eq(SluiceLever.gate_open(6), 0.5, 1e-6)

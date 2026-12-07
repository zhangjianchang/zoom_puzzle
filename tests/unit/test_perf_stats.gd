extends GutTest


func test_stats_max_p99_avg() -> void:
	var samples := PackedFloat32Array()
	for i in 98:
		samples.append(10.0)
	samples.append(50.0)
	samples.append(50.0)
	var s := PerfHUD.stats(samples)
	assert_eq(s["max"], 50.0)
	assert_eq(s["p99"], 50.0)
	assert_almost_eq(float(s["avg"]), 10.8, 1e-4)


func test_stats_empty_returns_zeros() -> void:
	var s := PerfHUD.stats(PackedFloat32Array())
	assert_eq(s["max"], 0.0)
	assert_eq(s["p99"], 0.0)
	assert_eq(s["avg"], 0.0)


func test_stats_single_sample() -> void:
	var s := PerfHUD.stats(PackedFloat32Array([16.5]))
	assert_eq(s["max"], 16.5)
	assert_eq(s["p99"], 16.5)
	assert_eq(s["avg"], 16.5)


func test_stats_unsorted_input_is_not_mutated() -> void:
	var samples := PackedFloat32Array([30.0, 10.0, 20.0])
	var s := PerfHUD.stats(samples)
	assert_eq(s["max"], 30.0)
	assert_eq(samples[0], 30.0)

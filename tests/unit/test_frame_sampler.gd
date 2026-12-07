extends GutTest

var _sampler: FrameSampler
var _done: Array[PackedFloat32Array] = []


func before_each() -> void:
	_done.clear()
	_sampler = FrameSampler.new()
	_sampler.completed.connect(func(s: PackedFloat32Array) -> void: _done.append(s))


func test_idle_ticks_are_ignored() -> void:
	_sampler.tick(0.01)
	assert_eq(_done.size(), 0)


func test_takes_exactly_one_trailing_sample_after_finish() -> void:
	_sampler.begin()
	_sampler.tick(0.010)
	_sampler.tick(0.012)
	_sampler.finish()
	assert_eq(_done.size(), 0, "not complete until the next frame")
	_sampler.tick(0.040)  # commit-frame cost lands here
	assert_eq(_done.size(), 1)
	assert_eq(_done[0].size(), 3)
	assert_almost_eq(_done[0][2], 40.0, 1e-3)
	_sampler.tick(0.099)  # must not leak into anything
	assert_eq(_done.size(), 1)


func test_instant_transition_gets_only_trailing_sample() -> void:
	_sampler.begin()
	_sampler.finish()
	_sampler.tick(0.020)
	assert_eq(_done[0].size(), 1)


func test_begin_resets_previous_samples() -> void:
	_sampler.begin()
	_sampler.tick(0.5)
	_sampler.begin()
	_sampler.tick(0.01)
	_sampler.finish()
	_sampler.tick(0.01)
	assert_eq(_done[0].size(), 2)

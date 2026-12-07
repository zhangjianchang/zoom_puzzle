extends GutTest


func test_push_pop() -> void:
	var s := NavStack.new()
	s.push(&"f_a", &"a_to_b", &"f_b")
	assert_eq(s.pop(), [&"f_a", &"a_to_b"])


func test_loop_truncates() -> void:
	var s := NavStack.new()
	s.push(&"f_a", &"a_to_b", &"f_b")
	s.push(&"f_b", &"b_to_c", &"f_c")
	s.push(&"f_c", &"c_to_a", &"f_a")
	assert_eq(s.size(), 0)


func test_cap() -> void:
	var s := NavStack.new()
	for i: int in range(40):
		s.push(StringName("f_%d" % i), &"p", StringName("g_%d" % i))
	assert_eq(s.size(), ZoomConst.NAV_STACK_MAX)
	assert_eq(s.pop(), [StringName("f_39"), &"p"])


func test_pop_empty() -> void:
	var s := NavStack.new()
	assert_eq(s.pop(), [])


func test_peek_does_not_pop() -> void:
	var s := NavStack.new()
	assert_eq(s.peek(), [])
	s.push(&"f_a", &"a_to_b", &"f_b")
	assert_eq(s.peek(), [&"f_a", &"a_to_b"])
	assert_eq(s.size(), 1)

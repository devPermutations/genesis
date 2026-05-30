extends SceneTree

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run_all()
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("FAIL: " + msg)

func _approx(a: float, b: float, eps := 0.0001) -> bool:
	return abs(a - b) < eps

func _run_all() -> void:
	pass

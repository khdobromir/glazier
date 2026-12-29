extends SceneTree
# Small checks for benchmark math and procfs parsing. Actual runtime harness
# is the shipping main-scene opt-in --benchmark, tested separately.
const Bench = preload("res://game/benchmark.gd")
func _initialize() -> void:
    var values: Array[float]=[9.0,1.0,4.0,2.0,7.0]
    var q: Dictionary=Bench.distribution(values)
    assert(q.count==5 and q.p50==4 and q.p95==9 and q.p99==9 and q.mean==4.6)
    assert(values[0]==9.0,"stats must not reorder raw sample record")
    assert(Bench.distribution([]).count==0)
    var path: String=Bench.temporary_save_path()
    assert(path.begins_with("user://benchmark/run-") and path.ends_with("/body-of-glass.save"))
    assert(Bench.valid_new_fixture_path(path))
    assert(not Bench.valid_new_fixture_path("user://body-of-glass.save"))
    assert(not Bench.valid_new_fixture_path("user://benchmark/body-of-glass.save"))
    assert(not Bench.valid_new_fixture_path("user://benchmark/run/../../body-of-glass.save"))
    if OS.get_name()=="Linux":
        var node := Bench.new()
        assert(node._rss()>0,"read actual procfs RSS even when st_size is zero")
        node.free()
    print("benchmark math, raw samples, isolated path and memory tests passed")
    quit()

extends RefCounted
## A single attack cycle has one committed warning direction, one damage contact and
## a real recovery. Submerged/airborne silhouettes never resize player physics.
var id: String
var type: String
var pos: Vector2
var home: Vector2
var origin: Vector2
var target: Vector2
var facing := -1.0
var hp: float
var maximum: float
var stats: Dictionary
var boss := false
var echo := false
var phase := 1
var pose := "idle"
var age := 0.0
var total := 0.0
var duration := 1.0
var cycles := 0
var hit_spent := false
var cuts_taken := 0
var completed_attacks := 0
var phase_start_attack := 0
var step_out := 0.0
var vulnerable := 0.0
var stagger := 0.0
var contact_box := Rect2()
var witness: String = "" # putative loose plate selected during windup

func setup(key:String, archetype:String, cfg:Dictionary, feet:Vector2, is_boss:bool, is_echo:bool=false) -> void:
	id=key;type=archetype;stats=cfg;pos=feet;home=feet;origin=feet;target=feet
	maximum=float(cfg.hp);hp=maximum;boss=is_boss;echo=is_echo
	age=0.0;duration=.42

func rect() -> Rect2:
	return Rect2(pos-Vector2(float(stats.width)*.5,0), Vector2(float(stats.width),float(stats.height)))

func state(name:String, seconds:float) -> void:
	pose=name; age=0.0; duration=maxf(.01,seconds)
	contact_box=Rect2();hit_spent=false

func view() -> Dictionary:
	return {"id":id,"type":type,"boss":boss,"pos":pos,"facing":facing,"pose":pose,"pose_time":age,
		"progress":clampf(age/duration,0,1),"phase":phase,"hp":hp,"max_hp":maximum,"rect":rect(),
		"seam":vulnerable>0 or pose=="recover","attack_rect":contact_box,"target":target,"echo":echo}

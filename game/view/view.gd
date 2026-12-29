class_name GlazierView
extends Node3D
const Palette=preload("res://game/view/material_library.gd")
const Forms=preload("res://game/view/forms.gd")
const Rooms=preload("res://game/view/rooms.gd")
const Performers=preload("res://game/view/performers.gd")
const Objects=preload("res://game/view/objects.gd")
var palette:Palette
var forms:=Forms.new()
var world:Dictionary
var room_data:Dictionary
var hall:Rooms
var performers:Performers
var objects:Objects
var active:Node3D
var camera:Camera3D
var scope:=1
var effect_strength:=1.
var look_ahead:=0.
var clock:=0.
var camera_look:=0.
var shake_age:=0.
var shake_max:=0.
var camera_base:=Vector2.ZERO
var snapped:=false
var last_state:Dictionary={}

func setup(data:Dictionary)->void:
    world=data
    palette=Palette.new()
    palette.quality=scope
    if palette.art.is_empty():push_error("Missing visual art manifest")
    var ambience:=WorldEnvironment.new()
    var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#14282e")
    env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
    ambience.environment=env;add_child(ambience)
    camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=11.25
    camera.near=.1;camera.far=52.;camera.position=Vector3(8.,3.,18);camera.current=true;add_child(camera)

func enter_room(room:Dictionary)->void:
    if room.is_empty():return
    if active:
        remove_child(active)
        active.queue_free()
    room_data=room;active=Node3D.new();active.name="CurrentRoom";add_child(active)
    hall=Rooms.new();active.add_child(hall);hall.configure(palette,forms,world,room_data)
    performers=Performers.new();performers.setup(active,palette,forms)
    objects=Objects.new();objects.setup(active,palette,forms,str(room.region));objects.effect_strength=effect_strength
    var spawn:=forms.point(room.spawn)
    camera.position=Vector3(spawn.x,spawn.y+2.6,18.)
    look_ahead=0.;camera_look=0.;shake_age=0.;snapped=false

func render_frame(state:Dictionary,delta:float)->void:
    if not active:return
    last_state=state
    var player_state:Dictionary=state.get("player",{})
    if player_state.is_empty():return
    var dt:=clampf(delta,0.,.1);clock+=dt
    var flash:=clampf(float(state.get("flashes",1.)),0.,1.);objects.effect_strength=effect_strength*(.25+.75*flash)
    performers.flash_strength=flash
    var shake:=clampf(float(state.get("shake",1.)),0.,1.)
    for e:Dictionary in state.get("effects",[]):
        if str(e.get("kind","")) in ["hurt","body_hit","death","died","boss_phase","shatter","enemy_down"]:
            shake_max=shake*(.12 if str(e.kind) in ["death","died","boss_phase"] else .055)
            shake_age=.17
    camera_look=lerpf(camera_look,clampf(float(state.get("look",0.)),-1.,1.)*1.72,1.-exp(-dt*5.8))
    var fire:=forms.point(player_state.get("pos",Vector2.ZERO))+Vector2(0.,.77)
    if palette.light_at(fire):hall.marquetry.light_at(fire)
    track(player_state,dt)
    var flags:Dictionary=state.get("flags",{}).duplicate()
    flags.merge(state.get("abilities",{}))
    hall.animate(camera.position.x,clock,flags,state.get("joints",{}))
    performers.time=clock;performers.update_player(player_state,dt)
    performers.actors(state.get("actors",[]),dt)
    objects.update_groups(state.get("plates",[]),state.get("projectiles",[]),state.get("platforms",[]),state.get("effects",[]),dt)

func track(p:Dictionary,dt:float)->void:
    var rect:=get_viewport().get_visible_rect()
    var aspect:=rect.size.x/maxf(rect.size.y,1.)
    var half_x:=camera.size*aspect*.5
    var at:=forms.point(p.get("pos",Vector2.ZERO));var v:=forms.point(p.get("vel",Vector2.ZERO))
    var lead:=clampf(v.x*.21,-1.30,1.3)
    look_ahead=lerpf(look_ahead,lead,1.-exp(-dt*3.9))
    var w:=float(room_data.size[0]);var h:=float(room_data.size[1])
    var want_x:=w*.5 if w<2.*half_x else clampf(at.x+look_ahead,half_x,w-half_x)
    var want_y:=clampf(at.y+2.29+clampf(v.y*.06,-.34,.42)+camera_look,.72,maxf(3.2,h-2.7))
    var target:=Vector2(want_x,want_y)
    var now:=camera_base
    var a:=1.-exp(-dt*5.2)
    if not snapped or now.distance_to(target)>6.5:now=target;snapped=true
    else:now=now.lerp(target,a)
    camera_base=now;shake_age=maxf(0.,shake_age-dt)
    var phase:=shake_age/.17
    var offset:=Vector2(sin(shake_age*93.),cos(shake_age*71.))*phase*phase*shake_max if shake_age>0. else Vector2.ZERO
    camera.position=Vector3(now.x+offset.x,now.y+offset.y,18.)

func screen_to_world(screen:Vector2)->Vector2:
    if not camera:return Vector2.ZERO
    var origin:=camera.project_ray_origin(screen);var direction:=camera.project_ray_normal(screen)
    if absf(direction.z)<.00001:return Vector2(origin.x,origin.y)
    var point:=origin+direction*(-origin.z/direction.z);return Vector2(point.x,point.y)

func set_quality(tier:int)->void:
    var level:=clampi(tier,0,2);scope=level
    var viewport:=get_viewport()
    if viewport:
        viewport.msaa_3d=Viewport.MSAA_2X if level==2 else Viewport.MSAA_DISABLED
        viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if level>0 else Viewport.SCREEN_SPACE_AA_DISABLED
        viewport.scaling_3d_scale=.75 if level==0 else 1.
    if not palette or palette.quality==level:return
    palette.quality=level
    if not room_data.is_empty():
        enter_room(room_data)
        if not last_state.is_empty():render_frame(last_state,0.)

func set_effect_strength(value:float)->void:
    effect_strength=clampf(value,0.,1.)
    if objects:objects.effect_strength=effect_strength

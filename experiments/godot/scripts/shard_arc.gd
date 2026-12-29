extends RefCounted
# Test-only 2D collision for the ballistic study. Plane XY; visual depth is never
# consulted. Sweep each chord, rather than looking for an end point inside glass.
var origin:=Vector2.ZERO
var velocity:=Vector2.ZERO
const GRAVITY:=Vector2(0.,-2.7)
var contact_time:=INF
var contact_point:=Vector2.ZERO

func configure(start:Vector2,support_offset:Vector2) -> void:
    origin=start
    var lip:=Vector2(2.5,2.965)+support_offset
    var nominal_flight:=1.44
    velocity=(lip-origin-.5*GRAVITY*nominal_flight*nominal_flight)/nominal_flight
    var bounds:=Rect2(Vector2(2.5,2.65)+support_offset,Vector2(7.5,.35))
    var previous:=origin
    for i: int in range(1,241):
        var t:=float(i)/120.
        var next:=at(t)
        var hit:=segment_fraction(previous,next,bounds)
        if hit>=0.:
            contact_time=(float(i)-1.+hit)/120.
            contact_point=previous.lerp(next,hit)
            return
        previous=next

static func segment_fraction(a:Vector2,b:Vector2,box:Rect2) -> float:
    var direction:=b-a
    var enter:=0.
    var leave:=1.
    for axis: int in 2:
        if absf(direction[axis])<.0000001:
            if a[axis]<box.position[axis] or a[axis]>box.end[axis]:return -1.
        else:
            var u:float=(box.position[axis]-a[axis])/direction[axis]
            var v:float=(box.end[axis]-a[axis])/direction[axis]
            enter=maxf(enter,minf(u,v))
            leave=minf(leave,maxf(u,v))
            if enter>leave:return -1.
    return enter

func at(t:float)->Vector2:
    return origin+velocity*t+.5*GRAVITY*t*t

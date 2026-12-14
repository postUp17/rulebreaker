extends RefCounted

const SPEED = 227.0
const DASH_SPEED = 670.0
const DASH_TIME = 0.16
const DASH_COOLDOWN = 2.0
const RADIUS = 10.0

var pos := Vector2(640, 395)
var velocity := Vector2.ZERO
var facing := Vector2.RIGHT
var dash_left := 0.0
var dash_active := false
var recharge := 0.0
var charges := 1
var max_charges := 1
var hearts := 3
var grace := 0.0
var motion := 0.0
var still := 0.0
var dashes := 0

func step(dt: float, direction: Vector2, dash: bool, arena: Rect2, momentum: bool) -> bool:
	grace = maxf(0, grace - dt)
	if charges < max_charges:
		recharge -= dt
		if recharge <= 0:
			charges += 1
			recharge = DASH_COOLDOWN
	var started := dash and charges > 0 and dash_left <= 0
	if started:
		if direction != Vector2.ZERO:
			facing = direction
		if charges == max_charges:
			recharge = DASH_COOLDOWN
		charges -= 1
		dash_left = DASH_TIME
		dashes += 1
	dash_active = dash_left > 0
	if dash_active:
		velocity = facing * DASH_SPEED
		dash_left = maxf(0, dash_left - dt)
	else:
		if direction != Vector2.ZERO:
			facing = direction
		var speed := SPEED + (68.0 * minf(motion / 2.0, 1.0) if momentum else 0.0)
		velocity = velocity.move_toward(direction * speed, 3200.0 * dt)
	motion = motion + dt if direction != Vector2.ZERO else 0.0
	still = still + dt if velocity.length_squared() < 9 else 0.0
	pos += velocity * dt
	pos = pos.clamp(arena.position + Vector2.ONE * RADIUS, arena.end - Vector2.ONE * RADIUS)
	return started

func protected() -> bool:
	return dash_active or grace > 0

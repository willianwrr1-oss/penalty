extends Node3D
## Barreira da falta: até 5 jogadores do rival a 9,15 m da bola, fechando a trave mais próxima.
const Athlete := preload("res://scripts/athlete.gd")
const DIST := 9.15
const GAP := 0.52
var rows: Array = [Athlete.new(), Athlete.new()]   # dois corpos animados, repetidos lado a lado
var count := 0
var origin := Vector3.ZERO
var ahead := Vector3.FORWARD      # da bola para a barreira
var along := Vector3.RIGHT        # ao longo da barreira, para o meio do gol
var jumping := false
var side := 1.0                  # trave que ela fecha

func _ready() -> void:
	for r in rows: add_child(r)
	visible = false

func offset_of(i: int) -> float: return -0.42 + i * GAP

func place(n: int, spot: Vector3) -> void:
	count = n; visible = n > 0; jumping = false; origin = Vector3(spot.x, 0, spot.z)
	var sg := signf(spot.x) if absf(spot.x) > 0.5 else 1.0
	side = sg
	ahead = (Vector3(sg * 3.66, 0, 0) - origin).normalized()
	along = ahead.cross(Vector3.UP).normalized()
	if along.x * sg > 0.0: along = -along
	var face := Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))
	for k in 2:
		var spots: Array = []
		for i in n:
			if i % 2 == k:
				var size: float = [1.0, 0.985, 1.02, 0.99, 1.01][i]
				spots.append(Transform3D(face.scaled(Vector3.ONE * size), origin + ahead * DIST + along * offset_of(i)))
		rows[k].copies(spots); rows[k].play("wall", 0.0, 1.0 - k * 0.12, true)

func dress(shirt: Color, shorts: Color) -> void:
	rows[0].dress(shirt, shorts, shirt, false, Color(0.62,0.40,0.28), 5)
	rows[1].dress(shirt, shorts, shirt, false, Color(0.36,0.21,0.14), 8)

func jump() -> void:
	jumping = true
	rows[0].play("wall_jump", 0.08, 1.0); rows[1].play("wall_jump", 0.08, 0.94)

func advance(dt: float) -> void:
	if visible:
		for r in rows: r.advance(dt)

## a bola bateu em alguém entre a e b?
## salto previsto alguns instantes depois do chute
func future_lift(i: int, time: float) -> float:
	var c: Dictionary = Athlete.data.clips.wall_jump; var f := clampi(int(time * [1.0, 0.94][i % 2] * c.fps), 0, c.frames - 1)
	return maxf(c.root[f].y - c.root[0].y, 0.0)

## with_jump_at: usa o salto previsto nesse instante, para avisar antes do chute
func blocks(a: Vector3, b: Vector3, with_jump_at := -1.0) -> bool:
	if count == 0: return false
	var da := (a - origin).dot(ahead) - DIST; var db := (b - origin).dot(ahead) - DIST
	if da > 0.0 or db < 0.0 or is_equal_approx(da, db): return false
	var p := a.lerp(b, da / (da - db)); var lateral := (p - origin).dot(along)
	for i in count:
		var lift: float = future_lift(i, with_jump_at) if with_jump_at >= 0.0 else (maxf(rows[i % 2].lift(), 0.0) if jumping else 0.0)
		if absf(lateral - offset_of(i)) < 0.34 and p.y < 1.88 + lift and p.y > lift - 0.08: return true
	return false

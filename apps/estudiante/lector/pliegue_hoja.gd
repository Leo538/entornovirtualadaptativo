extends Control

## Hoja que barre el papel hacia el lomo durante el cambio de página.
var avance := 0.0:
	set(valor):
		avance = valor
		queue_redraw()

var sentido := 1
var _giro: Tween


func pasar(direccion: int) -> void:
	detener()
	sentido = direccion
	avance = 0.0
	show()
	_giro = create_tween()
	_giro.tween_property(self, "avance", 1.0, 0.42).set_trans(Tween.TRANS_SINE)
	_giro.finished.connect(hide)


func detener() -> void:
	if _giro != null:
		_giro.kill()
		_giro = null
	hide()


func _draw() -> void:
	if avance <= 0.0 or avance >= 1.0:
		return
	var ancho := size.x
	var alto := size.y
	var eje := lerpf(ancho + 85.0, -100.0, avance)
	if sentido < 0:
		eje = ancho - eje
	var angulo := sin(avance * PI)
	var inclinacion := 75.0 * angulo * sentido
	var cuello := (16.0 + 38.0 * angulo) * sentido
	var a := Vector2(eje + inclinacion, 0)
	var b := Vector2(eje - inclinacion, alto)
	var c := b + Vector2(cuello, 0)
	var d := a + Vector2(cuello, 0)
	var sombra := 33.0 * sentido
	draw_polygon(
		PackedVector2Array([a - Vector2(sombra, 0), b - Vector2(sombra, 0), c, d]),
		PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, Color("#3e2c1d52"), Color("#3e2c1d52")])
	)
	draw_polygon(
		PackedVector2Array([a, b, c, d]),
		PackedColorArray([Color("#f9ebc9"), Color("#efe0b2"), Color("#8d7544"), Color("#c5ab76")])
	)
	draw_line(a, b, Color("#fff6d7"), 2.0, true)

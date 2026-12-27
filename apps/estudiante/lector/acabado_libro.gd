extends Control

enum Pieza { PAPEL, TAPA, SELLO }

const ORO := Color("#bb8b52")
const LATON_CLARO := Color("#f3d58d")
const ACUA := Color("#65c3b2")
const SOMBRA := Color("#0a1c22")
const INTERIOR := Color("#1f5051")

@export var pieza: Pieza


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	match pieza:
		Pieza.PAPEL:
			_marco(1, 3, Color("#a7763d62"))
			_marco(6, 1, Color("#72574057"))
			_marco(9, 2, Color("#f9ebc899"))
			_esquinas(9, Color("#aa8040a0"), Color("#f1d198"))
			_rect(8, 0, 13, 51, Color("#123a40"))
			_rect(8, 47, 5, 6, Color("#235b59"))
			_rect(16, 47, 5, 6, Color("#235b59"))
			_rect(8, 1, 2, 46, ACUA)
		Pieza.TAPA:
			_marco(1, 4, SOMBRA)
			_marco(6, 4, ORO)
			_marco(10, 2, LATON_CLARO)
			_marco(15, 2, INTERIOR.lightened(0.2))
			_marco(20, 2, ORO.darkened(0.18))
			_esquinas(19, ORO, LATON_CLARO)
			_rect(1, 3, 7, size.y - 6, INTERIOR)
			for y in range(34, int(size.y) - 34, 19):
				_rect(6, y, 6, 2, ORO)
		Pieza.SELLO:
			_sello()


func _marco(margen: int, grosor: int, color: Color) -> void:
	var ancho := size.x - 2 * margen
	var alto := size.y - 2 * margen
	_rect(margen + grosor, margen, ancho - 2 * grosor, grosor, color)
	_rect(margen + grosor, size.y - margen - grosor, ancho - 2 * grosor, grosor, color)
	_rect(margen, margen + grosor, grosor, alto - 2 * grosor, color)
	_rect(size.x - margen - grosor, margen + grosor, grosor, alto - 2 * grosor, color)


func _esquinas(margen: int, base: Color, luz: Color) -> void:
	for izquierda in [true, false]:
		for arriba in [true, false]:
			var x := float(margen if izquierda else size.x - margen - 14)
			var y := float(margen if arriba else size.y - margen - 14)
			_rect(x + 3, y, 9, 3, base)
			_rect(x, y + 3, 14, 9, base)
			_rect(x + 3, y + 12, 9, 2, base)
			_rect(x + 4, y + 4, 4, 4, luz)
			_rect(x + 8, y + 8, 2, 2, SOMBRA)


func _sello() -> void:
	var centro := (size * 0.5).floor()
	var radio := 52
	for fila in range(-radio, radio + 1, 3):
		var mitad := radio - absi(fila)
		var color := SOMBRA
		if mitad > 2:
			color = INTERIOR.darkened(0.25)
		_rect(centro.x - mitad, centro.y + fila, mitad * 2 + 1, 3, ORO)
		if mitad > 6 and absi(fila) < radio - 7:
			_rect(centro.x - mitad + 5, centro.y + fila, mitad * 2 - 9, 3, color)
	for lado in [-1, 1]:
		var signo := int(lado)
		_rect(centro.x + 18 * signo - 6, centro.y - 19, 12, 3, LATON_CLARO)
		_rect(centro.x + 18 * signo - 13, centro.y - 16, 23, 28, ORO)
		_rect(centro.x + 18 * signo - 10, centro.y - 13, 17, 21, LATON_CLARO)
		for i in range(3):
			_rect(centro.x + 18 * signo - 7, centro.y - 9 + i * 5, 11, 2, Color("#987246"))
	_rect(centro.x - 2, centro.y - 13, 4, 28, ACUA)
	_rect(centro.x - 8, centro.y + 19, 16, 3, ORO)


func _rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	if w > 0 and h > 0:
		draw_rect(Rect2(floorf(x), floorf(y), w, h), color)

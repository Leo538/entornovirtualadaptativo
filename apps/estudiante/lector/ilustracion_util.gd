extends Control

enum Modelo { LAPIZ, MARCADOR, GOMA }

var modelo: Modelo
var tono: Color


func _draw() -> void:
	var centro := (size * 0.5).floor()
	var largo := 12 if modelo != Modelo.GOMA else 7
	var medio_ancho := 2 if modelo == Modelo.LAPIZ else 3
	var celdas: Array[Vector2] = []
	var colores: Array[Color] = []
	for u in range(-largo - 3, largo + 4):
		for v in range(-medio_ancho - 1, medio_ancho + 2):
			var color := _pixel(u, v, largo, medio_ancho)
			if color.a == 0.0:
				continue
			var celda := Vector2(centro.x + (u + v) * 2, centro.y + (v - u) * 2)
			celdas.append(celda)
			colores.append(color)
	for celda in celdas:
		draw_rect(Rect2(celda + Vector2(1, 3), Vector2(4, 4)), Color("#0a181c"))
	for i in range(celdas.size()):
		draw_rect(Rect2(celdas[i], Vector2(4, 4)), colores[i])


func _pixel(u: int, v: int, largo: int, ancho: int) -> Color:
	if absi(v) > ancho:
		return Color.TRANSPARENT
	if modelo == Modelo.GOMA:
		if absi(u) > largo:
			return Color.TRANSPARENT
		if absi(u) == largo and absi(v) == ancho:
			return Color.TRANSPARENT
		if absi(u) <= 1:
			return Color("#e9d6aa") if v < 2 else Color("#a78e69")
		return tono.lightened(0.20) if v < 0 else tono
	if u > largo:
		if modelo == Modelo.LAPIZ and absi(v) <= largo + 3 - u:
			return Color("#14383c") if u == largo + 3 else Color("#e6be87")
		if modelo == Modelo.MARCADOR and u <= largo + 2 and v >= -2 and v <= 1:
			return tono.lightened(0.36)
		return Color.TRANSPARENT
	if u < -largo:
		return tono.darkened(0.45) if u >= -largo - 2 else Color.TRANSPARENT
	if u <= -largo + 3 and modelo == Modelo.LAPIZ:
		return Color("#dbad62") if v < 1 else Color("#98724d")
	if v == -ancho:
		return tono.lightened(0.28)
	if v == ancho:
		return tono.darkened(0.38)
	return tono

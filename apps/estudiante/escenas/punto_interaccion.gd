class_name PuntoInteraccion
extends Area2D

signal proximidad_cambiada(cerca: bool)

const TEMA := preload("res://interfaz/archivo.tres")

@export_enum("Turquesa", "Dorado") var tono: String = "Turquesa":
	set(valor):
		tono = valor
		queue_redraw()


func _ready() -> void:
	body_entered.connect(_actualizar.bind(true))
	body_exited.connect(_actualizar.bind(false))


func _actualizar(cuerpo: Node2D, cerca: bool) -> void:
	if cuerpo is Jugador:
		proximidad_cambiada.emit(cerca)


func _draw() -> void:
	var color := TEMA.get_color(tono, &"PuntoInteraccion")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.64))
	for radio in range(23, 8, -2):
		draw_circle(Vector2.ZERO, radio, Color(color, 0.045))
	for segmento in 6:
		var inicio: float = segmento * TAU / 6.0
		var fin: float = inicio + TAU / 6.0 - 0.15
		draw_arc(Vector2.ZERO, 11.0, inicio, fin, 10, Color(color, 0.28), 6.0, true)
		draw_arc(Vector2.ZERO, 11.0, inicio, fin, 10, color, 2.6, true)

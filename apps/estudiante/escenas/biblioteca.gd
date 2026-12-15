extends Node2D


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)


func _draw() -> void:
	var sala := get_viewport_rect()
	var inicio_piso := floorf(sala.size.y * 0.75)
	draw_rect(sala, Color("#f6dfb8"))
	draw_rect(Rect2(0, inicio_piso, sala.size.x, sala.size.y - inicio_piso), Color("#c98958"))
	draw_rect(Rect2(0, inicio_piso - 8, sala.size.x, 8), Color("#8c5034"))

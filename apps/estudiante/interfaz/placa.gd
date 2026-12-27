extends PanelContainer


func _process(_delta: float) -> void:
	# Desvanecer la placa antes de que el encuadre corte su texto.
	var rectangulo := get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size)
	var margen := rectangulo.position.min(get_viewport_rect().end - rectangulo.end)
	modulate.a = clampf(minf(margen.x, margen.y) / 8.0, 0.0, 1.0)

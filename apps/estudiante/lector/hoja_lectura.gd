extends TextEdit

signal seleccion_confirmada

const Marcas = preload("marcas_lectura.gd")
const RESALTADO := Color("#d49b1e42")
const SUBRAYADO := Color("#30756a")

var _tramos: Array[Vector3i] = []
var _lineas := PackedStringArray()
var _capa := Control.new()
var _origen := Vector2i(-1, -1)


func _ready() -> void:
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.clip_contents = true
	add_child(_capa)
	_capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa.draw.connect(_dibujar_marcas)
	resized.connect(_capa.queue_redraw)
	get_v_scroll_bar().value_changed.connect(_redibujar_al_desplazar)
	gui_input.connect(_arrastrar_fragmento)


func mostrar(texto_pagina: String, tramos: Array[Vector3i]) -> void:
	text = texto_pagina
	set_caret_line(0)
	set_caret_column(0)
	_lineas = text.split("\n")
	_origen = Vector2i(-1, -1)
	scroll_vertical = 0
	actualizar_marcas(tramos)


func actualizar_marcas(tramos: Array[Vector3i]) -> void:
	_tramos = tramos
	deselect()
	_capa.queue_redraw()


func seleccion() -> Vector2i:
	if not has_selection():
		return Vector2i(-1, -1)
	return Vector2i(
		_indice_absoluto(get_selection_from_line(), get_selection_from_column()),
		_indice_absoluto(get_selection_to_line(), get_selection_to_column())
	)


func _arrastrar_fragmento(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		if evento.pressed:
			_origen = get_line_column_at_pos(Vector2i(evento.position))
		elif _origen.y >= 0:
			var destino := get_line_column_at_pos(Vector2i(evento.position))
			_confirmar_arrastre.call_deferred(_origen, destino, text)
			_origen = Vector2i(-1, -1)


func _confirmar_arrastre(origen: Vector2i, destino: Vector2i, pagina: String) -> void:
	if pagina != text or not is_visible_in_tree():
		return
	if origen != destino and destino.y >= 0:
		select(origen.y, origen.x, destino.y, destino.x)
	seleccion_confirmada.emit()


func _indice_absoluto(linea: int, columna: int) -> int:
	for i in range(linea):
		columna += _lineas[i].length() + 1
	return columna


func _redibujar_al_desplazar(_valor: float) -> void:
	_capa.queue_redraw()


func _dibujar_marcas() -> void:
	for tramo: Vector3i in _tramos:
		var inicio_linea := 0
		for fila in range(_lineas.size()):
			var ultima_columna := _lineas[fila].length()
			var desde := maxi(0, tramo.x - inicio_linea)
			var hasta := mini(ultima_columna, tramo.y - inicio_linea)
			_dibujar_en_linea(fila, desde, hasta, tramo.z)
			inicio_linea += ultima_columna + 1


func _dibujar_en_linea(fila: int, desde: int, hasta: int, herramienta: int) -> void:
	var segmento := Rect2i()
	for columna in range(desde, hasta):
		var rect := get_rect_at_line_column(fila, columna)
		if rect.position.x < 0 or rect.position.y < 0 or not rect.has_area():
			continue
		if segmento.has_area() and rect.position.y != segmento.position.y:
			_pintar(segmento, herramienta)
			segmento = Rect2i()
		segmento = segmento.merge(rect) if segmento.has_area() else rect
	if segmento.has_area():
		_pintar(segmento, herramienta)


func _pintar(segmento: Rect2i, herramienta: int) -> void:
	if herramienta == Marcas.Herramienta.RESALTAR:
		_capa.draw_rect(Rect2(segmento).grow(-1), RESALTADO)
	else:
		var y := segmento.end.y - 3.0
		_capa.draw_line(Vector2(segmento.position.x, y), Vector2(segmento.end.x, y), SUBRAYADO, 1.5, true)

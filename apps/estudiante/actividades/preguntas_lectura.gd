class_name PreguntasLectura
extends VBoxContainer
## Presenta las opciones y los recibos del servidor en la escena común de actividades.

signal respuesta_solicitada(codigo: String)
signal pista_solicitada
signal avance_solicitado
signal libro_solicitado(fuente: String)
signal cierre_solicitado
signal resultado_mostrado(control: Control)

@onready var opciones: VBoxContainer = $Cuerpo/Actividad/Opciones
@onready var confirmar: Button = $Cuerpo/Actividad/Confirmar
@onready var consigna: Label = $Cuerpo/Actividad/Consigna
@onready var resultado: VBoxContainer = $Cuerpo/Actividad/Retroalimentacion
@onready var desplazamiento: ScrollContainer = $Cuerpo/Documento/Papel/Scroll

var _conclusion := false
var _parrafos: Array
var _evidencias := VBoxContainer.new()
var _pista := Button.new()
var _guia := Label.new()
var _grupo: ButtonGroup
var _confirmada := false


func _ready() -> void:
	var columna := opciones.get_parent()
	for control: Control in [_evidencias, _pista, _guia]:
		columna.add_child(control)
		columna.move_child(control, opciones.get_index())
		control.hide()
	_guia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pista.text = "Pedir pista al tutor"
	_pista.pressed.connect(pista_solicitada.emit)
	confirmar.pressed.connect(_confirmar)
	$Acciones/Consultar.pressed.connect(libro_solicitado.emit.bind("A"))
	$Acciones/FuenteB.pressed.connect(libro_solicitado.emit.bind("B"))
	$Acciones/Salir.pressed.connect(cierre_solicitado.emit)
	resized.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	var compacto := size.x < 780.0
	$Cuerpo.vertical = compacto
	$Acciones.vertical = size.x < 490
	desplazamiento.custom_minimum_size.y = 162 if compacto else 300


func usar_en_diagnostico() -> void:
	$Acciones.hide()
	$Separador.hide()


func identificar_diagnostico(intento: int) -> void:
	var titulo := "PRÁCTICA" if intento == 1 else "CORRECCIÓN"
	$Progreso.text = "%s   ·   %s" % [titulo, $Progreso.text]


func bloquear_opciones(bloquear: bool) -> void:
	if bloquear:
		confirmar.disabled = true
	else:
		_seleccionar(null)
	_pista.disabled = bloquear
	for nodo in _evidencias.get_children():
		if nodo is Button:
			nodo.disabled = bloquear
	for boton: Button in opciones.get_children():
		boton.disabled = bloquear


func cargar_texto(lectura: Dictionary) -> void:
	$Cuerpo/Documento.visible = not $Acciones.visible
	$Acciones/FuenteB.visible = LecturaCatalogo.es_expediente(lectura)
	$Acciones/Consultar.text = "Fuente A" if $Acciones/FuenteB.visible else "Consultar texto"
	$Cuerpo/Documento/TituloLectura.text = lectura.titulo
	_parrafos = lectura.parrafos
	var parrafos: Array = lectura.parrafos.duplicate()
	parrafos.append(lectura.referencia)
	desplazamiento.get_node("Texto").text = "\n\n".join(parrafos)
	desplazamiento.scroll_vertical = 0


func mostrar_pregunta(pregunta: Dictionary, total: int) -> void:
	_preparar_evidencia(pregunta)
	_confirmada = false
	resultado.hide()
	confirmar.show()
	confirmar.disabled = true
	confirmar.text = "Confirmar respuesta"
	$Progreso.text = "PREGUNTA %d DE %d  ·  %s" % [int(pregunta.orden), total, str(pregunta.nivel).to_upper()]
	consigna.text = pregunta.consigna
	if pregunta.get("tarea") == "Guiada":
		consigna.text = "Marca el pasaje que lo demuestra y responde. " + pregunta.consigna
		confirmar.text = "Entregar evidencia"
	elif _conclusion:
		confirmar.text = "Entregar conclusión"
	elif pregunta.get("tarea") == "Transferencia":
		consigna.text = "Ahora sin ayuda · " + pregunta.consigna
	for anterior in opciones.get_children():
		opciones.remove_child(anterior)
		anterior.queue_free()
	opciones.show()
	_grupo = ButtonGroup.new()
	_grupo.pressed.connect(_seleccionar)
	for opcion: Dictionary in pregunta.opciones:
		var boton := Button.new()
		boton.name = opcion.codigo
		boton.text = opcion.texto
		boton.theme_type_variation = &"Fragmento"
		boton.toggle_mode = true
		boton.button_group = _grupo
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		boton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		boton.custom_minimum_size.y = 44
		opciones.add_child(boton)


func _preparar_evidencia(pregunta: Dictionary) -> void:
	for nodo in _evidencias.get_children():
		_evidencias.remove_child(nodo)
		nodo.queue_free()
	_conclusion = pregunta.get("tarea") == "Conclusion"
	var fragmentos: Array = pregunta.get("fragmentos", [])
	_evidencias.visible = not fragmentos.is_empty()
	if _evidencias.visible:
		var titulo := Label.new()
		titulo.text = "Marca un pasaje de A y uno de B" if _conclusion else "Elige un solo fragmento"
		titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_evidencias.add_child(titulo)
	for numero in fragmentos:
		var opcion := Button.new()
		opcion.name = str(int(numero))
		var pasaje := str(_parrafos[int(numero) - 1])
		opcion.text = "%d · %s" % [int(numero), pasaje]
		opcion.toggle_mode = true
		opcion.theme_type_variation = &"Fragmento"
		opcion.alignment = HORIZONTAL_ALIGNMENT_LEFT
		opcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		opcion.pressed.connect(_seleccionar.bind(opcion))
		_evidencias.add_child(opcion)
	_pista.visible = pregunta.get("tarea") in ["Guiada", "Normal"] and $Acciones.visible
	_pista.disabled = false
	_guia.hide()
	if _pista.visible and pregunta.get("ayuda"):
		mostrar_pista(pregunta.ayuda)


func seleccion() -> Array[int]:
	var ids: Array[int] = []
	for nodo in _evidencias.get_children():
		if nodo is Button and nodo.button_pressed:
			ids.append(int(nodo.name))
	return ids


func error_de_pista() -> void:
	_guia.text = "No pudimos recuperar la pista. Puedes volver a pedirla."
	_guia.show()


func mostrar_pista(texto: String) -> void:
	_guia.text = texto
	_guia.show()
	_pista.hide()


func _seleccionar(_boton: BaseButton) -> void:
	var ids := seleccion()
	var incompleta := _evidencias.visible and ids.size() != 1
	if _conclusion:
		incompleta = ids.size() != 2 or ids[0] > 2 or ids[1] < 3
	confirmar.disabled = _grupo.get_pressed_button() == null or incompleta


func _confirmar() -> void:
	if _confirmada:
		avance_solicitado.emit()
		return
	var seleccion := _grupo.get_pressed_button()
	if seleccion == null:
		return
	bloquear_opciones(true)
	confirmar.text = "Enviando…"
	resultado.hide()
	# Mantener el contraste de la opción elegida mientras se confirma o se reintenta.
	seleccion.add_theme_color_override("font_disabled_color", Color("#8ffce0"))
	seleccion.add_theme_stylebox_override("disabled", seleccion.get_theme_stylebox("pressed"))
	respuesta_solicitada.emit(String(seleccion.name))


func mostrar_error(mensaje: String, recargar: bool) -> void:
	confirmar.text = "Recuperar sesión" if recargar else "Reenviar respuesta"
	confirmar.disabled = false
	_mostrar_detalle("Respuesta sin confirmar", mensaje, false)


func mostrar_recibo(recibo: Dictionary, ultima: bool) -> void:
	_confirmada = true
	confirmar.disabled = false
	confirmar.text = "Ver resultados" if ultima else "Siguiente pregunta"
	var estado := "Respuesta correcta" if recibo.correcta else "Respuesta incorrecta"
	_mostrar_detalle(estado, recibo.justificacion, recibo.correcta)


func _mostrar_detalle(estado: String, detalle: String, acierto: bool) -> void:
	resultado.get_node("Estado").text = estado
	resultado.get_node("Estado").theme_type_variation = &"Acierto" if acierto else &"Revision"
	resultado.get_node("Detalle").text = detalle
	resultado.show()
	confirmar.grab_focus()
	resultado_mostrado.emit(confirmar)


func mostrar_resumen(respuestas: Array) -> void:
	$Progreso.text = "LECTURA COMPLETADA"
	_evidencias.hide()
	_guia.hide()
	_pista.hide()
	opciones.hide()
	confirmar.hide()
	resultado.show()
	var aciertos := 0
	var detalles := PackedStringArray()
	for recibo: Dictionary in respuestas:
		if recibo.correcta:
			aciertos += 1
		var estado := "Correcta" if recibo.correcta else "Incorrecta"
		detalles.append("%d. Opción %s · %s\n%s" % [
			detalles.size() + 1, recibo.codigo, estado, recibo.justificacion
		])
	consigna.text = "%d de %d respuestas correctas" % [aciertos, respuestas.size()]
	resultado.get_node("Estado").text = "Respuestas guardadas"
	resultado.get_node("Estado").theme_type_variation = &"Acierto"
	resultado.get_node("Detalle").text = "\n\n".join(detalles)

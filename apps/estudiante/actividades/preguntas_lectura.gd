class_name PreguntasLectura
extends VBoxContainer
## Presenta las opciones y los recibos del servidor en la escena común de actividades.

signal respuesta_solicitada(codigo: String)
signal avance_solicitado
signal libro_solicitado
signal cierre_solicitado
signal resultado_mostrado(control: Control)

@onready var opciones: VBoxContainer = $Cuerpo/Actividad/Opciones
@onready var confirmar: Button = $Cuerpo/Actividad/Confirmar
@onready var consigna: Label = $Cuerpo/Actividad/Consigna
@onready var resultado: VBoxContainer = $Cuerpo/Actividad/Retroalimentacion
@onready var desplazamiento: ScrollContainer = $Cuerpo/Documento/Papel/Scroll

var _grupo: ButtonGroup
var _confirmada := false


func _ready() -> void:
	confirmar.pressed.connect(_confirmar)
	$Acciones/Consultar.pressed.connect(libro_solicitado.emit)
	$Acciones/Salir.pressed.connect(cierre_solicitado.emit)
	resized.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	var compacto := size.x < 780.0
	$Cuerpo.vertical = compacto
	desplazamiento.custom_minimum_size.y = 162 if compacto else 300


func usar_en_diagnostico() -> void:
	$Acciones.hide()
	$Separador.hide()


func identificar_diagnostico(intento: int) -> void:
	var titulo := "DIAGNÓSTICO INICIAL" if intento == 1 else "CORRECCIÓN"
	$Progreso.text = "%s   ·   %s" % [titulo, $Progreso.text]


func bloquear_opciones(bloquear: bool) -> void:
	confirmar.disabled = bloquear or _grupo.get_pressed_button() == null
	for boton: Button in opciones.get_children():
		boton.disabled = bloquear


func cargar_texto(lectura: Dictionary) -> void:
	$Cuerpo/Documento/TituloLectura.text = lectura.titulo
	var parrafos: Array = lectura.parrafos.duplicate()
	parrafos.append(lectura.referencia)
	desplazamiento.get_node("Texto").text = "\n\n".join(parrafos)
	desplazamiento.scroll_vertical = 0


func mostrar_pregunta(pregunta: Dictionary, total: int) -> void:
	_confirmada = false
	resultado.hide()
	confirmar.show()
	confirmar.disabled = true
	confirmar.text = "Confirmar respuesta"
	$Progreso.text = "PREGUNTA %d DE %d  ·  %s" % [int(pregunta.orden), total, str(pregunta.nivel).to_upper()]
	consigna.text = pregunta.consigna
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


func _seleccionar(_boton: BaseButton) -> void:
	confirmar.disabled = false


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

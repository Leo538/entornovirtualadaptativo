class_name ActividadEvidencia
extends PanelContainer

signal lectura_solicitada
signal cierre_solicitado
signal resultado_mostrado(resultado: Control)

var ejercicio: EjercicioEvidencia
var grupo: ButtonGroup

@onready var cuestionario: PreguntasLectura = %Cuestionario


func _ready() -> void:
	resized.connect(_distribuir_columnas)
	_distribuir_columnas()
	%Leer.pressed.connect(lectura_solicitada.emit)
	%Salir.pressed.connect(cierre_solicitado.emit)
	%Enviar.pressed.connect(_enviar)


func _distribuir_columnas() -> void:
	%Columnas.vertical = size.x < 810.0


func preparar(caso: CatalogoCasos.Caso, modalidad: EjercicioEvidencia.Modalidad) -> void:
	ejercicio = EjercicioEvidencia.new(caso, modalidad)
	%Titulo.text = caso.titulo
	%PreguntaOriginal.text = caso.pregunta
	%Pregunta.text = ejercicio.pregunta
	%Apoyo.visible = not ejercicio.apoyo.is_empty()
	%Detalle.text = ejercicio.apoyo
	match modalidad:
		EjercicioEvidencia.Modalidad.LECTURA:
			%Categoria.text = "LECTURAS  ·  EVIDENCIA"
		EjercicioEvidencia.Modalidad.TALLER:
			%Categoria.text = "TALLER  ·  PRÁCTICA GUIADA"
			%TipoApoyo.text = "PISTA"
		EjercicioEvidencia.Modalidad.CASOS_INTEGRADOS:
			%Categoria.text = "CASOS INTEGRADOS  ·  CONTRASTE"
			%TipoApoyo.text = "REGISTRO COMPLEMENTARIO"

	for anterior in %Fragmentos.get_children():
		anterior.queue_free()
	grupo = ButtonGroup.new()
	grupo.pressed.connect(_marcar)
	for fragmento: String in caso.fragmentos:
		var opcion := Button.new()
		opcion.theme_type_variation = &"Fragmento"
		opcion.button_group = grupo
		opcion.toggle_mode = true
		opcion.text = fragmento
		opcion.alignment = HORIZONTAL_ALIGNMENT_LEFT
		opcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		opcion.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		opcion.custom_minimum_size.y = 50
		%Fragmentos.add_child(opcion)


func mostrar_cuestionario() -> void:
	$Contenido.hide()
	cuestionario.show()


func comenzar() -> void:
	cuestionario.hide()
	$Contenido.show()
	var anterior := grupo.get_pressed_button()
	if anterior != null:
		anterior.button_pressed = false
	%Enviar.disabled = true
	%Resultado.hide()
	%Fragmentos.get_child(0).grab_focus()


func _marcar(_opcion: BaseButton) -> void:
	%Resultado.hide()
	%Enviar.disabled = false


func _enviar() -> void:
	var seleccion := grupo.get_pressed_button() as Button
	if seleccion == null:
		return
	var acierto := seleccion.text == ejercicio.evidencia
	%Estado.text = "Evidencia correcta" if acierto else "Revisa el fragmento"
	%Estado.theme_type_variation = &"Acierto" if acierto else &"Revision"
	%Devolucion.text = ejercicio.evaluar(seleccion.text)
	%Resultado.show()
	%Enviar.disabled = true
	resultado_mostrado.emit(%Resultado)

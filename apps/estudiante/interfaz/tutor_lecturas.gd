class_name TutorLecturas
extends PanelContainer
## Presenta la decisión del servidor. La habilidad y la dificultad no se calculan en el juego.

signal practica_solicitada(sesion_id: String)

var _cliente: ClienteLecturas
var _sesion := ""
var _consulta := 0


func _ready() -> void:
	%AbrirPractica.pressed.connect(_abrir)
	visibility_changed.connect(_invalidar_consulta)


func _invalidar_consulta() -> void:
	if not is_visible_in_tree():
		_consulta += 1


func consultar(cliente: ClienteLecturas) -> void:
	_cliente = cliente
	_consulta += 1
	var solicitud := _consulta
	_sesion = ""
	%Dimension.text = "SALA DE LECTURAS  ·  TUTOR"
	%TituloPractica.text = "Tu próxima práctica"
	%MensajePractica.text = "Consultando tu avance…"
	%MotivoPractica.hide()
	%AbrirPractica.hide()
	%SalirTutor.grab_focus()
	var respuesta := await cliente.obtener_recomendacion()
	if solicitud != _consulta or not is_visible_in_tree():
		return
	if not respuesta.correcto():
		%MensajePractica.text = "No pudimos recuperar la práctica. Comprueba tu conexión."
		if respuesta.codigo == 401:
			%MensajePractica.text = "Tu sesión caducó. Vuelve a iniciar sesión."
		elif respuesta.codigo == 404:
			%MensajePractica.text = "Completa el diagnóstico antes de consultar tu práctica."
		_mostrar_accion("Reintentar")
		return
	_presentar(respuesta.datos)


func _presentar(datos: Dictionary) -> void:
	%Dimension.text = "TUTOR  ·  %s  ·  NIVEL %d" % [str(datos.dimension).to_upper(), int(datos.dificultad)]
	%MensajePractica.text = datos.mensaje
	%MotivoPractica.text = datos.motivo
	%MotivoPractica.show()
	if datos.estado == "SinContenido":
		%TituloPractica.text = "Sin práctica disponible"
		return
	_sesion = datos.sesionId
	%TituloPractica.text = datos.titulo
	_mostrar_accion("Continuar actividad" if datos.fase == "Actividades" else "Abrir práctica")


func _mostrar_accion(texto: String) -> void:
	%AbrirPractica.text = texto
	%AbrirPractica.show()
	%AbrirPractica.grab_focus()


func _abrir() -> void:
	if _sesion.is_empty():
		consultar(_cliente)
	else:
		practica_solicitada.emit(_sesion)

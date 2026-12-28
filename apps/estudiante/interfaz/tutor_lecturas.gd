class_name TutorLecturas
extends PanelContainer
## Presenta la decisión del servidor. La habilidad y la dificultad no se calculan en el juego.

signal practica_solicitada(sesion_id: String)

var _sala: EjercicioEvidencia.Modalidad
var _cliente: ClienteLecturas
var _sesion := ""
var _consulta := 0


func _ready() -> void:
	%AbrirPractica.pressed.connect(_abrir)
	visibility_changed.connect(_invalidar_consulta)


func _invalidar_consulta() -> void:
	if not is_visible_in_tree():
		_consulta += 1


func consultar(cliente: ClienteLecturas, sala: EjercicioEvidencia.Modalidad) -> void:
	_cliente = cliente
	_sala = sala
	_consulta += 1
	var solicitud := _consulta
	_sesion = ""
	%Dimension.text = "ORIENTACIÓN DEL TUTOR"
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
	var taller := _sala == EjercicioEvidencia.Modalidad.TALLER
	var destino := StringName(datos.get("destino", "lecturas"))
	if destino != (&"taller" if taller else &"lecturas"):
		%TituloPractica.text = "Tu práctica está en otra sala"
		%MotivoPractica.text = RutaDiagnostico.SALAS.get(destino, "Consulta la bitácora")
		return
	var estrategias := {
		"LocalizarDatos": "Identifica qué dato te piden y busca la frase donde aparece.",
		"InferirSignificado": "Vuelve a leer las frases cercanas y relaciona dos pistas.",
		"EvaluarFuncion": "Piensa qué perdería el texto si quitaras ese recurso."
	}
	%MotivoPractica.text = estrategias.get(datos.get("habilidad", ""), datos.motivo)
	_sesion = datos.sesionId
	%TituloPractica.text = datos.titulo
	_mostrar_accion("Continuar actividad" if datos.fase == "Actividades" else "Abrir práctica")


func _mostrar_accion(texto: String) -> void:
	%AbrirPractica.text = texto
	%AbrirPractica.show()
	%AbrirPractica.grab_focus()


func _abrir() -> void:
	if _sesion.is_empty():
		consultar(_cliente, _sala)
	else:
		practica_solicitada.emit(_sesion)

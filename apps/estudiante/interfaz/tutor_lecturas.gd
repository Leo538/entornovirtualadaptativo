class_name TutorLecturas
extends PanelContainer
## Solicita la pista del ítem vigente solo cuando el estudiante la pide.

var _sala: EjercicioEvidencia.Modalidad
var _cliente: ClienteLecturas
var _consulta := 0
var _sesion := ""
var _pregunta := 0


func _ready() -> void:
	%AbrirPractica.pressed.connect(_abrir)
	visibility_changed.connect(_invalidar_consulta)


func _invalidar_consulta() -> void:
	if not is_visible_in_tree():
		_consulta += 1


func consultar(cliente: ClienteLecturas, sala: EjercicioEvidencia.Modalidad) -> void:
	_sesion = ""
	_cliente = cliente
	_sala = sala
	_consulta += 1
	var solicitud := _consulta
	%PerfilLector.hide()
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
			%PerfilLector.hide()
			%MensajePractica.text = "Lee en el atril y ve a la mesa. Allí puedes pedir una pista para la tarea actual."
			_ofrecer_pista(cliente.recuperar_diagnostico, solicitud)
			return
		_mostrar_accion("Reintentar")
		return
	%PerfilLector.show()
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
	%TituloPractica.text = datos.titulo
	%MotivoPractica.text = "Abre el libro y termina de leer para habilitar la mesa."
	if datos.fase == "Actividades":
		%MotivoPractica.text = "En la mesa, usa «Pedir pista al tutor» si está disponible. El ejercicio independiente se realiza sin pistas."
		_ofrecer_pista(_cliente.recuperar_sesion.bind(datos.sesionId), _consulta)


func _ofrecer_pista(recuperar: Callable, solicitud: int) -> void:
	var respuesta: ClienteLecturas.Resultado = await recuperar.call()
	if solicitud != _consulta or not respuesta.correcto() or respuesta.datos.pendientes.is_empty():
		return
	var tarea: Dictionary = respuesta.datos.pendientes.front()
	if tarea.get("tarea") not in ["Normal", "Guiada"]:
		return
	%TituloPractica.text = respuesta.datos.lectura.titulo
	%MensajePractica.text = tarea.consigna
	%MotivoPractica.show()
	if tarea.get("ayuda"):
		%MotivoPractica.text = tarea.ayuda
		return
	_sesion = respuesta.datos.id
	_pregunta = int(tarea.id)
	%MotivoPractica.text = "Si pides una pista, esta respuesta contará como asistida."
	_mostrar_accion("Pedir pista")


func _mostrar_accion(texto: String) -> void:
	%AbrirPractica.text = texto
	%AbrirPractica.show()
	%AbrirPractica.grab_focus()


func _abrir() -> void:
	if _sesion.is_empty():
		consultar(_cliente, _sala)
		return
	var solicitud := _consulta
	%AbrirPractica.hide()
	var ayuda := await _cliente.pedir_ayuda(_sesion, _pregunta)
	if solicitud != _consulta:
		return
	if ayuda.correcto():
		%MotivoPractica.text = ayuda.datos.texto
	else:
		%MotivoPractica.text = "No se pudo recuperar la pista. Vuelve a consultar al tutor."

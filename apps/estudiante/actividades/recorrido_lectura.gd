class_name RecorridoLectura
extends PanelContainer
## Coordina la sesión del atril. Las preguntas y los recibos proceden exclusivamente de la API.

signal vista_solicitada(vista: Control)
signal cierre_solicitado
signal cambio_de_practica

const LECTURA_ID := 20

var _cliente: ClienteLecturas
var _ruta: RutaDiagnostico
var _libro: LibroLecturas
var _actividad: ActividadEvidencia
var _preguntas: PreguntasLectura
var _sesion: String
var _recomendada := ""
var _desde_mesa := false
var _texto: LecturaCatalogo
var _solo_consulta := false
var lectura_en_atril := ""
var actividad_en_mesa := ""
var _pendientes: Array
var _recibos: Array
var _envio: Dictionary
var _recargar := false
var _generacion := 0


func configurar(
		cliente: ClienteLecturas, libro: LibroLecturas, actividad: ActividadEvidencia, ruta: RutaDiagnostico
) -> void:
	_cliente = cliente
	_ruta = ruta
	libro.fin_lectura_solicitado.connect(_finalizar_lectura)
	_libro = libro
	_actividad = actividad
	_preguntas = actividad.cuestionario
	libro.actividades_solicitadas.connect(_abrir_actividad)
	_preguntas.cierre_solicitado.connect(cierre_solicitado.emit)
	_preguntas.libro_solicitado.connect(_consultar_texto)
	_preguntas.respuesta_solicitada.connect(_responder)
	_preguntas.pista_solicitada.connect(_pedir_pista)
	_preguntas.avance_solicitado.connect(_actualizar_pregunta)
	$Contenido/Reintentar.pressed.connect(_reintentar)
	$Contenido/Salir.pressed.connect(cierre_solicitado.emit)


func configurado() -> bool:
	return _cliente != null


func cancelar() -> void:
	# Ignorar respuestas tardías si el estudiante ya cerró o volvió a abrir el atril.
	_generacion += 1


func iniciar(sesion_recomendada: String = "", consulta: bool = false, desde_mesa: bool = false) -> void:
	_desde_mesa = desde_mesa
	_solo_consulta = consulta
	_recomendada = sesion_recomendada
	_reintentar()


func _reintentar() -> void:
	_generacion += 1
	var solicitud := _generacion
	vista_solicitada.emit(self)
	$Contenido/Mensaje.text = "Recuperando la lectura y tus actividades…"
	$Contenido/Reintentar.hide()
	if not _recomendada.is_empty():
		var respuesta := await _cliente.recuperar_sesion(_recomendada)
		if _aceptar(respuesta, solicitud):
			_abrir_recomendacion(respuesta.datos)
		return
	if _ruta.fase != RutaDiagnostico.Fase.COMPLETADO:
		var diagnostico := await _cliente.abrir_lectura_inicial()
		if not _aceptar(diagnostico, solicitud):
			return
		_ruta.recibir(diagnostico.datos)
		if _ruta.fase != RutaDiagnostico.Fase.COMPLETADO:
			if _desde_mesa and _ruta.fase == RutaDiagnostico.Fase.ACTIVIDADES:
				_preparar_practica(diagnostico.datos)
				_abrir_actividad()
			else:
				_abrir_lectura_inicial(diagnostico.datos)
			return
	await _abrir_practica(solicitud)


func _aceptar(respuesta: ClienteLecturas.Resultado, solicitud: int) -> bool:
	if solicitud != _generacion:
		return false
	if not respuesta.correcto():
		var mensaje := "No se pudo cargar la lectura. Comprueba tu conexión y vuelve a intentarlo."
		if respuesta.codigo == 404:
			mensaje = "La lectura aún no está disponible en el servidor."
		elif respuesta.codigo == 401:
			mensaje = "Tu sesión caducó. Vuelve a iniciar sesión."
		$Contenido/Mensaje.text = mensaje
		$Contenido/Reintentar.show()
		$Contenido/Reintentar.grab_focus()
		return false
	return true


func _abrir_lectura_inicial(datos: Dictionary) -> void:
	_sesion = datos.id
	vista_solicitada.emit(_libro)
	var pendiente := _ruta.fase == RutaDiagnostico.Fase.LECTURA
	_libro.abrir(LecturaCatalogo.desde_api(datos.lectura), _sesion if pendiente else "")


func _abrir_recomendacion(datos: Dictionary) -> void:
	_sesion = datos.id
	var pendiente: bool = datos.fase == "Lectura"
	lectura_en_atril = _sesion if pendiente else ""
	actividad_en_mesa = _sesion if datos.fase == "Actividades" else ""
	cambio_de_practica.emit()
	if pendiente or _solo_consulta:
		vista_solicitada.emit(_libro)
		_libro.abrir(LecturaCatalogo.desde_api(datos.lectura), _sesion if pendiente else "")
	else:
		_preparar_practica(datos)
		_abrir_actividad()


func _finalizar_lectura() -> void:
	var es_diagnostico := _recomendada.is_empty()
	if es_diagnostico and _ruta.fase != RutaDiagnostico.Fase.LECTURA:
		return
	var solicitud := _generacion
	_libro.confirmar_lectura(true)
	var resultado := await _cliente.finalizar_lectura(_sesion)
	if solicitud != _generacion:
		# El alumno pudo cerrar el libro mientras el servidor guardaba la lectura.
		if es_diagnostico and resultado.correcto() and not _libro.is_visible_in_tree():
			_ruta.recibir(resultado.datos)
		return
	if not resultado.correcto():
		_libro.confirmar_lectura(false)
		return
	if es_diagnostico:
		_ruta.recibir(resultado.datos)
	else:
		_ruta.asignacion["fase"] = "Actividades"
		lectura_en_atril = ""
		actividad_en_mesa = _sesion
		cambio_de_practica.emit()
	cierre_solicitado.emit()


func _abrir_practica(solicitud: int) -> void:
	var respuesta := await _cliente.iniciar_o_retomar(LECTURA_ID)
	if not _aceptar(respuesta, solicitud):
		return
	_preparar_practica(respuesta.datos)


func _preparar_practica(datos: Dictionary) -> void:
	_sesion = datos.id
	_pendientes = datos.pendientes
	_recibos = datos.respuestas
	_envio = {}
	_recargar = false
	_texto = LecturaCatalogo.desde_api(datos.lectura)
	_preguntas.cargar_texto(datos.lectura)
	_actualizar_pregunta()
	if _desde_mesa or not _recomendada.is_empty():
		return
	vista_solicitada.emit(_libro)
	_libro.abrir(_texto)
	_libro.habilitar_actividades(_pendientes.is_empty())


func _consultar_texto(fuente: String) -> void:
	vista_solicitada.emit(_libro)
	_libro.consultar(_texto, fuente)


func _abrir_actividad() -> void:
	_actividad.mostrar_cuestionario()
	vista_solicitada.emit(_actividad)


func _actualizar_pregunta() -> void:
	if _pendientes.is_empty():
		_preguntas.mostrar_resumen(_recibos)
	else:
		_preguntas.mostrar_pregunta(_pendientes[0], int(_pendientes.back().orden))
	if _preguntas.is_visible_in_tree():
		vista_solicitada.emit(_actividad)


func _pedir_pista() -> void:
	var solicitud := _generacion
	_preguntas.bloquear_opciones(true)
	var ayuda := await _cliente.pedir_ayuda(_sesion, int(_pendientes[0].id))
	if solicitud != _generacion:
		return
	_preguntas.bloquear_opciones(false)
	if ayuda.correcto():
		_preguntas.mostrar_pista(ayuda.datos.texto)
	else:
		_preguntas.error_de_pista()


func _responder(codigo: String) -> void:
	if _recargar:
		_reintentar()
		return
	if _envio.is_empty():
		_envio = {
			"envioId": ClienteLecturas.nuevo_id_envio(),
			"preguntaId": int(_pendientes[0].id),
			"fragmentos": _preguntas.seleccion(),
			"codigo": codigo
		}
	var solicitud := _generacion
	var respuesta := await _cliente.responder(_sesion, _envio)
	if solicitud != _generacion:
		return
	if not respuesta.correcto() or respuesta.datos.get("envioId") != _envio.envioId:
		_recargar = respuesta.codigo in [400, 404, 409]
		var mensaje := "Conservamos tu opción. Comprueba la conexión y vuelve a enviarla."
		if _recargar:
			mensaje = "El estado de la sesión cambió. Recupera el avance guardado."
		elif respuesta.codigo == 401:
			mensaje = "Tu sesión caducó. Vuelve a iniciar sesión."
		_preguntas.mostrar_error(mensaje, _recargar)
		return

	_recibos.append(respuesta.datos)
	_pendientes.pop_front()
	_envio = {}
	if _desde_mesa and _recomendada.is_empty() and _pendientes.is_empty():
		_ruta.consultar(_cliente)
	elif not _recomendada.is_empty() and _pendientes.is_empty():
		actividad_en_mesa = ""
		_ruta.actualizar_practica(_cliente)
		cambio_de_practica.emit()
	_preguntas.mostrar_recibo(respuesta.datos, _pendientes.is_empty())

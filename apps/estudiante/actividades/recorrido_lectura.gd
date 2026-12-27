class_name RecorridoLectura
extends PanelContainer
## Coordina la sesión del atril. Las preguntas y los recibos proceden exclusivamente de la API.

signal vista_solicitada(vista: Control)
signal cierre_solicitado

const LECTURA_ID := 20

var _cliente: ClienteLecturas
var _libro: LibroLecturas
var _actividad: ActividadEvidencia
var _preguntas: PreguntasLectura
var _sesion: String
var _pendientes: Array
var _recibos: Array
var _envio: Dictionary
var _recargar := false
var _generacion := 0


func configurar(cliente: ClienteLecturas, libro: LibroLecturas, actividad: ActividadEvidencia) -> void:
	_cliente = cliente
	_libro = libro
	_actividad = actividad
	_preguntas = actividad.cuestionario
	libro.actividades_solicitadas.connect(_abrir_actividad)
	_preguntas.cierre_solicitado.connect(cierre_solicitado.emit)
	_preguntas.libro_solicitado.connect(vista_solicitada.emit.bind(libro))
	_preguntas.respuesta_solicitada.connect(_responder)
	_preguntas.avance_solicitado.connect(_actualizar_pregunta)
	$Contenido/Reintentar.pressed.connect(iniciar)
	$Contenido/Salir.pressed.connect(cierre_solicitado.emit)


func configurado() -> bool:
	return _cliente != null


func cancelar() -> void:
	# Ignorar respuestas tardías si el estudiante ya cerró o volvió a abrir el atril.
	_generacion += 1


func iniciar() -> void:
	_generacion += 1
	var solicitud := _generacion
	vista_solicitada.emit(self)
	$Contenido/Mensaje.text = "Recuperando la lectura y tus actividades…"
	$Contenido/Reintentar.hide()
	var respuesta := await _cliente.iniciar_o_retomar(LECTURA_ID)
	if solicitud != _generacion:
		return
	if not respuesta.correcto():
		var mensaje := "No se pudo cargar la lectura. Comprueba tu conexión y vuelve a intentarlo."
		if respuesta.codigo == 404:
			mensaje = "La lectura aún no está disponible en el servidor."
		elif respuesta.codigo == 401:
			mensaje = "Tu sesión caducó. Vuelve a iniciar sesión."
		$Contenido/Mensaje.text = mensaje
		$Contenido/Reintentar.show()
		$Contenido/Reintentar.grab_focus()
		return
	var datos := respuesta.datos
	_sesion = datos.id
	_pendientes = datos.pendientes
	_recibos = datos.respuestas
	_envio = {}
	_recargar = false
	_preguntas.cargar_texto(datos.lectura)
	_actualizar_pregunta()
	vista_solicitada.emit(_libro)
	_libro.abrir(LecturaCatalogo.desde_api(datos.lectura))
	_libro.habilitar_actividades(_pendientes.is_empty())


func _abrir_actividad() -> void:
	_actividad.mostrar_cuestionario()
	vista_solicitada.emit(_actividad)


func _actualizar_pregunta() -> void:
	if _pendientes.is_empty():
		_preguntas.mostrar_resumen(_recibos)
	else:
		_preguntas.mostrar_pregunta(_pendientes[0], _pendientes.size() + _recibos.size())
	if _preguntas.is_visible_in_tree():
		vista_solicitada.emit(_actividad)


func _responder(codigo: String) -> void:
	if _recargar:
		iniciar()
		return
	if _envio.is_empty():
		_envio = {
			"envioId": _nuevo_id(),
			"preguntaId": int(_pendientes[0].id),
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
	_preguntas.mostrar_recibo(respuesta.datos, _pendientes.is_empty())
	_libro.habilitar_actividades(_pendientes.is_empty())


static func _nuevo_id() -> String:
	# UUID v4 generado una sola vez por confirmación, incluso si se pierde el recibo.
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hexadecimal := bytes.hex_encode()
	return hexadecimal.insert(20, "-").insert(16, "-").insert(12, "-").insert(8, "-")

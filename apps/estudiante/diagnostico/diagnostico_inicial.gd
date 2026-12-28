class_name DiagnosticoInicial
extends Control
## Coordina el cuestionario con el diagnóstico propio de la cuenta autenticada.

signal continuar

@onready var cuestionario: PreguntasLectura = %Cuestionario
@onready var resumen: ResumenPerfil = %Resumen
@onready var desplazamiento: ScrollContainer = $Desplazamiento

var _cliente: ClienteLecturas
var _sesion: String
var _pendientes: Array
var _intento: int
var _envio: Dictionary
var _total: int
var _recargar := false


func _ready() -> void:
	cuestionario.usar_en_diagnostico()
	cuestionario.respuesta_solicitada.connect(_responder)
	cuestionario.avance_solicitado.connect(_avanzar)
	cuestionario.resultado_mostrado.connect(_enfocar_pie)
	resumen.continuar.connect(continuar.emit)
	%Recargar.pressed.connect(_recuperar)
	%Volver.pressed.connect(continuar.emit)
	%Pista.pressed.connect(_pedir_pista)
	%Corregir.pressed.connect(_mostrar_pregunta.bind(2))
	%Pie.resized.connect(_ajustar_pie)


func iniciar(cliente: ClienteLecturas) -> void:
	_cliente = cliente
	_recuperar()


func _recuperar() -> void:
	%Evaluacion.hide()
	%Estado.show()
	%Mensaje.text = "Recuperando tu avance…"
	%Recargar.hide()
	%Volver.hide()
	var respuesta := await _cliente.recuperar_diagnostico()
	if not respuesta.correcto():
		%Mensaje.text = "No pudimos cargar el diagnóstico. Comprueba tu conexión."
		if respuesta.codigo == 404:
			%Mensaje.text = "La lectura del diagnóstico todavía no está disponible."
		elif respuesta.codigo == 401:
			%Mensaje.text = "Tu sesión caducó. Vuelve a iniciar sesión."
		%Recargar.show()
		%Volver.show()
		%Recargar.grab_focus()
		return
	var datos := respuesta.datos
	%Estado.hide()
	if datos.perfil.completado:
		resumen.mostrar(datos.perfil)
		resumen.show()
		desplazamiento.scroll_vertical = 0
		return
	if datos.pendientes.is_empty():
		%Estado.show()
		%Mensaje.text = "Termina la lectura en el atril antes de empezar las actividades."
		%Volver.show()
		%Volver.grab_focus()
		return
	_sesion = datos.id
	_pendientes = datos.pendientes
	# El orden se asigna en el servidor. Las correcciones no son preguntas nuevas.
	_total = int(_pendientes.back().orden)
	cuestionario.cargar_texto(datos.lectura)
	%Evaluacion.show()
	_mostrar_pregunta()


func _mostrar_pregunta(intento: int = 1) -> void:
	_intento = intento
	_envio = {}
	_recargar = false
	var actual: Dictionary = _pendientes.front()
	cuestionario.mostrar_pregunta(actual, _total)
	cuestionario.identificar_diagnostico(intento)
	%Corregir.hide()
	%Pista.visible = intento == 1 and not actual.ayuda
	%Pista.disabled = false
	if actual.ayuda:
		%Detalle.text = actual.ayuda
	elif intento == 2:
		%Detalle.text = "La corrección se guarda por separado. Tu primera respuesta se conserva."
	else:
		%Detalle.text = "Puedes consultar el texto. Si pides una pista, se registrará su uso."
	desplazamiento.scroll_vertical = 0


func _pedir_pista() -> void:
	%Pista.disabled = true
	cuestionario.bloquear_opciones(true)
	var actual: Dictionary = _pendientes.front()
	var respuesta := await _cliente.pedir_ayuda(_sesion, int(actual.id))
	if respuesta.codigo == 409:
		_recuperar()
		return
	%Pista.disabled = false
	cuestionario.bloquear_opciones(false)
	if not respuesta.correcto():
		%Detalle.text = "No pudimos mostrar la pista. Puedes volver a pedirla."
		if respuesta.codigo == 401:
			%Detalle.text = "Tu sesión caducó. Vuelve a iniciar sesión."
		return
	actual.ayuda = respuesta.datos.texto
	%Detalle.text = actual.ayuda
	%Pista.hide()
	_enfocar_pie()


func _responder(codigo: String) -> void:
	if _recargar:
		_recuperar()
		return
	%Pista.hide()
	if _envio.is_empty():
		_envio = {
			"envioId": ClienteLecturas.nuevo_id_envio(),
			"preguntaId": int(_pendientes.front().id),
			"codigo": codigo,
			"intento": _intento
		}
	var respuesta := await _cliente.responder(_sesion, _envio)
	if not respuesta.correcto() or respuesta.datos.get("envioId") != _envio.envioId:
		_recargar = respuesta.codigo in [400, 404, 409]
		var mensaje := "Se conserva tu opción. Comprueba la conexión y vuelve a enviarla."
		if _recargar:
			mensaje = "La sesión cambió. Recupera el avance guardado."
		elif respuesta.codigo == 401:
			mensaje = "Tu sesión caducó. Vuelve a iniciar sesión."
		cuestionario.mostrar_error(mensaje, _recargar)
		return
	var recibo := respuesta.datos
	%Corregir.visible = not recibo.correcta and int(recibo.intento) == 1
	%Detalle.text = "Corrección guardada." if _intento == 2 else "Primera respuesta guardada."
	cuestionario.mostrar_recibo(recibo, _pendientes.size() == 1)


func _avanzar() -> void:
	_pendientes.pop_front()
	if _pendientes.is_empty():
		# Leer el perfil persistido en lugar de sumar los aciertos en el cliente.
		_recuperar()
	else:
		_mostrar_pregunta()


func _ajustar_pie() -> void:
	%Pie.vertical = %Pie.size.x < 570.0


func _enfocar_pie(_control: Control = null) -> void:
	await get_tree().process_frame
	if %Pie.is_visible_in_tree():
		desplazamiento.ensure_control_visible(%Pie)

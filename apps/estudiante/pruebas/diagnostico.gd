extends SceneTree
## Prueba del cuestionario sin red. No usa cuentas ni escribe perfiles en user://.

const ESCENA := preload("res://diagnostico/diagnostico_inicial.tscn")


class ClienteSimulado extends ClienteLecturas:
	var envios: Array[Dictionary] = []
	var pista := ""

	func recuperar_diagnostico() -> Resultado:
		if envios.size() >= 2:
			var dimensiones: Array[Dictionary] = []
			for nivel in ["Literal", "Inferencial", "Crítico"]:
				dimensiones.append({
					"nivel": nivel, "respondidos": 2, "aciertos": 1,
					"conAyuda": int(nivel == "Crítico"), "reintentos": int(nivel == "Crítico"),
					"faltaEvidencia": nivel == "Crítico"
				})
			return Resultado.new(200, {"perfil": {"completado": true, "dimensiones": dimensiones}})
		return Resultado.new(200, {
			"id": "diagnostico", "perfil": {"completado": false},
			"lectura": {"titulo": "Lectura de prueba", "parrafos": ["Texto"], "referencia": "Fuente"},
			"pendientes": [{
				"id": 11, "orden": 6, "nivel": "Crítico", "consigna": "Elige una opción",
				"ayuda": pista, "opciones": [{"codigo": "A", "texto": "A"}, {"codigo": "B", "texto": "B"}]
			}]
		})

	func pedir_ayuda(_sesion: String, _pregunta_id: int) -> Resultado:
		pista = "Revisa la intención del autor."
		return Resultado.new(200, {"texto": pista})

	func responder(_sesion: String, envio: Dictionary) -> Resultado:
		envios.append(envio.duplicate())
		if envios.size() == 1:
			return Resultado.new(0, {})
		return Resultado.new(200, {
			"envioId": envio.envioId, "intento": envio.intento,
			"correcta": envio.intento == 2, "justificacion": "Devolución de prueba"
		})


var fallos := 0


func _initialize() -> void:
	_probar.call_deferred()


func _comprobar(condicion: bool, detalle: String) -> void:
	if not condicion:
		push_error(detalle)
		fallos += 1


func _abrir(cliente: ClienteLecturas) -> DiagnosticoInicial:
	var pantalla := ESCENA.instantiate() as DiagnosticoInicial
	root.add_child(pantalla)
	pantalla.iniciar(cliente)
	return pantalla


func _probar() -> void:
	create_timer(10).timeout.connect(func() -> void: quit(1))
	var cliente := ClienteSimulado.new(root)
	var pantalla := _abrir(cliente)
	pantalla.get_node("%Pista").pressed.emit()
	pantalla.queue_free()
	await process_frame
	pantalla = _abrir(cliente)
	var preguntas := pantalla.cuestionario
	_comprobar("6 DE 6" in preguntas.get_node("Progreso").text, "Se perdió el orden al reanudar.")
	_comprobar(pantalla.get_node("%Detalle").text == cliente.pista, "Se perdió la pista al reabrir.")
	var opcion := preguntas.opciones.get_node("A") as Button
	opcion.button_pressed = true
	preguntas.confirmar.pressed.emit()
	_comprobar(opcion.button_pressed and not preguntas.confirmar.disabled, "No se puede reenviar.")
	preguntas.confirmar.pressed.emit()
	_comprobar(cliente.envios[0] == cliente.envios[1], "El reenvío cambió la respuesta original.")
	_comprobar(pantalla.get_node("%Corregir").visible, "Falta la corrección tras un primer error.")
	pantalla.get_node("%Corregir").pressed.emit()
	preguntas.opciones.get_node("B").button_pressed = true
	preguntas.confirmar.pressed.emit()
	var correccion := cliente.envios.back() as Dictionary
	_comprobar(correccion.intento == 2 and correccion.envioId != cliente.envios[0].envioId,
			"Una corrección debe tener un intento e identificador propios.")
	_comprobar(not pantalla.get_node("%Corregir").visible, "Se ofreció una tercera respuesta.")
	preguntas.confirmar.pressed.emit()
	await process_frame
	_comprobar(pantalla.resumen.visible, "Falta el resumen.")
	pantalla.queue_free()
	await process_frame
	pantalla = _abrir(cliente)
	_comprobar(pantalla.resumen.visible and not pantalla.cuestionario.is_visible_in_tree(),
			"El diagnóstico terminado volvió a pedir respuestas.")
	_comprobar(pantalla.resumen.get_node("Contenido/Dimensiones").get_child_count() == 3,
			"El perfil debe mostrar las tres dimensiones.")
	print("Diagnóstico inicial. Fallos: ", fallos)
	quit(1 if fallos else 0)

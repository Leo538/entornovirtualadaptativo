extends SceneTree
## Prueba del cuestionario sin red. No usa cuentas ni escribe perfiles en user://.

const ESCENA := preload("res://diagnostico/diagnostico_inicial.tscn")


class ClienteSimulado extends ClienteLecturas:
	var envios: Array[Dictionary] = []
	var pista := ""
	var fase := "Actividades"
	var error_al_confirmar := false

	func abrir_lectura_inicial() -> Resultado:
		if fase.is_empty():
			fase = "Lectura"
		return recuperar_diagnostico()

	func finalizar_lectura(_sesion: String) -> Resultado:
		if error_al_confirmar:
			return Resultado.new(0, {})
		fase = "Actividades"
		return recuperar_diagnostico()

	func recuperar_diagnostico() -> Resultado:
		if fase.is_empty():
			return Resultado.new(404, {})
		if envios.size() >= 2:
			var dimensiones: Array[Dictionary] = []
			for nivel in ["Literal", "Inferencial", "Crítico"]:
				dimensiones.append({
					"nivel": nivel, "respondidos": 2, "aciertos": 1,
					"conAyuda": int(nivel == "Crítico"), "reintentos": int(nivel == "Crítico"),
					"faltaEvidencia": nivel == "Crítico"
				})
			return Resultado.new(200, {
				"fase": "Completado", "respuestas": envios, "pendientes": [],
				"perfil": {"completado": true, "dimensiones": dimensiones}
			})
		return Resultado.new(200, {
			"id": "diagnostico", "fase": fase, "respuestas": [], "perfil": {"completado": false},
			"lectura": {
				"titulo": "Lectura de prueba", "tipologia": "Descriptivo",
				"parrafos": ["Texto"], "referencia": "Fuente"
			},
			"pendientes": [] if fase == "Lectura" else [{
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
	await _probar_biblioteca()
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


func _probar_biblioteca() -> void:
	var cliente := ClienteSimulado.new(root)
	cliente.fase = ""
	var ingreso := preload("res://ingreso/ingreso.tscn").instantiate()
	ingreso.servicio = cliente
	root.add_child(ingreso)
	ingreso.perfil = PerfilEstudiante.new("prueba_temporal")
	ingreso.perfil.personaje = "Mujer"
	ingreso.perfil.asignar_preferencias("Pruebas y errores", "Caso práctico", "Sin apoyo")
	ingreso._continuar()
	await process_frame
	_comprobar(ingreso.pantalla is Vestibulo and cliente.fase.is_empty(),
			"Entrar en la biblioteca no debe crear un diagnóstico.")
	var vestibulo := ingreso.pantalla as Vestibulo
	_comprobar("Iniciar lectura" in vestibulo.indicador.get_node("%Texto").text,
			"Falta la indicación de la primera lectura.")
	vestibulo.entrada_solicitada.emit(&"lecturas", &"Lecturas")
	await process_frame
	var sala := ingreso.pantalla as Biblioteca
	var libro := sala.hud.libro
	libro.ruta_marcas = ""
	libro.animar_paginas = false
	await _interactuar(sala, sala.puesto_consulta)
	_comprobar(ingreso.pantalla == sala and not sala.expediente_abierto,
			"La mesa debe permanecer bloqueada hasta confirmar la lectura.")
	await _interactuar(sala, sala.atril)
	_comprobar(libro.titulo.text == "Lectura de prueba" and libro.cubierta.visible,
			"El libro debe abrir el documento devuelto por el servidor.")
	libro.get_node("%Abrir").pressed.emit()
	var terminar := libro.get_node("%TerminarLectura") as Button
	_comprobar(terminar.is_visible_in_tree() and not libro.get_node("%Actividades").visible,
			"El primer libro debe ofrecer terminar la lectura y reservar la práctica.")
	cliente.error_al_confirmar = true
	terminar.pressed.emit()
	_comprobar(ingreso.ruta.fase == RutaDiagnostico.Fase.LECTURA and not terminar.disabled,
			"Un fallo de conexión debe permitir volver a confirmar sin abrir la mesa.")
	cliente.error_al_confirmar = false
	terminar.pressed.emit()
	_comprobar(ingreso.pantalla == sala and not sala.expediente_abierto,
			"Terminar de leer debe devolver el control al personaje.")
	await _interactuar(sala, sala.puesto_consulta)
	_comprobar(sala.hud.actividad.cuestionario.is_visible_in_tree(), "La mesa debe abrir la tarea en la sala.")
	ingreso.queue_free()
	await process_frame


func _interactuar(sala: Biblioteca, puesto: PuntoInteraccion) -> void:
	sala.jugador.global_position = puesto.global_position
	for paso in 3:
		await physics_frame
	for presionada: bool in [true, false]:
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_E
		tecla.pressed = presionada
		root.push_input(tecla)
	await process_frame

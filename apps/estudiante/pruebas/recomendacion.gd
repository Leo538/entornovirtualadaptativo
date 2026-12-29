extends SceneTree
## Prueba la interfaz del tutor con decisiones simuladas y sin escribir el perfil del alumno.


class ClientePrueba extends ClienteLecturas:
	var fase := "Lectura"
	var sin_conexion := true
	var destino := "lecturas"
	var envios: Array[Dictionary] = []

	func obtener_recomendacion() -> Resultado:
		if sin_conexion:
			return Resultado.new(0, {})
		return Resultado.new(200, {
			"dimension": "Crítico", "habilidad": "EvaluarFuncion", "regla": "PracticaAdicional",
			"progreso": {"validas": 3, "aciertos": 1, "lecturas": 3, "minimoItems": 5, "minimoLecturas": 2}, "dificultad": 1, "titulo": "Libro de prueba",
			"estado": "SinContenido" if fase == "Completado" else "Pendiente",
			"sesionId": "asignada", "fase": fase, "ayuda": "Consulta al tutor.",
			"destino": null if fase == "Completado" else destino,
			"mensaje": "Practica la intención de una expresión.", "motivo": "Decisión de prueba"
		})

	func recuperar_sesion(sesion: String) -> Resultado:
		if sesion != "asignada":
			return Resultado.new(404, {})
		return Resultado.new(200, {
			"id": sesion, "tipo": "Recomendada", "fase": fase, "respuestas": [],
			"lectura": {"titulo": "Libro de prueba", "tipologia": "Descriptivo",
				"parrafos": ["Párrafo de prueba."], "referencia": "Fuente"},
			"pendientes": [] if fase == "Lectura" else [{
				"id": 12, "orden": 1, "nivel": "Crítico", "consigna": "¿Qué función cumple?",
				"opciones": [{"codigo": "A", "texto": "A) Explicar"}]
			}]
		})

	func finalizar_lectura(sesion: String) -> Resultado:
		fase = "Actividades"
		return recuperar_sesion(sesion)

	func responder(sesion: String, envio: Dictionary) -> Resultado:
		envios.append(envio.duplicate())
		if envios.size() == 1 or sesion != "asignada":
			return Resultado.new(0, {})
		fase = "Completado"
		return Resultado.new(200, {
			"envioId": envio.envioId, "codigo": "A", "correcta": true, "justificacion": "Bien"
		})


var fallos := 0


func _initialize() -> void:
	_probar.call_deferred()


func _comprobar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		push_error(mensaje)
		fallos += 1


func _abrir_sala(cliente: ClienteLecturas) -> Biblioteca:
	var sala := preload("res://escenas/biblioteca.tscn").instantiate() as Biblioteca
	var perfil := PerfilEstudiante.new("temporal")
	perfil.asignar_preferencias("Pruebas y errores", "Caso práctico", "Sin apoyo")
	var ruta := RutaDiagnostico.new()
	ruta.recibir({"fase": "Completado", "respuestas": []})
	sala.configurar("Mujer", perfil.caso)
	sala.conectar_lecturas(cliente, perfil.estudiante_id, ruta)
	root.add_child(sala)
	sala.hud.libro.ruta_marcas = ""
	sala.hud.libro.animar_paginas = false
	return sala


func _probar_bitacora() -> void:
	var cliente := ClientePrueba.new(root)
	cliente.sin_conexion = false
	var ruta := RutaDiagnostico.new()
	var vestibulo := preload("res://vestibulo/vestibulo.tscn").instantiate() as Vestibulo
	vestibulo.configurar("Mujer", &"")
	root.add_child(vestibulo)
	vestibulo.seguir_ruta(ruta, cliente)
	ruta.recibir({"fase": "Lectura", "respuestas": []})
	_comprobar(ruta.destino == &"lecturas", "El diagnóstico debe abrir Lecturas.")
	ruta.recibir({"fase": "Completado", "respuestas": []})
	var ficha := vestibulo.bitacora
	var boton := ficha.get_node("%Iniciar") as Button
	for destino in ["lecturas", "taller", "casos_integrados"]:
		cliente.destino = destino
		cliente.fase = "Lectura"
		ruta.actualizar_practica(cliente)
		ficha.presentar(ruta)
		_comprobar(boton.text == "Iniciar", "Se esperaba una práctica sin empezar.")
		_comprobar(ficha.get_node("%Titulo").text == "Libro de prueba", "Falta el título.")
		_comprobar("3 de 5" in ficha.get_node("%Motivo").text, "Falta el avance de la habilidad.")
		_comprobar("Faltan 2" in ficha.get_node("%Tarea").text, "Faltan las respuestas necesarias.")
		vestibulo.habilitar_paso_temporal(true)
		vestibulo.habilitar_paso_temporal(false)
		for puerta: Puerta in vestibulo.accesos.get_children():
			_comprobar(puerta.recomendada == (puerta.destino == destino), "Puerta incorrecta.")
			_comprobar(puerta.disponible == (puerta.recomendada or puerta.destino == &"lecturas"),
					"El permiso temporal cambió la ruta.")
		cliente.fase = "Actividades"
		ruta.actualizar_practica(cliente)
		_comprobar(boton.text == "Continuar" and ruta.destino == destino, "Cambió la asignación.")
	cliente.fase = "Completado"
	ruta.actualizar_practica(cliente)
	_comprobar(not boton.visible and ruta.destino.is_empty(), "Se ofreció una tarea inexistente.")
	_comprobar("Sin más tareas" in ficha.get_node("%Tarea").text, "Falta explicar el agotamiento.")
	var salir := ficha.get_node("%Cerrar") as Button
	_comprobar(salir.is_visible_in_tree() and not salir.disabled, "Falta salir al agotarse el catálogo.")
	salir.pressed.emit()
	_comprobar(not ficha.visible, "La bitácora debe devolver el control al estudiante.")
	vestibulo.queue_free()
	await process_frame


func _probar_fuentes() -> void:
	var libro := LecturaCatalogo.desde_api({
		"id": 1001, "titulo": "Comparación", "tipologia": "Expediente",
		"parrafos": ["A · Inicio", "A · Dato", "B · Inicio", "B · Dato"], "referencia": "Fuentes"
	})
	_comprobar(libro.inicio_b > 0 and libro.paginas[libro.inicio_b].begins_with("B ·"),
			"Las fuentes deben tener páginas de inicio independientes.")


func _probar() -> void:
	_probar_fuentes()
	create_timer(10).timeout.connect(func() -> void: quit(1))
	await _probar_bitacora()
	var cliente := ClientePrueba.new(root)
	var sala := _abrir_sala(cliente)
	await process_frame
	var hud := sala.hud
	hud.mostrar_expediente(true, false, true)
	var abrir := hud.get_node("%AbrirPractica") as Button
	_comprobar(abrir.text == "Reintentar", "Se debe poder recuperar una consulta fallida.")
	cliente.sin_conexion = false
	abrir.pressed.emit()
	_comprobar(not abrir.visible and hud.get_node("%PerfilLector").is_visible_in_tree(),
			"El tutor no debe duplicar el libro.")
	hud.mostrar_expediente(false)
	sala._ruta.actualizar_practica(cliente)
	sala.punto_cercano = sala.atril
	sala._interactuar_lecturas()
	var libro := hud.libro
	_comprobar(libro.is_visible_in_tree() and libro.titulo.text == "Libro de prueba",
			"El libro debe corresponder a la sesión del servidor.")
	libro.get_node("%Abrir").pressed.emit()
	libro.get_node("%TerminarLectura").pressed.emit()
	_comprobar(hud.recorrido.actividad_en_mesa == "asignada", "La lectura debe habilitar la mesa.")
	sala.queue_free()
	await process_frame

	sala = _abrir_sala(cliente)
	await process_frame
	hud = sala.hud
	hud.mostrar_expediente(true, false, true)
	abrir = hud.get_node("%AbrirPractica")
	_comprobar(not abrir.visible, "El tutor no debe abrir la tarea.")
	hud.mostrar_expediente(false)
	sala._ruta.actualizar_practica(cliente)
	sala.punto_cercano = sala.puesto_consulta
	sala._interactuar_lecturas()
	var vista := hud.actividad.cuestionario
	_comprobar(vista.is_visible_in_tree() and vista.consigna.text == "¿Qué función cumple?",
			"La recomendación debe reanudar la pregunta pendiente.")
	var a := vista.opciones.get_node("A") as Button
	a.button_pressed = true
	vista.get_node("Acciones/Consultar").pressed.emit()
	_comprobar(hud.libro.is_visible_in_tree(), "Falta el visor de consulta.")
	hud.libro.get_node("%Actividades").pressed.emit()
	_comprobar(a.button_pressed and vista.is_visible_in_tree(), "Consultar perdió la selección.")
	vista.confirmar.pressed.emit()
	_comprobar(a.button_pressed and vista.confirmar.text == "Reenviar respuesta",
			"Un corte debe conservar la opción elegida.")
	vista.confirmar.pressed.emit()
	_comprobar(cliente.envios.size() == 2 and cliente.envios[0] == cliente.envios[1],
			"El reenvío debe conservar el identificador y la respuesta.")
	hud.mostrar_expediente(false)
	hud.mostrar_expediente(true, false, true)
	_comprobar(not abrir.visible and hud.get_node("%TituloPractica").text == "Sin práctica disponible",
			"No se puede ofrecer una actividad inexistente.")
	sala.queue_free()
	await process_frame
	print("Recomendación del tutor. Fallos: ", fallos)
	quit(1 if fallos else 0)

extends SceneTree
## Ejecutar tras importar con Godot 4.8 desde la raíz del repositorio.
## godot --headless --path apps/estudiante --script res://pruebas/recorrido.gd


# Reutiliza la validación local, pero nunca abre ni escribe el perfil de la demo.
class AccesoDePrueba extends AccesoDesarrollo:
	var id_prueba: String

	func autenticar(usuario: String, clave: String) -> String:
		return "" if super.autenticar(usuario, clave).is_empty() else id_prueba


const INICIO := preload("res://ingreso/ingreso.tscn")
const MAPA := Rect2(0, 0, 72 * 32, 44 * 32)
const ENTRADA := Vector2(1152, 1280)
const PATIO_SUR := Vector2(1152, 880)
const PATIO_NORTE := Vector2(1152, 352)
const PATIO_OESTE := Vector2(784, 640)
const PATIO_ESTE := Vector2(1520, 640)
const ESTACIONES := {
	"Biblioteca": ["Archivo", "Atril", "Mesa"],
	"Taller": ["Actividad", "Expediente"],
	"CasosIntegrados": ["Actividad", "Expediente", "Registro"]
}

var acceso := AccesoDePrueba.new()
var flujo: Node
var errores: int = 0


func _initialize() -> void:
	_probar.call_deferred()


func _comprobar(correcto: bool, detalle: String) -> void:
	if not correcto:
		errores += 1
		push_error(detalle)


func _probar() -> void:
	create_timer(15.0).timeout.connect(func() -> void: quit(1))
	_comprobar(
		ProjectSettings.get_setting("application/run/main_scene") == INICIO.resource_path,
		"La escena de inicio debe cargar el flujo de ingreso."
	)
	for tema: String in CatalogoCasos.TEMAS:
		for tipo: String in CatalogoCasos.TIPOS:
			for apoyo: String in CatalogoCasos.APOYOS:
				var caso := CatalogoCasos.recomendar(tema, tipo, apoyo)
				_comprobar(caso != null and not caso.titulo.is_empty(), "Falta un caso del catálogo.")
				_comprobar(caso.ayuda.is_empty() == (apoyo == "Sin apoyo"), "Apoyo incorrecto.")
	for id: String in CatalogoCasos.CASOS:
		var lectura := CatalogoCasos.obtener(id, "Sin apoyo")
		for modalidad in EjercicioEvidencia.Modalidad.values():
			var ejercicio := EjercicioEvidencia.new(lectura, modalidad)
			_comprobar(ejercicio.evidencia in lectura.fragmentos, "Falta evidencia en " + id)
			_comprobar(ejercicio.evaluar("") != ejercicio.evaluar(ejercicio.evidencia),
					"La devolución debe distinguir la evidencia del caso " + id)
	await _probar_perfil("Hombre", 0, "Dos reservas para un turno")
	await _probar_perfil("Mujer", 1, "¿Cuándo está lista una entrega?")
	print("Recorrido del estudiante. Fallos: ", errores)
	quit(1 if errores else 0)


func _iniciar() -> Login:
	if is_instance_valid(flujo):
		flujo.queue_free()
		await process_frame
	flujo = INICIO.instantiate()
	flujo.servicio = acceso
	root.add_child(flujo)
	_comprobar(flujo.pantalla is Login, "El flujo debe comenzar en Login.")
	return flujo.pantalla as Login


func _entrar(login: Login) -> void:
	login.usuario.text = AccesoDesarrollo.CORREO
	login.clave.text = AccesoDesarrollo.CLAVE
	login.get_node("%Entrar").pressed.emit()
	await process_frame


func _probar_perfil(avatar: String, opcion: int, titulo: String) -> void:
	acceso.id_prueba = "prueba-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var login := await _iniciar()
	login.get_node("%Entrar").pressed.emit()
	_comprobar(flujo.pantalla == login and login.get_node("%Error").text != "", "Campos vacíos.")
	login.usuario.text = AccesoDesarrollo.CORREO
	login.clave.text = "incorrecta"
	login.get_node("%Entrar").pressed.emit()
	_comprobar(flujo.pantalla == login and "correctos" in login.get_node("%Error").text,
			"Una contraseña incorrecta debe mostrar un error en el login.")
	await _entrar(login)
	_comprobar(flujo.pantalla is SeleccionPersonaje, "Falta elegir personaje.")
	flujo.pantalla.get_node("%" + avatar).button_pressed = true
	flujo.pantalla.get_node("%Continuar").pressed.emit()
	_comprobar(flujo.pantalla is Encuesta, "Falta responder la encuesta.")
	await _entrar(await _iniciar())
	_comprobar(flujo.pantalla is Encuesta, "No se retomó la encuesta.")
	flujo.pantalla.get_node("%Continuar").pressed.emit()
	_comprobar(flujo.pantalla is Encuesta, "Se aceptó una encuesta incompleta.")
	for fila: String in ["Tema", "Tipo", "Apoyo"]:
		flujo.pantalla.get_node("%" + fila).get_child(opcion).button_pressed = true
	flujo.pantalla.get_node("%Continuar").pressed.emit()
	_comprobar(flujo.pantalla is Vestibulo, "La encuesta debe abrir el vestíbulo.")
	await _entrar(await _iniciar())
	_comprobar(flujo.pantalla is Vestibulo, "El perfil completo debe ir al vestíbulo.")
	var ruta := "user://perfil_%s.cfg" % acceso.id_prueba
	var datos := FileAccess.get_file_as_string(ruta)
	await _probar_vestibulo(flujo.pantalla, avatar, titulo)
	await _probar_depuracion()
	_comprobar(datos == FileAccess.get_file_as_string(ruta), "Las pruebas modificaron el perfil.")
	_comprobar(not datos.contains(AccesoDesarrollo.CLAVE), "La contraseña no debe persistir.")
	DirAccess.remove_absolute(ruta)


func _interactuar() -> void:
	for presionado: bool in [true, false]:
		var evento := InputEventKey.new()
		evento.physical_keycode = KEY_E
		evento.pressed = presionado
		root.push_input(evento)
	await process_frame
	await _sincronizar_fisica()


func _probar_patio(vestibulo: Vestibulo) -> void:
	var suelo := vestibulo.get_node("MapaVestibulo/Suelo") as Sprite2D
	var jugador := vestibulo.jugador
	_comprobar(suelo.get_rect().size * suelo.global_scale == MAPA.size, "Dimensiones del mapa.")
	_comprobar(jugador.global_position == ENTRADA, "La partida debe comenzar al sur.")

	# Barrer la colisión real del personaje por el pasillo y las cuatro caras de la jardinera.
	var circuito: Array[Vector2] = [
		ENTRADA, PATIO_SUR, Vector2(PATIO_OESTE.x, PATIO_SUR.y), PATIO_OESTE,
		Vector2(PATIO_OESTE.x, PATIO_NORTE.y), PATIO_NORTE,
		Vector2(PATIO_ESTE.x, PATIO_NORTE.y), PATIO_ESTE,
		Vector2(PATIO_ESTE.x, PATIO_SUR.y), PATIO_SUR
	]
	for indice in range(1, circuito.size()):
		_comprobar_paso(jugador, circuito[indice - 1], circuito[indice])
	var lecturas := vestibulo.get_node("Accesos/Lecturas") as Puerta
	var taller := vestibulo.get_node("Accesos/Taller") as Puerta
	var casos := vestibulo.get_node("Accesos/CasosIntegrados") as Puerta
	_comprobar(lecturas.punto.global_position.x < PATIO_OESTE.x, "Lecturas debe quedar al oeste.")
	_comprobar(taller.punto.global_position.y < PATIO_NORTE.y, "Taller debe quedar al norte.")
	_comprobar(casos.punto.global_position.x > PATIO_ESTE.x, "Casos integrados debe quedar al este.")
	_comprobar_paso(jugador, PATIO_OESTE, lecturas.punto.global_position)
	_comprobar_paso(jugador, PATIO_NORTE, taller.punto.global_position)
	_comprobar_paso(jugador, PATIO_ESTE, casos.punto.global_position)
	for puerta: Puerta in [lecturas, taller, casos]:
		_comprobar_paso(jugador, puerta.punto.global_position, puerta.retorno.global_position)

	var origen := jugador.global_transform
	origen.origin = Vector2(1152, 1120)
	_comprobar(jugador.test_move(origen, Vector2.LEFT * 320), "Falta la colisión de recepción.")
	_comprobar(jugador.test_move(origen, Vector2.RIGHT * 320), "Falta la colisión de bitácora.")
	var centro := Vector2(1152, 608)
	for lado: Vector2 in [PATIO_SUR, PATIO_OESTE, PATIO_NORTE, PATIO_ESTE]:
		origen.origin = lado
		_comprobar(jugador.test_move(origen, centro - lado), "Se atraviesa la jardinera desde %s." % lado)


func _comprobar_paso(jugador: Jugador, desde: Vector2, hasta: Vector2) -> void:
	var origen := jugador.global_transform
	origen.origin = desde
	_comprobar(not jugador.test_move(origen, hasta - desde),
			"Paso obstruido entre %s y %s." % [desde, hasta])


func _comprobar_camara(vestibulo: Vestibulo) -> void:
	var vista := vestibulo.get_viewport()
	var camara := vista.get_camera_2d()
	_comprobar(camara != null, "El vestíbulo debe tener una cámara activa.")
	if camara == null:
		return
	_comprobar(Vector2(camara.limit_left, camara.limit_top) == MAPA.position
			and Vector2(camara.limit_right, camara.limit_bottom) == MAPA.end,
			"Los límites de la cámara no coinciden con los bordes del mapa.")
	# Los saltos de posición de la prueba no deben depender del tiempo de suavizado.
	camara.reset_smoothing()
	camara.force_update_scroll()
	var visible := vista.get_canvas_transform().affine_inverse() * vista.get_visible_rect()
	_comprobar(visible.size.x < MAPA.size.x or visible.size.y < MAPA.size.y,
			"La cámara debe seguir al personaje durante el recorrido.")
	_comprobar(MAPA.grow(1.0).encloses(visible), "La cámara muestra el exterior del mapa.")
	_comprobar(visible.has_point(vestibulo.jugador.global_position), "La cámara perdió al personaje.")


func _probar_vestibulo(vestibulo: Vestibulo, avatar: String, titulo: String) -> void:
	await _sincronizar_fisica()
	var jugador := vestibulo.jugador
	var aviso := vestibulo.indicador.get_node("%Aviso") as Control
	var texto := vestibulo.indicador.get_node("%Texto") as Label
	_probar_patio(vestibulo)
	_comprobar_camara(vestibulo)
	_comprobar(jugador.imagen.texture.resource_path.contains(avatar.to_lower()), "Avatar del vestíbulo.")
	_comprobar(not aviso.visible, "La entrada está lejos de las puertas.")
	await _interactuar()
	_comprobar(flujo.pantalla == vestibulo, "No debe navegar lejos de una puerta.")
	for nombre: String in ["Taller", "CasosIntegrados"]:
		var puerta := vestibulo.get_node("Accesos/" + nombre) as Puerta
		jugador.global_position = puerta.punto.global_position
		await _sincronizar_fisica()
		_comprobar_camara(vestibulo)
		_comprobar(aviso.visible and texto.text == "E · Entrar", "Aviso de " + nombre)
		await _interactuar()
		_comprobar(flujo.pantalla == vestibulo and texto.text == puerta.mensaje,
				"La puerta pendiente debe mostrar su mensaje.")
		jugador.global_position = ENTRADA
		await _sincronizar_fisica()
		_comprobar(not aviso.visible, "El mensaje no se ocultó al alejarse.")
	var lecturas := vestibulo.get_node("Accesos/Lecturas") as Puerta
	var retorno := lecturas.retorno.global_position
	jugador.global_position = lecturas.punto.global_position
	await _sincronizar_fisica()
	_comprobar_camara(vestibulo)
	_comprobar(jugador.test_move(jugador.global_transform, Vector2.UP * 100), "Falta la pared de Lecturas.")
	_comprobar(aviso.visible and texto.text == "E · Entrar", "Aviso de Lecturas.")
	await _interactuar()
	var sala := flujo.pantalla as Biblioteca
	_comprobar(sala != null, "Lecturas debe abrir la biblioteca.")
	_comprobar(sala.jugador.imagen.texture.resource_path.contains(avatar.to_lower()), "Avatar en Lecturas.")
	_comprobar(sala.hud.get_node("%Titulo").text == titulo, "Expediente asignado incorrecto.")
	await _probar_sala(sala, retorno)
	var regreso := flujo.pantalla as Vestibulo
	_comprobar(regreso.jugador.imagen.texture.resource_path.contains(avatar.to_lower()),
			"Se perdió el avatar al volver al vestíbulo.")


func _probar_sala(sala: Biblioteca, retorno: Vector2) -> void:
	var lugar := String(sala.name)
	var entrada := sala.jugador.global_position
	_comprobar(entrada == sala.mapa.get_node("PuntoDeEntrada").global_position,
			"El personaje no apareció en la entrada de " + lugar)
	var aviso := sala.hud.get_node("%Aviso") as Control
	_comprobar(sala.puesto_consulta != null, "Falta el puesto de consulta de " + lugar)
	_comprobar(not aviso.visible, "Hay un aviso lejos de la interacción.")
	for nombre: String in ESTACIONES[lugar]:
		var punto := sala.mapa.get_node_or_null("Interacciones/" + nombre) as PuntoInteraccion
		_comprobar(punto != null, "Falta el punto de interacción " + nombre + " en " + lugar)
		if punto == null:
			continue
		if punto == sala.estacion_actividad:
			_comprobar_paso(sala.jugador, entrada, punto.global_position)
		sala.jugador.global_position = punto.global_position
		await _sincronizar_fisica()
		_comprobar(aviso.visible and sala.punto_cercano == punto, "Falta el aviso en " + nombre)
		_comprobar(sala.jugador.test_move(sala.jugador.global_transform, Vector2.UP * 30),
				"Falta la colisión frente a " + nombre)
		await _interactuar()
		_comprobar(sala.expediente_abierto and not aviso.visible, "No se abrió " + nombre)
		if nombre == "Atril":
			_probar_lectura_atril(sala, punto)
		elif punto == sala.estacion_actividad:
			_probar_evidencia(sala)
			sala.hud.actividad.get_node("%Salir").pressed.emit()
		else:
			_comprobar(sala.hud.get_node("%Panel").is_visible_in_tree(), "Falta el expediente en " + nombre)
			_comprobar(sala.hud.get_node("%IrActividad").is_visible_in_tree(),
					"Falta el acceso a la actividad desde " + nombre)
			var contenido: String = sala.hud.get_node("%Texto").text
			if punto == sala.puesto_consulta:
				_comprobar(not contenido.is_empty() and contenido != sala.caso.texto,
						"La consulta debe aportar información propia en " + lugar)
			else:
				_comprobar(contenido == sala.caso.texto, "Falta el texto del expediente en " + nombre)
			sala.hud.get_node("%IrActividad").pressed.emit()
			_probar_evidencia(sala)
			sala.hud.actividad.get_node("%Leer").pressed.emit()
			_comprobar(sala.hud.get_node("%Panel").is_visible_in_tree(), "No se recuperó la lectura.")
			_comprobar(sala.hud.get_node("%Texto").text == sala.caso.texto,
					"Volver a la lectura debe recuperar el texto completo.")
			sala.hud.get_node("%Cerrar").pressed.emit()
		sala.jugador.global_position = entrada
		await _sincronizar_fisica()
		_comprobar(not aviso.visible and not sala.expediente_abierto, "El aviso sigue visible.")
	_comprobar(sala.jugador.test_move(sala.jugador.global_transform, Vector2.DOWN * 150),
			"Falta la colisión con la pared frontal.")
	sala.jugador.global_position = sala.get_node("Salida").global_position
	await _sincronizar_fisica()
	_comprobar(sala.hud.get_node("%Accion").text == "E · Volver al vestíbulo", "Aviso de salida.")
	await _interactuar()
	var regreso := flujo.pantalla as Vestibulo
	_comprobar(regreso != null and regreso.jugador.global_position == retorno,
			"Retorno incorrecto desde " + lugar)
	_comprobar(regreso.puerta_cercana == null, "El retorno debe quedar fuera del área de interacción.")
	_comprobar_camara(regreso)


func _probar_lectura_atril(sala: Biblioteca, punto: PuntoInteraccion) -> void:
	var hud := sala.hud
	var libro := hud.libro
	_comprobar(sala.atril == punto and hud.get_node("%Accion").text == "E · Abrir lectura",
			"El atril debe ofrecer abrir la lectura.")
	_comprobar(libro.is_visible_in_tree() and not hud.get_node("%Panel").is_visible_in_tree()
			and not sala.jugador.is_physics_processing(), "El libro debe abrirse en modo consulta.")
	_comprobar(libro.titulo.text == "Dos reservas para un turno" and libro.tipologia.text == "NARRATIVO",
			"El libro debe mostrar la lectura del atril, incluso con otro expediente asignado.")
	var inicio := libro.texto.text
	_comprobar(libro.contador.text == "1 / 2" and libro.anterior.disabled and not libro.siguiente.disabled,
			"Los controles deben comenzar en la primera página.")
	libro.siguiente.pressed.emit()
	_comprobar(libro.contador.text == "2 / 2" and not libro.anterior.disabled and libro.siguiente.disabled,
			"Solo se debe poder retroceder al llegar al final.")
	var parrafos: Array = sala.catalogo_atril.data["readings"][0]["text"]
	_comprobar(inicio + "\n\n" + libro.texto.text == "\n\n".join(parrafos),
			"Debe poder leerse todo el texto en orden, sin omisiones ni repeticiones.")
	libro.anterior.pressed.emit()
	_comprobar(libro.texto.text == inicio and libro.anterior.disabled, "Anterior debe recuperar el inicio.")
	libro.cerrar.pressed.emit()
	_comprobar(not libro.is_visible_in_tree() and sala.jugador.global_position == punto.global_position
			and sala.jugador.is_physics_processing(), "Al cerrar el libro debe poder caminar desde el atril.")
	_comprobar(hud.get_node("%Aviso").visible and hud.caso == sala.caso,
			"Al volver al atril se deben conservar el aviso y el caso asignado.")


func _probar_evidencia(sala: Biblioteca) -> void:
	var actividad := sala.hud.actividad
	var enviar := actividad.get_node("%Enviar") as Button
	var resultado := actividad.get_node("%Resultado") as Control
	_comprobar(actividad.is_visible_in_tree(), "Falta la actividad.")
	_comprobar(enviar.disabled and not resultado.visible, "Se conservó una respuesta previa.")
	_comprobar(not sala.jugador.is_physics_processing(), "El jugador se mueve durante la práctica.")
	var texto := PackedStringArray()
	for boton: Button in actividad.get_node("%Fragmentos").get_children():
		texto.append(boton.text)
		boton.button_pressed = true
		_comprobar(not enviar.disabled and not resultado.visible, "No se puede marcar otra evidencia.")
		enviar.pressed.emit()
		var mensaje: String = actividad.get_node("%Devolucion").text
		_comprobar(resultado.visible and not mensaje.is_empty(), "Falta la devolución.")
		_comprobar(mensaje == actividad.ejercicio.evaluar(boton.text), "Se evaluó otra selección.")
	_comprobar(texto == sala.caso.fragmentos, "La actividad debe conservar la lectura completa.")


func _probar_depuracion() -> void:
	var menu := flujo.depuracion as MenuDepuracion
	_comprobar(menu != null and not menu.todas_habilitadas, "El permiso debe iniciar apagado.")
	var ruta := flujo.pantalla as Vestibulo
	var interruptor := menu.get_node("%Todas") as CheckButton
	interruptor.button_pressed = true
	for nombre: String in ["Taller", "CasosIntegrados"]:
		var puerta := ruta.get_node("Accesos/" + nombre) as Puerta
		var retorno := puerta.retorno.global_position
		_comprobar(puerta.disponible and puerta.estado == Puerta.Estado.PENDIENTE,
				"El permiso temporal no debe reemplazar la ruta de " + nombre)
		ruta.jugador.global_position = puerta.punto.global_position
		await _sincronizar_fisica()
		await _interactuar()
		var sala := flujo.pantalla as Biblioteca
		_comprobar(sala.name == nombre, "La puerta no cargó " + nombre)
		await _probar_sala(sala, retorno)
		ruta = flujo.pantalla as Vestibulo
		_comprobar(ruta.get_node("Accesos/" + nombre).disponible, "El permiso se perdió al volver.")

	interruptor.button_pressed = false
	for nombre: String in ["Taller", "CasosIntegrados"]:
		var puerta := ruta.get_node("Accesos/" + nombre) as Puerta
		_comprobar(not puerta.disponible, "Se mantuvo el permiso temporal en " + nombre)
	_comprobar(ruta.get_node("Accesos/Lecturas").disponible, "Se alteró la ruta de Lecturas.")
	var destinos := {"Lecturas": "Biblioteca", "Taller": "Taller",
			"CasosIntegrados": "CasosIntegrados", "Vestibulo": "Vestibulo"}
	for atajo: String in destinos:
		menu.get_node("%Alternar").button_pressed = true
		menu.get_node("%" + atajo).pressed.emit()
		await process_frame
		_comprobar(not paused and flujo.pantalla.name == destinos[atajo], "Atajo incorrecto " + atajo)
		_comprobar(not menu.todas_habilitadas, "El atajo cambió los permisos de la sesión.")


func _sincronizar_fisica() -> void:
	# Dar tiempo a registrar los cuerpos, detectar solapamientos y emitir las señales.
	for _paso in 3:
		await physics_frame

class_name HudArchivo
extends CanvasLayer

signal cierre_solicitado
signal perfil_solicitado

var caso: CatalogoCasos.Caso
var modalidad: EjercicioEvidencia.Modalidad
var _cliente: ClienteLecturas

@onready var tutor: TutorLecturas = %TutorLecturas

@onready var recorrido: RecorridoLectura = %RecorridoLectura
@onready var libro: LibroLecturas = %LibroLecturas
@onready var actividad: ActividadEvidencia = %ActividadEvidencia


func _ready() -> void:
	%Desplazamiento.resized.connect(_ajustar_lectura)
	_ajustar_lectura()
	%Cerrar.pressed.connect(cierre_solicitado.emit)
	%PerfilLector.pressed.connect(perfil_solicitado.emit)
	%SalirTutor.pressed.connect(cierre_solicitado.emit)
	tutor.practica_solicitada.connect(recorrido.iniciar)
	libro.cierre_solicitado.connect(cierre_solicitado.emit)
	%IrActividad.pressed.connect(_ir_a_actividad)
	actividad.lectura_solicitada.connect(_ir_a_lectura)
	actividad.cierre_solicitado.connect(cierre_solicitado.emit)
	actividad.resultado_mostrado.connect(_enfocar_resultado)


func _ajustar_lectura() -> void:
	var compacto: bool = %Desplazamiento.size.x < 560.0
	%Titulo.theme_type_variation = &"Encabezado" if compacto else &"Titulo"
	%Texto.theme_type_variation = &"LecturaCompacta" if compacto else &"Lectura"


func mostrar_caso(asignado: CatalogoCasos.Caso, tipo: EjercicioEvidencia.Modalidad) -> void:
	caso = asignado
	modalidad = tipo
	if tipo == EjercicioEvidencia.Modalidad.CASOS_INTEGRADOS:
		libro.indicar_sala("Casos integrados")
		recorrido.get_node("Contenido/Sala").text = "CASOS INTEGRADOS"
	elif tipo == EjercicioEvidencia.Modalidad.TALLER:
		libro.indicar_sala("Taller de lectura")
		recorrido.get_node("Contenido/Sala").text = "TALLER DE LECTURA"
	actividad.preparar(caso, modalidad)
	_preparar_lectura()


func accion_consulta() -> String:
	match modalidad:
		EjercicioEvidencia.Modalidad.TALLER:
			return "E · Revisar el tablero"
		EjercicioEvidencia.Modalidad.CASOS_INTEGRADOS:
			return "E · Consultar registro"
		_:
			return "E · Consultar al tutor"


func configurar_atril(cliente: ClienteLecturas, estudiante_id: String, ruta: RutaDiagnostico) -> void:
	_cliente = cliente
	get_viewport().size_changed.connect(_ubicar_aviso)
	_ubicar_aviso()
	libro.ruta_marcas = "user://marcas_%s.cfg" % estudiante_id.validate_filename()
	recorrido.configurar(cliente, libro, actividad, ruta)
	recorrido.vista_solicitada.connect(_mostrar_vista)
	recorrido.cierre_solicitado.connect(cierre_solicitado.emit)
	actividad.cuestionario.resultado_mostrado.connect(_enfocar_resultado)


func _ubicar_aviso() -> void:
	# El letrero de la salida está en la parte inferior, a la izquierda del centro.
	var ancho := get_viewport().get_visible_rect().size.x
	%Aviso.size_flags_horizontal = Control.SIZE_SHRINK_END if ancho >= 780 else Control.SIZE_SHRINK_CENTER


func abrir_asignacion(sesion: String, consulta: bool = false) -> void:
	%Expediente.show()
	recorrido.iniciar(sesion, consulta)


func abrir_documento(lectura: LecturaCatalogo) -> void:
	%Expediente.show()
	if recorrido.configurado():
		recorrido.iniciar(recorrido.lectura_en_atril)
		return
	_mostrar_vista(libro)
	libro.abrir(lectura)


func _preparar_lectura() -> void:
	%Categoria.text = "EXPEDIENTE  ·  LECTURA INICIAL"
	%Titulo.text = caso.titulo
	%Texto.text = caso.texto
	%Apoyo.text = caso.ayuda
	%Recuadro.visible = not caso.ayuda.is_empty()


func _preparar_consulta() -> void:
	var ejercicio := actividad.ejercicio
	%Recuadro.show()
	match modalidad:
		EjercicioEvidencia.Modalidad.TALLER:
			%Categoria.text = "TALLER  ·  TABLERO DE EVIDENCIAS"
			%Texto.text = ejercicio.pregunta
			%Apoyo.text = ejercicio.pista
		EjercicioEvidencia.Modalidad.CASOS_INTEGRADOS:
			%Categoria.text = "CASOS INTEGRADOS  ·  REGISTRO COMPLEMENTARIO"
			%Texto.text = ejercicio.apoyo
			%Apoyo.text = ejercicio.pregunta
		_:
			%Categoria.text = "LECTURAS  ·  ORIENTACIÓN DEL TUTOR"
			%Texto.text = ejercicio.pregunta
			%Apoyo.text = ejercicio.pista


func mostrar_aviso(accion: String) -> void:
	%Accion.text = accion
	%Aviso.visible = not accion.is_empty() and not %Expediente.visible


func mostrar_expediente(abierto: bool, practicar: bool = false, consultar: bool = false) -> void:
	if not abierto:
		recorrido.cancelar()
	%Expediente.visible = abierto
	if abierto:
		if consultar and recorrido.configurado():
			if recorrido.actividad_en_mesa.is_empty() or modalidad == EjercicioEvidencia.Modalidad.TALLER:
				_mostrar_vista(tutor)
				tutor.consultar(_cliente, modalidad)
			else:
				recorrido.iniciar(recorrido.actividad_en_mesa)
		elif practicar:
			_ir_a_actividad()
		else:
			_ir_a_lectura()
			if consultar:
				_preparar_consulta()


func _enfocar_resultado(resultado: Control) -> void:
	# El recuadro adquiere su altura después de que los contenedores ajusten el texto.
	await get_tree().process_frame
	if resultado.is_visible_in_tree():
		%Desplazamiento.ensure_control_visible(resultado)


func _mostrar_vista(vista: Control) -> void:
	%Panel.visible = vista == %Panel
	tutor.visible = vista == tutor
	actividad.visible = vista == actividad
	libro.visible = vista == libro
	recorrido.visible = vista == recorrido
	%Desplazamiento.scroll_vertical = 0


func _ir_a_actividad() -> void:
	_mostrar_vista(actividad)
	actividad.comenzar()


func _ir_a_lectura() -> void:
	_preparar_lectura()
	_mostrar_vista(%Panel)
	%IrActividad.grab_focus()

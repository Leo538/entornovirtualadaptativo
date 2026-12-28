class_name ResumenPerfil
extends PanelContainer

signal continuar


func _ready() -> void:
	$Contenido/Continuar.pressed.connect(continuar.emit)


func mostrar(perfil: Dictionary) -> void:
	for anterior in $Contenido/Dimensiones.get_children():
		anterior.queue_free()
	var falta_evidencia := false
	for dimension: Dictionary in perfil.dimensiones:
		_agregar_dimension(dimension)
		falta_evidencia = falta_evidencia or dimension.faltaEvidencia
	$Contenido/Nota.text = (
		"Falta evidencia cuando aún no hay dos respuestas sin pista en esa dimensión."
		if falta_evidencia else "Tu avance quedó guardado. Puedes continuar con las lecturas."
	)


func _agregar_dimension(dimension: Dictionary) -> void:
	var tarjeta := PanelContainer.new()
	tarjeta.theme_type_variation = &"Aviso"
	var fila := VBoxContainer.new()
	var encabezado := HBoxContainer.new()
	var nivel := Label.new()
	nivel.text = dimension.nivel
	nivel.theme_type_variation = &"TextoHud"
	nivel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var aciertos := Label.new()
	aciertos.text = "%d de %d aciertos" % [dimension.aciertos, dimension.respondidos]
	aciertos.theme_type_variation = &"Acierto"
	encabezado.add_child(nivel)
	encabezado.add_child(aciertos)
	fila.add_child(encabezado)

	var datos := PackedStringArray()
	if dimension.faltaEvidencia:
		datos.append("Falta evidencia")
	else:
		datos.append("Sin pistas")
	if dimension.conAyuda > 0:
		datos.append("%d con pista" % dimension.conAyuda)
	if dimension.reintentos > 0:
		datos.append("1 reintento" if dimension.reintentos == 1 else "%d reintentos" % dimension.reintentos)
	var detalle := Label.new()
	detalle.theme_type_variation = &"Detalle"
	detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle.text = "  ·  ".join(datos)
	fila.add_child(detalle)
	tarjeta.add_child(fila)
	$Contenido/Dimensiones.add_child(tarjeta)

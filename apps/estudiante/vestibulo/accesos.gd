class_name AccesosGalerias
extends Node2D

signal proximidad_cambiada(cerca: bool)

var cercana: Puerta


func _ready() -> void:
	for puerta: Puerta in get_children():
		_configurar_ruta(puerta)
		puerta.proximidad_cambiada.connect(_actualizar_proximidad.bind(puerta))


# La ruta se determina por sala. Varias puertas pueden llevar al mismo destino.
func _configurar_ruta(puerta: Puerta) -> void:
	match puerta.destino:
		&"lecturas":
			puerta.configurar("Lecturas", Puerta.Estado.DISPONIBLE)
		&"taller":
			puerta.configurar("Taller", Puerta.Estado.PENDIENTE,
					"El taller se abrirá al comenzar la práctica guiada.")
		&"casos_integrados":
			puerta.configurar("Casos integrados", Puerta.Estado.PENDIENTE,
					"Los casos integrados se habilitarán según tu desempeño en las lecturas.")


func habilitar_paso_temporal(habilitado: bool) -> void:
	for puerta: Puerta in get_children():
		puerta.permiso_temporal = habilitado


func buscar_retorno(origen: StringName) -> Marker2D:
	# A pie se recuerda la puerta exacta. Los atajos solo indican la sala.
	for puerta: Puerta in get_children():
		if puerta.name == origen:
			return puerta.retorno
	for puerta: Puerta in get_children():
		if puerta.destino == origen:
			return puerta.retorno
	return null


func _actualizar_proximidad(cerca: bool, puerta: Puerta) -> void:
	if cerca:
		cercana = puerta
	elif cercana == puerta:
		cercana = null
	proximidad_cambiada.emit(cercana != null)

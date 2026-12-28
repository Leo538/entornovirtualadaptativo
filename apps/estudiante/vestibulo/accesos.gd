class_name AccesosGalerias
extends Node2D

signal proximidad_cambiada(cerca: bool)

var cercana: Puerta


func _ready() -> void:
	for puerta: Puerta in get_children():
		_configurar_ruta(puerta)
		puerta.proximidad_cambiada.connect(_actualizar_proximidad.bind(puerta))


# La ruta se determina por sala. Varias puertas pueden llevar al mismo destino.
func orientar(destino: StringName) -> void:
	for puerta: Puerta in get_children():
		_configurar_ruta(puerta, destino)


func _configurar_ruta(puerta: Puerta, destino: StringName = &"lecturas") -> void:
	var elegida := puerta.destino == destino
	var acceso := Puerta.Estado.DISPONIBLE if elegida else Puerta.Estado.PENDIENTE
	match puerta.destino:
		&"lecturas":
			puerta.configurar("Lecturas", Puerta.Estado.DISPONIBLE, "", elegida)
		&"taller":
			puerta.configurar("Taller", acceso,
					"El taller se abrirá al comenzar la práctica guiada.", elegida)
		&"casos_integrados":
			puerta.configurar("Casos integrados", acceso,
					"Los casos integrados se habilitarán según tu desempeño en las lecturas.", elegida)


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

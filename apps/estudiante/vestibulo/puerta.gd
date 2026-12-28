class_name Puerta
extends Node2D

signal proximidad_cambiada(cerca: bool)

enum Estado { DISPONIBLE, PENDIENTE }

const ABIERTA := preload("res://recursos/vestibulo/puerta_abierta.png")
const CERRADA := preload("res://recursos/vestibulo/puerta_cerrada.png")

@export var destino: StringName

var estado: Estado = Estado.PENDIENTE
var mensaje: String
var recomendada := false
var permiso_temporal := false:
	set(valor):
		permiso_temporal = valor
		if is_node_ready():
			_actualizar_estado()

var disponible: bool:
	get:
		return estado == Estado.DISPONIBLE or permiso_temporal

@onready var placa: PanelContainer = $Cartel/Placa
@onready var punto: PuntoInteraccion = $PuntoInteraccion
@onready var retorno: Marker2D = $Retorno


func _ready() -> void:
	punto.proximidad_cambiada.connect(proximidad_cambiada.emit)


func configurar(nombre: String, acceso: Estado, aviso: String = "", destacar: bool = false) -> void:
	placa.get_node("Nombre").text = nombre
	estado = acceso
	recomendada = destacar
	mensaje = aviso
	_actualizar_estado()


func _actualizar_estado() -> void:
	$Imagen.texture = ABIERTA if disponible else CERRADA
	# La prueba permite cruzar otras puertas sin cambiar la recomendación.
	$LuzDeRuta.visible = recomendada
	placa.theme_type_variation = &"ZonaRuta" if recomendada else &"Zona"
	punto.tono = "Turquesa" if disponible else "Dorado"

class_name LecturaCatalogo
extends RefCounted
## Contenido de consulta del atril, independiente del caso asignado al estudiante.

const CARACTERES_POR_PAGINA := 560

var titulo: String
var tipologia: String
var inicio_b := 0
var paginas: PackedStringArray


static func desde_api(datos: Dictionary) -> LecturaCatalogo:
	var lectura := LecturaCatalogo.new()
	lectura.titulo = datos["titulo"]
	lectura.tipologia = datos["tipologia"]
	var bloques: Array = datos["parrafos"].duplicate()
	if es_expediente(datos):
		lectura.paginas = _paginar(bloques.slice(0, 2))
		lectura.inicio_b = lectura.paginas.size()
		lectura.paginas.append_array(_paginar(bloques.slice(2)))
		lectura.paginas.append_array(_paginar([datos.referencia]))
		return lectura
	bloques.append(datos["referencia"])
	lectura.paginas = _paginar(bloques)
	return lectura


static func es_expediente(datos: Dictionary) -> bool:
	return datos.get("id") == 1001 and datos.parrafos.size() == 4


static func cargar(catalogo: JSON) -> Array[LecturaCatalogo]:
	var lecturas: Array[LecturaCatalogo] = []
	if catalogo == null or not catalogo.data is Dictionary:
		return lecturas
	var entradas: Variant = catalogo.data.get("readings")
	if not entradas is Array:
		return lecturas
	for entrada: Variant in entradas:
		if not entrada is Dictionary:
			continue
		var nombre: Variant = entrada.get("title")
		var bloques: Variant = entrada.get("text")
		if not nombre is String or nombre.strip_edges().is_empty() or not bloques is Array:
			continue
		var lectura := LecturaCatalogo.new()
		lectura.paginas = _paginar(bloques)
		if lectura.paginas.is_empty():
			continue
		lectura.titulo = nombre.strip_edges()
		var tipo: Variant = entrada.get("typology")
		lectura.tipologia = tipo.strip_edges() if tipo is String else ""
		lecturas.append(lectura)
	return lecturas


static func _paginar(bloques: Array) -> PackedStringArray:
	# Los párrafos largos se pueden desplazar sin cortarlos ni cambiar de página al redimensionar.
	var paginas := PackedStringArray()
	var pagina := ""
	for bloque: Variant in bloques:
		if not bloque is String:
			continue
		for linea: String in bloque.split("\n", false):
			var parrafo := linea.strip_edges()
			if parrafo.is_empty():
				continue
			if not pagina.is_empty() and pagina.length() + 2 + parrafo.length() > CARACTERES_POR_PAGINA:
				paginas.append(pagina)
				pagina = ""
			if not pagina.is_empty():
				pagina += "\n\n"
			pagina += parrafo
	if not pagina.is_empty():
		paginas.append(pagina)
	return paginas

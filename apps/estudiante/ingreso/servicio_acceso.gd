@abstract
class_name ServicioAcceso
extends RefCounted

var error_acceso: String

## Devuelve el identificador del estudiante autenticado o una cadena vacía.
@abstract func autenticar(usuario: String, clave: String) -> String

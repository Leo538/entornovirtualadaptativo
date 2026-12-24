@abstract
class_name ServicioAcceso
extends RefCounted

## Devuelve el identificador del estudiante autenticado o una cadena vacía.
@abstract func autenticar(usuario: String, clave: String) -> String

# Lecturas y actividades

## Arranque local

Se necesita Docker Desktop con contenedores Linux y Docker Compose. Los
comandos de PowerShell parten de la raíz del repositorio. El SDK de
.NET 10 se ejecuta dentro de Docker.

```powershell
Set-Location .\services\api
.\Preparar.ps1
docker compose up -d --wait postgres
docker compose build api
docker compose run --rm api migrar
docker compose run --rm api importar /datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json
docker compose up -d api
Get-Content .env | Select-String '^ALUMNO'
```

`Preparar.ps1` crea `.env` con claves aleatorias solo si falta y descarga
[el catálogo de main](https://github.com/Papuxking/virtual-world-reading-ai-backend/blob/main/LECTURAS_TIPOLOGIAS_TEXTUALES.json)
si no hay una copia. Ambos archivos se excluyen de Git y de la imagen.
También puedes colocar una copia en
`services/api/datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json`. Para actualizarla
usa `.\Preparar.ps1 -ActualizarCatalogo` y vuelve a ejecutar la importación.

La base de datos escucha en `127.0.0.1:55432` y la API en
`http://127.0.0.1:5180`. Comprueba [salud](http://127.0.0.1:5180/salud)
y [OpenAPI](http://127.0.0.1:5180/openapi/v1.json). Para detener el
entorno usa `docker compose down`. El volumen conserva los datos.
En los siguientes arranques basta con `docker compose up -d` si el
código, el contenido y el esquema no han cambiado. Conserva `.env`
mientras uses el mismo volumen.

## Actualizar una instalación de la versión anterior

Desde `services/api`, conserva el archivo `.env`, el catálogo y el volumen
existentes. Aplica las migraciones con la nueva imagen antes de abrir Godot.

```powershell
docker compose up -d --wait postgres
docker compose build api
docker compose run --rm api migrar
docker compose run --rm api importar /datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json
docker compose up -d api
```

## Verificación con F5

Abre `apps/estudiante/project.godot` con Godot 4.8. El cliente usa
`http://127.0.0.1:5180/api` por defecto. Para otro entorno, define
`$env:EVA_API_URL` con la URL completa, incluido `/api`, antes de
iniciar el editor. También admite el ajuste de proyecto `archivo/api_url`.
La variable de entorno tiene prioridad.

1. Pulsa F5. Usa `alumno10` o `alumno11`, también válidos con el sufijo
   `@test.com`. Sus claves son `ALUMNO10_PASSWORD` y `ALUMNO11_PASSWORD`
   de `.env`. El acceso de desarrollo se ofrece únicamente en Development.
2. Elige personaje y completa la encuesta si están pendientes. Debes
   llegar al vestíbulo. Con WASD o las flechas, ve al oeste del patio y
   pulsa E en la puerta de Lecturas.
3. Con una cuenta nueva, prueba primero la mesa de la derecha. Las preguntas
   siguen bloqueadas. Pulsa E frente al atril del centro, cambia de página
   y cierra el juego con F8. Vuelve a ingresar y abre el libro para recuperar
   la página en el mismo dispositivo.
4. Pulsa **Terminé de leer**. Al volver a la sala, camina hasta la mesa de
   análisis. Puedes reiniciar antes de llegar. El vestíbulo debe indicar
   **Continuar actividades** y permitirte ir directamente a la mesa.
5. Pulsa E en la mesa. Confirma dos respuestas, pide una pista en la
   tercera pregunta y reinicia. Regresa a la mesa y verifica que se
   mantienen la pregunta y la pista. Los errores admiten una corrección.
6. Termina las seis preguntas, revisa el resumen y vuelve a la biblioteca.
   Reinicia y comprueba que puedes seguir caminando. Consulta el resultado
   desde **Ver mi perfil lector** en el tutor.
7. Vuelve al atril y abre **Actividades**. Confirma la primera respuesta,
   reinicia y comprueba que la práctica continúa en la segunda pregunta.
   El perfil del diagnóstico debe conservar los mismos resultados.
8. Para simular una interrupción, ejecuta `docker compose stop api` antes
   de confirmar la lectura o una respuesta. Espera el aviso, ejecuta
   `docker compose start api` y vuelve a intentarlo. Si recreas el
   contenedor, vuelve a iniciar sesión para obtener un token nuevo.

## Importación y reglas

El comando `importar` valida y carga 10 de las 24 lecturas aprobadas.
Se seleccionaron las lecturas 3, 10, 11, 12, 13, 14, 20, 21, 22 y 23
para trabajar las tres habilidades en cuatro tipologías. Cada texto
conserva sus párrafos y la referencia final en campos separados. Convierte `activites`
en preguntas y presenta el nivel `Critico` como «Crítico». Cada revisión
se identifica con el ID de origen y el SHA-256 del contenido de esa
lectura y su banco. Una importación idéntica no crea otra revisión.
Si una versión cambia, revisa sus vínculos y actualiza el identificador de
versión en el catálogo del piloto antes de importarla. Las sesiones en curso
siguen vinculadas a su versión.

Cada lectura contiene 12 preguntas con cuatro opciones. La práctica libre del atril
usa los ítems 1, 5 y 9. El diagnóstico inicial usa dos rondas en orden
literal, inferencial y crítico, con los ítems 2, 6, 10, 3, 7 y 11.
Cada estudiante tiene un único diagnóstico, incluso si se publica otra
revisión del texto. Las sesiones de práctica siguen siendo independientes
por estudiante y versión. Las asignaciones se guardan al crear cada sesión.

La migración `DiagnosticoInicial` identifica como práctica las sesiones que
ya existían. Para verificar la separación ejecuta las pruebas de integración
de esta guía. Comprueban dos aperturas simultáneas, la reanudación con otro
cliente y el aislamiento entre las dos cuentas y ambos tipos de sesión.

Para verificar la importación puedes repetir el comando y consultar las
cantidades. Con una versión por lectura deben aparecer 11 lecturas (10 originales y un expediente), 123 preguntas y 489 opciones.

```powershell
docker compose run --rm api importar /datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json
docker compose exec -T postgres psql -U archivo -d archivo -c "SELECT (SELECT count(*) FROM lecturas) lecturas, (SELECT count(*) FROM preguntas) preguntas, (SELECT count(*) FROM opciones) opciones"
```

## API

ASP.NET Core emite tokens Bearer protegidos mediante Data Protection. El
cliente conserva el token en memoria. Salvo el acceso de desarrollo, las
rutas de la tabla requieren `Authorization: Bearer <token>`. La identidad
se obtiene del token y cada consulta de sesión incluye al propietario.

| Método y ruta | Operación |
| --- | --- |
| `POST /api/acceso` | Autenticar con `usuario` y `clave` |
| `POST /api/recomendacion` | Recuperar la asignación propia o crearla para un diagnóstico anterior. Devuelve 404 si todavía falta completar el diagnóstico |
| `GET /api/yo` | Consultar el identificador del estudiante autenticado |
| `POST /api/diagnostico` | Crear o recuperar el diagnóstico inicial, incluso si terminó |
| `GET /api/diagnostico` | Consultar el diagnóstico propio sin crearlo |
| `PUT /api/sesiones/{id}/lectura-finalizada` | Confirmar la lectura del diagnóstico o de la práctica recomendada |
| `GET /api/perfil-lector` | Consultar el perfil propio, parcial o terminado, con 404 si aún no se inició |
| `POST /api/sesiones/{id}/ayudas` | Pedir una pista para la pregunta actual mediante `preguntaId` |
| `GET /api/lecturas/20` | Consultar la última revisión sin claves de respuesta |
| `POST /api/lecturas/20/sesion` | Iniciar o recuperar lectura, pendientes y recibos |
| `GET /api/lecturas/20/sesion` | Consultar la sesión activa, con 404 si no hay ninguna |
| `GET /api/sesiones/{id}` | Consultar una sesión propia, incluso terminada |
| `POST /api/sesiones/{id}/respuestas` | Confirmar `envioId` (UUID), `preguntaId` de origen y `codigo` de opción e `intento` opcional |

La respuesta se confirma en una transacción de PostgreSQL que bloquea
la fila de la sesión. Un reintento idéntico devuelve el recibo guardado.
Reutilizar el identificador con otros datos o repetir el mismo intento con
otro identificador devuelve 409. Una opción ajena devuelve 400. Una sesión
ajena se trata como inexistente (404).

## Fases del diagnóstico

Consultar el estado desde el vestíbulo con `GET /api/diagnostico` devuelve
404 si todavía no hay sesión. Solo se crea al abrir el atril con
`POST /api/diagnostico`. El campo `fase` se calcula en el dominio.

- `Lectura` entrega el documento con la lista de preguntas pendientes vacía.
  En esta fase, pedir pistas o enviar respuestas devuelve 409.
- `Actividades` comienza al confirmar la lectura. Repetir la confirmación
  conserva la primera fecha. La mesa recupera los ítems pendientes y sus
  respuestas guardadas mediante la misma consulta del diagnóstico.
- `Completado` conserva el perfil y permite acceder a la práctica del atril.

La migración `FaseLectura` usa la fecha de la primera respuesta como referencia
para los diagnósticos anteriores. Las sesiones vacías conservan la lectura
pendiente. En la práctica libre, `fase` queda en `null` y los tres ítems siguen
disponibles. La prueba de migración cubre estos estados en un esquema aislado.

## Evidencias del diagnóstico

La API devuelve el perfil en el diagnóstico y el motor usa sus resultados
para asignar la práctica inicial. PostgreSQL guarda una fila de
`perfil_lector` por sesión diagnóstica y dimensión. La respuesta, el avance
y los contadores se confirman en la misma transacción.

- El intento 1 es el predeterminado. Cada ítem cuenta una vez en
  `respondidos` y solo la primera respuesta cuenta para `aciertos`.
- Una pista solicitada antes de confirmar queda vinculada al ítem y se
  recupera al reabrirlo. Consultar el texto forma parte de la actividad.
  `conAyuda` cuenta ítems con pista y `aciertosSinAyuda` permite distinguir
  el rendimiento autónomo.
- Tras un error se puede corregir una vez el último ítem respondido con
  `intento: 2` y otro UUID. Se guardan `reintentos` y `aciertosEnReintento`.
  El reenvío del mismo UUID por un corte de red mantiene los contadores.
- Como criterio provisional, `faltaEvidencia` sigue activo mientras haya
  menos de dos primeras respuestas sin ayuda en la dimensión. Puede quedar
  activo al completar los seis ítems. Los resultados describen lo observado
  y no asignan un nivel de dominio.
- Las respuestas del atril pertenecen a sesiones de tipo `Practica` y se
  mantienen fuera del diagnóstico. El acceso al perfil usa la identidad
  autenticada, sin aceptar un identificador de estudiante del cliente.

## Motor de recomendación

El perfil orienta la primera actividad. El servidor prioriza una dimensión
con evidencia suficiente y aciertos sin ayuda por debajo del umbral de
mantenimiento. Entre esas dimensiones elige el porcentaje más bajo.
Si ninguna cumple esa condición, prioriza obtener evidencia donde falte,
empezando por la dimensión con menos respuestas autónomas. En los demás
casos elige el porcentaje más bajo. El desempate siempre sigue el orden
literal, inferencial y crítico.

La tipología proviene de la lectura. Los vínculos de habilidad y dificultad
son provisionales y están en [CatalogoPracticas.cs](Application/Adaptacion/CatalogoPracticas.cs).
Cada par de la tabla identifica una lectura y una pregunta de origen.
La entrada y el refuerzo pertenecen a la dificultad 1. La dificultad 2
requiere superar los criterios de la misma habilidad en la dificultad 1.

| Dimensión y habilidad | Entrada | Práctica de nivel 1 | Refuerzo | Nivel 2 |
| --- | --- | --- | --- | --- |
| Literal, localizar datos explícitos | 20/4 | 3/2, 10/2, 12/3, 13/3, 14/3, 21/2 | 10/3, 14/2, 21/4 | 3/4, 22/3, 23/3 |
| Inferencial, deducir un significado a partir de pistas | 20/8 | 10/7, 11/8, 12/5, 13/6, 22/7 | 3/6, 22/5 | 11/5, 23/6 |
| Crítica, evaluar la función de un recurso del texto | 20/12 | 3/11, 11/12, 12/10, 13/10, 22/9, 23/11 | 14/10, 21/11 | 10/12, 13/12 |

Se asigna una pregunta por sesión `Recomendada`. Se prefieren lecturas
distintas y luego los identificadores de origen en orden ascendente.
El historial de una habilidad y dificultad usa solo la primera respuesta
de cada par de origen, sin pistas. Una repetición posterior no convierte
una respuesta asistida en evidencia autónoma. De la práctica libre solo
20/1 está vinculado a la misma habilidad de localización de datos en el
nivel 1. Las respuestas del diagnóstico quedan fuera del cálculo.

| Evidencia de práctica | Decisión |
| --- | --- |
| Menos de 5 ítems o menos de 2 lecturas | Buscar más práctica en la dificultad actual |
| Menos del 60 % de aciertos con evidencia suficiente | Seleccionar refuerzo de la misma habilidad |
| Desde el 60 % hasta menos del 80 % | Mantener dificultad |
| Desde el 80 % | Subir un nivel si hay actividad elegible y se cumplen todos sus prerrequisitos |

Para cambiar los criterios en `.env`, usa `ADAPTACION_ITEMS`,
`ADAPTACION_LECTURAS`, `ADAPTACION_MANTENER` y `ADAPTACION_AVANZAR`.
Aplica los cambios con `docker compose up -d api`. Los mínimos son
positivos y los umbrales porcentuales deben ser crecientes entre 0 y 100.
El cambio se aplica en la siguiente decisión y conserva la asignación pendiente.

La última respuesta y la decisión se confirman en una misma transacción.
`decisiones_adaptativas` vincula el diagnóstico y la sesión recomendada con
su habilidad, dificultad, regla, motivo y evidencia en JSONB. Guarda los
umbrales usados, el perfil inicial o las respuestas de práctica utilizadas
con sus identificadores. Solo una decisión por diagnóstico puede estar vigente.
El tutor recupera la misma asignación aunque el alumno cierre el juego.

Si faltan ítems elegibles, la API devuelve `SinContenido`, el motivo y
`sesionId` nulo. El tutor conserva el acceso al perfil. Una consulta posterior
puede asignar contenido recién importado. Si sigue faltando material,
la decisión de espera se reutiliza. El piloto cubre el primer avance
a dificultad 2 y tiene un número limitado de ítems por ruta.

### Destinos de las 34 actividades originales y del expediente

La respuesta de `POST /api/recomendacion` incluye `destino` y `ayuda`.
La API deriva el destino de la regla persistida. Al recuperar una sesión
se usan su versión del texto, su pregunta y su fase. El diagnóstico sigue
en Lecturas. Sin actividad elegible, el destino es nulo y la bitácora
muestra el motivo sin ofrecer un botón para empezar.

| Sala | Material disponible | Recorrido |
| --- | --- | --- |
| Lecturas | 27 ítems de la tabla anterior. Son 3 entradas, 17 prácticas y 7 de nivel 2. | El avance de dificultad mantiene la lectura autónoma. |
| Taller de lectura | 7 refuerzos. Localizar datos con 10/3, 14/2 y 21/4. Inferir significado con 3/6 y 22/5. Evaluar la función con 14/10 y 21/11. | 14/2 incorpora guía y transferencia. Los otros seis conservan la práctica de una pregunta. |
| Casos integrados | Expediente 1001, «Entre la lluvia y el granizo». | Compara fragmentos de «Florecían» (3) y «Mal tiempo» (12). |

**Taller.** En «Los colores en la física» se localiza un dato explícito
sobre el experimento de Newton. La fase `Guiada` requiere un fragmento.
La pista del tutor queda registrada con su fecha. La guía se considera
vista y se excluye de la puntuación aunque no se pida pista. La fase
`Transferencia` usa 14/1 para localizar el año sin ayuda. Solo su primer
intento independiente puede sumar evidencia de progresión.

**Caso.** ¿Cómo cambia la experiencia del clima entre las dos fuentes?
El expediente combina perspectivas sobre la lluvia y el granizo. Primero
se recupera un dato, luego se infiere una relación y al final se defiende
una conclusión con un fragmento de cada fuente. Se ofrece una vez por
diagnóstico tras un acierto independiente de primer intento en la habilidad
actual de nivel 2. Sus tres respuestas quedan fuera de la medición autónoma.
Al terminar se retoma la habilidad de origen.

En `POST /api/sesiones/{id}/respuestas`, envía `fragmentos` como lista
de números de párrafo desde 1 según el orden del texto. Para la conclusión,
1 y 2 son de A, 3 y 4 de B. Conserva el mismo `envioId`, código y selección
al reintentar. Recupera la tarea desde `pendientes` de la sesión.
La migración conserva las asignaciones anteriores en su formato original.

Los textos mantienen su uso individual en Lecturas. La puerta este
queda reservada para una asignación explícita de caso. Los permisos de
depuración permiten revisar la sala sin generar una asignación.

### Comprobar dos perfiles con F5

Para probar cuentas nuevas sin modificar tus partidas, usa un proyecto
de Compose con otro nombre y puertos libres. En PowerShell, desde
`services/api`, ejecuta lo siguiente y abre Godot desde esa misma consola
para que herede `EVA_API_URL`.

```powershell
.\Preparar.ps1
$env:COMPOSE_PROJECT_NAME = "eva-prueba-motor"
$env:POSTGRES_PORT = "55439"
$env:API_PORT = "5190"
$env:EVA_API_URL = "http://127.0.0.1:5190/api"
docker compose up -d --wait postgres
docker compose build api
docker compose run --rm api migrar
docker compose run --rm api importar /datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json
docker compose up -d api
godot --editor --path ..\..\apps\estudiante
```

1. Con `alumno10`, completa el diagnóstico sin pistas con menos aciertos
   en literal. Con `alumno11`, deja inferencial como la dimensión más baja.
   Cada dimensión tiene dos preguntas. Cierra el juego con F8 y reinicia
   con F5 para cambiar de cuenta.
2. Tras el resumen pulsa E junto a la **Bitácora** del vestíbulo. En ambos
   perfiles el libro inicial es «Otavalo». El primer alumno debe localizar
   las especies del centro de rescate y el segundo deducir el valor de Peguche.
3. Pulsa **Iniciar**. Si cierras el libro antes de terminar, puedes
   reabrirlo en el atril. Pulsa **Terminé de leer** y luego E en la mesa.
   Reinicia antes de contestar y vuelve a la bitácora. **Continuar**
   debe recuperar la misma pregunta.
4. Confirma la respuesta, vuelve al vestíbulo y consulta la bitácora otra vez.
   La siguiente lectura literal es «Florecían» y la inferencial es
   «La redención de Juan Montalvo». La práctica libre de tres preguntas
   sigue disponible en el atril.
5. Para verificar el Taller, completa cinco ítems autónomos distintos
   de la misma habilidad con menos de tres aciertos, sin pedir pistas
   y sin mezclar la práctica libre. La bitácora debe señalar el norte.
   Confirma la lectura, reinicia y comprueba que **Continuar** abre la
   misma pregunta del Taller.
6. En una base nueva, para repetir el ensayo de Taller, usa las opciones
   en orden de pregunta **A, B, D, A, D, A** en el diagnóstico de alumno10
   y **A** en cada una de las cinco prácticas. En la guía pide una pista,
   marca un párrafo y responde. Reinicia antes de responder sobre el año.
   Confirma que la mesa recupera el segundo ítem sin botón de pista.
7. Para probar el caso con alumno11 usa **D, A, D, C, A, A** en el
   diagnóstico y **C, D, A, B, D** en las prácticas sin ayuda. El avance
   sigue en Lecturas. En «¡Vaya gas!» elige C y en «La adopción de
   decisiones humilde» elige C. Abre la bitácora y entra por el este.
   Responde las dos primeras preguntas del caso. Reinicia y comprueba que
   se conserva la conclusión pendiente. Selecciona evidencia de A y B,
   confirma y revisa la nueva decisión. Estas secuencias son para pruebas
   aisladas con el catálogo y los umbrales predeterminados.
8. Para detener esta prueba ejecuta `docker compose down` en esa consola.
   El volumen se conserva. Abre una consola nueva para usar los puertos
   habituales. Si las cuentas ya tienen progreso, el tutor lo retomará.

## Pruebas y desarrollo

```powershell
docker compose --profile pruebas run --rm --build pruebas
```

Las pruebas unitarias verifican el orden, las opciones y los reintentos.
La integración crea un esquema temporal en el PostgreSQL de Compose, aplica
la migración, importa dos veces, contrasta los datos con la fuente, prueba
dos cuentas, envíos concurrentes y las rutas del catálogo. Cada prueba
elimina solo su esquema al terminar.
Sin `EVA_TEST_POSTGRES` la ejecución local de `dotnet test` omite la prueba
de integración. Compose entrega esa variable al contenedor de pruebas.

Con el SDK de .NET 10 local, para comprobar las migraciones desde
`services/api` usa los siguientes comandos.

```powershell
dotnet tool restore
dotnet build Archivo.slnx
dotnet ef migrations has-pending-model-changes --project Infrastructure --startup-project Api
```

El dominio define el contenido y la evaluación. Application transforma la
fuente y construye las respuestas públicas. Infrastructure implementa los
repositorios y las migraciones con EF Core y Npgsql. Api configura los
endpoints, la autenticación y la inyección de dependencias.

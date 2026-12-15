# Entorno Virtual Adaptativo

## Objetivo

Desarrollar un entorno virtual que adapte progresivamente las lecturas y las
actividades al desempeño de los estudiantes de Ingeniería de Software de la UTA
para apoyar la comprensión lectora literal, inferencial y crítica.

El proyecto está en etapa de planificación. Este documento describe el alcance
general y la arquitectura prevista. El primer incremento se limitará al recorrido
desde la encuesta inicial hasta el regreso a la sala después de una lectura.

## Alcance general

### Experiencia del estudiante

El estudiante comenzará con una encuesta breve que orientará la selección de la
primera lectura y de los apoyos disponibles. A partir de entonces, el desempeño
observado en las actividades guiará los ajustes de dificultad, la secuencia de
lecturas y los refuerzos.

El estudiante recorrerá una biblioteca 2D con objetos interactivos y una
estética de *pixel art* en tonos cálidos. En las actividades podrá marcar
evidencias en el texto, relacionar fragmentos y justificar sus decisiones
mediante respuestas abiertas.

### Gestión docente

El docente podrá cargar, editar, previsualizar y publicar lecturas, escenarios
y actividades. También podrá revisar los intentos y las justificaciones de los
estudiantes. El tutor proporcionará los materiales definitivos.

En una etapa posterior, la IA generativa ayudará al docente a preparar borradores
de materiales que podrá revisar antes de publicarlos.

### Evaluación y adaptación

La API registrará las evidencias, los intentos, las pistas y las decisiones de
adaptación. Las reglas de progresión y las relaciones entre habilidades y
actividades se incorporarán por incrementos. La lógica adaptativa residirá en
el servidor.

## Arquitectura prevista

### Tecnologías y estructura del repositorio

- **`apps/estudiante`** alojará el entorno en Godot 4 con GDScript, el
  renderizador Compatibility y exportación web. El código se organizará por
  funciones, como biblioteca, encuesta, lectura y actividades. Las escenas
  reutilizables, el acceso a la API y los recursos gráficos se mantendrán
  separados.
- **`apps/administracion`** alojará el panel docente en Angular 22 y TypeScript
  con componentes *standalone*. Cada función del panel concentrará sus llamadas
  HTTP en sus propios servicios.
- **`services/api`** alojará una API REST con ASP.NET Core sobre .NET 10 LTS y
  documentación OpenAPI. Será un monolito modular con módulos de contenido,
  evaluación y adaptación. Los tres compartirán una base de datos PostgreSQL
  a la que accederán mediante EF Core y Npgsql.
- **`docs`** reunirá las decisiones técnicas y los diagramas cuando se necesiten.

Se prevé servir los tres componentes bajo un único dominio. La ruta `/` dará
acceso al entorno del estudiante, `/admin/` al panel docente y `/api/` a la API.
El proveedor de alojamiento se definirá más adelante.

### Capas y dependencias de la API

| Capa | Responsabilidad y dependencias |
| --- | --- |
| `Domain` | Contendrá las entidades, los criterios de evaluación y las reglas de negocio. Será independiente de HTTP, Entity Framework, PostgreSQL y OpenAI. |
| `Application` | Dependerá de `Domain` y declarará las interfaces externas que necesite. Coordinará casos de uso como publicar una actividad, registrar un intento, actualizar el perfil y asignar el siguiente contenido. |
| `Infrastructure` | Implementará las interfaces de `Application` para la persistencia y las integraciones externas, incluida la IA cuando se incorpore. También gestionará las migraciones. |
| `Api` | Expondrá los endpoints, recibirá y devolverá objetos de transferencia de datos (DTO) e invocará los casos de uso de `Application`. Configurará la autenticación y registrará las dependencias de `Infrastructure`. |

### Ejemplo de procesamiento de una respuesta

En una actividad, el estudiante deberá seleccionar los fragmentos que respaldan
una afirmación y justificar su elección.

1. Godot enviará a la API los fragmentos elegidos y la justificación.
2. La API registrará el intento. Para evaluar la parte verificable, comparará
   la selección con las evidencias definidas para la actividad. La justificación
   quedará disponible para la revisión docente.
3. El servidor aplicará una regla de adaptación. Por ejemplo, si falta una
   evidencia necesaria, devolverá una pista para orientar la relectura. Si la
   selección cumple el criterio, devolverá la siguiente actividad.
4. Godot mostrará la pista o abrirá la actividad indicada por el servidor.
   Desde el panel de Angular, el docente podrá consultar el resultado, los
   fragmentos seleccionados y la justificación.

## Prácticas de implementación

- Usar nombres descriptivos, funciones con una sola responsabilidad y módulos
  que puedan probarse por separado.
- Aplicar la inyección de dependencias y usar DTO en los límites de la API.
  Introducir interfaces cuando exista una dependencia externa o una variación
  real. Usar el patrón *Strategy* cuando haya varios tipos de evaluación con
  lógica distinta.
- Cubrir las reglas de evaluación y adaptación con pruebas unitarias. Verificar
  los endpoints y la persistencia con pruebas de integración.
- Mantener las credenciales fuera de Git y documentar la configuración con
  valores de ejemplo al incorporar cada proyecto.
- Hacer un commit por cada cambio comprobable y documentar en cada incremento
  cómo verificar el recorrido implementado.

## Primer incremento previsto

El primer incremento consistirá en una sala 2D recorrible en Godot con una
encuesta breve, una mesa interactiva y un visor de lectura. Se utilizará una
lectura de ejemplo. El panel docente, la API y las reglas de adaptación
quedarán para incrementos posteriores.

### Cómo se verificará en el navegador

1. Abrir la exportación web de Godot y comprobar que aparece la encuesta.
2. Responder la encuesta y comprobar que se puede recorrer la sala.
3. Caminar hasta la mesa e interactuar con ella para abrir el visor con la
   lectura de ejemplo.
4. Cerrar el visor y comprobar que el estudiante vuelve a la sala y puede
   seguir caminando.

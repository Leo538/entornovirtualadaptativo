using Archivo.Domain.Contenido;

namespace Archivo.Domain.Evaluacion;

public sealed class ConflictoDeSesion(string mensaje) : Exception(mensaje);
public sealed class RespuestaInvalida(string mensaje) : Exception(mensaje);

public enum TipoSesion { Practica, Diagnostico }

public sealed class Sesion
{
    public Guid Id { get; init; } = Guid.NewGuid();
    public TipoSesion Tipo { get; init; }
    public required string EstudianteId { get; init; }
    public Guid LecturaId { get; init; }
    public required Lectura Lectura { get; init; }
    public DateTimeOffset IniciadaEn { get; init; } = DateTimeOffset.UtcNow;
    public DateTimeOffset? TerminadaEn { get; private set; }
    public List<Asignacion> Asignaciones { get; init; } = [];

    public static Sesion Iniciar(string estudiante, Lectura lectura, TipoSesion tipo = TipoSesion.Practica)
    {
        var preguntas = tipo == TipoSesion.Diagnostico
            ? lectura.SeleccionarDiagnostico() : lectura.SeleccionarPreguntas();
        return new Sesion
        {
            Tipo = tipo,
            EstudianteId = estudiante,
            Lectura = lectura,
            LecturaId = lectura.Id,
            Asignaciones = preguntas.Select((pregunta, indice) =>
                new Asignacion { Pregunta = pregunta, PreguntaId = pregunta.Id, Orden = indice + 1 }).ToList()
        };
    }

    public Respuesta Responder(Guid envioId, int preguntaId, string codigo)
    {
        if (envioId == Guid.Empty || preguntaId <= 0 || string.IsNullOrWhiteSpace(codigo))
            throw new RespuestaInvalida("Faltan el identificador del envío, la pregunta o la opción.");

        // Un reintento debe poder recuperar el recibo incluso después de terminar la sesión.
        var previa = Asignaciones.SingleOrDefault(a => a.Respuesta?.EnvioId == envioId);
        if (previa != null)
        {
            if (previa.Pregunta.OrigenId != preguntaId || previa.Respuesta!.Codigo != codigo)
                throw new ConflictoDeSesion("Ese envío ya se utilizó con otros datos.");
            return previa.Respuesta;
        }

        var actual = Asignaciones.Where(a => a.Respuesta == null).MinBy(a => a.Orden);
        if (actual == null || actual.Pregunta.OrigenId != preguntaId)
            throw new ConflictoDeSesion("La pregunta ya se respondió o no es la siguiente.");
        if (!actual.Pregunta.Opciones.Any(o => o.Codigo == codigo))
            throw new RespuestaInvalida("La opción no pertenece a esta pregunta.");

        actual.Respuesta = new Respuesta
        {
            SesionId = Id,
            PreguntaId = actual.PreguntaId,
            EnvioId = envioId,
            Codigo = codigo,
            Correcta = codigo == actual.Pregunta.Clave,
            Justificacion = actual.Pregunta.Justificacion
        };
        if (Asignaciones.All(a => a.Respuesta != null))
            TerminadaEn = actual.Respuesta.RespondidaEn;
        return actual.Respuesta;
    }
}

public sealed class Asignacion
{
    public Guid SesionId { get; init; }
    public Guid PreguntaId { get; init; }
    public required Pregunta Pregunta { get; init; }
    public required int Orden { get; init; }
    public Respuesta? Respuesta { get; internal set; }
}

public sealed class Respuesta
{
    public Guid SesionId { get; init; }
    public Guid PreguntaId { get; init; }
    public required Guid EnvioId { get; init; }
    public required string Codigo { get; init; }
    public required bool Correcta { get; init; }
    public required string Justificacion { get; init; }
    public DateTimeOffset RespondidaEn { get; init; } = DateTimeOffset.UtcNow;
}

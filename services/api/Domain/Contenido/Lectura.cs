namespace Archivo.Domain.Contenido;

public enum Nivel { Literal = 1, Inferencial, Critico }

public sealed class Lectura
{
    public Guid Id { get; init; } = Guid.NewGuid();
    public required int OrigenId { get; init; }
    public required string Version { get; init; }
    public DateTimeOffset ImportadaEn { get; init; } = DateTimeOffset.UtcNow;
    public required string Titulo { get; init; }
    public required string Tipologia { get; init; }
    public required string Tipo { get; init; }
    public required string[] Parrafos { get; init; }
    public required string Referencia { get; init; }
    public List<Pregunta> Preguntas { get; init; } = [];

    public IEnumerable<Pregunta> SeleccionarPreguntas() =>
        Enum.GetValues<Nivel>().Select(nivel => PorNivel(nivel).First());

    public IEnumerable<Pregunta> SeleccionarDiagnostico()
    {
        // El primer ítem de cada dimensión se reserva para la práctica del atril.
        foreach (var ronda in new[] { 1, 2 })
            foreach (var nivel in Enum.GetValues<Nivel>())
                yield return PorNivel(nivel).ElementAtOrDefault(ronda)
                    ?? throw new InvalidOperationException($"Faltan preguntas de nivel {nivel} para el diagnóstico.");
    }

    private IEnumerable<Pregunta> PorNivel(Nivel nivel) =>
        Preguntas.Where(p => p.Nivel == nivel).OrderBy(p => p.OrigenId);
}

public sealed class Pregunta
{
    public Guid Id { get; init; } = Guid.NewGuid();
    public Guid LecturaId { get; init; }
    public required int OrigenId { get; init; }
    public required Nivel Nivel { get; init; }
    public required string Consigna { get; init; }
    public required string Clave { get; init; }
    public required string Justificacion { get; init; }
    public List<Opcion> Opciones { get; init; } = [];
}

public sealed class Opcion
{
    public Guid PreguntaId { get; init; }
    public required string Codigo { get; init; }
    public required string Texto { get; init; }
}

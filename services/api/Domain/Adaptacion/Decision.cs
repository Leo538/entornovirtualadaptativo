using Archivo.Domain.Evaluacion;

namespace Archivo.Domain.Adaptacion;

/// <summary>La sesión fija la versión de la lectura y su ítem. Sin sesión hay un motivo de espera.</summary>
public sealed class Decision
{
    public Guid Id { get; private init; } = Guid.NewGuid();
    public Guid DiagnosticoId { get; private init; }
    public Guid? SesionId { get; private init; }
    public Sesion? Practica { get; private init; }
    public Habilidad Habilidad { get; private init; }
    public int Dificultad { get; private init; }
    public Regla Regla { get; private init; }
    public required string Motivo { get; init; }
    public required Evidencia Evidencia { get; init; }
    public DateTimeOffset CreadaEn { get; private init; } = DateTimeOffset.UtcNow;
    public bool Vigente { get; private set; } = true;

    public Objetivo Objetivo => new(Habilidad, Dificultad);

    // Si faltó la actividad de entrada, conservamos el criterio del diagnóstico al ampliar el catálogo.
    public Objetivo? ObjetivoDePractica() =>
        SesionId == null && Regla is Regla.ApoyoInicial or Regla.ExplorarDimension or Regla.Entrada
            ? null : Objetivo;

    public static Decision Crear(Sesion diagnostico, Plan plan, Sesion? practica) => new()
    {
        DiagnosticoId = diagnostico.Id,
        Practica = practica,
        SesionId = practica?.Id,
        Habilidad = plan.Objetivo.Habilidad,
        Dificultad = plan.Objetivo.Dificultad,
        Regla = plan.Regla,
        Motivo = plan.Motivo,
        Evidencia = plan.Evidencia
    };

    public void Archivar() => Vigente = false;
}

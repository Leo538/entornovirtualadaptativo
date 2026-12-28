using Archivo.Domain.Adaptacion;

namespace Archivo.Application.Adaptacion;

public interface IRecomendaciones
{
    Task<Decision?> ObtenerOCrear(string estudiante, CancellationToken ct);
}

public sealed record RecomendacionDto(Guid Id, Guid? SesionId, string Estado, string Dimension,
    string Habilidad, int Dificultad, string? Titulo, string? Tipologia, string Regla,
    string Motivo, string Mensaje, string? Fase)
{
    public static RecomendacionDto De(Decision d)
    {
        var lectura = d.Practica?.Lectura;
        var mensaje = d.Habilidad switch
        {
            Domain.Adaptacion.Habilidad.LocalizarDatos => "Practicarás cómo localizar un dato que aparece en el texto.",
            Domain.Adaptacion.Habilidad.InferirSignificado => "Practicarás cómo relacionar pistas para deducir un significado.",
            Domain.Adaptacion.Habilidad.EvaluarFuncion => "Practicarás cómo reconocer para qué usa el autor una expresión.",
            _ => throw new ArgumentOutOfRangeException(nameof(d))
        };
        return new(d.Id, d.SesionId, lectura == null ? "SinContenido" : "Pendiente",
            DimensionDto.Nombre(d.Objetivo.Dimension), d.Habilidad.ToString(), d.Dificultad,
            lectura?.Titulo, lectura?.Tipologia, d.Regla.ToString(), d.Motivo,
            lectura == null ? "Tu avance está guardado." : mensaje, d.Practica?.Fase?.ToString());
    }
}

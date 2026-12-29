using Archivo.Domain.Adaptacion;

namespace Archivo.Application.Adaptacion;

public interface IRecomendaciones
{
    Task<Decision?> ObtenerOCrear(string estudiante, CancellationToken ct);
}

// Se lee la muestra que justificó la decisión, sin volver a evaluar intentos en el cliente.
public sealed record ProgresoDto(int Validas, int Aciertos, int Lecturas, int MinimoItems, int MinimoLecturas)
{
    public static ProgresoDto De(Decision decision)
    {
        var criterios = decision.Evidencia.Criterios;
        var muestra = decision.Evidencia.Practica.SingleOrDefault(m => m.Objetivo == decision.Objetivo);
        return new(muestra?.Respuestas.Length ?? 0, muestra?.Aciertos ?? 0, muestra?.Lecturas ?? 0,
            criterios.MinimoItems, criterios.MinimoLecturas);
    }
}

public sealed record RecomendacionDto(Guid Id, Guid? SesionId, string Estado, string Dimension,
    string Habilidad, int Dificultad, string? Titulo, string? Tipologia, string Regla,
    string Motivo, string Mensaje, string? Fase, string? Destino, string Ayuda, ProgresoDto Progreso)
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
        // Avanzar de dificultad no convierte una lectura autónoma en un caso integrado.
        var destino = lectura == null ? null :
            d.Regla == Domain.Adaptacion.Regla.CasoIntegrado ? "casos_integrados" :
            d.Regla == Domain.Adaptacion.Regla.Refuerzo ? "taller" : "lecturas";
        var ayuda = destino switch
        {
            "casos_integrados" => "Lee A y B. Recupera un dato, relaciona las fuentes y justifica tu conclusión.",
            "taller" => "Consulta el tablero para repasar la estrategia. Puedes releer el texto en la mesa.",
            "lecturas" => "Abre el libro en el atril. En la mesa puedes volver a consultar el texto.",
            _ => ""
        };
        if (destino == "casos_integrados") mensaje = CasoClima.Consigna;
        return new(d.Id, d.SesionId, lectura == null ? "SinContenido" : "Pendiente",
            DimensionDto.Nombre(d.Objetivo.Dimension), d.Habilidad.ToString(), d.Dificultad,
            lectura?.Titulo, lectura?.Tipologia, d.Regla.ToString(), d.Motivo,
            lectura == null ? "Tu avance está guardado." : mensaje, d.Practica?.Fase?.ToString(), destino, ayuda, ProgresoDto.De(d));
    }
}

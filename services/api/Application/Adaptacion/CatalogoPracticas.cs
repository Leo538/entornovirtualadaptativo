using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;

namespace Archivo.Application.Adaptacion;

public sealed record FichaPractica(string Version, Actividad Actividad);

/// <summary>Vínculos revisados para el piloto. El JSON original no clasifica habilidades ni dificultad.</summary>
public sealed class CatalogoPracticas(params FichaPractica[] fichas)
{
    private const string Otavalo = "d4d18ecdf5680eea08dbee8c5f9c613b2e74a83ac39a94c94ea2f7c5d948bb85";

    public static CatalogoPracticas Piloto { get; } = new(
        Entrada(4, Habilidad.LocalizarDatos),
        Entrada(8, Habilidad.InferirSignificado),
        Entrada(12, Habilidad.EvaluarFuncion));

    private static FichaPractica Entrada(int pregunta, Habilidad habilidad) => new(Otavalo,
        new(new(ImportarOtavalo.OrigenId, pregunta), new(habilidad, 1), UsoActividad.Entrada));

    public string[] Versiones => fichas.Select(f => f.Version).Distinct().ToArray();

    public IEnumerable<Actividad> Disponibles(IEnumerable<Lectura> lecturas)
    {
        foreach (var ficha in fichas)
        {
            var actividad = ficha.Actividad;
            var lectura = lecturas.SingleOrDefault(l => l.OrigenId == actividad.Item.Lectura && l.Version == ficha.Version);
            if (lectura != null && lectura.Preguntas.Any(p => p.OrigenId == actividad.Item.Pregunta
                && p.Nivel == actividad.Objetivo.Dimension))
                yield return actividad;
        }
    }

    // Solo este ítem de la práctica libre mide la misma habilidad concreta que una de las rutas.
    public static Objetivo? ClasificarPracticaLibre(string version, Item item) =>
        version == Otavalo && item == new Item(ImportarOtavalo.OrigenId, 1)
            ? new(Habilidad.LocalizarDatos, 1) : null;
}

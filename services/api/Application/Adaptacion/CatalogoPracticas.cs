using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;

namespace Archivo.Application.Adaptacion;

public sealed record FichaPractica(string Version, Actividad Actividad);

/// <summary>Vínculos revisados para el piloto. El JSON original no clasifica habilidades ni dificultad.</summary>
public sealed class CatalogoPracticas(params FichaPractica[] fichas)
{
    public const int LecturaInicial = 20;

    // Una revisión editorial no hereda automáticamente la clasificación del ítem anterior.
    private static readonly Dictionary<int, string> Revisiones = new()
    {
        [3] = "a58457dab41569c1a9d0b4bb4fcd520068a419e2b2a93889d0b63d623e816acb",
        [10] = "fe40f6148335f07c16f2ecf1f0baaf855d34450845f5bc5bab18cf31aadf93e0",
        [11] = "0de8d69e0edf8336c1a1e170d4dcc356af94c8c991706d93fada80d6f7f4ab4e",
        [12] = "750a53d5296a52ca829ccced159de471c77e4064320259eabe779db276937289",
        [13] = "584217a637bd31cd68a9a7cbaefe8994ac3bf4a2ef0cb00d4872f362790ad608",
        [14] = "c3ce1ac80343fec2c55f269ed4ea80b1d334ab7c9160d0667dbf39c7ef53fd03",
        [20] = "d4d18ecdf5680eea08dbee8c5f9c613b2e74a83ac39a94c94ea2f7c5d948bb85",
        [21] = "0d77a6c78742ba47dff8a0b5e75f9be87c5172ecff1e7be6d5f81a39e0318ab6",
        [22] = "5fd5483d2d497cdad36dcebc9d0f2b8c7c68b1c2907093574dc067ca86a7c746",
        [23] = "df939903d59825ed127e77e8b9d6b909d7ebd52fb0070bc7b1f6914934e3ac17",
    };

    public static CatalogoPracticas Piloto { get; } = new([
        .. Ruta(Habilidad.LocalizarDatos, entrada: 4,
            practica: [new(3, 2), new(10, 2), new(12, 3), new(13, 3), new(14, 3), new(21, 2)],
            refuerzo: [new(10, 3), new(14, 2), new(21, 4)],
            avance: [new(3, 4), new(22, 3), new(23, 3)]),
        .. Ruta(Habilidad.InferirSignificado, entrada: 8,
            practica: [new(10, 7), new(11, 8), new(12, 5), new(13, 6), new(22, 7)],
            refuerzo: [new(3, 6), new(22, 5)],
            avance: [new(11, 5), new(23, 6)]),
        .. Ruta(Habilidad.EvaluarFuncion, entrada: 12,
            practica: [new(3, 11), new(11, 12), new(12, 10), new(13, 10), new(22, 9), new(23, 11)],
            refuerzo: [new(14, 10), new(21, 11)],
            avance: [new(10, 12), new(13, 12)])
    ]);

    private static IEnumerable<FichaPractica> Ruta(Habilidad habilidad, int entrada,
        Item[] practica, Item[] refuerzo, Item[] avance)
    {
        var inicial = new Objetivo(habilidad, 1);
        yield return new(Revisiones[LecturaInicial], new(new(LecturaInicial, entrada), inicial, UsoActividad.Entrada));
        foreach (var item in practica)
            yield return new(Revisiones[item.Lectura], new(item, inicial, UsoActividad.Practica));
        foreach (var item in refuerzo)
            yield return new(Revisiones[item.Lectura], new(item, inicial, UsoActividad.Refuerzo));
        foreach (var item in avance)
            yield return new(Revisiones[item.Lectura], new(item, new(habilidad, 2), UsoActividad.Practica, inicial));
    }

    public int[] Origenes => fichas.Select(f => f.Actividad.Item.Lectura).Distinct().Order().ToArray();

    public void ValidarImportacion(Lectura lectura)
    {
        var esperadas = fichas.Where(f => f.Actividad.Item.Lectura == lectura.OrigenId).ToArray();
        if (esperadas.Length == 0 || esperadas.Any(f => f.Version != lectura.Version)
            || Disponibles([lectura]).Count() != esperadas.Length)
            throw new InvalidDataException($"Revisa la versión y los ítems del piloto de la lectura {lectura.OrigenId}.");
    }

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
        version == Revisiones[LecturaInicial] && item == new Item(LecturaInicial, 1)
            ? new(Habilidad.LocalizarDatos, 1) : null;
}

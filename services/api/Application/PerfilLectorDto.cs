using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;

namespace Archivo.Application;

public sealed record PerfilLectorDto(Guid SesionId, bool Completado, DimensionDto[] Dimensiones)
{
    public static PerfilLectorDto De(Sesion sesion) => new(sesion.Id, sesion.TerminadaEn.HasValue,
        sesion.Perfil.OrderBy(d => d.Nivel).Select(DimensionDto.De).ToArray());
}

public sealed record DimensionDto(string Nivel, int Respondidos, int Aciertos, int ConAyuda,
    int AciertosSinAyuda, int Reintentos, int AciertosEnReintento, bool FaltaEvidencia)
{
    internal static string Nombre(Nivel nivel) =>
        nivel == Archivo.Domain.Contenido.Nivel.Critico ? "Crítico" : nivel.ToString();

    internal static DimensionDto De(PerfilDimension d) => new(Nombre(d.Nivel), d.Respondidos,
        d.Aciertos, d.ConAyuda, d.AciertosSinAyuda, d.Reintentos, d.AciertosEnReintento, d.FaltaEvidencia);
}

public sealed record SolicitudAyuda(int PreguntaId);

public sealed record AyudaDto(int PreguntaId, string Texto)
{
    public static AyudaDto De(Asignacion a) => new(a.Pregunta.OrigenId,
        a.Tarea == Tarea.Guiada ? EvidenciaTextual.Pista : a.Pregunta.Nivel switch
    {
        Nivel.Literal => "Busca en el texto el nombre del lugar y comprueba los datos que aparecen junto a él.",
        Nivel.Inferencial => "Relaciona dos pistas del texto. ¿Qué conclusión se sostiene con ambas?",
        Nivel.Critico => "Piensa en la intención del autor y en cómo los datos y la redacción afectan al lector.",
        _ => throw new ArgumentOutOfRangeException(nameof(a))
    });
}

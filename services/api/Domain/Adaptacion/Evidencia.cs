using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;

namespace Archivo.Domain.Adaptacion;

public sealed record Observacion(Nivel Dimension, int SinAyuda, int Aciertos, bool FaltaEvidencia)
{
    public static Observacion De(PerfilDimension perfil) => new(perfil.Nivel,
        perfil.Respondidos - perfil.ConAyuda, perfil.AciertosSinAyuda, perfil.FaltaEvidencia);

    public decimal Porcentaje => SinAyuda == 0 ? 0 : 100m * Aciertos / SinAyuda;
}

public sealed record IntentoPractica(Item Item, Objetivo Objetivo, Guid EnvioId, DateTimeOffset Fecha,
    int Intento, bool UsoAyuda, bool Correcta);

public sealed record Muestra(Objetivo Objetivo, IntentoPractica[] Respuestas)
{
    public int Aciertos => Respuestas.Count(r => r.Correcta);
    public int Lecturas => Respuestas.Select(r => r.Item.Lectura).Distinct().Count();
    public decimal Porcentaje => Respuestas.Length == 0 ? 0 : 100m * Aciertos / Respuestas.Length;
}

public sealed record Evidencia(CriteriosPiloto Criterios, Observacion[] Perfil, Muestra[] Practica);

public sealed record CriteriosPiloto(int MinimoItems = 5, int MinimoLecturas = 2,
    int UmbralMantener = 60, int UmbralAvanzar = 80)
{
    public void Validar()
    {
        if (MinimoItems < 1 || MinimoLecturas < 1 || UmbralMantener < 0 ||
            UmbralMantener >= UmbralAvanzar || UmbralAvanzar > 100)
            throw new ArgumentException("Revisa los mínimos de evidencia y los umbrales de adaptación.");
    }

    public bool Suficiente(Muestra muestra) =>
        muestra.Respuestas.Length >= MinimoItems && muestra.Lecturas >= MinimoLecturas;

    public bool Cumplido(Muestra muestra) => Suficiente(muestra) && muestra.Porcentaje >= UmbralAvanzar;
}

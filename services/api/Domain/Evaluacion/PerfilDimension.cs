using Archivo.Domain.Contenido;

namespace Archivo.Domain.Evaluacion;

/// <summary>Observaciones del diagnóstico inicial, sin clasificar al estudiante por un único acierto.</summary>
public sealed class PerfilDimension
{
    private const int MinimoSinAyuda = 2;

    public Guid SesionId { get; init; }
    public required Nivel Nivel { get; init; }
    public int Respondidos { get; private set; }
    public int Aciertos { get; private set; }
    public int ConAyuda { get; private set; }
    public int AciertosSinAyuda { get; private set; }
    public int Reintentos { get; private set; }
    public int AciertosEnReintento { get; private set; }
    public bool FaltaEvidencia { get; private set; } = true;

    internal void Registrar(Respuesta respuesta)
    {
        if (respuesta.Intento > 1)
        {
            Reintentos++;
            if (respuesta.Correcta)
                AciertosEnReintento++;
            return;
        }

        Respondidos++;
        if (respuesta.UsoAyuda)
            ConAyuda++;
        if (respuesta.Correcta)
        {
            Aciertos++;
            if (!respuesta.UsoAyuda)
                AciertosSinAyuda++;
        }
        FaltaEvidencia = Respondidos - ConAyuda < MinimoSinAyuda;
    }
}

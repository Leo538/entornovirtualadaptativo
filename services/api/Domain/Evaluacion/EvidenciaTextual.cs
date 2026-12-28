namespace Archivo.Domain.Evaluacion;

public enum Tarea { Normal, Guiada, Transferencia }

public static class EvidenciaTextual
{
    public const string Pista = "Busca dónde comienza el experimento. Distingue el instrumento que separa la luz del que reúne los colores.";

    public static int[] Opciones(Tarea tarea) => tarea switch
    {
        Tarea.Guiada => [1, 3, 4],
        _ => []
    };

    public static (bool Valida, string Comentario) Evaluar(Tarea tarea, int[] seleccion)
    {
        var opciones = Opciones(tarea);
        if (seleccion.Except(opciones).Any() || (opciones.Length > 0 && seleccion.Length == 0))
            throw new RespuestaInvalida("Selecciona evidencia entre los fragmentos de esta tarea.");
        if (tarea == Tarea.Guiada)
            return seleccion.SequenceEqual([1])
                ? (true, "La primera frase identifica el instrumento y la acción. ")
                : (false, "Solo el primer fragmento explica cómo separar la luz. Los otros describen mezclas. ");
        return (true, "");
    }
}

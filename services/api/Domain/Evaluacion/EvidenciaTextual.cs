namespace Archivo.Domain.Evaluacion;

public enum Tarea { Normal, Guiada, Transferencia, Dato, Relacion, Conclusion }

public static class EvidenciaTextual
{
    public const string Pista = "Busca dónde comienza el experimento. Distingue el instrumento que separa la luz del que reúne los colores.";

    public static int[] Opciones(Tarea tarea) => tarea switch
    {
        Tarea.Guiada => [1, 3, 4],
        Tarea.Conclusion => [1, 2, 3, 4],
        _ => []
    };

    public static (bool Valida, string Comentario) Evaluar(Tarea tarea, int[] seleccion)
    {
        var opciones = Opciones(tarea);
        if (seleccion.Except(opciones).Any() || (opciones.Length > 0 && seleccion.Length == 0))
            throw new RespuestaInvalida("Selecciona evidencia entre los fragmentos de esta tarea.");
        if (tarea == Tarea.Conclusion)
        {
            if (seleccion.Length != 2 || seleccion[0] > 2 || seleccion[1] < 3)
                throw new RespuestaInvalida("Elige un fragmento de A y otro de B.");
            return seleccion.SequenceEqual([2, 4])
                ? (true, "Las dos evidencias son pertinentes. ")
                : (false, "Revisa qué pasajes describen el juego y el impacto del granizo. ");
        }
        if (tarea == Tarea.Guiada)
            return seleccion.SequenceEqual([1])
                ? (true, "La primera frase identifica el instrumento y la acción. ")
                : (false, "Solo el primer fragmento explica cómo separar la luz. Los otros describen mezclas. ");
        return (true, "");
    }
}

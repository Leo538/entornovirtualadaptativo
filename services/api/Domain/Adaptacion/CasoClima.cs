using Archivo.Domain.Contenido;

namespace Archivo.Domain.Adaptacion;

public static class CasoClima
{
    public const int Id = 1001;
    public const string Consigna = "¿Cómo cambia la experiencia del clima entre las dos fuentes?";

    public static Lectura Crear(Lectura a, Lectura b) => new()
    {
        OrigenId = Id, Version = $"clima-v1-{a.Version}-{b.Version}",
        Titulo = "Entre la lluvia y el granizo", Tipo = "Expediente", Tipologia = "Narrativo y argumentativo",
        Parrafos = [
            $"A · {a.Titulo} — {a.Parrafos[2]}",
            $"A · {a.Titulo} — {a.Parrafos[4]}",
            $"B · {b.Titulo} — {b.Parrafos[0].Split('.')[0]}.",
            $"B · {b.Titulo} — {b.Parrafos[2]}"
        ],
        Referencia = $"A · {a.Referencia}\nB · {b.Referencia}",
        Preguntas = [
            CrearPregunta(1, Nivel.Literal, "En A, ¿con qué juegan los niños en las cunetas?",
                ["Guadúas", "Barquichuelos de papel", "Piedras de granizo"], "B",
                "En Florecían, los niños aprovechan la lluvia para hacer navegar barcos de papel."),
            CrearPregunta(2, Nivel.Inferencial, "Relaciona el juego de A y los golpes contra los vidrios de B. ¿Qué se infiere?",
                ["El agua provoca experiencias distintas según cómo cae.", "Los hechos ocurren en la misma calle.", "Los niños de A temen la lluvia."],
                "A", "El juego sugiere alegría en A y los golpes revelan la intensidad del granizo en B."),
            CrearPregunta(3, Nivel.Critico, "Elige la conclusión mejor respaldada y marca un fragmento de cada fuente que la demuestre.",
                ["Ambos autores presentan el mal tiempo como un peligro constante.", "La tormenta se produjo a las seis en ambos lugares.",
                 "A destaca el disfrute de la lluvia y B la fuerza con que impacta el granizo."],
                "C", "El juego bajo la lluvia y el granizo golpeando el vidrio permiten sostener el contraste.")
        ]
    };

    private static Pregunta CrearPregunta(int id, Nivel nivel, string consigna, string[] opciones,
        string clave, string explicacion) => new()
    {
        OrigenId = id, Nivel = nivel, Consigna = consigna, Clave = clave, Justificacion = explicacion,
        Opciones = opciones.Select((texto, i) => new Opcion
        {
            Codigo = ((char)('A' + i)).ToString(), Texto = $"{(char)('A' + i)}) {texto}"
        }).ToList()
    };
}

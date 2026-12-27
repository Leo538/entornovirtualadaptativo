using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;
using Archivo.Domain.Contenido;

namespace Archivo.Application;

public sealed class ImportarOtavalo(IContenidos contenidos)
{
    public const int OrigenId = 20;

    public async Task<string> Ejecutar(Stream archivo, CancellationToken ct)
    {
        var lectura = Leer(archivo);
        var insertada = await contenidos.Importar(lectura, ct);
        var estado = insertada ? "Importada" : "Ya existe";
        return $"{estado} · {lectura.Titulo} · {lectura.Preguntas.Count} preguntas · {lectura.Version}";
    }

    public static Lectura Leer(Stream archivo)
    {
        using var documento = JsonDocument.Parse(archivo);
        var origen = documento.RootElement.GetProperty("readings").EnumerateArray()
            .Single(e => e.GetProperty("id").ToString() == OrigenId.ToString());
        var datos = origen.Deserialize<Ficha>(JsonSerializerOptions.Web)
            ?? throw new InvalidDataException("Lectura 20 ausente.");
        if (datos.Title != "Otavalo, una joya para visitar" || string.IsNullOrWhiteSpace(datos.Typology)
            || datos.Text is not { Length: >= 2 } || datos.Text.Any(string.IsNullOrWhiteSpace)
            || !datos.Text[^1].StartsWith("Referencia:", StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException("Revisa el título, los párrafos y la referencia de la lectura 20.");

        var preguntas = datos.Actividades.Select(Convertir).ToList();
        if (preguntas.Count != 12 || preguntas.Select(p => p.OrigenId).Distinct().Count() != 12
            || Enum.GetValues<Nivel>().Any(n => preguntas.Count(p => p.Nivel == n) != 4))
            throw new InvalidDataException("Se esperan 12 preguntas únicas y cuatro por nivel.");

        // La versión solo depende del contenido de esta lectura y su banco, sin el resto del catálogo.
        var version = Convert.ToHexStringLower(SHA256.HashData(JsonSerializer.SerializeToUtf8Bytes(datos)));
        return new Lectura
        {
            OrigenId = OrigenId, Version = version, Titulo = datos.Title, Tipo = datos.Type,
            Tipologia = datos.Typology, Parrafos = datos.Text[..^1], Referencia = datos.Text[^1],
            Preguntas = preguntas
        };
    }

    private static Pregunta Convertir(Actividad entrada)
    {
        if (!int.TryParse(entrada.Id, out var id) || id < 1 || string.IsNullOrWhiteSpace(entrada.Question)
            || string.IsNullOrWhiteSpace(entrada.Justification) || entrada.Answers is not { Length: 4 })
            throw new InvalidDataException($"Pregunta incompleta: {entrada.Id}.");

        var opciones = entrada.Answers.Select((texto, indice) =>
        {
            var codigo = ((char)('A' + indice)).ToString();
            if (string.IsNullOrWhiteSpace(texto) || !texto.StartsWith(codigo + ")", StringComparison.Ordinal))
                throw new InvalidDataException($"Opción {codigo} inválida en la pregunta {id}.");
            return new Opcion { Codigo = codigo, Texto = texto };
        }).ToList();
        if (!opciones.Any(o => o.Codigo == entrada.Correcta))
            throw new InvalidDataException($"Clave inválida en la pregunta {id}.");

        return new Pregunta
        {
            OrigenId = id, Consigna = entrada.Question, Justificacion = entrada.Justification,
            Clave = entrada.Correcta, Opciones = opciones,
            Nivel = entrada.Nivel switch
            {
                "Literal" => Nivel.Literal,
                "Inferencial" => Nivel.Inferencial,
                "Critico" or "Crítico" => Nivel.Critico,
                _ => throw new InvalidDataException($"Nivel desconocido en la pregunta {id}.")
            }
        };
    }

    private sealed record Ficha(string Title, string Typology, string Type, string[] Text,
        [property: JsonPropertyName("activites")] Actividad[] Actividades);

    private sealed record Actividad(
        [property: JsonPropertyName("question_id")] string Id,
        [property: JsonPropertyName("comprehension_level")] string Nivel,
        string Question, string[] Answers,
        [property: JsonPropertyName("correct_answer")] string Correcta, string Justification);
}

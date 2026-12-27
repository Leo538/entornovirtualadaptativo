using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;

namespace Archivo.Application;

public interface IContenidos
{
    Task<Lectura?> Buscar(int origenId, CancellationToken ct);
    Task<bool> Importar(Lectura lectura, CancellationToken ct);
}

public interface ISesiones
{
    Task<Sesion?> Buscar(string estudiante, Guid id, CancellationToken ct);
    Task<Sesion?> Activa(string estudiante, int lecturaId, CancellationToken ct);
    Task<Sesion?> Diagnostico(string estudiante, CancellationToken ct);
    Task<Sesion> ObtenerOCrear(string estudiante, Lectura lectura, TipoSesion tipo, CancellationToken ct);
    Task<Respuesta?> Responder(string estudiante, Guid id, EnvioDto envio, CancellationToken ct);
}

public sealed record LecturaDto(int Id, string Version, string Titulo, string Tipologia,
    string[] Parrafos, string Referencia)
{
    public static LecturaDto De(Lectura l) =>
        new(l.OrigenId, l.Version, l.Titulo, l.Tipologia, l.Parrafos, l.Referencia);
}

public sealed record OpcionDto(string Codigo, string Texto);
public sealed record PreguntaDto(int Id, int Orden, string Nivel, string Consigna, OpcionDto[] Opciones);
public sealed record EnvioDto(Guid EnvioId, int PreguntaId, string Codigo);
public sealed record ResultadoDto(Guid EnvioId, int PreguntaId, string Codigo, bool Correcta, string Justificacion)
{
    public static ResultadoDto De(int origenId, Respuesta r) =>
        new(r.EnvioId, origenId, r.Codigo, r.Correcta, r.Justificacion);
}

public sealed record SesionDto(Guid Id, LecturaDto Lectura, PreguntaDto[] Pendientes, ResultadoDto[] Respuestas,
    string Tipo)
{
    public static SesionDto De(Sesion sesion)
    {
        var ordenadas = sesion.Asignaciones.OrderBy(a => a.Orden).ToArray();
        var pendientes = ordenadas.Where(a => a.Respuesta == null).Select(a =>
        {
            var p = a.Pregunta;
            var nivel = p.Nivel == Nivel.Critico ? "Crítico" : p.Nivel.ToString();
            return new PreguntaDto(p.OrigenId, a.Orden, nivel, p.Consigna,
                p.Opciones.OrderBy(o => o.Codigo).Select(o => new OpcionDto(o.Codigo, o.Texto)).ToArray());
        });
        var respuestas = ordenadas.Where(a => a.Respuesta != null)
            .Select(a => ResultadoDto.De(a.Pregunta.OrigenId, a.Respuesta!));
        return new(sesion.Id, LecturaDto.De(sesion.Lectura), pendientes.ToArray(), respuestas.ToArray(), sesion.Tipo.ToString());
    }
}

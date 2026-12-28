using System.Text.Json;
using System.Text.Json.Serialization;
using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;
using Microsoft.EntityFrameworkCore;

namespace Archivo.Infrastructure;

public sealed class ArchivoDb(DbContextOptions<ArchivoDb> options) : DbContext(options)
{
    private static readonly JsonSerializerOptions JsonEvidencia = new(JsonSerializerDefaults.Web)
    {
        Converters = { new JsonStringEnumConverter() }
    };

    public DbSet<Decision> Decisiones => Set<Decision>();
    public DbSet<Lectura> Lecturas => Set<Lectura>();
    public DbSet<Sesion> Sesiones => Set<Sesion>();
    public DbSet<Respuesta> Respuestas => Set<Respuesta>();

    protected override void OnModelCreating(ModelBuilder model)
    {
        var lectura = model.Entity<Lectura>();
        lectura.ToTable("lecturas");
        lectura.HasIndex(l => new { l.OrigenId, l.Version }).IsUnique();
        lectura.HasMany(l => l.Preguntas).WithOne().HasForeignKey(p => p.LecturaId);

        var pregunta = model.Entity<Pregunta>();
        pregunta.ToTable("preguntas");
        pregunta.HasIndex(p => new { p.LecturaId, p.OrigenId }).IsUnique();
        pregunta.Property(p => p.Nivel).HasConversion<string>();
        pregunta.HasMany(p => p.Opciones).WithOne().HasForeignKey(o => o.PreguntaId);
        model.Entity<Opcion>().ToTable("opciones").HasKey(o => new { o.PreguntaId, o.Codigo });

        var sesion = model.Entity<Sesion>();
        sesion.ToTable("sesiones");
        sesion.Property(s => s.Tipo).HasConversion<string>().HasDefaultValue(TipoSesion.Practica);
        sesion.HasIndex(s => new { s.EstudianteId, s.LecturaId }).IsUnique()
            .HasFilter("\"Tipo\" = 'Practica'");
        sesion.HasIndex(s => s.EstudianteId).IsUnique()
            .HasFilter("\"Tipo\" = 'Diagnostico'");
        sesion.HasOne(s => s.Lectura).WithMany().HasForeignKey(s => s.LecturaId).OnDelete(DeleteBehavior.Restrict);
        sesion.HasMany(s => s.Asignaciones).WithOne().HasForeignKey(a => a.SesionId);

        sesion.HasMany(s => s.Perfil).WithOne().HasForeignKey(d => d.SesionId);
        var dimension = model.Entity<PerfilDimension>();
        dimension.ToTable("perfil_lector");
        dimension.HasKey(d => new { d.SesionId, d.Nivel });
        dimension.Property(d => d.Nivel).HasConversion<string>();

        var decision = model.Entity<Decision>();
        decision.ToTable("decisiones_adaptativas");
        decision.Property(d => d.Habilidad).HasConversion<string>();
        decision.Property(d => d.Regla).HasConversion<string>();
        decision.Property(d => d.Evidencia).HasColumnType("jsonb").HasConversion(
            e => JsonSerializer.Serialize(e, JsonEvidencia),
            json => JsonSerializer.Deserialize<Evidencia>(json, JsonEvidencia)!);
        decision.HasOne<Sesion>().WithMany().HasForeignKey(d => d.DiagnosticoId).OnDelete(DeleteBehavior.Restrict);
        decision.HasOne(d => d.Practica).WithOne().HasForeignKey<Decision>(d => d.SesionId)
            .OnDelete(DeleteBehavior.Restrict);
        decision.HasIndex(d => d.DiagnosticoId).IsUnique().HasFilter("\"Vigente\"");

        var asignacion = model.Entity<Asignacion>();
        asignacion.ToTable("asignaciones");
        asignacion.HasKey(a => new { a.SesionId, a.PreguntaId });
        asignacion.HasIndex(a => new { a.SesionId, a.Orden }).IsUnique();
        asignacion.HasOne(a => a.Pregunta).WithMany().HasForeignKey(a => a.PreguntaId).OnDelete(DeleteBehavior.Restrict);
        asignacion.HasMany(a => a.Intentos).WithOne()
            .HasForeignKey(r => new { r.SesionId, r.PreguntaId });

        var respuesta = model.Entity<Respuesta>();
        respuesta.ToTable("respuestas");
        respuesta.HasKey(r => new { r.SesionId, r.PreguntaId, r.Intento });
        respuesta.HasIndex(r => new { r.SesionId, r.EnvioId }).IsUnique();
        respuesta.HasOne<Opcion>().WithMany().HasForeignKey(r => new { r.PreguntaId, r.Codigo })
            .OnDelete(DeleteBehavior.Restrict);
    }
}

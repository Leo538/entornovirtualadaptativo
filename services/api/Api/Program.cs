using Archivo.Application.Adaptacion;
using Archivo.Domain.Adaptacion;
using Archivo.Api;
using Archivo.Application;
using Archivo.Infrastructure;
using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.EntityFrameworkCore;

var comando = args.FirstOrDefault() is "migrar" or "importar" ? args[0] : null;
var builder = WebApplication.CreateBuilder(comando == null ? args : []);
var servicios = builder.Services;

servicios.AddDbContext<ArchivoDb>(opciones =>
    opciones.UseNpgsql(builder.Configuration.GetConnectionString("Archivo")));
var criterios = builder.Configuration.GetSection("Adaptacion").Get<CriteriosPiloto>() ?? new();
servicios.AddSingleton(new MotorRecomendacion(criterios));
servicios.AddSingleton(CatalogoPracticas.Piloto);
servicios.AddScoped<AsignarPractica>();
servicios.AddScoped<Recomendaciones>();
servicios.AddScoped<IRecomendaciones>(p => p.GetRequiredService<Recomendaciones>());
servicios.AddScoped<Repositorio>();
servicios.AddScoped<IContenidos>(p => p.GetRequiredService<Repositorio>());
servicios.AddScoped<ISesiones>(p => p.GetRequiredService<Repositorio>());
servicios.AddScoped<Recorrido>();
servicios.AddScoped<ImportarCatalogo>();
servicios.AddOpenApi();
servicios.AddAuthentication(BearerTokenDefaults.AuthenticationScheme)
    .AddBearerToken(o => o.BearerTokenExpiration = TimeSpan.FromHours(8));
servicios.AddAuthorization();
if (builder.Environment.IsDevelopment())
    servicios.AddSingleton<CuentasDesarrollo>();

var app = builder.Build();
if (comando != null)
{
    await using var scope = app.Services.CreateAsyncScope();
    var proveedor = scope.ServiceProvider;
    if (comando == "migrar")
    {
        await proveedor.GetRequiredService<ArchivoDb>().Database.MigrateAsync();
        Console.WriteLine("Migraciones aplicadas.");
    }
    else
    {
        if (args.Length != 2)
            throw new ArgumentException("Uso: importar <ruta del catálogo JSON>");
        await using var archivo = File.OpenRead(args[1]);
        Console.WriteLine(await proveedor.GetRequiredService<ImportarCatalogo>()
            .Ejecutar(archivo, proveedor.GetRequiredService<CatalogoPracticas>().Origenes, CancellationToken.None));
    }
    return;
}

app.UseAuthentication();
app.UseAuthorization();
if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
    app.MapPost("/api/acceso", (Credenciales datos, CuentasDesarrollo cuentas) => cuentas.Ingresar(datos))
        .Produces<AccessTokenResponse>().Produces(401);
}
app.MapGet("/salud", () => Results.Ok());
app.MapGroup("/api").RequireAuthorization().MapearRecorrido();
app.Run();

public partial class Program;

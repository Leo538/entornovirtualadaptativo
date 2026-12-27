using System.Security.Claims;
using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.AspNetCore.Identity;

namespace Archivo.Api;

public sealed record Credenciales(string Usuario, string Clave);

/// <summary>Exclusivo del entorno Development. Los secretos se reciben por configuración local.</summary>
public sealed class CuentasDesarrollo
{
    private readonly PasswordHasher<string> _hasher = new();
    private readonly Dictionary<string, string> _cuentas = [];

    public CuentasDesarrollo(IConfiguration configuracion)
    {
        foreach (var usuario in new[] { "alumno10", "alumno11" })
        {
            var clave = configuracion[$"Desarrollo:{usuario}"];
            if (!string.IsNullOrWhiteSpace(clave))
                _cuentas[usuario] = _hasher.HashPassword(usuario, clave);
        }
    }

    public IResult Ingresar(Credenciales datos)
    {
        if (string.IsNullOrWhiteSpace(datos.Usuario) || string.IsNullOrEmpty(datos.Clave))
            return Results.Unauthorized();
        var usuario = datos.Usuario.Trim().ToLowerInvariant();
        if (usuario.EndsWith("@test.com", StringComparison.Ordinal))
            usuario = usuario[..^"@test.com".Length];
        if (!_cuentas.TryGetValue(usuario, out var hash) ||
            _hasher.VerifyHashedPassword(usuario, hash, datos.Clave) == PasswordVerificationResult.Failed)
            return Results.Unauthorized();

        var identidad = new ClaimsIdentity([new Claim(ClaimTypes.NameIdentifier, usuario)],
            BearerTokenDefaults.AuthenticationScheme);
        return Results.SignIn(new ClaimsPrincipal(identidad), authenticationScheme: identidad.AuthenticationType);
    }
}

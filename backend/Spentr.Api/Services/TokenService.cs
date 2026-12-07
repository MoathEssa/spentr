using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.IdentityModel.Tokens;
using Spentr.Api.Models;

namespace Spentr.Api.Services;

/// <summary>Settings for the signed access tokens (section "Jwt").</summary>
public class JwtOptions
{
    public string Issuer { get; set; } = "spentr-api";
    public string Audience { get; set; } = "spentr-app";

    /// <summary>
    /// Signing key, at least 32 characters. Never committed: set it with
    /// user-secrets or the Jwt__Key environment variable.
    /// </summary>
    public string Key { get; set; } = "";

    public int LifetimeDays { get; set; } = 30;

    public SymmetricSecurityKey SigningKey() => new(Encoding.UTF8.GetBytes(Key));
}

public class TokenService(JwtOptions options, TimeProvider clock)
{
    public AuthResponse Issue(User user)
    {
        var now = clock.GetUtcNow();
        var expires = now.AddDays(options.LifetimeDays);
        var token = new JwtSecurityToken(
            issuer: options.Issuer,
            audience: options.Audience,
            claims:
            [
                new Claim(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
                new Claim(JwtRegisteredClaimNames.Email, user.Email),
            ],
            notBefore: now.UtcDateTime,
            expires: expires.UtcDateTime,
            signingCredentials: new SigningCredentials(options.SigningKey(), SecurityAlgorithms.HmacSha256));
        return new AuthResponse(
            new JwtSecurityTokenHandler().WriteToken(token),
            expires.ToUnixTimeMilliseconds(),
            new UserDto(user.Id, user.Email));
    }
}

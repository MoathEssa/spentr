using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Spentr.Api.Data;
using Spentr.Api.Models;

namespace Spentr.Api.Tests;

/// <summary>
/// Runs the real API in memory. SQL Server is swapped for an in-memory SQLite
/// database, so the tests need no database server.
/// </summary>
public class SpentrApiFactory : WebApplicationFactory<Program>
{
    private readonly SqliteConnection _connection = new("DataSource=:memory:");

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseSetting("Jwt:Key", "test-signing-key-that-is-long-enough-1234567890");
        builder.UseSetting("RateLimit:AuthPerMinute", "1000");
        builder.ConfigureServices(services =>
        {
            services.RemoveAll<DbContextOptions<SpentrDbContext>>();
            services.RemoveAll(typeof(IDbContextOptionsConfiguration<SpentrDbContext>));
            _connection.Open();
            services.AddDbContext<SpentrDbContext>(options => options.UseSqlite(_connection));
        });
    }

    protected override void Dispose(bool disposing)
    {
        base.Dispose(disposing);
        if (disposing) _connection.Dispose();
    }

    /// <summary>Registers a fresh account and returns a client that sends its token.</summary>
    public async Task<(HttpClient Client, AuthResponse Auth)> SignedInClient(string? email = null)
    {
        var client = CreateClient();
        var response = await client.PostAsJsonAsync("/api/auth/register",
            new RegisterRequest(email ?? $"user{Guid.NewGuid():N}@example.com", "password123"));
        response.EnsureSuccessStatusCode();
        var auth = (await response.Content.ReadFromJsonAsync<AuthResponse>())!;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.Token);
        return (client, auth);
    }
}

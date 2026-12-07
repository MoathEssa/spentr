using System.Net;
using System.Net.Http.Json;
using Microsoft.AspNetCore.Mvc;
using Spentr.Api.Models;

namespace Spentr.Api.Tests;

public class AuthTests(SpentrApiFactory factory) : IClassFixture<SpentrApiFactory>
{
    [Fact]
    public async Task Register_returns_a_token_that_opens_protected_endpoints()
    {
        var (client, auth) = await factory.SignedInClient("New.User@Example.com");

        Assert.False(string.IsNullOrEmpty(auth.Token));
        Assert.Equal("new.user@example.com", auth.User.Email);
        var me = await client.GetFromJsonAsync<UserDto>("/api/auth/me");
        Assert.Equal(auth.User.Id, me!.Id);
    }

    [Fact]
    public async Task Register_rejects_a_duplicate_email_in_any_letter_case()
    {
        await factory.SignedInClient("taken@example.com");

        var response = await factory.CreateClient().PostAsJsonAsync("/api/auth/register",
            new RegisterRequest("TAKEN@example.com", "password123"));

        Assert.Equal(HttpStatusCode.Conflict, response.StatusCode);
    }

    [Fact]
    public async Task Register_rejects_an_invalid_email_and_a_short_password()
    {
        var response = await factory.CreateClient().PostAsJsonAsync("/api/auth/register",
            new RegisterRequest("not-an-email", "short"));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var problem = await response.Content.ReadFromJsonAsync<ValidationProblemDetails>();
        Assert.Contains("email", problem!.Errors.Keys);
        Assert.Contains("password", problem.Errors.Keys);
    }

    [Fact]
    public async Task Login_accepts_the_right_password_and_rejects_the_wrong_one()
    {
        await factory.SignedInClient("login@example.com");
        var client = factory.CreateClient();

        var ok = await client.PostAsJsonAsync("/api/auth/login",
            new LoginRequest(" Login@Example.com ", "password123"));
        var wrong = await client.PostAsJsonAsync("/api/auth/login",
            new LoginRequest("login@example.com", "wrong-password"));
        var unknown = await client.PostAsJsonAsync("/api/auth/login",
            new LoginRequest("nobody@example.com", "password123"));

        Assert.Equal(HttpStatusCode.OK, ok.StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, wrong.StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, unknown.StatusCode);
    }

    [Fact]
    public async Task Protected_endpoints_need_a_valid_token()
    {
        var client = factory.CreateClient();

        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync("/api/shifts")).StatusCode);
        client.DefaultRequestHeaders.Authorization = new("Bearer", "not-a-real-token");
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync("/api/settings")).StatusCode);
    }

    [Fact]
    public async Task Health_reports_the_database_is_reachable()
    {
        var response = await factory.CreateClient().GetAsync("/api/health");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }
}

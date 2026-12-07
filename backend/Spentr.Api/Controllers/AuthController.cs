using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Spentr.Api.Data;
using Spentr.Api.Models;
using Spentr.Api.Services;

namespace Spentr.Api.Controllers;

[Route("api/auth")]
[EnableRateLimiting("auth")]
public class AuthController(
    SpentrDbContext db,
    IPasswordHasher<User> hasher,
    TokenService tokens,
    TimeProvider clock) : ApiControllerBase
{
    /// <summary>Creates an account and signs it in.</summary>
    [HttpPost("register")]
    [AllowAnonymous]
    public async Task<ActionResult<AuthResponse>> Register(RegisterRequest request)
    {
        var email = ShiftRules.NormalizeEmail(request.Email);
        var errors = ShiftRules.ValidateCredentials(email, request.Password);
        if (errors.Count > 0) return Invalid(errors);

        if (await db.Users.AnyAsync(u => u.Email == email))
        {
            return Problem(
                title: "An account with this email already exists.",
                statusCode: StatusCodes.Status409Conflict);
        }

        var user = new User
        {
            Id = Guid.NewGuid(),
            Email = email,
            CreatedAt = clock.GetUtcNow().UtcDateTime,
        };
        user.PasswordHash = hasher.HashPassword(user, request.Password);
        db.Users.Add(user);
        try
        {
            await db.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            // Two registrations with the same email at the same moment.
            return Problem(
                title: "An account with this email already exists.",
                statusCode: StatusCodes.Status409Conflict);
        }
        return Ok(tokens.Issue(user));
    }

    /// <summary>Signs in with email and password.</summary>
    [HttpPost("login")]
    [AllowAnonymous]
    public async Task<ActionResult<AuthResponse>> Login(LoginRequest request)
    {
        var email = ShiftRules.NormalizeEmail(request.Email);
        var user = await db.Users.SingleOrDefaultAsync(u => u.Email == email);
        var result = user == null || string.IsNullOrEmpty(request.Password)
            ? PasswordVerificationResult.Failed
            : hasher.VerifyHashedPassword(user, user.PasswordHash, request.Password);
        if (result == PasswordVerificationResult.Failed)
        {
            // Same answer for an unknown email and a wrong password.
            return Problem(
                title: "Email or password is incorrect.",
                statusCode: StatusCodes.Status401Unauthorized);
        }
        if (result == PasswordVerificationResult.SuccessRehashNeeded)
        {
            user!.PasswordHash = hasher.HashPassword(user, request.Password);
            await db.SaveChangesAsync();
        }
        return Ok(tokens.Issue(user!));
    }

    /// <summary>The signed-in account; used by the app to check a saved token.</summary>
    [HttpGet("me")]
    [Authorize]
    public async Task<ActionResult<UserDto>> Me()
    {
        var user = await db.Users.FindAsync(CurrentUserId);
        if (user == null) return Unauthorized();
        return new UserDto(user.Id, user.Email);
    }
}

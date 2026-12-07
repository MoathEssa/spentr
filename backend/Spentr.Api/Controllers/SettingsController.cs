using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Spentr.Api.Data;
using Spentr.Api.Models;

namespace Spentr.Api.Controllers;

/// <summary>The account's hourly rate and currency.</summary>
[Route("api/settings")]
[Authorize]
public class SettingsController(SpentrDbContext db) : ApiControllerBase
{
    [HttpGet]
    public async Task<ActionResult<SettingsDto>> Get()
    {
        var user = await db.Users.FindAsync(CurrentUserId);
        if (user == null) return Unauthorized();
        return ToDto(user);
    }

    /// <summary>
    /// Saves the settings if this change is newer than the stored one, and
    /// returns whichever version won so the app can adopt it.
    /// </summary>
    [HttpPut]
    public async Task<ActionResult<SettingsDto>> Put(SettingsDto settings)
    {
        var errors = ShiftRules.ValidateSettings(settings);
        if (errors.Count > 0) return Invalid(errors);

        var user = await db.Users.FindAsync(CurrentUserId);
        if (user == null) return Unauthorized();
        if (settings.UpdatedAt > user.SettingsUpdatedAt)
        {
            user.HourlyRate = settings.HourlyRate;
            user.CurrencyCode = settings.CurrencyCode;
            user.SettingsUpdatedAt = settings.UpdatedAt;
            await db.SaveChangesAsync();
        }
        return ToDto(user);
    }

    private static SettingsDto ToDto(User user) =>
        new(user.HourlyRate, user.CurrencyCode, user.SettingsUpdatedAt);
}

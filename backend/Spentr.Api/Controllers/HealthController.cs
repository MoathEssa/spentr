using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Spentr.Api.Data;

namespace Spentr.Api.Controllers;

/// <summary>Lets the app (and the demo) check that the API and its database are reachable.</summary>
[Route("api/health")]
[AllowAnonymous]
public class HealthController(SpentrDbContext db) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get()
    {
        var databaseUp = await db.Database.CanConnectAsync();
        return databaseUp
            ? Ok(new { status = "ok" })
            : StatusCode(StatusCodes.Status503ServiceUnavailable, new { status = "database unavailable" });
    }
}

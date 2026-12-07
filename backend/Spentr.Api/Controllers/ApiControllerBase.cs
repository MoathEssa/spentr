using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using Microsoft.AspNetCore.Mvc;

namespace Spentr.Api.Controllers;

[ApiController]
public abstract class ApiControllerBase : ControllerBase
{
    /// <summary>The signed-in user's id from the token's "sub" claim.</summary>
    protected Guid CurrentUserId
    {
        get
        {
            var sub = User.FindFirstValue(JwtRegisteredClaimNames.Sub)
                ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
            return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
        }
    }

    /// <summary>400 with field errors in the standard problem-details shape.</summary>
    protected ActionResult Invalid(Dictionary<string, string[]> errors) =>
        ValidationProblem(new ValidationProblemDetails(errors));
}

using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Spentr.Api.Data;
using Spentr.Api.Models;

namespace Spentr.Api.Controllers;

/// <summary>
/// Shift sync. The app pushes each changed shift with PUT (create, edit or
/// delete) and pulls everything stored since its last cursor with GET.
/// </summary>
[Route("api/shifts")]
[Authorize]
public class ShiftsController(SpentrDbContext db, TimeProvider clock) : ApiControllerBase
{
    private const int PageSize = 500;

    /// <summary>Shifts stored after <paramref name="since"/>, deleted ones included.</summary>
    [HttpGet]
    public async Task<ActionResult<ShiftChangesResponse>> Changes([FromQuery] long since = 0)
    {
        var userId = CurrentUserId;
        var rows = await db.Shifts
            .Where(s => s.UserId == userId && s.ServerModifiedAt > since)
            .OrderBy(s => s.ServerModifiedAt)
            .Take(PageSize)
            .ToListAsync();
        var cursor = rows.Count == 0 ? since : rows[^1].ServerModifiedAt;
        return new ShiftChangesResponse(rows.Select(ToDto).ToList(), cursor);
    }

    /// <summary>
    /// Creates or updates one shift. The id comes from the app, so a retry is
    /// safe. If the stored copy was changed more recently, it is kept and
    /// returned instead (newer change wins).
    /// </summary>
    [HttpPut("{id:guid}")]
    public async Task<ActionResult<ShiftDto>> Put(Guid id, ShiftDto shift)
    {
        if (shift.Id != id)
        {
            return Invalid(new() { ["id"] = ["The id in the body must match the URL."] });
        }
        var errors = ShiftRules.ValidateShift(shift);
        if (errors.Count > 0) return Invalid(errors);

        var userId = CurrentUserId;
        var stored = await db.Shifts.FindAsync(id);
        if (stored != null && stored.UserId != userId)
        {
            return NotFound(); // Never reveal another account's shift.
        }
        if (stored != null && shift.UpdatedAt <= stored.UpdatedAt)
        {
            return ToDto(stored);
        }
        if (stored == null)
        {
            stored = new Shift { Id = id, UserId = userId };
            db.Shifts.Add(stored);
        }
        stored.StartTime = shift.Start;
        stored.EndTime = shift.End;
        stored.DurationMs = shift.DurationMs;
        stored.Note = shift.Note ?? "";
        stored.TagsJson = JsonSerializer.Serialize(shift.Tags ?? []);
        stored.LinksJson = JsonSerializer.Serialize(shift.Links ?? []);
        stored.UpdatedAt = shift.UpdatedAt;
        stored.IsDeleted = shift.IsDeleted;
        stored.ServerModifiedAt = await NextServerTime(userId);
        await db.SaveChangesAsync();
        return ToDto(stored);
    }

    /// <summary>
    /// A strictly increasing server timestamp per account, so two changes
    /// stored in the same millisecond still get different cursors.
    /// </summary>
    private async Task<long> NextServerTime(Guid userId)
    {
        var now = clock.GetUtcNow().ToUnixTimeMilliseconds();
        var latest = await db.Shifts
            .Where(s => s.UserId == userId)
            .MaxAsync(s => (long?)s.ServerModifiedAt) ?? 0;
        return Math.Max(now, latest + 1);
    }

    private static ShiftDto ToDto(Shift s) => new(
        s.Id,
        s.StartTime,
        s.EndTime,
        s.DurationMs,
        s.Note,
        JsonSerializer.Deserialize<List<string>>(s.TagsJson) ?? [],
        JsonSerializer.Deserialize<List<string>>(s.LinksJson) ?? [],
        s.UpdatedAt,
        s.IsDeleted);
}

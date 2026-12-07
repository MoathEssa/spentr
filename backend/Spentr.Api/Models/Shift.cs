namespace Spentr.Api.Models;

/// <summary>
/// One worked shift. The id is created by the app, so sending the same shift
/// twice (for example after a lost response) updates it instead of duplicating it.
/// All times are UTC epoch milliseconds, the same as the app's SQLite table.
/// </summary>
public class Shift
{
    public Guid Id { get; set; }

    public Guid UserId { get; set; }

    public User? User { get; set; }

    public long StartTime { get; set; }

    public long EndTime { get; set; }

    /// <summary>Worked time with pauses removed.</summary>
    public long DurationMs { get; set; }

    public string Note { get; set; } = "";

    /// <summary>Client / project tags as a JSON array.</summary>
    public string TagsJson { get; set; } = "[]";

    /// <summary>Reference links as a JSON array.</summary>
    public string LinksJson { get; set; } = "[]";

    /// <summary>When the user last changed the shift on a device. The newer change wins.</summary>
    public long UpdatedAt { get; set; }

    /// <summary>Soft delete, so a deletion reaches the user's other devices.</summary>
    public bool IsDeleted { get; set; }

    /// <summary>
    /// When the server last stored this row (server clock). Devices ask for
    /// "everything stored after X", so a wrong phone clock cannot hide a change.
    /// </summary>
    public long ServerModifiedAt { get; set; }
}

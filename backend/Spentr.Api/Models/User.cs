namespace Spentr.Api.Models;

/// <summary>A Spentr account. The hourly rate and currency are synced settings.</summary>
public class User
{
    public Guid Id { get; set; }

    /// <summary>Stored trimmed and lower-case, so sign-in ignores letter case.</summary>
    public string Email { get; set; } = "";

    /// <summary>ASP.NET Core Identity password hash (PBKDF2 with a per-user salt).</summary>
    public string PasswordHash { get; set; } = "";

    public decimal HourlyRate { get; set; }

    public string CurrencyCode { get; set; } = "SAR";

    /// <summary>When the app last changed the settings (UTC epoch ms). The newer change wins.</summary>
    public long SettingsUpdatedAt { get; set; }

    public DateTime CreatedAt { get; set; }

    public List<Shift> Shifts { get; set; } = [];
}

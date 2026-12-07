using System.Text.RegularExpressions;

namespace Spentr.Api.Models;

/// <summary>Input rules shared by the controllers. They match the app's own checks.</summary>
public static partial class ShiftRules
{
    public const int MaxNoteLength = 2000;
    public const int MaxItems = 20;
    public const int MaxTagLength = 50;
    public const int MaxLinkLength = 500;
    public const int MinPasswordLength = 8;
    public const int MaxPasswordLength = 128;

    public static readonly string[] Currencies = ["SAR", "USD", "EUR", "GBP", "AED"];

    [GeneratedRegex(@"^[^@\s]+@[^@\s]+\.[^@\s]+$")]
    private static partial Regex EmailPattern();

    public static string NormalizeEmail(string? email) => (email ?? "").Trim().ToLowerInvariant();

    public static Dictionary<string, string[]> ValidateCredentials(string email, string? password)
    {
        var errors = new Dictionary<string, string[]>();
        if (email.Length == 0 || email.Length > 254 || !EmailPattern().IsMatch(email))
        {
            errors["email"] = ["Enter a valid email address."];
        }
        if (string.IsNullOrEmpty(password) || password.Length < MinPasswordLength)
        {
            errors["password"] = [$"Use at least {MinPasswordLength} characters."];
        }
        else if (password.Length > MaxPasswordLength)
        {
            errors["password"] = [$"Use at most {MaxPasswordLength} characters."];
        }
        return errors;
    }

    public static Dictionary<string, string[]> ValidateSettings(SettingsDto settings)
    {
        var errors = new Dictionary<string, string[]>();
        if (settings.HourlyRate <= 0 || settings.HourlyRate > 1_000_000 ||
            decimal.Round(settings.HourlyRate, 2) != settings.HourlyRate)
        {
            errors["hourlyRate"] = ["Hourly rate must be greater than zero, with at most two decimals."];
        }
        if (!Currencies.Contains(settings.CurrencyCode))
        {
            errors["currencyCode"] = ["Choose a supported currency."];
        }
        if (settings.UpdatedAt <= 0)
        {
            errors["updatedAt"] = ["updatedAt is required."];
        }
        return errors;
    }

    public static Dictionary<string, string[]> ValidateShift(ShiftDto shift)
    {
        var errors = new Dictionary<string, string[]>();
        if (shift.End <= shift.Start)
        {
            errors["end"] = ["End must be after start."];
        }
        if (shift.DurationMs < 0 || shift.DurationMs > shift.End - shift.Start)
        {
            errors["durationMs"] = ["Worked duration must fit within the shift."];
        }
        if ((shift.Note ?? "").Length > MaxNoteLength)
        {
            errors["note"] = [$"Notes can be at most {MaxNoteLength} characters."];
        }
        var tags = shift.Tags ?? [];
        if (tags.Count > MaxItems || tags.Any(t => string.IsNullOrWhiteSpace(t) || t.Length > MaxTagLength))
        {
            errors["tags"] = [$"Use at most {MaxItems} tags of up to {MaxTagLength} characters."];
        }
        var links = shift.Links ?? [];
        if (links.Count > MaxItems || links.Any(l => l.Length > MaxLinkLength || !IsValidLink(l)))
        {
            errors["links"] = ["Reference links must be full http/https URLs."];
        }
        if (shift.UpdatedAt <= 0)
        {
            errors["updatedAt"] = ["updatedAt is required."];
        }
        return errors;
    }

    public static bool IsValidLink(string value) =>
        !value.Any(char.IsWhiteSpace) &&
        Uri.TryCreate(value, UriKind.Absolute, out var uri) &&
        (uri.Scheme == Uri.UriSchemeHttp || uri.Scheme == Uri.UriSchemeHttps) &&
        uri.Host.Length > 0;
}

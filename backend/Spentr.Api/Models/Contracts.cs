namespace Spentr.Api.Models;

// Request and response bodies. JSON uses camelCase; times are UTC epoch ms.

public record RegisterRequest(string Email, string Password);

public record LoginRequest(string Email, string Password);

public record UserDto(Guid Id, string Email);

public record AuthResponse(string Token, long ExpiresAt, UserDto User);

public record SettingsDto(decimal HourlyRate, string CurrencyCode, long UpdatedAt);

public record ShiftDto(
    Guid Id,
    long Start,
    long End,
    long DurationMs,
    string Note,
    List<string> Tags,
    List<string> Links,
    long UpdatedAt,
    bool IsDeleted);

/// <summary>Shifts stored after the cursor, plus the cursor to send next time.</summary>
public record ShiftChangesResponse(List<ShiftDto> Shifts, long Cursor);

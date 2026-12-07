using System.Net;
using System.Net.Http.Json;
using Spentr.Api.Models;

namespace Spentr.Api.Tests;

public class SyncTests(SpentrApiFactory factory) : IClassFixture<SpentrApiFactory>
{
    private static readonly long Nine = DateTimeOffset.Parse("2026-12-01T09:00:00Z").ToUnixTimeMilliseconds();
    private const long Hour = 3_600_000;

    private static ShiftDto Shift(Guid id, long updatedAt, string note = "Website redesign", bool deleted = false) =>
        new(id, Nine, Nine + 3 * Hour, (long)(2.5 * Hour), note, ["Acme"],
            ["https://github.com/example/pull/1"], updatedAt, deleted);

    [Fact]
    public async Task A_pushed_shift_is_pulled_back_and_the_cursor_moves_on()
    {
        var (client, _) = await factory.SignedInClient();
        var id = Guid.NewGuid();

        var put = await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 100));
        Assert.Equal(HttpStatusCode.OK, put.StatusCode);

        var first = await client.GetFromJsonAsync<ShiftChangesResponse>("/api/shifts?since=0");
        var saved = Assert.Single(first!.Shifts);
        Assert.Equal(id, saved.Id);
        Assert.Equal(["Acme"], saved.Tags);
        Assert.Equal((long)(2.5 * Hour), saved.DurationMs);

        var next = await client.GetFromJsonAsync<ShiftChangesResponse>($"/api/shifts?since={first.Cursor}");
        Assert.Empty(next!.Shifts);
        Assert.Equal(first.Cursor, next.Cursor);
    }

    [Fact]
    public async Task Sending_the_same_shift_twice_does_not_duplicate_it()
    {
        var (client, _) = await factory.SignedInClient();
        var id = Guid.NewGuid();

        await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 100));
        await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 100));

        var changes = await client.GetFromJsonAsync<ShiftChangesResponse>("/api/shifts?since=0");
        Assert.Single(changes!.Shifts);
    }

    [Fact]
    public async Task The_newer_change_wins_and_an_older_one_is_ignored()
    {
        var (client, _) = await factory.SignedInClient();
        var id = Guid.NewGuid();
        await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 200, "Newer note"));

        var stale = await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 150, "Older note"));
        var kept = await stale.Content.ReadFromJsonAsync<ShiftDto>();
        Assert.Equal("Newer note", kept!.Note);

        var newer = await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 300, "Newest note"));
        Assert.Equal("Newest note", (await newer.Content.ReadFromJsonAsync<ShiftDto>())!.Note);
    }

    [Fact]
    public async Task A_deletion_reaches_other_devices_as_a_deleted_shift()
    {
        var (client, _) = await factory.SignedInClient();
        var id = Guid.NewGuid();
        await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 100));
        var before = await client.GetFromJsonAsync<ShiftChangesResponse>("/api/shifts?since=0");

        await client.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 200, deleted: true));

        var after = await client.GetFromJsonAsync<ShiftChangesResponse>($"/api/shifts?since={before!.Cursor}");
        Assert.True(Assert.Single(after!.Shifts).IsDeleted);
    }

    [Fact]
    public async Task One_account_cannot_read_or_overwrite_another_accounts_shift()
    {
        var (owner, _) = await factory.SignedInClient();
        var (other, _) = await factory.SignedInClient();
        var id = Guid.NewGuid();
        await owner.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 100));

        var overwrite = await other.PutAsJsonAsync($"/api/shifts/{id}", Shift(id, 999, "Hijacked"));
        var otherView = await other.GetFromJsonAsync<ShiftChangesResponse>("/api/shifts?since=0");
        var ownerView = await owner.GetFromJsonAsync<ShiftChangesResponse>("/api/shifts?since=0");

        Assert.Equal(HttpStatusCode.NotFound, overwrite.StatusCode);
        Assert.Empty(otherView!.Shifts);
        Assert.Equal("Website redesign", Assert.Single(ownerView!.Shifts).Note);
    }

    [Fact]
    public async Task Invalid_shifts_are_rejected_with_field_errors()
    {
        var (client, _) = await factory.SignedInClient();
        var id = Guid.NewGuid();
        var bad = Shift(id, 100) with { End = Nine, Links = ["javascript:alert(1)"] };

        var response = await client.PutAsJsonAsync($"/api/shifts/{id}", bad);
        var mismatched = await client.PutAsJsonAsync($"/api/shifts/{Guid.NewGuid()}", Shift(id, 100));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadAsStringAsync();
        Assert.Contains("end", body);
        Assert.Contains("links", body);
        Assert.Equal(HttpStatusCode.BadRequest, mismatched.StatusCode);
    }

    [Fact]
    public async Task Settings_keep_the_newer_change_and_reject_invalid_values()
    {
        var (client, _) = await factory.SignedInClient();

        var initial = await client.GetFromJsonAsync<SettingsDto>("/api/settings");
        Assert.Equal(0, initial!.HourlyRate);

        await client.PutAsJsonAsync("/api/settings", new SettingsDto(75m, "SAR", 200));
        var stale = await client.PutAsJsonAsync("/api/settings", new SettingsDto(50m, "USD", 100));
        Assert.Equal(75m, (await stale.Content.ReadFromJsonAsync<SettingsDto>())!.HourlyRate);

        var invalid = await client.PutAsJsonAsync("/api/settings", new SettingsDto(-5m, "XYZ", 300));
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);

        var final = await client.GetFromJsonAsync<SettingsDto>("/api/settings");
        Assert.Equal(new SettingsDto(75m, "SAR", 200), final);
    }
}

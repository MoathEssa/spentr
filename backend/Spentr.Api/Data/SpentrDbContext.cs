using Microsoft.EntityFrameworkCore;
using Spentr.Api.Models;

namespace Spentr.Api.Data;

public class SpentrDbContext(DbContextOptions<SpentrDbContext> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();

    public DbSet<Shift> Shifts => Set<Shift>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<User>(user =>
        {
            user.HasIndex(u => u.Email).IsUnique();
            user.Property(u => u.Email).HasMaxLength(254).IsRequired();
            user.Property(u => u.PasswordHash).IsRequired();
            user.Property(u => u.HourlyRate).HasPrecision(12, 2);
            user.Property(u => u.CurrencyCode).HasMaxLength(3).IsRequired();
        });

        modelBuilder.Entity<Shift>(shift =>
        {
            shift.HasOne(s => s.User)
                .WithMany(u => u.Shifts)
                .HasForeignKey(s => s.UserId)
                .OnDelete(DeleteBehavior.Cascade);
            shift.HasIndex(s => new { s.UserId, s.ServerModifiedAt });
            shift.Property(s => s.Note).HasMaxLength(ShiftRules.MaxNoteLength).IsRequired();
            shift.Property(s => s.TagsJson).IsRequired();
            shift.Property(s => s.LinksJson).IsRequired();
            shift.ToTable(t =>
            {
                t.HasCheckConstraint("CK_Shifts_Window", "[EndTime] > [StartTime]");
                t.HasCheckConstraint("CK_Shifts_Duration",
                    "[DurationMs] >= 0 AND [DurationMs] <= [EndTime] - [StartTime]");
            });
        });
    }
}

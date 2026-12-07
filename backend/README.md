# Spentr Web API

ASP.NET Core Web API (.NET 10) with SQL Server and EF Core. It holds Spentr accounts and syncs each
account's shifts and hourly rate between devices (feature E6).

## Requirements

- .NET 10 SDK
- SQL Server: LocalDB (installed with Visual Studio), SQL Server Express, or SQL Server in Docker

## 1. Configure (nothing secret is committed)

The API needs a JWT signing key and a database connection. Set them as
[user-secrets](https://learn.microsoft.com/aspnet/core/security/app-secrets) on your machine:

```bash
cd backend/Spentr.Api
dotnet user-secrets set "Jwt:Key" "<any random text of at least 32 characters>"
```

The default connection string uses LocalDB: `Server=(localdb)\MSSQLLocalDB;Database=Spentr;...`.
If you use SQL Server Express or another server instead, set your own:

```bash
dotnet user-secrets set "ConnectionStrings:Spentr" "Server=.\SQLEXPRESS;Database=Spentr;Trusted_Connection=True;TrustServerCertificate=True"
```

Environment variables work too: `Jwt__Key` and `ConnectionStrings__Spentr`. In Development, a missing
`Jwt:Key` falls back to a temporary random key, so users must sign in again after each restart.
Outside Development the API refuses to start without one.

## 2. Run

```bash
cd backend/Spentr.Api
dotnet run --launch-profile http
```

The API listens on `http://0.0.0.0:5080` and creates or upgrades the database on start (EF Core
migrations). Check it at <http://localhost:5080/api/health>, which returns `{"status":"ok"}`.

## 3. Connect the app

The app calls `http://127.0.0.1:5080` by default.

- **Phone over USB, or an emulator:** forward the port, then run the app.

  ```bash
  adb reverse tcp:5080 tcp:5080
  cd app && flutter run
  ```

- **Any other address**, for example a hosted API:
  `flutter run --dart-define=SPENTR_API_URL=https://your-api.example.com`

Android allows plain HTTP only for `127.0.0.1`, `localhost` and `10.0.2.2`; any other address must
use HTTPS.

## 4. Test

```bash
cd backend
dotnet test
```

The 13 integration tests start the real API in memory against SQLite, so they need no SQL Server.

## Endpoints

| Method | Path | Purpose |
|---|---|---|
| POST | `/api/auth/register` | Create an account; returns a JWT |
| POST | `/api/auth/login` | Sign in; returns a JWT |
| GET | `/api/auth/me` | The signed-in account |
| GET / PUT | `/api/settings` | Hourly rate and currency (the newer change wins) |
| GET | `/api/shifts?since={cursor}` | Shifts stored after the cursor, deleted ones included |
| PUT | `/api/shifts/{id}` | Create, edit or delete one shift (the id comes from the app; the newer change wins) |
| GET | `/api/health` | API and database reachable |

All endpoints except auth and health need `Authorization: Bearer <token>`. Errors use the standard
problem-details JSON: 400 with field errors, 401, 409 (email taken), 429 (too many sign-in attempts).

## Design notes

- Passwords are hashed with ASP.NET Core Identity's `PasswordHasher` (PBKDF2 with a per-user salt).
- Shift ids are UUIDs made by the app, so re-sending a shift after a lost response updates it
  instead of creating a duplicate.
- Deletes are soft (`IsDeleted`), so a deletion reaches the user's other devices.
- Pull uses a server-side cursor (`ServerModifiedAt`), so a wrong phone clock cannot hide a change.
  Conflicts compare the devices' `UpdatedAt`: the newer change wins.
- Sign-in and register are rate-limited per IP address to slow down password guessing.

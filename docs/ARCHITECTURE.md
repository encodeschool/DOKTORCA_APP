# Architecture

```
Flutter app (patients)   apps/web (patients)   apps/admin (doctors, admins)
          \          |          /
           REST + JWT (/api/v1)
                  |
        Spring Boot (modular monolith)
   auth | user | doctor | place | maps | appointment | family | health | timeline
   prescription | consent | audit | messaging | notification | journey | emergency
   document | storage | review | admin | common
                  |
        PostgreSQL + PostGIS   (Redis prepared) + encrypted files on local disk
```

- **Layers:** Controller → Service → Repository. Controllers only map HTTP; business rules live in services. DTOs/projections are returned, not entities (the `Doctor` entity is only returned by the profile endpoint and should get a DTO in the next iteration).
- **Geolocation:** `doctors.location` is a PostGIS `geography` column generated from latitude/longitude and indexed with GIST. `/doctors/nearby` uses `ST_DWithin` and `ST_Distance`, so no distances are computed in Java.
- **Security:** BCrypt passwords, short-lived access token + refresh token, stateless sessions, role-based access (`Role` enum with all 11 roles), CORS from env, errors never leak internals.
- **File storage:** `FileStorage` interface with a local-disk implementation (AES-256-GCM, UUID file names, path-traversal safe). PostgreSQL keeps only metadata.
- **Swappable providers:** the map is an OSM tile layer in one widget; payments, AI, storage and wearables are planned as adapter interfaces (phases 3–4).
- **Errors:** every endpoint returns `{timestamp,status,code,message,details}`.

- **Maps:** `MapProvider` interface with an OpenStreetMap implementation (Nominatim geocoding, Overpass search, cached and throttled). Tiles are loaded directly by the apps.
- **Access control for medical data:** owner-only by default; a doctor reads a patient's data only with an active `Consent` (scope + expiry) and every read is written to `audit_logs`.
- **Background work:** `ReminderJob` (Spring `@Scheduled`) creates appointment and vaccination reminders.

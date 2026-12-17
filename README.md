# Salomat – Family Health

> One account, one family, one health history, connected to the whole healthcare ecosystem.

![Feature graphic](store/graphics/feature_graphic_1024x500.png)

## Project layout (monorepo)
```
apps/
  backend/   Spring Boot 3 + PostgreSQL/PostGIS  (REST API, JWT, Flyway, Swagger)
  admin/     React + TypeScript admin panel for administrators and doctors   → http://localhost:3000
  web/       React + TypeScript public website for patients                   → http://localhost:3001
  mobile/    Flutter patient app (Android / iOS)
store/       Google Play kit: listing texts, graphics, generator script
docs/        Architecture, privacy policy template
scripts/     setup_mobile (.sh/.ps1), smoke_test.sh
docker-compose.yml   postgres+postgis, redis, backend, admin, web
```
Each app is independent: own `package.json`/`pom.xml`/`pubspec.yaml`, own Dockerfile, deployable separately.

### Wokwi health-band prototype
The ESP32/Wokwi wearable is a simulator and bench prototype, not a production or medical device. See the [build guide](apps/wokwi-health-band/docs/README.md) for illustrated components and wiring, local setup, and production gaps.

## Start everything (Docker)
Requirements: Docker Desktop (4 GB+ memory). The first build downloads dependencies and needs internet.
```bash
cp .env.example .env          # then edit .env (see below)
docker compose up --build
```
Edit `.env` before the first start:
- `JWT_SECRET`: any text of **32+ characters**
- `STORAGE_ENCRYPTION_KEY`: output of `openssl rand -base64 32` (Windows without openssl: use any 32 random bytes, base64 encoded)
- `DATABASE_PASSWORD`: your choice
- `SMS_GATEWAY_TOKEN`: generate with `openssl rand -hex 32` to enable SMS verification. Enter the same value in the Android gateway app; leave blank to disable SMS registration.
- Doctor self-registration is available from the admin sign-in screen; admins review requests under **Directory → Doctor applications**.
- To send invitations when adding doctors, configure `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, and optionally `SMTP_FROM`. Gmail requires a Google App Password (not your regular account password). Keep these secrets only in `.env`; do not share them in chat or commit them. `ADMIN_BASE_URL` controls the invitation link (default `http://localhost:3000`). Without SMTP, doctors can still self-register and await approval, but email invitations cannot be sent.

| What | URL |
|---|---|
| API / Swagger | http://localhost:8080 · http://localhost:8080/swagger-ui.html |
| Admin panel (doctors, admins) | http://localhost:3000 |
| Patient website | http://localhost:3001 |

## Deploy to the Doktorcha VDS

Production addresses:

| Service | Canonical address | `www` address |
|---|---|---|
| Patient website | https://doktorcha.encode.uz | https://www.doktorcha.encode.uz (redirects) |
| Admin panel | https://admin-doktorcha.encode.uz | https://www.admin-doktorcha.encode.uz (redirects) |
| API | https://api-doktorcha.encode.uz | https://www.api-doktorcha.encode.uz (redirects) |

`docker-compose.prod.yml` runs the API, admin, website, and PostGIS database. Only the host Nginx reverse proxy is public; app ports bind to loopback (`18081`, `13000`, `13001`). The API uses `18081` to avoid a conflict with the Slideforge service already using host port `18080`. PostgreSQL is not exposed outside Docker. Persistent database and encrypted uploads are Docker volumes; back up both and keep `STORAGE_ENCRYPTION_KEY` safe.

### First-time VDS setup (Ubuntu)

1. Point all six DNS A records (`doktorcha`, `www.doktorcha`, `admin-doktorcha`, `www.admin-doktorcha`, `api-doktorcha`, `www.api-doktorcha` under `encode.uz`) to the VDS IPv4 address. If you use IPv6, make sure the AAAA records also point to this server. Allow inbound TCP ports 22, 80, and 443 in the VDS/provider firewall.
2. Install Docker Engine with the Compose plugin, Nginx, and Certbot. For Ubuntu, the official Docker apt repository is recommended:

   ```bash
   sudo apt update
   sudo apt install -y ca-certificates curl gnupg nginx certbot rsync
   sudo install -m 0755 -d /etc/apt/keyrings
   curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
   sudo chmod a+r /etc/apt/keyrings/docker.gpg
   echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
   sudo apt update
   sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
   sudo systemctl enable --now docker nginx
   ```

3. Ensure the `encode` account exists (create it with `sudo adduser --disabled-password --gecos "" encode` if needed), create the deployment folder, and add the user to the Docker group:

   ```bash
   sudo install -d -o encode -g encode /home/encode/doktorcha
   sudo usermod -aG docker encode
   ```

   The workflow transfers source files with `rsync`; no Git checkout or GitHub deploy key is required on the VDS. If `encode` was just added to the Docker group, log out and back in as `encode` once before using Docker so the new group membership is active.

4. Configure the GitHub Actions SSH secrets as described below, then push to `main` or run **Actions → CI and deploy → Run workflow** once. The first run copies the source to the VDS and creates `.env` from the production example, then stops so you can configure it. Connect to the VDS as `encode`, fill in the production secrets, and keep the file private:

   ```bash
   cd /home/encode/doktorcha
   openssl rand -hex 32       # use as JWT_SECRET
   openssl rand -base64 32    # use as STORAGE_ENCRYPTION_KEY
   nano .env
   chmod 600 .env
   ```

   Generate the two random values before editing `.env` and paste them into their entries. Set a unique database password and your contact in `MAP_USER_AGENT`. Keep the storage encryption key backed up separately; losing it makes encrypted uploads unreadable. Keep the same key across deployments. Leave SMTP and SMS gateway values blank if those services are not configured.

5. Set up an HTTP-only Nginx site so Certbot can answer its webroot challenge:

   ```bash
   sudo install -d -m 755 /var/www/certbot
   sudo cp deploy/nginx/doktorcha.bootstrap.conf /etc/nginx/sites-available/default
   if [ ! -e /etc/nginx/sites-enabled/default ]; then
     sudo ln -s /etc/nginx/sites-available/default /etc/nginx/sites-enabled/default
   fi
   sudo nginx -t
   sudo systemctl reload nginx
   ```

   If the default Nginx site is enabled and conflicts with these hostnames, disable that site before reloading.

6. Issue one Let's Encrypt certificate containing all six hostnames. Replace the email with an address you monitor; all DNS records must resolve to this VDS and port 80 must be reachable.

   ```bash
   sudo certbot certonly --webroot \
     --webroot-path /var/www/certbot \
     --cert-name doktorcha.encode.uz \
     --email admin@encode.uz --agree-tos --no-eff-email --non-interactive \
     -d doktorcha.encode.uz \
     -d www.doktorcha.encode.uz \
     -d admin-doktorcha.encode.uz \
     -d www.admin-doktorcha.encode.uz \
     -d api-doktorcha.encode.uz \
     -d www.api-doktorcha.encode.uz
   ```

7. Configure the restricted sudo permission described in the GitHub Actions section below. Then rerun the workflow; it finds an unexpired certificate for each hostname under `/etc/letsencrypt/live` (one SAN certificate or separate certificates both work, regardless of Certbot certificate name), creates stable symlinks in `/home/encode/doktorcha/.deploy-certs`, replaces `/etc/nginx/sites-available/default` with the HTTPS reverse proxy, validates Compose, builds and starts the production stack, and checks the public endpoints. Certificate renewals continue to work because the symlinks point to Certbot's `live` paths. You can also start it manually:

   The workflow replaces the `default` site file. Move any unrelated Nginx sites out of that file before deploying.

   ```bash
   cd /home/encode/doktorcha
   mkdir -p .deploy-certs
   for domain in doktorcha.encode.uz www.doktorcha.encode.uz admin-doktorcha.encode.uz www.admin-doktorcha.encode.uz api-doktorcha.encode.uz www.api-doktorcha.encode.uz; do
     ln -sfn /etc/letsencrypt/live/doktorcha.encode.uz/fullchain.pem ".deploy-certs/$domain.fullchain.pem"
     ln -sfn /etc/letsencrypt/live/doktorcha.encode.uz/privkey.pem ".deploy-certs/$domain.privkey.pem"
   done
   sudo cp deploy/nginx/doktorcha.conf /etc/nginx/sites-available/default
   sudo nginx -t
   sudo systemctl reload nginx
   docker compose -f docker-compose.prod.yml up -d --build
   docker compose -f docker-compose.prod.yml ps
   ```

   Verify `https://doktorcha.encode.uz`, `https://admin-doktorcha.encode.uz`, `https://api-doktorcha.encode.uz/actuator/health`, and that each `www` hostname redirects to its canonical address.

### Automatic deployment with GitHub Actions

`.github/workflows/ci-cd.yml` runs backend tests plus admin/website type checks and production builds for pull requests and pushes to `main`. A successful push to `main` then transfers the tested source to `/home/encode/doktorcha` with `rsync` (preserving the server's `.env`), reloads Nginx config, and rebuilds/restarts the production Compose stack. It does not need a Git checkout or GitHub deploy key on the VDS.

For SSH access from Actions, generate a separate key pair on a trusted workstation (no passphrase, because Actions uses it non-interactively), add its public key to `/home/encode/.ssh/authorized_keys` on the VDS, and save its private key in GitHub:

```bash
ssh-keygen -t ed25519 -C "github-actions-vds" -f doktorcha-vds-actions -N ""
ssh-copy-id -i doktorcha-vds-actions.pub encode@<VDS_IP>
```

In the GitHub repository, open **Settings → Secrets and variables → Actions → New repository secret** and add these three secrets:

| Secret | Value |
|---|---|
| `VDS_HOST` | VDS IP address or SSH hostname only (no `https://` and no username) |
| `VDS_USER` | `encode` |
| `VDS_SSH_PRIVATE_KEY` | Private half of the Actions-to-VDS SSH key |

The workflow runs `ssh-keyscan` for `VDS_HOST` and requires strict host-key checking during that deployment, so there is no separate known-hosts secret to create. This accepts the key returned during the workflow run but does not authenticate it against a key you verified independently; a pinned `known_hosts` entry is safer against a network-level man-in-the-middle attack.

For `VDS_SSH_PRIVATE_KEY`, paste the contents of the private key file created above; never share or commit it. The public key must be in `/home/encode/.ssh/authorized_keys` on the VDS.

The workflow checks required secrets and scans the SSH host key before connecting. If Actions reports `ssh: usage:`, verify `VDS_HOST` and `VDS_USER` are both set and that `VDS_HOST` contains only the IP/hostname.

The VDS user needs access to `/home/encode/doktorcha` and Docker (membership in the `docker` group). To grant only the Nginx operations used by the workflow without password prompts, install this sudoers rule with `sudo visudo -f /etc/sudoers.d/doktorcha-deploy`:

```sudoers
encode ALL=(root) NOPASSWD: /usr/bin/cp /home/encode/doktorcha/deploy/nginx/doktorcha.conf /etc/nginx/sites-available/default, /usr/sbin/nginx -t, /usr/bin/systemctl reload nginx
```

### Certificate renewal

Certbot's systemd timer renews the webroot-issued certificate without stopping Nginx. Install a deploy hook so Nginx reloads the renewed certificate:

```bash
sudo install -d -m 755 /etc/letsencrypt/renewal-hooks/deploy
sudo tee /etc/letsencrypt/renewal-hooks/deploy/reload-nginx <<'EOF'
#!/bin/sh
systemctl reload nginx
EOF
sudo chmod 755 /etc/letsencrypt/renewal-hooks/deploy/reload-nginx
sudo systemctl enable --now certbot.timer
sudo certbot renew --dry-run
```

### VDS operations

```bash
cd /home/encode/doktorcha
docker compose -f docker-compose.prod.yml logs -f --tail=100 backend
docker compose -f docker-compose.prod.yml ps
docker compose -f docker-compose.prod.yml up -d --build
```

Do not use `docker compose down -v` on production; it deletes the database and uploaded files. For manual updates, fast-forward the `main` checkout before rebuilding. Vite embeds the production API URL in the frontend at image-build time; changing it requires rebuilding the admin and website images.

Demo accounts (created only while `SPRING_PROFILES_ACTIVE=dev`; password `Passw0rd!dev` or your `DEV_SEED_PASSWORD`):
`demo@salomat.dev` (patient) · `doctor1@salomat.dev` … `doctor5@salomat.dev` · `admin@salomat.dev`.
**Use `SPRING_PROFILES_ACTIVE=prod` on a real server.**

Check that everything works: `./scripts/smoke_test.sh` (15 checks against the running API).

## Flutter app
```bash
./scripts/setup_mobile.sh          # Windows: .\scripts\setup_mobile.ps1
cd apps/mobile
flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1     # Android emulator
# Production builds default to https://api-doktorcha.encode.uz/api/v1.
```
The setup script creates the android/ios folders, adds permissions, removes the sample test, installs packages and applies the logo. On a real phone use your computer's LAN IP instead of `10.0.2.2`. The script enables cleartext HTTP for development only; use HTTPS in production.

### SMS phone verification
Patient signup and doctor applications send verification codes through the dedicated Android gateway phone. Set `SMS_GATEWAY_TOKEN` in `.env` (or in the backend process environment for a non-Docker run), start the backend, open **SMS gateway** from the mobile sign-in screen on the Android phone with the Ucell SIM, enter the reachable API URL and the same token, grant SMS permission, and keep the gateway screen open while the phone is plugged in. On the emulator use `http://10.0.2.2:8080/api/v1`; on a physical development phone use the computer's LAN IP. Deployed servers must use HTTPS. The gateway token is stored in Android secure storage; do not share or commit it. The Android SMS permission is intended for this privately distributed gateway app, not general Play Store distribution.

## Run without Docker
- Backend: PostgreSQL with PostGIS on localhost:5432 (db/user/password `salomat`), then `cd apps/backend && STORAGE_ENCRYPTION_KEY=<base64> SPRING_PROFILES_ACTIVE=dev mvn spring-boot:run` (Java 21).
- Admin/Web: `cd apps/admin` (or `apps/web`) `&& npm install && npm run dev`. Type check: `npm run typecheck`.

## Troubleshooting
| Problem | Fix |
|---|---|
| `set JWT_SECRET in .env` / `set STORAGE_ENCRYPTION_KEY` | Create `.env` from `.env.example` and fill both values |
| Backend exits: `STORAGE_ENCRYPTION_KEY must be 32 bytes` | Use the output of `openssl rand -base64 32` |
| Backend exits: weak key / `JWT_SECRET` | Use 32+ characters |
| Port already in use (5432, 8080, 3000, 3001) | Stop the other program or change the left side of `ports:` in `docker-compose.yml` |
| Database problems after changing migrations | `docker compose down -v` (deletes DB and uploaded files), then `up --build` |
| Map shows no tiles / city search fails | Needs internet. Set `MAP_USER_AGENT` with your contact email (OpenStreetMap policy) |
| App cannot reach API on Android emulator | Use `10.0.2.2`, not `localhost` |
| 401/403 in the browser after restart | Sign out and in again |
| Apple Silicon Mac is slow to start | The PostGIS image runs emulated (`platform: linux/amd64`); this is normal |

If something still fails, send me the **first error line** of the log (`docker compose logs backend`) and I will fix it.

## What is built
Auth (JWT, refresh, SMS-verified patient and doctor signup, one-time doctor invitations) · OpenStreetMap maps (tiles, Nominatim geocoding, Overpass search) · nearest doctors/clinics/hospitals/labs/pharmacies (PostGIS) · slots, booking, cancel, complete · verified reviews · family & children · growth/BMI/vitals · vaccination passport · medical timeline · prescriptions (integrity hash) · consent + audit log · doctor–patient chat · notifications and reminders · Health Journey · emergency Health ID · encrypted local document storage · admin dashboard · uz/ru/en · light/dark.

**Not built yet:** WebSocket queue/live push, video telemedicine, payments, pharmacy reservation, AI features, production-ready wearable hardware/telemetry (a Wokwi demo exists), pregnancy/mental-health modules, login MFA, Firebase push, clinic admin panel, analytics, offline mode, document upload screens in the web apps.

## Verification status (honest)
No Docker, Maven or Flutter was available where this was written, so a full build could not be run. What **was** checked: Java syntax with javac (no syntax errors; dependency symbols cannot resolve offline), all Lombok accessors and Spring Data query names against the entities, all project imports, TypeScript type check of `admin` and `web` (with simplified React typings), bracket balance in all Java/Dart/TS files, Dart imports and translation keys. This pass found and fixed real bugs from the previous version (missing `Doctor.userId`, missing Vite types, TypeScript union error, wrong 401/403 behaviour, Postgres alias casing, missing SPA routing in nginx). Please run the smoke test and report anything that still fails.

## OpenStreetMap
Tiles load from `tile.openstreetmap.org` (attribution shown). Geocoding (Nominatim) and live place search (Overpass) are called by the backend only, cached 1 hour, throttled to 1 request/second, logged-in users only. For production traffic use your own tile server or provider. `MapProvider` interface allows other providers.

## Local file storage
Uploads go to `STORAGE_DIR` (Docker volume `files`), AES-256-GCM encrypted, random UUID names; PostgreSQL stores metadata only. Back up the folder and the key together.

## API overview (`/api/v1`)
`auth` (patient/doctor registration, login, invitation acceptance) · `users/me` · `doctors` (+`/nearby`, `/{id}/slots`, `/{id}/reviews`) · `places/nearby` · `maps` · `appointments` · `doctor` (portal) · `family` (+measurements, growth, vaccinations) · `timeline` · `prescriptions` · `consents` · `audit/mine` · `messages` · `notifications` · `documents` · `health-id` · `journey` · `admin` (stats, directory, doctor-application review).

## Google Play listing kit
Console answers: [`store/listing/PLAY_CONSOLE_FIELDS.md`](store/listing/PLAY_CONSOLE_FIELDS.md). Texts in `store/listing/{en-US,ru-RU,uz}`; graphics in `store/graphics` (icon 512, logo, adaptive icon, feature graphic 1024×500, promo banner, 6 screenshots). Rebuild: `python3 store/tools/generate_assets.py`.

| | | |
|---|---|---|
| ![Home](store/graphics/screenshots/01_home.png) | ![Nearest doctors](store/graphics/screenshots/02_nearest_doctors.png) | ![Booking](store/graphics/screenshots/03_book_appointment.png) |
| ![Family](store/graphics/screenshots/04_family_child_health.png) | ![Journey](store/graphics/screenshots/05_health_journey.png) | ![Emergency](store/graphics/screenshots/06_emergency_health_id.png) |

> Designed mock-ups. Replace with real device screenshots before uploading (Google Play requires screenshots to match the real app).

## Security and medical notes
BCrypt passwords · JWT access+refresh · role checks · pending doctor access blocked until approval · expiring, single-use doctor invitations stored as token hashes · owner-only patient data · consent for doctor access · audit log · encrypted files · validated input · no internals in errors. Before launch: MFA/OTP, rate limiting, HTTPS proxy, secret management, backups, legal review of the privacy policy. Salomat is not a diagnostic device and does not replace a doctor.

# Aakeeo SuiteCRM 8

Dockerized SuiteCRM 8.7.1 — ready to run with a single command.

## Quick Start

### Option A: Guided Setup (beginners)

```bash
./setup.sh
```

Answer the prompts and the wizard will configure everything, start the containers, and show a live progress monitor:

```
  Aakeeo SuiteCRM 8 — Installation Progress
  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  ⠋ [2/6] ████░░░░░░  33%  Installing SuiteCRM (this takes a few minutes)...
```

### Option B: Manual Setup (power users)

```bash
cp .env.example .env    # edit .env with your settings
docker compose up -d
```

First boot takes a few minutes while SuiteCRM installs. The logs show step-by-step progress with a visual progress bar:

```bash
docker compose logs -f suitecrm
```

```
[1/6] ██░░░░░░░░  17%  Database is ready.
[2/6] ████░░░░░░  33%  Installing SuiteCRM (this takes a few minutes)...
[3/6] ██████░░░░  50%  Verifying installation...
[4/6] ████████░░  67%  Setting file permissions...
[5/6] ██████████  83%  Starting cron scheduler...
[6/6] ██████████ 100%  Starting Apache...
```

Once you see **"Installation complete!"**, open your browser:

```
http://localhost:8080
```

Login with the admin credentials from your `.env` file (default: `admin` / `admin`).

## Configuration

All settings are in the `.env` file:

| Variable | Default | Description |
|----------|---------|-------------|
| `SUITECRM_ADMIN_USER` | `admin` | Admin login username |
| `SUITECRM_ADMIN_PASSWORD` | `admin` | Admin login password |
| `SUITECRM_DEMO_DATA` | `false` | Populate with sample data (`true`/`false`) |
| `DB_HOST` | `db` | Database hostname (use `db` for the bundled MariaDB) |
| `DB_NAME` | `suitecrm` | Database name |
| `DB_USER` | `suitecrm` | Database user |
| `DB_PASSWORD` | `suitecrm` | Database password |
| `DB_ROOT_PASSWORD` | `rootpassword` | MariaDB root password |
| `SUITECRM_SITE_URL` | `http://localhost:8080` | Public URL of the CRM |
| `SUITECRM_PORT` | `8080` | Host port mapped to the container |

## Demo Data

To start with sample accounts, contacts, and leads:

```bash
# In .env, set:
SUITECRM_DEMO_DATA=true
```

This only applies on first boot. To re-install with demo data, reset the volumes first (see below).

## Data Persistence

All data is stored in Docker named volumes:

| Volume | Contents |
|--------|----------|
| `aakeeo_suitecrm_app` | SuiteCRM application files, uploads, config |
| `aakeeo_suitecrm_db` | MariaDB database files |

Your data survives `docker compose down` and `docker compose up -d` cycles.

### Full Reset

To completely wipe everything and start fresh:

```bash
docker compose down -v
docker compose up -d
```

The `-v` flag removes the named volumes, triggering a fresh install on next start.

## Common Commands

```bash
# Start
docker compose up -d

# Stop (keeps data)
docker compose down

# View logs
docker compose logs -f suitecrm

# Restart
docker compose restart suitecrm

# Shell into the container
docker compose exec suitecrm bash

# Check cron is running
docker compose exec suitecrm service cron status

# Rebuild after Dockerfile changes
docker compose build --no-cache
docker compose up -d
```

## Troubleshooting

**Container keeps restarting:**
Check the logs for errors:
```bash
docker compose logs suitecrm
```

**"Database not reachable" errors:**
The entrypoint waits up to 3 minutes for MariaDB. If it times out, check that the `db` container is healthy:
```bash
docker compose ps
docker compose logs db
```

**Permission errors:**
If you see file permission issues, fix them inside the container:
```bash
docker compose exec suitecrm chown -R www-data:www-data /var/www/html
```

**Port conflict:**
If port 8080 is in use, change `SUITECRM_PORT` in `.env`:
```
SUITECRM_PORT=9090
SUITECRM_SITE_URL=http://localhost:9090
```

**Want to start completely fresh:**
```bash
docker compose down -v
docker compose up -d
```

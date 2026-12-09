# Prongo, self-hosted

Deploy your whole monorepo as one thing, on **your own server**. Developers only.

> **Two layers.** [Quick start](#quick-start) is the short version. [In depth](#in-depth) is everything
> you should know before you trust it with real projects. Read the first, skim the second, come back when stuck.

---

## Quick start

**You need:** a Linux VPS (4 GB RAM is enough to start) · Docker · a domain pointing at the VPS.

### 1. Install (5 min)

| # | Do this | You get |
|---|---|---|
| 1 | Point two `A` records at the VPS: `prongo.your-domain.com` and `*.your-domain.com` | DNS ready |
| 2 | `git clone https://github.com/MeanRom/prongo.git && cd prongo` | the installer (no app source needed) |
| 3 | `./install.sh` | asks domain, e-mail and dashboard host, makes every secret, starts the stack |
| 4 | Open `https://prongo.your-domain.com/onboarding` | admin account wizard |

Done when: you can log in at `https://prongo.your-domain.com`. Your bare `your-domain.com` stays free for your own site.

### 2. First deploy

1. Dashboard → **New project** → paste a GitHub repo.
2. Press **Deploy**.
3. Watch the log. Green = live.

### 3. Connect your AI (optional, 2 min)

1. Dashboard → **Settings → Developer** → create an **API token**.
2. Copy the command from the **Connect an AI client** card.
3. Ask your AI: *"Use the `fix_project` prompt on my project."*

It checks the project, fixes what is *your* fault, and **stops** if the server is at fault.

### Cheat sheet

| I want to… | Run |
|---|---|
| Start / update | `./install.sh --update` (pulls the images, restarts; the database migrates itself) |
| See logs | `docker compose logs -f api` |
| Stop | `docker compose down` |
| Back up the database | `docker compose exec postgres pg_dump -U prongo prongo > backup.sql` |
| Read-only AI access | add `MCP_READONLY: "true"` to the `api` service in `docker-compose.yml`, then `docker compose up -d` |

### Stuck? (60-second triage)

| Symptom | Likely cause | Fix |
|---|---|---|
| Site not loading | DNS not pointing yet | `dig prongo.your-domain.com` must show the VPS IP |
| No HTTPS | Ports 80/443 closed, or Cloudflare proxy on | Open both; set Cloudflare to **DNS only** |
| Deploy logs don't stream | `/v1` not reaching the API | `docker compose logs traefik`; the dashboard host must route `/v1` to the API |
| API won't start, "password authentication failed" | `POSTGRES_PASSWORD` in `.env` was changed after the first start | Restore the old value, or change it in Postgres first (see Security) |
| Deploy says "low on disk" | Server disk ≥ 80 % | Free disk space; this is **not** your code |
| AI says `verdict: platform` | Server problem | Fix the server, then ask the AI to re-check |

---

## In depth

### What this is

Prongo turns one repo with several services (web, API, database…) into one deployable unit:
shared secrets, dependency-ordered deploys, one dashboard. The **self-hosted edition** runs the
whole platform on your VPS. The dashboard and API contain no analytics or tracker. They only talk
outward to what you switch on: GitHub (repos), Cloudflare (domains), Let's Encrypt (certificates), and
Google Gemini if you enable AI failure explanations (off by default; it sends recent deploy logs).

### What runs where

```
Internet ──► Traefik (80/443, Let's Encrypt)
               ├─ prongo.your-domain.com       ──► dashboard (Next.js)
               ├─ prongo.your-domain.com/v1    ──► api (the dashboard's browser calls)
               ├─ prongo.your-domain.com/mcp   ──► api (MCP endpoint, bearer token)
               ├─ <service>-<project>.your-domain.com ──► your deployed apps
               └─ your own domains (incl. the bare domain) ──► the project you attach them to
dashboard ──► api (Hono) ──► postgres   (internal network only, no published port)
api ──► Docker socket ──► builds + runs your services
```

- **Postgres is invisible to you.** The installer generates its password; it lives only in `.env`.
- **The API migrates the database on start.** `./install.sh --update` is the whole upgrade procedure.
- **No app source on your server.** The compose file pulls prebuilt images. (`./install.sh --build` exists for
  contributors who have the full source repo.)

### Configuration

| Variable | Where | Meaning |
|---|---|---|
| `PRONGO_VERSION` | `.env` | Release to run (`latest` or e.g. `1.2.0`). Pin it for repeatable updates |
| `PRONGO_DOMAIN` | `.env` (made by the installer) | Your domain; also the apps domain |
| `PRONGO_DASHBOARD_HOST` | `.env` | Where the dashboard lives; default `prongo.<domain>`. Reserved: no project can claim it |
| `ACME_EMAIL` | `.env` | Let's Encrypt contact |
| `POSTGRES_PASSWORD`, `SECRET_ENCRYPTION_KEY`, `FORGEJO_WEBHOOK_SECRET` | `.env` | Generated. **Never regenerate the encryption key**: stored secrets become unreadable |
| `SELF_HOSTED` | the compose file | Turns on onboarding, the trimmed sidebar, `/traefik`, and `/mcp`. Already set for you |
| `MCP_READONLY` | API env | `true` = AI clients get read-only tools only |
| `APP_DOMAIN`, `DASHBOARD_HOST` | dashboard env | Domain shown in the sidebar; dashboard host used in the MCP snippets |

### Your own site on your own domain

Prongo is the platform, not your website. Deploy your own project (a landing page, a portfolio, a product)
and attach a domain to it. The dashboard stays on `prongo.your-domain.com`.

1. Point the DNS of the domain at this server: an `A` record to the VPS IP (for the bare domain, and `www`).
2. Dashboard → project → **Settings → Domain** → enter the domain on the service that serves the site.
3. **Redeploy that service.** The domain goes live on the next deploy (Docker labels can't change on a running container).
4. The `www` and bare versions are both served. HTTPS certificates are issued automatically once DNS resolves.

With a Cloudflare token (Settings → Connect) Prongo also creates the DNS records for you; without one you set them
yourself. The dashboard host (`prongo.…`) and any host already routed to a service can't be claimed. Only an admin can
attach your platform domain itself (the bare domain, `www`, other subdomains of it); other users attach domains they own.

### Security: read this once

- **The Docker socket is root-equivalent.** The API mounts it to run your services. That is acceptable
  for *one trusted owner*; do **not** host untrusted users' code on this edition.
- **The database is not reachable** from outside. Keep it that way: don't add a `ports:` entry.
- **Keep `.env` private** (`chmod 600`, never commit). Losing it means losing access to encrypted secrets.
- **Never change `POSTGRES_PASSWORD` after the first start.** Postgres only sets the password when it creates its data volume.
  Editing it in `.env` later makes the API unable to log in to the database. To rotate it, change it inside Postgres first
  (`docker compose exec postgres psql -U prongo -c "ALTER USER prongo PASSWORD '<new>'"`), then update `.env` and run
  `docker compose up -d`.
- **Never change `SECRET_ENCRYPTION_KEY`**, ever. Every stored project secret is encrypted with it and becomes unreadable
  without the original. Back up `.env` together with the database.
- **Cloudflare:** the orange-cloud proxy breaks certificate issuing and wildcard routing. Use **DNS only**.
- **Updates:** read the [CHANGELOG](CHANGELOG.md) before moving versions, and take a backup first.

### The MCP server (AI clients)

**What it is.** An endpoint at `https://prongo.your-domain.com/mcp` that lets Claude Code, Cursor or Claude
Desktop operate this Prongo, using the same API token as the CLI.

**Connect:**

```bash
# Claude Code
claude mcp add --transport http prongo https://prongo.your-domain.com/mcp \
  --header "Authorization: Bearer <token>"

# stdio-only clients (Claude Desktop): bridge through the CLI
{ "mcpServers": { "prongo": { "command": "prongo", "args": ["mcp", "--url", "https://prongo.your-domain.com/mcp"] } } }
```

**Tools.** Read: `overview`, `list_projects`, `get_project`, `list_services`, `list_deployments`,
`get_deployment`, `explain_deployment`, `service_logs`, `list_secret_keys`, `project_traffic`,
`domain_status`, `check_project`, … Write: `deploy`, `create_project`, `service_lifecycle`,
`set_secret`, `set_domain`, … Destructive: `delete_project`, `delete_service`, `remove_domain`
(deletes need a `confirm` that repeats the target).

**Verify and fix a project: `check_project` + `fix_project`.**

`check_project` runs health checks (services running, last deploy, public URL answers, runtime log
tail, server disk) and returns **one verdict**:

| Verdict | Meaning | What the AI does |
|---|---|---|
| `ok` | Everything runs and answers | Reports the URLs, done |
| `pending` | A deploy is in flight | Waits, checks again |
| `app` | Your code or config is at fault | Fixes the repo, deploys, re-checks (max 5 attempts) |
| `platform` | The **server** is at fault (disk full, DNS/TLS, Prongo hiccup) | **Stops.** Does not touch code; tells you what to fix |

Platform wins over app: with a broken server, code fixes can't be judged. The `fix_project`
prompt also stops after the same error twice, never invents secret values, and never deletes
anything to make a check pass.

**Limits, honestly.**
- A token is all-or-nothing today. There is no read-only *token*, only the server-wide `MCP_READONLY`.
- Anything an AI can do with your token it can do wrongly. Use a dedicated token and revoke it when done.
- MCP actions appear in the activity log as *you*, not tagged as MCP.
- The URL check runs from inside the server. A wrong DNS setup is reported as `platform`, not as an app bug.

### Backups and updates

- **Backup:** the cheat-sheet `pg_dump` covers platform data. Project volumes (e.g. database data of
  your deployed services) are separate Docker volumes: back them up with your VPS snapshot tool.
  Test a restore once before you need it.
- **Restore:** `docker compose exec -T postgres psql -U prongo prongo < backup.sql` on a fresh stack
  *with the same `.env`*.
- **Update:** `./install.sh --update`. Set `PRONGO_VERSION` in `.env` to a specific release to control when you move.
- **Rollback:** set `PRONGO_VERSION` back and run `./install.sh --update`. Migrations only move forward, so restore a
  backup if a release changed the schema.

### Troubleshooting (deeper)

- **Build can't pull/clone:** check the repo URL, branch, and the GitHub/GitLab token in Settings → Connect.
- **A service flaps / OOM:** raise the service memory or reduce usage; `check_project` shows `oom` as an app problem.
- **Cert errors on a custom domain:** DNS must resolve before the first request, or Let's Encrypt rate-limits you.
- **A custom domain doesn't show up:** redeploy that service; it is applied at deploy time.
- **`/mcp` returns 401:** missing/revoked token. **404:** `SELF_HOSTED` is not `true` on the API.
- **Images won't pull:** the release isn't published yet, or `PRONGO_VERSION` is wrong.

### Database: bundled Postgres today, external Postgres later

Prongo keeps its own data (users, projects, deployments, encrypted secrets) in **Postgres**, started for you by the
installer. Today that bundled database is the only supported setup.

**Planned: bring your own Postgres.** Prongo only needs a standard `DATABASE_URL` (plain SQL migrations, no
extensions, no `LISTEN/NOTIFY`), so managed Postgres such as **Supabase**, Neon, RDS or your own server should work:
the installer would ask "use the built-in database?" and skip the `postgres` container when you say no. Things to know
before that ships (untested):
- Supabase: use the **direct or session-pooler** connection. The *transaction* pooler (port 6543) breaks Drizzle's
  migrations and prepared statements.
- TLS: newer `pg` versions treat `sslmode=require` as full verification. A provider with its own CA can then fail with
  "self-signed certificate"; you'd supply the CA or use `sslmode=no-verify`.
- Backups become the provider's job, and every API call pays the network latency to the database.

**Not possible: Firebase / Firestore.** They are NoSQL; Prongo's schema is relational (joins, cascades, transactions).

This is about Prongo's own database only. The apps you deploy can use Supabase, Firebase or anything else today, through
project secrets.

### Known limits (this edition)

- The Docker deploy backend is the supported one; this edition does not use Kubernetes.
- Not yet verified end to end on a clean VPS: the installer, the `/v1` and `/mcp` Traefik routes, custom-domain routing and first-run onboarding. Report what breaks.
- Custom domains apply on the next deploy of the service (no live switch yet). `www`/bare detection counts labels, so `example.co.uk` isn't treated as a bare domain.
- Third-party connections in onboarding (Cloudflare/GitHub/GitLab) are UI-only; connect them in Settings.
- Planned: read-only tokens, MCP-tagged audit entries, scheduled offsite backups, an external Postgres option.

### What is in this folder

| File | What |
|---|---|
| `install.sh` | First install, `--update`, `--build` |
| `docker-compose.yml` | The stack (Postgres, API, dashboard, Traefik); pulls images |
| `docker-compose.build.yml` | Override used by `--build` (needs the full source repo) |
| `.env.example` | What `install.sh` writes |
| `CHANGELOG.md` | What changed per release |

---

## Licence

| What | Licence |
|---|---|
| This repository (installer, compose files, docs) | [GNU AGPL-3.0-or-later](LICENSE), © 2026 Thomas Moerman |
| The Prongo images and CLI that the installer pulls | [Prongo Software Licence](PRONGO-SOFTWARE-LICENSE.md): free to run on your own servers, not to redistribute or resell |
| The names and logos "Prongo" and "ForkDeploy" | [Reserved](TRADEMARK.md) |
| Third-party components | Their own licences, see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) |

Contributions: see [CONTRIBUTING.md](CONTRIBUTING.md).

# Changelog

## Unreleased
- Dashboard on its own host (`prongo.<domain>`), so your bare domain stays free for your own project.
- Custom domains on the Docker backend (applied on the next deploy of the service); Cloudflare is optional.
- MCP endpoint (`/mcp`) with `check_project` and the `fix_project` prompt; `prongo mcp` stdio bridge in the CLI.
- Planned: external Postgres (Supabase, Neon, RDS) instead of the bundled database. See the README, section Database.
- Image-based install: `./install.sh`, `./install.sh --update`, `./install.sh --build`.

# Security policy

Prongo runs on a server you own and can control that server's containers, so security reports matter. Thank you for taking the time.

## Reporting a vulnerability

Please report it **privately** before you publish anything.

- Email: **hello@tm-dev.be** with the subject "Prongo security".
- Include what you found, the version (`PRONGO_VERSION` in your `.env`, or the `ui`/`api` build shown in the dashboard sidebar), and steps to reproduce.
- Do not open a public issue for a vulnerability.

What to expect: Prongo is a small project run by one developer. You will get a personal reply as soon as possible, but there is no guaranteed response or fix time, and no bug bounty. When a fix ships it is listed in `CHANGELOG.md`, and we will credit you if you want that.

## Supported versions

Only the **latest release** gets security fixes. Update with `./install.sh --update`.

## What counts, and what the trust model is

Prongo's self-hosted edition is built for **one trusted owner or a small trusting team**. The API uses the Docker socket on your server, so anyone who can deploy can run containers on that host. Reports that assume hostile users sharing one install (for example "a user can run a container on the host") describe the documented trust model, not a vulnerability. Reports about the following are very welcome:

- authentication or session bypass, password-reset or token flaws;
- secrets or API tokens leaking in logs, responses or images;
- access to another account's data;
- anything reachable from the internet without authentication that should not be;
- flaws in the installer or in how `.env` and the encryption key are handled.

See the [Security page](https://prongo.dev/docs/security) for the full model and your own responsibilities as the server owner.

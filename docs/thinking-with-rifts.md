# Thinking with Rifts on Hetzner

Production: https://portal.infiniter.tech

The Vite/Three.js game is served as static files by Nginx. The host module
`modules/services/thinking-with-rifts.nix` declares its HTTPS virtual host, ACME
certificate, Websupport A record and release-directory ownership. It is imported
only by `hosts/hetzner/default.nix`. No process runs in production, and progress
stays in each player's browser.

- Source: https://github.com/nagy135/thinking-with-rifts, branch `master`
- Checkout: `/home/infiniter/services/thinking-with-rifts`
- Releases: `/var/www/portal/releases/<commit>-<timestamp>`
- Served symlink: `/var/www/portal/current`
- Release identity: `https://portal.infiniter.tech/version.json`

Run `npm run deploy` in a clean, committed Mac checkout. The deployment pushes
`master`, pulls that commit on Hetzner as `infiniter`, checks and builds it there,
switches the release atomically and restores the previous one if verification fails.
Previous releases stay available: replace the `current` symlink to go back.

For infrastructure changes, follow [AGENTS.md](../AGENTS.md) for `.#hetzner`. On a
first deployment, start `websupport-ddns.service`, and retry
`acme-order-renew-portal.infiniter.tech.service` once the A record resolves to
`91.99.204.136`. Names in the zone without a record of their own fall back to a
wildcard record for `49.13.139.140`, a separate Ubuntu server outside this flake.

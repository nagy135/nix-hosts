# HTML sharing on Hetzner

Public pages are served at `https://html.infiniter.tech/<name>`.
The NixOS option `services.infiniter.htmlSharing.enable` enables the nginx
virtual host and creates the upload directory, owned by `infiniter`.
`services.infiniter.htmlSharing.directory` defaults to `/var/www/html-sharing`.
The `html` DNS record is maintained by the Websupport DDNS service on Hetzner.
Only one host may list the record, otherwise the updaters overwrite each other.

Upload a self-contained HTML file over SSH, then rename it atomically:

```sh
scp ./page.html infiniter@91.99.204.136:/var/www/html-sharing/.example.html.upload
ssh infiniter@91.99.204.136 \
  'chmod 644 /var/www/html-sharing/.example.html.upload && mv /var/www/html-sharing/.example.html.upload /var/www/html-sharing/example.html'
```

Share `https://html.infiniter.tech/example`. The `.html` URL works too.
No rebuild is needed for uploading, replacing or removing a page. A page stays
available until its file is removed; there is no automatic expiration.

```sh
ssh infiniter@91.99.204.136 'rm /var/www/html-sharing/example.html'
```

There is no upload API or public index. Dotfiles and symbolic links cannot be
served. HTML is served with `Cache-Control: no-store` and `X-Robots-Tag` to avoid
search indexing. These are public links: only put content intended for sharing
in the configured directory. Images can be embedded in a single HTML file.

Kinzig Homes uploads its photos and thumbnails before replacing the page.
Only files named by the SHA-256 of their contents under
`/kinzigtal-rentals-images/<64 lowercase hex digits>.webp` or `.jpg` have a
one-year immutable cache lifetime. Never overwrite those URLs with new bytes.
Keep earlier files available for open tabs and rollbacks.

For infrastructure changes, commit and push `master`, pull it on Hetzner and run
`nixos-rebuild switch --flake /etc/nix-hosts#hetzner` there without changing the lockfile.
Start `websupport-ddns.service` to create the DNS record immediately. If the
first certificate attempt precedes DNS propagation, retry
`acme-order-renew-html.infiniter.tech.service` once the hostname resolves to Hetzner.

## Temporary guest uploads

POST a single UTF-8 document to `https://html.infiniter.tech/api/upload` with
`Content-Type: text/html` and `Authorization: Bearer <password>`. See the
[client example and tests](https://github.com/nagy135/dots/tree/master/services/html-upload).
Each HTTP 201 response contains a fresh public URL. The process writes only
guest pages under `/var/lib/html-upload`. Remove an individual page there as
root to withdraw it. The original SSH upload directory is separate.

Set the password in `/etc/nixos/secrets/html-upload` on Hetzner, owned by
root with mode 0600. Restart `html-upload.service` after rotation.
The deadline in `hosts/hetzner/default.nix` closes writes with HTTP 410.
Remove `uploadUntil` and redeploy to retire the socket and endpoint while
keeping published pages online. To deploy code changes, first push dots,
then update the commit and `nix hash file services/html-upload/upload.py`
hash in `modules/services/html-upload.nix` and deploy Hetzner.

# Sites

A site personalises the images `scripts/gl-be3600/build.sh` builds, without
changing the tree. `scripts/gl-be3600/configure.sh` creates one interactively.
Or copy an example, edit the copy, build with it:

```sh
cp -r sites/example-router sites/home        # sites/home/ is ignored by git
$EDITOR sites/home/site.conf
cp ~/.ssh/id_ed25519.pub sites/home/authorized_keys
scripts/gl-be3600/build.sh -p be3600-router -s home
```

`-s` takes a name under `sites/` or any directory path, so a site can also
live outside the tree.

| Example | Profile | For |
|---|---|---|
| [`example-basic`](example-basic) | `be3600` | annotated template with every setting |
| [`example-router`](example-router) | `be3600-router` | home or VPN/policy router: LAN on its own subnet, key-only SSH, the Vantage LuCI theme |
| [`example-travel`](example-travel) | `be3600-extra` | travel router: stock-like 192.168.8.1 LAN, USB tethering and modems, side-screen spinner |
| [`example-full`](example-full) | `be3600-full` | router + travel in one: WireGuard, pbr, NetBird, travelmate, USB tethering and modems, storage, OpenVPN, Vantage theme |

## Files

All optional:

| File | Effect |
|---|---|
| `site.conf` | First-boot settings: image name (`SITE_NAME`), hostname, time zone, LAN address and domain, SSH key-only login, root password hash, Wi-Fi country, SSIDs and key |
| `authorized_keys` | Installed as `/etc/dropbear/authorized_keys` (never tracked by git; the examples ship `authorized_keys.example`) |
| `packages.config` | `CONFIG_PACKAGE_…=y` lines on top of the profile |
| `feeds.conf` | Extra feeds appended to `feeds.conf.default` |
| `files/` | Copied into the image root after the tree's `files/` |

`site.conf` settings are applied once, on first boot (for the 5 GHz radio once
it registers, about 30 s later); later changes made on the router are kept.

## Secrets

Everything in a site ends up in the image in **clear text**. Keep Wi-Fi
passphrases, password hashes and private keys out of images you share, and
set up VPN keys (WireGuard, NetBird setup keys) on the router after flashing.
`sites/.gitignore` keeps your own sites and any `authorized_keys`, `*.key`,
`*.pem`, `*.psk` and `*.secret` file out of git.

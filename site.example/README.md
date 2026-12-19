# Site customisation

`scripts/gl-be3600/build.sh -p <profile> -s <site-dir>` reads, all optional:

| File | Effect |
|---|---|
| `site.conf` | First-boot settings: hostname, time zone, LAN address and domain, SSH, root password hash, Wi-Fi country/SSIDs/key |
| `authorized_keys` | Installed as `/etc/dropbear/authorized_keys` |
| `packages.config` | Extra `CONFIG_PACKAGE_…=y` lines on top of the profile |
| `feeds.conf` | Extra feeds, appended to `feeds.conf.default` |
| `files/` | Copied into the image root after the tree's `files/` |

Copy this directory to `site/` (ignored by git) or keep your own outside the
tree. Everything in a site ends up in the image in clear text: keep
passphrases and private keys out of images you share, and configure VPN keys
on the router after flashing.

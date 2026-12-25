# AGENTS.md

NixOS flake for all machines. Home Manager runs as a NixOS module, so one
`nixos-rebuild switch` applies both.

**This repo is public.** Never add secrets, password hashes, private keys, IP
addresses, disk serial numbers or anything from the private `nix-secrets` repo.
Public SSH keys are fine.

## Layout

| Path | What |
|---|---|
| `hosts/nixos/<host>/` | one folder per machine, found automatically |
| `hosts/common/core/` | applied to every host |
| `hosts/common/opt/` | opt-in modules, imported by a host |
| `home/<user>/<host>.nix` | that user's home on that host, found automatically |
| `home/<user>/common/` | shared home modules |
| `modules/common/host-spec.nix` | `hostSpec`: hostname, username, `isServer`, ... |
| `docs/zfs.md` | ZFS on naviserver |

## Hosts

- **zenhammer**: personal desktop.
- **naviserver**: k3s and podman server on a laptop, with GNOME for basic use.
  Dual boots Windows.

## Rules

- **Do not push.** Commit only when asked. The user pushes.
- Changes in `hosts/common` or `home/*/common` affect every host. Keep defaults
  as they are and let the new host opt in.
- Use `config.hostSpec.*` instead of repeating a hostname or username.
- New files must be `git add`ed, or the flake does not see them.
- Never change `system.stateVersion` or `networking.hostId` on an installed host.
- Never format, partition or run destructive `zfs`/`zpool` commands without
  explicit approval. `nvme0` and `nvme1` swap between boots: use labels or
  `/dev/disk/by-id`.

## Secrets

Handled by sops-nix. The encrypted files live in the private `nix-secrets` input.

- Personal devices use the defaults: shared `secrets.yaml`, user key installed.
- Servers use their own file and do not get the user key:
  ```nix
  hostSecrets = {
    file = "${config.hostSpec.hostName}.yaml";
    installUserKey = false;
  };
  ```
- After a change in that repo: `nix flake update nix-secrets`, then rebuild.

## Build and check

```bash
nixos-rebuild build  --flake .#<host>          # check only
nixos-rebuild switch --flake .#<host> --sudo   # apply
```

Use `--sudo`, not `sudo nixos-rebuild`: fetching `nix-secrets` needs the user's
SSH agent.

Without Nix or access to the secrets, evaluate with a stub:

```bash
mkdir -p /tmp/stub && echo '{}' > /tmp/stub/secrets.yaml
docker run --rm --network host -v "$PWD":/src:ro -v /tmp/stub:/stub:ro nixos/nix \
  nix --extra-experimental-features "nix-command flakes" eval --raw \
  --override-input nix-secrets path:/stub --no-write-lock-file \
  path:/src#nixosConfigurations.<host>.config.system.build.toplevel.drvPath
```

When touching shared modules, compare the other host's result before and after.

## naviserver must stay unattended

It runs 24/7, and after a power cut someone non-technical may switch it on.
Everything has to come up without a login or keyboard:

- keep suspend and hibernate blocked, and `systemd.enableEmergencyMode = false`
- keep `nofail` on `/data`, and no disk password at boot
- NixOS stays the default boot entry
- run services in k3s or declare them; `podman run` does not survive a reboot

## Known issues

- zenhammer may fail to evaluate on a clean store: Apple replaced `SF-Pro.dmg`, so
  the hash pinned by `apple-fonts` no longer matches.
- `home-manager switch --flake .#user@host` in `README.md` is outdated. The flake
  has no `homeConfigurations`.

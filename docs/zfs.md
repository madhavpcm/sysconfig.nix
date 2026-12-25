# ZFS on naviserver

Pool `data`: a mirror of one 225 GB partition on each SSD, about 217 GB usable.
The system itself is on ext4, not ZFS.

```
partitions -> mirror -> pool "data" -> datasets
```

| Dataset | Mounted at | Settings |
|---|---|---|
| `data/files` | `/data/files` | |
| `data/media` | `/data/media` | `recordsize=1M`, for large files |
| `data/k3s` | `/data/k3s` | `quota=60G`; k3s does not use it yet |

The pool and datasets were made by hand. Nix only mounts the pool, checks it
regularly (scrub) and trims the SSDs.

## Everyday

```bash
zpool status -x                                # healthy?
zfs list -o name,used,avail,quota,mountpoint   # space
sudo zfs create data/<name>                    # new dataset
sudo zfs set quota=80G data/k3s                # maximum, "none" removes it
```

Make a dataset when something needs its own snapshots, limit or backup. Otherwise
use a folder. Moving files between datasets is a full copy.

## Snapshots

```bash
sudo zfs snapshot data/files@before-cleanup
zfs list -t snapshot
cp /data/files/.zfs/snapshot/before-cleanup/<file> /data/files/   # restore one file
sudo zfs destroy data/files@before-cleanup
```

`zfs rollback` resets the whole dataset and loses everything newer. Prefer copying
files back. Deleted files keep using space while a snapshot still holds them.

## Backup to an external drive

A mirror is not a backup. Setting up the drive **erases it**, and Windows cannot
read it afterwards.

```bash
# once
ls -l /dev/disk/by-id | grep usb
sudo zpool create -o ashift=12 -O compression=lz4 backup /dev/disk/by-id/<usb-drive>

# every time
nix shell nixpkgs#sanoid
sudo zpool import backup             # skip right after creating it
sudo $(which syncoid) data/files backup/files
sudo $(which syncoid) data/media backup/media
sudo zpool export backup             # always, before unplugging
```

Keep the drive unplugged between backups.

## Dump one snapshot to a file

For any external drive, without erasing it. exFAT, NTFS and ext4 work; FAT32 does
not, because files there cannot exceed 4 GB. GNOME mounts drives under
`/run/media/$USER/<label>`.

```bash
D=/run/media/$USER/<label>
N=files-$(date +%F)

sudo zfs snapshot data/files@$N
sudo zfs send -nvc data/files@$N                 # size, writes nothing
df -h "$D"                                       # enough space?
sudo zfs send -c data/files@$N > "$D/$N.zfs"

(cd "$D" && sha256sum $N.zfs > $N.zfs.sha256)    # to check it later
zstream dump < "$D/$N.zfs" | tail -3             # readable to the end?
sync && udisksctl unmount -b /dev/disk/by-label/<label>
```

Restore into a **new** dataset, then copy back what you need:

```bash
(cd "$D" && sha256sum -c $N.zfs.sha256)
sudo zfs receive data/files-restored < "$D/$N.zfs"
```

The file cannot be browsed, and one damaged spot can make all of it unusable. It is
good for a one-off copy. For regular backups use the ZFS drive above: it only sends
changes and can be browsed.

## When an SSD fails

`zpool status` shows `DEGRADED`, and `/data` keeps working. Replace the SSD, make a
225 GB partition of type `bf01` on it, then:

```bash
sudo zpool replace data <old-device> /dev/disk/by-id/<new-ssd>-partN
zpool status data                    # wait for the resilver to finish
```

This only covers `/data`. If the NixOS SSD dies, the system must be reinstalled.
Then run `sudo zpool import data`, adding `-f` only if it says another system used
the pool.

## Careful

- `zfs destroy` and `zpool destroy` do not ask. Preview with
  `sudo zfs destroy -nv <dataset>`.
- Do not use `-f` to get past an error before you understand it.
- Always use `/dev/disk/by-id` names. `nvme0` and `nvme1` swap between boots.
- In our shell `ls` is an alias. In scripts and `$(...)`, use `command ls`.
- Never let Windows initialize or format partitions it does not recognize.
- Try to stay below 80% full. ZFS slows down after that.

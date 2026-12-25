# Build script for crun-krun

## Dependencies

- Podman or Docker
- Tar
- Gzip

## Build

This will build `crun-binary.tar.gz`:
```shell
git clone https://github.com/raphaelcoeffic/build-crun-krun.git
cd build-crun-krun
./build.sh
```

The versions are set at the top of the `Dockerfile` (Debian 13 by default) and
the sources are downloaded during the build. They have to fit together: libkrun
1.x needs libkrunfw 5.x. libkrun 2.x is not compatible with this setup.

### Newer kernel

libkrunfw's own kernel is often a few releases behind. To use the current one
from [kernel.org](https://www.kernel.org) (same series, currently 6.12):

```shell
./build.sh --build-arg KERNEL=6.12.123
```

This kernel doesn't have libkrun's own patches, so there is no TSI: containers
that need the network have to use `krun.use_passt=1`. `krun.disks` works.

## Install

```shell
sudo tar xf crun-binary.tar.gz -C /usr/local
sudo ldconfig
```

## Using `krun` runtime

### Docker

Add the following to `/etc/docker/daemon.json`:
```json
{
    "runtimes": {
        "krun": {
            "path": "krun"
        }
    }
}
```

### Podman

The necessary configuration for `krun` is already included in newer Podman versions.
If it isn't in the version you are using, please refer to the
[Podman documentation](https://github.com/containers/common/blob/main/docs/containers.conf.5.md).

For example:
```shell
podman run --rm --runtime krun --annotation krun.use_passt=1 \
  --annotation krun.cpus=2 --annotation krun.ram_mib=1024 debian uname -r
```

## Disk images

By default, everything a microVM reads or writes goes through a shared folder
(virtio-fs). `krun-disks.patch` adds the annotation `krun.disks` to crun, which
attaches disk images as real virtual disks (`/dev/vda`, `/dev/vdb`, ...). That
is faster, and needed for nested Podman, for example.

- It takes a comma-separated list of raw images or block devices.
- Paths are the ones inside the container, so mount the image into it as well.
- Add `:ro` to a path to attach the disk read-only.
- The disk has to be mounted by the program in the microVM, running as root.

```shell
truncate -s 10G disk.img && mkfs.ext4 disk.img
podman run --rm --runtime krun -v ./disk.img:/disk.img \
  --annotation krun.disks=/disk.img debian \
  sh -c 'mount /dev/vda /mnt && df -h /mnt'
```

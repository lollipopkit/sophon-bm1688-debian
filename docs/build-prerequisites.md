# Build Prerequisites

当前 `bm1688-linux` 目录里的 `make rootfs` 依赖以下主机条件：

- Linux x86_64 主机
- `mmdebstrap`
- `zstd`
- `tar`
- root 权限

可选但推荐：

- `qemu-user-static`
- `binfmt-support`
- `fakeroot`

## 最小安装示例

Debian/Ubuntu:

```bash
sudo apt update
sudo apt install -y mmdebstrap qemu-user-static binfmt-support fakeroot zstd
```

## 当前仓库状态

已经具备：

- `fetch-artifacts`
- `repack-rootfs`
- `stage-image`

当前尚未直接执行 `make rootfs` 的原因：

- 本机没有 `mmdebstrap`
- 当前会话不是 root

## 建议顺序

1. 先装好主机构建依赖。
2. 执行 `sudo make -C bm1688-linux rootfs`。
3. 再执行 `make -C bm1688-linux repack-rootfs`。
4. 最后执行 `make -C bm1688-linux stage-image`。

## 常见问题

### `tar: ./sys/...: File shrank by ... bytes`

这是把运行时伪文件系统一起打包时的典型现象，常见于：

- `sysfs`
- `procfs`
- `run`
- `dev`

这些目录里的内容会动态变化，不应该进入离线 rootfs tarball。

`bm1688-linux/scripts/build-rootfs.sh` 现在会在最终打包前清理并重建这些运行时目录，因此如果你已经拉到最新脚本，重新执行一次即可。

另外，脚本现在会在 `chroot` 配置阶段自动挂载：

- `/proc`
- `/sys`
- `/dev`
- `/dev/pts`
- `/dev/shm`
- `/run`

配置结束后再自动卸载，因此 `systemctl enable` 一类操作会更干净。

### `rm: cannot remove ... Read-only file system`

这通常说明上一次失败后，`chroot` 里残留了挂载点，例如：

- `sysfs`
- `proc`
- `devtmpfs`
- `tmpfs`

先卸载，再删除输出目录：

```bash
sudo umount bm1688-linux/out/rootfs/chroot/dev/pts 2>/dev/null || true
sudo umount bm1688-linux/out/rootfs/chroot/dev/shm 2>/dev/null || true
sudo umount bm1688-linux/out/rootfs/chroot/dev 2>/dev/null || true
sudo umount bm1688-linux/out/rootfs/chroot/proc 2>/dev/null || true
sudo umount bm1688-linux/out/rootfs/chroot/run 2>/dev/null || true
sudo umount bm1688-linux/out/rootfs/chroot/sys 2>/dev/null || true
sudo rm -rf bm1688-linux/out/rootfs
```

如果普通卸载失败，再用 lazy unmount：

```bash
sudo umount -l bm1688-linux/out/rootfs/chroot/dev/pts 2>/dev/null || true
sudo umount -l bm1688-linux/out/rootfs/chroot/dev/shm 2>/dev/null || true
sudo umount -l bm1688-linux/out/rootfs/chroot/dev 2>/dev/null || true
sudo umount -l bm1688-linux/out/rootfs/chroot/proc 2>/dev/null || true
sudo umount -l bm1688-linux/out/rootfs/chroot/run 2>/dev/null || true
sudo umount -l bm1688-linux/out/rootfs/chroot/sys 2>/dev/null || true
sudo rm -rf bm1688-linux/out/rootfs
```

# Complete Build Workflow

这份文档描述当前仓库已经验证过的完整构建链路：

1. 从远端 BM1688 设备抓取启动资产
2. 在 x86_64 Linux 主机构建 Debian 13 arm64 rootfs
3. 将 rootfs 重打包为 `rootfs.tgz` / `rootfs_rw.tgz`
4. 组织 `stage/` 中间目录
5. 从远端抓取 `socbak` 基底
6. 在本地生成可直接复制到 SD 卡根目录的最终文件

当前方案明确保持：

- 官方 `bootloader + kernel + DTB`
- Debian 13 userland
- 本地生成最终 `out/sdcard-root/`

当前方案明确不做：

- 不切换到 Debian 原生内核
- 不修改官方 `boot.itb`
- 不把官方二进制作为仓库默认受控内容提交

## 1. 目录与产物

仓库关键目录：

- `config/rootfs/`：rootfs 包列表、APT 源、MOTD
- `scripts/`：构建脚本
- `docs/`：设计和流程文档
- `vendor/`：外部抓取或下载的非仓库源码资产
- `out/`：本地构建产物

关键产物：

- `out/rootfs/chroot/`
- `out/rootfs/debian-13-arm64-rootfs.tar.zst`
- `out/package/rootfs.tgz`
- `out/package/rootfs_rw.tgz`
- `out/stage/`
- `out/sdcard-root/`

## 2. 主机要求

推荐主机：

- x86_64 Linux
- Debian / Ubuntu

构建依赖：

- `mmdebstrap`
- `qemu-user-static`
- `binfmt-support`
- `fakeroot`
- `zstd`
- `pigz`
- `u-boot-tools`
- `e2fsprogs`
- `dosfstools`
- `tar`
- `sudo`

建议安装命令：

```bash
sudo apt update
sudo apt install -y \
  mmdebstrap qemu-user-static binfmt-support fakeroot \
  zstd pigz u-boot-tools e2fsprogs dosfstools
```

如果要通过 SSH 抓取设备文件，还需要 Python 依赖：

- `paramiko`

如果仓库内已有虚拟环境，可直接使用 Makefile 默认逻辑；否则安装：

```bash
python3 -m pip install --user paramiko
```

## 3. 远端设备要求

当前文档默认远端设备：

- 已能正常启动
- 可 SSH 登录
- 当前有可用的官方启动链和分区布局

默认环境变量：

```bash
export BM1688_HOST=192.168.31.162
export BM1688_USER=linaro
export BM1688_PASSWORD='你的密码'
```

## 4. 仓库自检

在正式构建前，先做最小自检：

```bash
cd /home/lk/proj/sophon-bm1688-debian
make check
```

这一步只校验脚本和配置文件是否齐全，不会生成镜像。

## 5. 抓取设备启动资产

这一步从现有设备抓取当前可工作的官方启动资产和元信息。

执行：

```bash
cd /home/lk/proj/sophon-bm1688-debian
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts
```

输出目录：

```text
vendor/device-192.168.31.162/
```

默认抓取内容：

- `boot.itb`
- `fip.bin`
- `boot.scr.emmc`
- `multi.its`
- `rootfs_rw.tgz`（若远端存在）
- `uname` / `cmdline` / `os-release` / `ip-link` / `mount` / `df`

如需抓取 `/media/root-ro` 快照：

```bash
BM1688_FETCH_ROOT_RO=1 \
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts
```

注意：

- 这一步只做读取，不应修改远端分区
- `root-ro` 快照很大，默认关闭

## 6. 构建 Debian 13 rootfs

这一步会在本地生成 `Debian 13 arm64` 的 chroot 和压缩包。

执行：

```bash
cd /home/lk/proj/sophon-bm1688-debian
sudo make rootfs
```

如需预置默认用户密码：

```bash
cd /home/lk/proj/sophon-bm1688-debian
sudo BM1688_DEFAULT_PASSWORD='your-strong-password' make rootfs
```

输出：

- `out/rootfs/chroot/`
- `out/rootfs/debian-13-arm64-rootfs.tar.zst`

当前 rootfs 默认行为：

- 用户名默认 `linaro`
- `eth0` DHCP
- 默认启用 `systemd-networkd`
- 默认启用 `ssh`
- 默认禁用 `PasswordAuthentication`
- 只有显式传入 `BM1688_DEFAULT_PASSWORD` 才开启密码登录

## 7. 重打包 rootfs

将构建好的 rootfs 转成后续封装所需的 `tgz` 包。

执行：

```bash
cd /home/lk/proj/sophon-bm1688-debian
sudo make repack-rootfs
```

输出：

- `out/package/rootfs.tgz`
- `out/package/rootfs_rw.tgz`

说明：

- `rootfs.tgz` 来自 `out/rootfs/chroot`
- `rootfs_rw.tgz` 当前为最小 overlay 空包

## 8. 组织 stage 中间目录

把“远端启动资产”和“本地生成 rootfs”组织成稳定输入目录。

执行：

```bash
cd /home/lk/proj/sophon-bm1688-debian
make stage-image
make validate-stage
```

输出：

```text
out/stage/
```

其中应包含：

- `boot/boot.itb`
- `boot/fip.bin`
- `boot/boot.scr.emmc`
- `boot/multi.its`
- `package/rootfs.tgz`
- `package/rootfs_rw.tgz`
- `meta/source-device-manifest.json`
- `meta/source-build.json`

如果 `validate-stage` 失败，先不要继续封装 SD 卡目录。

## 9. 抓取 socbak 基底

当前本地最终封装依赖远端设备已经跑出的 `socbak` 输出目录。

默认远端路径：

```text
/socrepack/socbak/output
```

抓取命令：

```bash
cd /home/lk/proj/sophon-bm1688-debian
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-socbak-base
```

输出目录：

```text
vendor/socbak-base/device-192.168.31.162/
```

当前最少需要的文件：

- `fip.bin`
- `partition32G.xml`
- `sparse-file-boot`
- `sparse-file-recovery`

说明：

- `sparse-file-rootfs` 当前不需要抓回，本地会用 Debian 13 的 `rootfs.tgz` 替换
- 如果远端 `socbak` 输出不在默认路径，可设置 `BM1688_SOCBAK_OUTPUT`

## 10. 本地封装 SD 卡根目录

这是当前链路的最后一步，会在本地生成可直接拷到 SD 卡根目录的文件集。

执行：

```bash
cd /home/lk/proj/sophon-bm1688-debian
sudo make pack-sdcard-local
```

输出：

```text
out/sdcard-root/
```

当前封装逻辑：

- 使用远端 `socbak` 提供的：
  - `fip.bin`
  - `partition32G.xml`
  - `sparse-file-boot`
  - `sparse-file-recovery`
- 使用本地生成的：
  - `rootfs.tgz`
  - `rootfs_rw.tgz`
- 通过本地宿主机工具和 `qemu-aarch64-static` 包装官方 `mk_gpt`
- 产出 `boot.scr`、各分区 `.cmd/.scr`、`gpt.gz`、分片后的 `.gz` 数据包

## 11. 最终产物检查

建议至少检查以下三类内容：

1. 文件清单

```bash
find out/sdcard-root -maxdepth 1 -type f | sort
```

2. 分片完整性

```bash
for f in out/sdcard-root/*.gz; do gzip -t "$f"; done
```

3. U-Boot 脚本头

```bash
file out/sdcard-root/*.scr
```

当前一套正常产物至少应包含：

- `BOOT`
- `boot.cmd`
- `boot.scr`
- `boot_emmc.cmd`
- `boot_emmc.scr`
- `boot_fip.cmd`
- `boot_fip.scr`
- `boot_emmc-*.cmd`
- `boot_emmc-*.scr`
- `fip.bin`
- `partition32G.xml`
- `gpt.gz`
- `boot.*.gz`
- `recovery.*.gz`
- `misc.*.gz`
- `rootfs.*.gz`
- `rootfs_rw.*.gz`
- `clawbox-sdcard-manifest.json`

## 12. 刷机方式

当前目录 `out/sdcard-root/` 的设计目标是：

- 将目录内全部文件复制到 SD 卡根目录
- 由板子从 SD 卡启动后执行刷写脚本

推荐做法：

1. 将 SD 卡格式化为 FAT32
2. 清空根目录
3. 把 `out/sdcard-root/` 下全部文件复制到 SD 卡根目录
4. 插入板子并按板子当前的 SD 启动方式上电
5. 观察串口或板载指示灯，等待刷写完成

## 13. 首次启动后验证

刷写完成后，至少验证：

1. 板子能正常启动到 Debian 13 用户态
2. `eth0` 能通过 DHCP 获取地址
3. `ssh` 能启动
4. `apt update` 正常
5. `uname -a` 仍对应官方内核/BSP

建议命令：

```bash
ip -br a
systemctl status ssh --no-pager
systemctl status systemd-networkd --no-pager
cat /etc/os-release
uname -a
```

## 14. 常见问题

### `tar: ./sys/...: File shrank by ... bytes`

这是把运行时伪文件系统打进 rootfs 时常见的报错。当前 `build-rootfs.sh` 已在打包前清理：

- `/dev`
- `/proc`
- `/run`
- `/sys`
- `/tmp`

正常重跑即可。

### `Read-only file system`

通常是前一次失败后 `chroot` 里残留挂载。先卸载再重跑：

```bash
sudo umount -l out/rootfs/chroot/dev/pts 2>/dev/null || true
sudo umount -l out/rootfs/chroot/dev/shm 2>/dev/null || true
sudo umount -l out/rootfs/chroot/dev 2>/dev/null || true
sudo umount -l out/rootfs/chroot/proc 2>/dev/null || true
sudo umount -l out/rootfs/chroot/run 2>/dev/null || true
sudo umount -l out/rootfs/chroot/sys 2>/dev/null || true
sudo rm -rf out/rootfs
```

### `sudo: unable to resolve host <hostname>`

这是主机 `/etc/hosts` 与 `hostname` 不一致，不一定影响构建，但建议修复。

### `mkimage: command not found`

安装：

```bash
sudo apt install -y u-boot-tools
```

### `qemu-aarch64-static: Could not open '/lib/ld-linux-aarch64.so.1'`

说明 `out/rootfs/chroot` 未准备好或已损坏。重新执行：

```bash
sudo make rootfs
```

### `./mk_gpt: No such file or directory`

当前脚本已经处理了这个相对路径问题。如果再次出现，先确认：

- `vendor/official/socbak/socbak/binTools/mk_gpt` 存在
- `out/rootfs/chroot/lib/ld-linux-aarch64.so.1` 存在
- `sudo make pack-sdcard-local` 使用的是当前最新脚本

## 15. 清理策略

当前 `make clean` 只清理：

```text
out/rootfs/
```

如果你要全量重建，建议手动删除：

```bash
rm -rf out/local-pack out/package out/stage out/sdcard-root
```

不要默认删除：

- `vendor/device-*`
- `vendor/socbak-base/*`

因为这些需要重新从设备抓取。

## 16. 当前限制

- `vendor/official` 里的官方工具不属于默认仓库受控源码，应通过外部下载或本地缓存恢复
- 目前文档覆盖的是已验证过的“本地 socbak 封装”路径
- `prepare-sdcard-root` 当前只是转发到 `pack-sdcard-local`
- 尚未恢复“直接基于官方 `sdcard.tgz` 重封装”的通路

## 17. 推荐最短流程

如果从零开始，推荐按这个顺序跑：

```bash
cd /home/lk/proj/sophon-bm1688-debian
make check

BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts

sudo make rootfs
sudo make repack-rootfs
make stage-image
make validate-stage

BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-socbak-base

sudo make pack-sdcard-local
```

完成后，把：

```text
out/sdcard-root/
```

中的全部文件复制到 SD 卡根目录。

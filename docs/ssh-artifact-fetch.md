# SSH Artifact Fetch

当你暂时没有完整 SOPHGO SDK，但手上有一台已启动的 BM1688 设备时，可以先通过 SSH 提取最关键的厂商资产。

## 默认抓取内容

- `/boot/boot.itb`
- `/boot/fip.bin`
- `/boot/boot.scr.emmc`
- `/boot/multi.its`
- `/media/root-rw/.rootfs_rw.tgz`
- 设备信息：
  - `uname -a`
  - `/proc/cmdline`
  - `/etc/os-release`
  - `ip -br link`
  - `mount`

## 可选抓取内容

- `/media/root-ro` 的只读根文件系统快照

默认不抓这个快照，因为通常接近数 GB。只有在显式设置 `BM1688_FETCH_ROOT_RO=1` 时才会拉取。

## 用法

```bash
cd bm1688-linux
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts
```

如需抓取 root-ro 快照：

```bash
BM1688_FETCH_ROOT_RO=1 \
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts
```

## 输出位置

```text
bm1688-linux/vendor/device-<host>/
```

## 安全说明

- 脚本需要 SSH 密码，仅用于当前设备调试。
- 默认不会修改远端文件。
- 只会在远端短暂读取和打包 `/media/root-ro`，不会覆盖系统分区。

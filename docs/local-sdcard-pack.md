# Local SD Card Pack

当远端设备可以完成 `socbak` 分区导出，但无法在设备上完成最终 `sdcard` 封装时，可以在本地继续。

本地封装方案：

- 复用远端 `socbak` 导出的：
  - `fip.bin`
  - `partition32G.xml`
  - `sparse-file-boot`
  - `sparse-file-recovery`
- 使用本地生成的：
  - `rootfs.tgz`
  - `rootfs_rw.tgz`
- 通过 `qemu-aarch64-static` 包装官方 ARM64 `mk_gpt`
- 使用宿主机原生 `mkimage`、`mkfs.ext4`、`e2fsck`、`resize2fs`、`fsck.fat`

## 依赖

- `qemu-aarch64-static`
- `u-boot-tools`
- `e2fsprogs`
- `dosfstools`
- `pigz`
- `sudo`

## 操作顺序

```bash
cd bm1688-linux
make validate-stage
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-socbak-base
sudo make pack-sdcard-local
```

## 输出

- 最终产物统一落在本地 `out/sdcard-root/`
- 该目录下文件可直接复制到 SD 卡根目录

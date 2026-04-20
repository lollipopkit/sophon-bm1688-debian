# SD Card Root Preparation

`prepare-sdcard-root` 的目标是生成一个可以直接拷到 SD 卡 FAT32 根目录的工作区。

当前恢复状态下，仓库内可用的可靠路径是：

1. 先通过 `fetch-socbak-base` 抓取远端 `socbak` 产物基底
2. 再执行 `pack-sdcard-local`

## 当前可用模式

```bash
cd bm1688-linux
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-socbak-base

sudo make pack-sdcard-local
```

## 输出

最终目录输出到：

```text
out/sdcard-root/
```

其中内容可直接复制到 SD 卡根目录。

## 说明

- `BM1688_REPACK_DIR` 模式和 `BM1688_BASE_SDCARD_TGZ` 模式未在本次恢复中重建
- 当前优先保留已经验证过的 `local socbak pack` 路径

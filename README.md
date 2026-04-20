# BM1688 Linux

这个目录用于承载 BM1688 设备的 Linux 镜像构建资产，当前目标是：

- 保留 SOPHGO 官方 `bootloader + kernel + DTB`
- 生成可替换的 `Debian 13 (trixie) arm64` rootfs
- 后续再接入官方 SDK 的 package/repack 流程

当前阶段只做第一层骨架：

- 计划文档
- rootfs 构建脚本
- 包清单和 `apt` 源配置
- 本地构建入口
- 通过 SSH 拉取设备必需文件
- 将 Debian rootfs 重打包为官方 SDK 常用 `rootfs.tgz`
- 校验 `stage/` 中间目录
- 本地基于 `socbak` 基底封装 SD 卡根目录

## 目录结构

- `docs/`：计划、约束、后续接入说明
- `config/rootfs/`：Debian 13 rootfs 配置
- `scripts/`：构建脚本

完整流程请直接看：

- `docs/complete-build-workflow.md`

## 快速开始

先在 x86_64 Linux 主机准备：

- `mmdebstrap`
- `qemu-user-static`
- `binfmt-support`
- `fakeroot`
- `xz-utils`
- `zstd`

然后执行：

```bash
cd bm1688-linux
make rootfs
make repack-rootfs
make stage-image
make validate-stage
```

默认产物会输出到：

```text
bm1688-linux/out/rootfs/
```

镜像工作目录会输出到：

```text
bm1688-linux/out/stage/
```

最终 SD 卡根目录会输出到：

```text
bm1688-linux/out/sdcard-root/
```

如果要从现有设备拉取官方启动资产和 overlay 包：

```bash
cd bm1688-linux
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts
```

拉取结果默认会放到：

```text
bm1688-linux/vendor/device-192.168.31.162/
```

如需额外抓取 `/media/root-ro` 全量快照，再显式开启：

```bash
BM1688_FETCH_ROOT_RO=1 \
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-artifacts
```

如果你确实需要预置密码用户，显式传环境变量：

```bash
cd bm1688-linux
sudo BM1688_DEFAULT_PASSWORD='your-strong-password' make rootfs
```

如果要从远端 `socbak` 结果继续在本地完成最终 SD 卡根目录封装：

```bash
cd bm1688-linux
BM1688_HOST=192.168.31.162 \
BM1688_USER=linaro \
BM1688_PASSWORD=linaro \
make fetch-socbak-base
sudo make pack-sdcard-local
```

## 当前不做的事

- 不直接改官方 `boot.itb`
- 不切换到 Debian 原生内核
- 不在仓库内提交官方 BSP 二进制
- 不默认内置任何未核查 license 的第三方二进制
- 不在这个阶段直接生成最终可刷写 `sdcard.tgz`

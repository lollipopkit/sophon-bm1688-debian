# BM1688 Debian 13 Build Plan

## 背景

当前设备是 BM1688 平台，官方 BSP 默认用户态为 Ubuntu 20.04，启动链和外设支持强依赖厂商 BSP。为降低风险，本阶段采用：

- Debian 13 userland
- 官方 BM1688 kernel
- 官方 BM1688 bootloader
- 官方板级 DTB/DTBO

## 本阶段目标

1. 在 x86_64 Linux 主机上生成 `Debian 13 arm64` rootfs tarball。
2. 约束 rootfs 只包含最小系统能力：
   - `systemd`
   - `openssh-server`
   - `sudo`
   - `networkd`/`netplan` 相关基础包
   - 常用排障工具
3. 为后续接入 SOPHGO SDK 重打包流程保留稳定目录结构。

## 构建原则

- 不碰官方 boot 链，先只替换 rootfs。
- 第一版以串口、SSH、联网、`apt` 正常为验收标准。
- NPU、多媒体、厂商 runtime 放到第二阶段。
- 所有构建文件统一落到 `bm1688-linux/`。

## 计划步骤

1. 建立 rootfs 构建脚手架和包清单。
2. 生成 Debian 13 arm64 rootfs tarball。
3. 增加首启用户、SSH、网络和最小安全基线。
4. 衔接官方 SDK 的 `rootfs.tgz` / `rootfs_rw.tgz` 打包流程。
5. 最后才处理厂商 `.deb` 和运行时兼容性。
6. 在没有完整 SDK 的情况下，先允许通过 SSH 从现有设备提取启动资产和 overlay 包。
7. 在本地组织一个稳定的 stage 目录，作为后续 SDK 打包或 SD 卡刷机输入。

## 已知风险

- 厂商用户态包可能依赖 Ubuntu 20.04 的库版本。
- Debian 13 与官方 service 布局可能存在差异。
- 若直接换内核，NPU/多媒体能力高概率失效，因此当前明确不做。

## 下一阶段

- 确认当前板型对应的官方 `defconfig`、DTS、DTB。
- 引入 SDK 外部目录变量，不把官方二进制提交进仓库。
- 设计 `repack-rootfs` 和 `sdcard-image` 脚本。
- 增加通过 SSH 抓取 `boot.itb`、`fip.bin`、`boot.scr.emmc`、`multi.its`、`rootfs_rw.tgz` 和 root-ro 快照的脚本。
- 输出统一 `stage/` 工作目录，明确哪些文件来自设备、哪些文件来自本地构建。

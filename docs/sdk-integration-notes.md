# SDK Integration Notes

后续接入官方 SDK 时，约束如下：

- 官方 SDK、源码包、刷机包不提交到仓库。
- 统一通过外部路径变量引用，例如：
  - `BM1688_SDK_ROOT`
  - `BM1688_SDCARD_TGZ`
- `bm1688-linux` 只保存：
  - 构建脚本
  - 配置文件
  - 文档
  - 可审计的补丁

## 预期后续脚本

- `scripts/repack-rootfs.sh`
- `scripts/import-vendor-sdk.sh`
- `scripts/build-sdcard-image.sh`

## 接入顺序

1. 用官方 SDK 构建一版原厂镜像并记录板型信息。
2. 将 `Debian 13 rootfs` 替换进 `rootfs.tgz`。
3. 保持 `boot.tgz` 和官方 kernel/DTB 不变。
4. 用 SD 卡刷机做第一轮验证。

## 没有完整 SDK 时的替代路径

允许先通过 SSH 从现有设备提取以下文件，作为本地调试输入：

- `/boot/boot.itb`
- `/boot/fip.bin`
- `/boot/boot.scr.emmc`
- `/boot/multi.its`
- `/media/root-rw/.rootfs_rw.tgz`
- `/media/root-ro` 的 tar 快照（可选，默认关闭）

这条路径适合：

- 验证 rootfs 替换流程
- 做 boot 资产留档
- 做板型信息归档

这条路径不替代完整 SDK，只能作为前期调试与资产留存方案。

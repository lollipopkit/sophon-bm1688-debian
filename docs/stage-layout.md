# Stage Layout

`stage/` 是一个中间工作目录，不是最终刷机包。

目的：

- 把设备抓取到的 boot 资产和本地生成的 Debian rootfs 放到统一位置
- 给后续 SDK 重打包或 SD 卡镜像生成提供稳定输入
- 明确资产来源，避免混淆“设备原件”和“本地生成件”

## 目录结构

```text
out/stage/
  manifest.json
  boot/
    boot.itb
    fip.bin
    boot.scr.emmc
    multi.its
  package/
    rootfs.tgz
    rootfs_rw.tgz
  meta/
    source-device-manifest.json
    source-build.json
```

## 来源规则

- `boot/` 来自 SSH 抓取的现有设备
- `package/rootfs.tgz` 来自本地 `make repack-rootfs`
- `package/rootfs_rw.tgz` 默认来自本地空 overlay 包
- `meta/` 记录来源和构建时间

## 不变量

- 不在这个目录里做 destructive 修改
- 不把 stage 目录提交到 git
- 不在这里伪造“最终可刷写”状态；缺少官方 SDK 的情况下，它只是中间产物

# 阶段 0-N｜iPhoneOS 日志探针云端构建方案

**状态。** 本地准备完成，等待确认 GitHub 仓库及可见性。constructor 离线构建成果已通过 Chat 验收并冻结。本工程的三份探针输入与该验收版本逐字节一致，构建前会核对 `SOURCES.sha256`。

## 构建与费用

[workflow](.github/workflows/build.yml) 只接受手动触发，使用标准 `xcode-27` Runner。构建前核对 Xcode 27.2（`27B52`）和 `iphoneos27.2` SDK。用 Xcode 的 Clang 和链接器直接编译现有 constructor 与 `os_log` 适配源码，目标为 iPhoneOS arm64，最低 iOS 15.6。Framework 采用 iOS 的平面包结构，包含动态二进制与 `Info.plist`。链接时禁用链接器生成的 ad hoc 签名。运行器只依赖镜像自带的工具。 [Runner 镜像清单](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md#xcode) · [Apple Bundle 结构](https://developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle)

公开仓库的标准 Runner 免费。当前 workflow 的任务仅在公开仓库运行，避免误用私人仓库额度或产生费用。远程仓库的选择、公开源码和触发运行均待用户确认。拟提交的范围为本目录内的探针源码、构建文件、workflow 和说明。产物步骤只接收检查完成的归档及其摘要，保留 7 天。 [GitHub 标准 Runner 计费说明](https://docs.github.com/en/actions/reference/runners/github-hosted-runners#standard-github-hosted-runners-for-public-repositories)

## 预期产物与验收

归档 `stage0n-ios-arm64.tar.gz` 包含：

| 产物 | 验收 |
| --- | --- |
| `Stage0NCtor.framework` | iPhoneOS 平面 Framework。二进制为 ARM64 `MH_DYLIB`，最低 iOS 15.6，SDK 27.2，安装名为 `@rpath/Stage0NCtor.framework/Stage0NCtor`，无签名命令 |
| `libstage0n_ctor_oslog.dylib` | Framework 二进制的逐字节副本，供独立检查 |
| `INSPECTION.json`、`BUILD_AND_INSPECT.txt` | 检查 iPhoneOS 设备平台、constructor 初始化项、`os_log` 导入、系统库依赖和构建标识。日志保留符号、加载命令与反汇编 |
| `SHA256SUMS` | 核对归档内文件。归档另有独立 SHA-256 文件 |

固定构建标识为 `YYG_0N_CTOR build=0N-20261201-69f4a4629ac74cac982add840b3ce5bc`。通过云端检查表示编译、链接和包装达标。实际 constructor 执行需要后续获准的宿主加载与设备日志，使用已初步验证的爱思助手 USB 通道核对该标识。

本地 GitHub CLI 与 Git 凭据未确认登录，Codex GitHub 连接的账户身份已确认。本轮只在本地准备工程，没有创建远程仓库、推送、触发 Runner 或处理签名凭据和游戏文件。

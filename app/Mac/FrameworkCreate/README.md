# FrameworkCreate（macOS）

把共享静态库 `core.a` 打成 macOS `Core.xcframework`。

## 内容

- `Headers/`：umbrella `Core.h` + `module.modulemap`（Swift 可 `import Core`）
- `Info.plist`：framework 元数据
- `scripts/package_xcframework.sh`：host `.a` → `Core.xcframework`
- `scripts/install_macpro.sh`：覆盖 MacSDK + 挂到 MacPro
- `scripts/run_macpro.sh`：编译并启动 `release/Mac/MacPro`
- `scripts/export_macpro.sh`：Release 编译、ad-hoc 签名，导出 `release/Mac/share/MacPro.zip`

## 一键入口

```bash
./app/core/scripts/build_mac.sh
```

流程：

1. 本机编 `.a` → `release/Mac/a/macos`
2. 打 XCFramework → `release/Mac/MacSDK/Core.xcframework`
3. 安装到 → `release/Mac/MacPro/Frameworks/Core.xcframework`
4. 编译 `MacPro` 并启动

临时发给同事：

```bash
./app/Mac/FrameworkCreate/scripts/export_macpro.sh
```

产物是 `release/Mac/share/MacPro.zip`。同事解压后右键打开，需要 Apple 芯片和 macOS 27。

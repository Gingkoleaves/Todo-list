# 留白 Liubai

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Rust 原生透明桌面日记，支持 Windows 和 Linux。不需要 PowerShell、Python 或 SQL 数据库。

## About · 关于留白

留白（Liubai）是一款用 Rust 构建的透明桌面待办与轻日记应用，让计划、进度和随手记录自然融入桌面。你可以按项目分组管理事项，原地编辑描述、拖拽调整分组，并通过归档回顾完成记录与持续天数。半透明界面、彩色分组和简洁排版，让信息清晰可见；系统托盘支持随时唤起、隐藏与退出，普通浮动窗口可自由切换前后层级。

应用支持 Windows 与 Linux，提供可安装的发行包和可选的开机自启。数据保存在本地加密文件中，无需数据库；源码采用 MIT 许可证，欢迎使用、修改和分发。

## 安装

在 [Releases](https://github.com/Gingkoleaves/Todo-list/releases) 下载：

- Windows 10/11 x64：`Liubai-1.0.1-windows-x64-setup.exe`，双击安装，提供桌面/开始菜单快捷方式与卸载程序。
- Ubuntu 24.04 / 同等 glibc 的 Debian 系 Linux x64：`.deb` 安装包；其他兼容发行版可用 `.tar.gz`。

安装包暂未代码签名。Linux 透明、定位支持取决于桌面合成器；Wayland 通常限制精确窗口位置。

## 界面预览

透明分组列表，以及分组折叠、归档事项和持续天数展示。

| 分组列表 | 折叠与归档 |
| --- | --- |
| <img src="docs/images/grouped-todos.png" alt="透明桌面分组待办列表" width="360" /> | <img src="docs/images/archived-todos.png" alt="分组折叠与归档持续天数" width="360" /> |

## 使用

- 点击顶部时间条收起/展开；拖动移动，锁定按钮禁止移动及缩放。
- 底部白色横杠调整高度，滚轮滚动，无可见滚动条。
- 新建组和事项支持 Enter 或右侧对钩。点击组标题切换折叠并选中组。
- 事项点击后原地编辑标题和描述，自动保存；拖到整个组区域可换组，列表边缘自动滚动。
- 勾选归档后显示持续天数，archived 按钮控制每组归档显示，选中时加粗。
- 非空组不能删除，日常组不可删除；删除事项是直接删除，请谨慎操作。
- 右键时间条 → 导入旧版日记 → 填写 `entries.json` 所在目录。按 ID 去重，保留原文件。

顶部右侧“自启”滑动开关控制登录后自动启动，默认关闭。Windows 使用当前用户 Run 项，Linux 使用 XDG Autostart，无需管理员权限。

## 数据

- Windows：`%LOCALAPPDATA%\Liubai\diary.enc`，使用当前 Windows 用户的 DPAPI 加密。
- Linux：`$XDG_DATA_HOME/liubai`（默认 `~/.local/share/liubai`），AES-256-GCM；密钥 `key.bin` 权限 0600、目录 0700。
- 备份为 `diary.bak`，同样加密。卸载不删除个人数据。Linux 备份须同时保留密钥；Windows 密文依赖原用户凭据。两个平台的密文不能直接互换。
- 旧归档未记录完成时间时显示“时长未知”，不伪造历史日期。
- 数据损坏或解密失败时停止写入并显示错误，原文件保留。

## 构建

Rust 1.92+；项目固定 GUI 依赖并提交 Cargo.lock。

```sh
cargo test --locked
cargo build --release --locked
```

Windows 使用 MSVC 工具链；运行 Inno Setup 7 的 `ISCC.exe packaging/windows.iss` 生成安装包。
Linux 需要 gcc、pkg-config 和桌面图形运行库；运行 `sh packaging/linux.sh` 生成 deb 和 tar.gz。中文字体建议安装 `fonts-noto-cjk`。
`liubai --smoke-test` 只用于开发验证，普通使用直接从应用菜单启动。

Windows 透明层显式启用 DWM alpha 合成，绕过部分 OpenGL 驱动错误报告透明能力导致的黑底。

## 历史

旧 PowerShell 原型及 `.bat` 启动器已从当前源码中移除，可从历史提交恢复。当前 Windows 入口为 `liubai.exe`，Linux 入口为 `liubai`，均不依赖脚本解释器。
历史恢复见 [VERSION_HISTORY.md](VERSION_HISTORY.md)。

## 开源许可

本项目源码采用 [MIT License](LICENSE)，允许任何人使用、复制、修改、分发、再许可和商业使用。分发时需保留版权声明和许可证文本。第三方依赖仍遵循各自许可证。

## 自动发布

每次推送到 `main`，GitHub Actions 会测试并构建 Windows/Linux 安装包，只有两个平台全部成功后才发布 Release。版本号采用 `v基础版本-build.运行编号`，每次提交独立保留，不覆盖旧版本；重复运行同一次 CI 会更新同一个构建版本。

Windows CI 验证无控制台子系统、实际安装/卸载与文件一致性；Linux CI 验证 GUI 启动、deb 和 tar.gz 包内容。全部下载附带 SHA-256 校验文件。

[查看发布 CI](https://github.com/Gingkoleaves/Todo-list/actions/workflows/release.yml) · [下载最新版本](https://github.com/Gingkoleaves/Todo-list/releases/latest)

### 应用图标

任务栏、Windows 桌面快捷方式、安装程序和 Linux 应用菜单使用统一的薄荷绿记事页图标。Windows 程序内嵌多尺寸图标（16–256 px），快捷方式随安装更新。图标源文件与生成脚本位于 `packaging/generate-icons.py`，开发时可用 Pillow 重新生成。

## 后台与窗口行为

- 点击界面 × 或按 Alt+F4 隐藏到系统托盘，进程继续运行；隐藏前保存修改。
- Windows 托盘图标左键切换显示/隐藏，右键菜单提供“显示留白”“隐藏留白”“退出留白”。Linux 通过托盘菜单操作。
- 只有“退出留白”结束程序；时间行右键菜单也保留退出入口。
- 窗口采用普通浮动层级，点击可位于其他普通窗口上方，切换到其他应用后可被覆盖，不强制置顶或置底。锁定按钮仅锁定移动与缩放。
- Linux 桌面需要支持 AppIndicator 系统托盘（GNOME 需启用对应扩展）。

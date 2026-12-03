# 留白 · Python/Tkinter 历史原型

本分支 `legacy-tkinter` 保存留白最早的 Python/Tkinter 原型，供回顾、对比及恢复使用。**它早于 Rust 重构，但不是紧接 Rust 重构之前使用的版本。**

## 版本顺序

| 阶段 | 技术与定位 | 源码位置 |
| --- | --- | --- |
| 最早原型 | Python + Tkinter，先是大窗口，后改为透明窄列表 | 本分支 |
| Rust 重构前的版本 | PowerShell + WPF，逐步加入分组折叠、归档、拖拽、锁定等功能 | [Rust 重构前的最后一个提交](https://github.com/Gingkoleaves/Todo-list/tree/36c7c9a43fe8a9ac69c0a1141e6456e2d1903ba0)，入口 `Diary.ps1` |
| 当前应用 | Rust 原生桌面程序，提供安装包和加密存储 | [main 分支](https://github.com/Gingkoleaves/Todo-list/tree/main) / [Releases](https://github.com/Gingkoleaves/Todo-list/releases) |

普通使用请下载当前 Release。本分支不作为当前应用的安装入口。

## 本分支包含什么

- [`legacy-tkinter-v1`](https://github.com/Gingkoleaves/Todo-list/tree/legacy-tkinter-v1)：最初的大窗口原型，含项目侧栏、按日期记录任务与描述、完成勾选。
- [`legacy-tkinter-v2`](https://github.com/Gingkoleaves/Todo-list/tree/legacy-tkinter-v2)：270 像素宽的透明纵向列表，也是本分支当前 `app.py` 的版本。

这些源码是从开发聊天中留存的创建和修改记录恢复后补入 Git 的，提交时间是恢复时间，并非当时实际开发提交；不代表每一个中间修改都已完整保存。

## 当前原型的操作

- 顶部日期可拖动；窗口置顶，背景通过透明色处理。
- 项目名、任务标题及描述纵向显示，高度随内容变化。
- 底部「＋ 新建」先询问项目名，再弹窗填写标题和描述。
- 右侧勾选完成；双击文字编辑或删除。
- 右键菜单可切换前一天、后一天、今天或关闭。

此版尚不具备后来 WPF / Rust 版的 archived 分区、事项跨组拖拽、原地编辑、锁定和加密存储。

## 运行方式

这是面向 Windows 的源码原型，使用 Python 标准库 Tkinter；透明色窗口设置依赖 Windows，不保证在 Linux 上直接运行。

原项目已验证环境为 Conda `comfyenv`（Python 3.10）。在包含 `app.py` 的目录打开 PowerShell 后运行：

```powershell
& 'D:\Miniconda3\envs\comfyenv\python.exe' .\app.py
```

其他机器可使用含 Tkinter 的 Conda 环境，将解释器路径替换为对应环境的 `python.exe`。本历史分支仅恢复源码，未附安装包或原启动脚本。

## 数据说明

数据自动保存到 `app.py` 同目录的 `entries.json`，是**未加密的明文 JSON**。备份时保留该文件，请勿将个人日记提交到公开仓库。

该版本采用 `projects` 下嵌套 `tasks` 的结构，与后续 WPF 版和 Rust 版不同。当前 Rust 的旧版导入面向 WPF 数据，不能假设它能直接导入本 Tkinter 版本的数据；需要先进行结构转换。

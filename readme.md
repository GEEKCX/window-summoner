<img align="left" width="75" height="75" src="misc/icon_480.png">

# 呼来唤去 — 全局老板键

<figure>
    <img src="misc/demo1.gif">
    <!-- <figcaption>演示</figcaption> -->
</figure>


## 功能

- 召唤：为任意程序自定义老板键，随叫随到
- 绑定：为当前窗口绑定老板键，来去自如
- 工作区：将窗口显示状态保存为工作区，一键切换
- 退出：按热键退出 / 强杀当前前台应用，对标 macOS 的 Cmd+Q

### 可选

- 开机自启、最小化到托盘
- 多种窗口匹配模式，自动 / 进程、类名、标题
- 唤起新窗口时隐藏其他已唤起的窗口
- 用最小化代替隐藏
- 打开/关闭过渡动画

## 截图
<div>
<figure>
    <img width="380" src="misc/screenshot1.png">
    <!-- <figcaption>召唤配置</figcaption> -->
</figure>
<figure>
    <img width="380" src="misc/screenshot2.png">
    <!-- <figcaption>绑定配置</figcaption> -->
</figure>
<figure>
    <img width="380" src="misc/screenshot3.png">
    <!-- <figcaption>工作区配置</figcaption> -->
</figure>
<figure>
    <img width="380" src="misc/screenshot4.png">
    <!-- <figcaption>设置</figcaption> -->
</figure>
</div>

## 下载

> 更新时请覆盖上一个版本，配置会保留

[![](https://img.shields.io/badge/download-latest-orange.svg)](https://github.com/john-walks-slow/window-summoner/releases/latest)

## Q&A

**开机自启失效？**

可能是因为勾选了可执行文件属性中的“以管理员身份运行此程序”。建议取消勾选那个，而是勾选呼来唤去设置中的“以管理员身份运行”。

**无法操作 UWP 窗口和系统窗口？**

请尝试勾选“以管理员身份运行”。有部分系统窗口还是无法操作，我需要研究一下 -.-

**使用进程+类名模式时无法隐藏窗口？**

有些应用的窗口类名是动态生成的，可能需要手动修改类名的表达式（或留空类名）。

**还原工作区后窗口叠放顺序不正确？**

这个问题没找到好的解决方案，完美还原叠放顺序速度太慢。目前只保证活跃窗口在最前方，其他窗口叠放顺序可能有变化。

## 开发

本项目依赖 [AutoHotkey_H](https://github.com/thqby/AutoHotkey_H)（标准 AutoHotkey v2 缺少 `UMap`、`Array.Map`、`NewThread` 等 API，直接运行会报错）。

1. 下载 [最新 release](https://github.com/thqby/AutoHotkey_H/releases)，解压到 `C:\Program Files\AutoHotkey\ahk_h v2.1-alpha.28\`
2. 用该目录下的 `AutoHotkey64.exe` 运行 `app.ahk`（或 `app.ahk --no-gui` 后台启动）
3. 打包：安装 [Bandizip](https://www.bandizip.com/) 与 AutoHotkey 自带的 Ahk2Exe，执行 `compile.bat`；若 AHK_H 版本号不同，需同步修改该脚本里的 `/bin` 路径

## Todos
- [ ] 在隐藏状态下退出程序或隐藏失败时托盘无法正确更新。
- [ ] 研究一下是否能够操作系统窗口。
- [ ] 支持为每个程序配置额外选项，如静音、隐藏托盘、启动参数、是否以管理员身份运行等。（待定）
- [x] 在设置中增加以管理员权限运行的选项。解决在以管理员权限运行时开机自启失效的问题。
- [x] 更丰富的捕获方式配置，支持匹配窗口标题、进程、类名
- [x] 用 GUI 嗅探窗口信息
- [x] 在托盘菜单中列出目前隐藏的窗口，允许单独还
- [x] 切换工作区时复原窗口位置、大小

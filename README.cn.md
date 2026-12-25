# Scratchpad · macOS 菜单栏便签

[English](README.md)

Scratchpad 是一款 macOS 菜单栏便签工具。用全局快捷键就能唤出置顶窗口，随时写 Markdown 笔记、粘贴截图。

## 主要功能

- 用标签页管理多份笔记，支持 Markdown 和代码语法高亮、自动续写列表和内嵌图片。
- 在独立窗口离线预览 Mermaid 图表，编辑时自动刷新。
- 自动保存笔记到 `~/Library/Application Support/Scratchpad/tabs.plist`，启动时恢复标签页和窗口位置。

## 使用方式

1. 按 `Shift + Command + D` 显示或聚焦笔记窗口。窗口已有焦点时，按此快捷键会保存并隐藏窗口。
2. 点击 `+` 或按 `Command + T` 新建标签页，点击当前标签页的名称即可重命名，拖动标签页可调整顺序。
3. 按 `Command + V` 粘贴图片或截图，按 `Command + S` 手动保存。
4. 将光标放在用三反引号包围的 `mermaid` 代码块内，按 `Option + Command + M` 预览图表。

若要修改全局快捷键或主题，点击笔记窗口底部的 **设置**、菜单栏中的 Scratchpad 图标，或选择 **设置…**；**主题模式** 提供 **深色 / 浅色 / 护眼 / 跟随系统** 四项，切换后即时生效并自动记住。点击快捷键录入区，按下新组合键，再点击 **保存**。

## 构建与运行

需要 macOS 13 或更高版本、Swift 5.9 或更高版本，以及 Xcode 或 Xcode Command Line Tools 提供的 macOS SDK。

```sh
bash scripts/build-app.sh
open dist/Scratchpad.app
```

脚本生成供本机使用的 ad-hoc 签名应用包，并打包随项目提供的 Mermaid 渲染器。日常开发可用 `swift build` 编译，使用 `swift test` 运行测试。

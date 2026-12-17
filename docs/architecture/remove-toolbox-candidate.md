# 温油工具箱下线与“我的”设置入口调整

2026-12-16 · 移动端候选，待负责人确认

本次基于 `708ebaaf`，保留负责人已确认的首页首行。工具箱的目录、详情页、离线词库、生成脚本和专用测试资源一起移除。移动端不再依赖 Web 的工具数据，后端和 Foundation 无需改动。

## 在手机上核对

| 状态 | 操作与预期 |
| --- | --- |
| 登录且资料就绪 | 打开“我的”。收藏夹、表情包、油卡、设置依次排列。点设置进入账号设置，再返回原页。 |
| 窄屏或大字 | 四项放不下一行时优先排成两行两列，设置仍在油卡右侧。向上滑动至资料区离开视口后，只有主题、动态、参与、回复四个内容页签吸顶。 |
| 表情包不可用 | 其余入口平均分配空间，设置仍可点。 |
| 资料加载中或失败 | 顶栏保留一个设置入口，失败时可重试或退出当前账号。 |
| 游客 | 登录行下方直接显示偏好与帮助，可进入外观、主题帖字号、编辑器工具栏和故障诊断。 |
| 历史地址 | 旧目录及详情在应用路由内回到“我的”，不带回参数。没有新增 Android 外部链接。 |

[普通字号](https://github.com/morenk/wenyousite-mobile/blob/b5810663a7b5ef4933604a9a841c63f4bd342896/test/features/app_shell/goldens/main_tabs_me_360.png?raw=true) · [双倍字号](https://github.com/morenk/wenyousite-mobile/blob/b5810663a7b5ef4933604a9a841c63f4bd342896/test/features/app_shell/goldens/main_tabs_me_320_2x.png?raw=true) · [深色大字](https://github.com/morenk/wenyousite-mobile/blob/b5810663a7b5ef4933604a9a841c63f4bd342896/test/features/users/goldens/me_page_320_2x_dark.png?raw=true) · [游客](../../test/features/users/goldens/me_guest_400_light.png)

## 验证范围

- 把新检查放到 `708ebaaf` 上运行，游客和已登录的个人页仍显示工具箱，已登录时的设置入口还在页签旁。新版本已通过这组检查，以及从入口进入账号设置再返回的检查。
- 定向运行以下 8 个文件，共 115 项通过。包含设置、旧地址、资料刷新、页面视觉、明暗主题、宽度与字体缺字对照。

```text
test/features/users/me_settings_entry_test.dart
test/features/users/me_page_visual_test.dart
test/features/app_shell/main_tabs_layout_test.dart
test/app_shell_test.dart
test/features/users/me_page_test.dart
test/tool/font_format_probe_test.dart
test/features/settings/appearance_settings_page_test.dart
test/features/users/me_page_relation_counts_test.dart
```

- 回归覆盖 6 种屏宽、7 档字号及表情包开启和关闭两种状态，共 84 种组合。沿用原布局时，有 13 种组合会让设置单独占一行。调整列数后，油卡和设置在全部组合中均保持相邻。以 400dp 宽、双倍字号、开启表情包为例，功能区高度从 178dp 减至 106dp，系统字号和最小触控范围保持不变。
- 单独运行 `test/features/threads/thread_tag_input_test.dart`，18 项通过。首次完整检查仅有两张 320dp 常规字号的主题标签编辑截图不同，明暗模式各 329 个像素。用移除工具箱前的 `708ebaaf` 复测，实际截图与移除后字节一致。差异在背景设置行的“角色扮演”文字，标签编辑弹层无变化。仅同步对应两张基线。
- 固定 Foundation `v7.6.0`。后端 `4e525c50cb16ee169e82f61f51be81da455e0a59` 对应 API `5.45.0-dev.20261215.2`。公网兼容性检查仅读取数据。本次没有修改后端契约、生成客户端或 Android 配置。
- [Web 同步移除工具箱](https://github.com/morenk/wenyousite-frontend/pull/114) 的旧页面和嵌入地址返回站内 404。两端没有部署顺序依赖。

## 本地检查与安装包

- Windows 本地 `npm run check:apk -- -TestConcurrency 3` 通过。Flutter 测试通过 7,832 项，跳过 1 项须显式启用的 Sentry 真实回执检查。Windows 工具测试通过 52 项。格式、应用和生成客户端静态分析、契约再生成、架构、22 个模块文档和 175 个移动端 API 的覆盖检查均通过。
- 对应 Git 目录摘要为 `lib` 树 `bc68e4f4f050198d9680262fbea23e44680390c6` 与 `test` 树 `b9947d5e92eada08b171607e224d6941e7b939d7`。
- 独立候选 `wenyou-debug-settings-B05E9158D722.apk`，应用名“温油站 Debug”，包名 `site.wenyou.app.debug`，版本 `0.12.0-debug`，构建号 `102`，最低 API 26，仅含 `arm64-v8a`。签名方案 v2 校验通过，证书与上次候选一致。
- APK 大小 114,303,185 字节。SHA-256 为 `B05E9158D722D12157E8409D049023499EAA90B1236929CCEC5071413F6D9B4C`。上次首页已确认的包摘要以 `BA6BB889` 开头，两包版本号一致。
- 核对 APK 内的 Flutter Debug 程序，路由、个人主页面、内容页签及功能区共 5 个源文件与已检查版本一致，未检出工具箱页面、生成器和入口。构建使用默认 API `https://wenyou.site/api/v1`。
- 构建日志提示 `flutter_image_compress_common` 与 `photo_manager` 后续需要迁移 Kotlin Gradle 插件，并提示 SDK XML 读取版本差异。未改动原生依赖或工具链。
- 本次打包完成时，ADB 未列出设备，未执行覆盖安装或热重载。负责人对上次首页首行的确认继续有效。此次工具箱移除与设置入口调整仍待真机验收。

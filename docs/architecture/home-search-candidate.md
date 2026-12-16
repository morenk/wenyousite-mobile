# 首页宽搜索与分类下方筛选

2026-12-17 · 移动端候选，待负责人真机验收

> 负责人选择只同步任务分支，手机保持首页版。以下安装与验证记录对应提交 [56c57b8f](https://github.com/morenk/wenyousite-mobile/commit/56c57b8fc18b29b2535976803f2187a0149de6a4)。任务分支随后同步了 `dev` 的 `eda53955`，包含已验收的长帖阅读与跳转优化。手机未覆盖为同步版本。

本轮延续 [移动端 PR #153](https://github.com/morenk/wenyousite-mobile/pull/153)，基于 `b5810663`。负责人此前确认了旧安装包问题和当时的同排布局，随后要求加宽搜索框，把推荐排序和状态移到分类下方。原验收记录保留在[主栏与功能页布局候选](mobile-ui-space-candidate.md)。本版同时包含[工具箱下线与个人设置入口调整](remove-toolbox-candidate.md)。

## 布局与操作

| 360dp 默认字号 | 400dp 已选条件 | 320dp 双倍字号、深色 |
| --- | --- | --- |
| [![首页及底部导航](https://github.com/morenk/wenyousite-mobile/blob/56c57b8fc18b29b2535976803f2187a0149de6a4/test/features/app_shell/goldens/main_tabs_home_360.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/56c57b8fc18b29b2535976803f2187a0149de6a4/test/features/app_shell/goldens/main_tabs_home_360.png?raw=true) | [![演绎、最近活跃、招募中](https://github.com/morenk/wenyousite-mobile/blob/56c57b8fc18b29b2535976803f2187a0149de6a4/test/features/home/goldens/home_filters_400_light.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/56c57b8fc18b29b2535976803f2187a0149de6a4/test/features/home/goldens/home_filters_400_light.png?raw=true) | [![大字下的排序与状态菜单](https://github.com/morenk/wenyousite-mobile/blob/56c57b8fc18b29b2535976803f2187a0149de6a4/test/features/home/goldens/home_filters_320_dark_2x.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/56c57b8fc18b29b2535976803f2187a0149de6a4/test/features/home/goldens/home_filters_320_dark_2x.png?raw=true) |

以上为 Flutter 测试渲染，使用固定字体和示例数据。左侧含系统安全区和底栏，另两张仅含首页内容。以 360dp 默认字号、没有公告的场景为例，从顶部安全区下缘测量。

- 首行保留品牌，右侧搜索从 48dp 图标入口扩为约 242dp 宽的搜索框。整框可点，进入全站搜索时自动聚焦。动态入口也进入同一页面，主题内搜索保留原行为。
- 第二行选分类，短线标记当前分类。第三行左侧用浅底标记当前排序，右侧状态菜单与搜索框右边缘对齐。空间不足时先隐藏辅助图标，再缩短排序名称，最后才改成两个菜单。
- 新增筛选行占用 48dp，首卡距安全区下缘由 104dp 变为 152dp。向下浏览时筛选行移出，常驻区域仍为 96dp。向列表开头回滑即可重新筛选，改变条件才回到新列表开头。
- 保留原有分类横滑、下拉刷新、分页、公告和详情返回行为。没有改动线上 API、会话、存储、依赖、系统字体或 Android 配置。

## Windows 验证

与后端 `origin/dev` 和公网 `/meta` 核对至 `1ab27fa3`，API `5.45.0-dev.20261215.2` 与本地固定来源 `4e525c50` 一致，契约与接入指南无变化。Foundation 远端最新正式版和本地锁定均为 `v7.6.0`。

- 改动前运行新的布局和焦点用例，旧版搜索入口实测仅 48dp，无法直接点选三种排序，进入搜索未自动聚焦。
- 改动后以 320、360、390、400、430、600dp 和 1、1.15、1.3、1.5、1.7、1.85、2 倍字号，分别检查默认和已筛选状态，共 84 组。核验文字完整、48dp 点击区、右边缘对齐、读屏名称和选中状态。
- 首页与四个主栏结合检查搜索框右侧点按、输入和返回、分类与排序、回滑筛选、状态菜单及切换主栏。另跑 `flutter test --no-pub test/features/threads/thread_detail_page_test.dart --plain-name "首页整卡进入详情，返回后保留已加载首页"`，通过 1 项。
- 本次 Git 目录摘要为 `lib` 树 `d6ae8cc6cc7b0e7bb5a9c66d41db552687fa4b73`、`test` 树 `2b5f1ff51e0c651f5caad399e3968f489edb92fe`。仅使用此版本的独立 APK 做真机核对。

```powershell
npm run candidate:apk -- test/features/home test/app_shell_test.dart test/features/app_shell/main_tabs_layout_test.dart test/features/app_shell/maintenance_notice_test.dart test/features/search test/core/widgets/wenyou_selection_surfaces_test.dart -TestConcurrency 2
```

格式检查覆盖 1,644 个 Dart 文件，应用及生成客户端全量静态分析均为零问题。上述六条路径中的 139 项测试通过。当前为普通交互调整，集成门禁在负责人验收后、合并前执行。

## 独立 APK 与保留数据覆盖安装

- Windows 任务目录 `D:\codex-worktrees\mobile-remove-toolbox\wenyousite-mobile`，任务分支 `codex/20261216-remove-toolbox-mobile`。使用默认 API `https://wenyou.site/api/v1`，未执行自动化业务写入或热重载。
- `wenyou-debug-home-03E61F903A82.apk`，温油站 Debug，包名 `site.wenyou.app.debug`，版本 `0.12.0-debug`，构建号 `102`。最低 API 26，单包仅含 `arm64-v8a`，114,303,185 字节。
- SHA-256 为 `03E61F903A821E32C5836CFB8FCA387877F9B300C852D7411DB2705ACAD881B6`。已验证 APK v2 签名与原设备 Debug 证书一致。解包比对首页、筛选、搜索、个人功能区、个人页和路由共 7 个源码文件，均与工作区匹配。未检出旧同排顶栏类和工具箱入口、页面实现。
- 构建保留 `flutter_image_compress_common`、`photo_manager` 需要迁移 Kotlin Gradle 插件的提示。本次未更改工具链或插件版本。
- 负责人明确选择保留数据切到首页版。原阅读候选的 SHA-256 前缀为 `EE12D40987F3`。两份应用同名同版本，首页候选没有纳入独立长帖阅读任务的改动。
- 通过 `npm run dev` 配合 `--no-hot --no-resident --no-pub --use-application-binary` 安装已核对的 APK。安装前确认 2509FPN0BC 为 ARM64，当前用户原包哈希符合预期，没有其他 Flutter 调试会话占用。安装保护禁止卸载和清空应用数据。
- 北京时间 2026-12-17 05:32:55 已覆盖更新 Debug 包。首次安装时间仍为 2026-12-16 13:22:43。手机内 `base.apk` 大小和 SHA-256 与本地候选完全一致，启动后进程存在。未操作 Profile 或正式包。安装后只读核对了首页无障碍节点，未检查个人登录内容和本地草稿。
- 设备宽 1200px、密度 480dpi、默认字号，即 400dp。以安全区下缘为起点，品牌和搜索框位于前 48dp，搜索点击区为 282 × 48dp。四个分类位于 48 至 96dp，排序和状态位于 96 至 144dp。实测“最新发布”处于选中状态，三个排序和“全部状态”均可点按。该记录仅证明布局和读屏选中标识，尚待负责人确认手感。

## 任务分支同步

负责人授权将 `origin/dev` 的 `eda53955` 同步到首页任务分支。已保留新版分类下方排序、搜索聚焦、已知父楼的回复直达和原路返回。合并两侧验收记录时保留工具箱下线结果。同步后未构建替换包、未覆盖手机、未合入 `dev`。

受影响的 17 个 Dart 文件格式无变化，应用全量静态分析、架构检查和 22 个模块的文档检查通过。以下 12 条测试路径共 329 项通过。

```powershell
flutter test --no-pub --concurrency=2 --reporter expanded test/features/home test/app_shell_test.dart test/features/app_shell/main_tabs_layout_test.dart test/features/app_shell/maintenance_notice_test.dart test/features/search test/core/widgets/wenyou_selection_surfaces_test.dart test/features/threads/thread_detail_page_test.dart test/features/threads/thread_legacy_reply_navigation_test.dart test/features/users/public_user_page_test.dart test/features/users/me_page_test.dart test/features/posts/post_replies_resume_test.dart test/core/navigation/wenyou_page_transitions_test.dart
```

## 负责人真机复验

- [ ] 打开“温油站 Debug”。确认品牌右侧为宽搜索框，下一行是分类，排序和状态在分类下方。
- [ ] 点按搜索框靠右的空白，直接输入文字。返回首页，确认列表位置和条件未丢失。
- [ ] 切到“演绎”，点“最近活跃”，选“招募中”。向下浏览时观察筛选收起，稍微回滑后改为“最新发布”，确认从新结果第一张卡开始。
- [ ] 在“我的”从油卡旁打开“设置”再返回，确认没有温油工具箱入口。核对登录态和本地草稿。
- [ ] 有条件时复查大字、深色、读屏和减少动态效果。以上自动检查及安装核对均不代替负责人验收。

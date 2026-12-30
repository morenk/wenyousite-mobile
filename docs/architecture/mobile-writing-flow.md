# 移动端发言创作验证记录

状态为视觉与功能候选，Windows 高风险门禁已通过，待负责人真机验收。

## 范围与基线

- 独立工作树 `D:\codex-worktrees\5311\wenyousite-mobile`，分支 `codex/20261229-mobile-writing-flow`，起点 `be9aa9b7200261868ee7a621e3a36eb3e2e16172`。
- 沿用公共提交 `759467f927435e53fad375fabe75742089c7d09c` 同步的 API `5.46.0-dev.20261217.1` 来源。只读镜像 `origin/dev`、固定来源与公网 `GET /api/v1/meta` 同为 `62fccd45bd12176c3bf091cb60b3233253c47c78`。相对原来源 `a18ad716` 契约目录和移动指南无差异。Foundation 已获取远端标签，最新正式版及锁定版均为 `v7.6.1`。
- 不改接口、生成代码或其他端。保持原草稿摘要，不增加预览功能。回复上下文由阅读切片负责。[#164](https://github.com/morenk/wenyousite-mobile/pull/164) 的未确认请求迁移独立验收，本切片不改其目标分配、迁移和幂等逻辑。光标校验包含实际存储目标，草稿迁到另一存储位置时旧光标自动失效。

## 复现与实现边界

- 缩小测试上限至 3 个码点，打开 `😀𠮷`，原实现计为 4，期望为 2。在 `😀甲` 中以 UTF-16 区间 `[2, 3)` 替换为 `𠮷😀`，应得到 `😀𠮷😀`，光标为 6。原实现拒绝粘贴。完整 Markdown `**😀**` 应计 5，原工具栏以可见文本长度计 2。三项已在改动前失败。这是本地构造的边界回归，未取得负责人真机原始输入。
- 富文本使用最终序列化结果计数，粘贴被拒不污染正文计数。余量从上限的 90% 开始显示。动态与评论沿用原子编辑器的码点校验，标题沿用提交时去除首尾空白的规则。保存和发表前仍执行各自业务校验。
- 仅本机新建楼层和回复快照附带可选 `caret`，保存版本、内容及目标摘要和编辑坐标，不落盘 Delta。账号切换、换稿、插入新引用、不同回复位置或校验失败不复用旧光标。常用骰子只保存合法表达式，原会话内上次成功输入与手动保存的组合分开。
- 单图、成功项、在途项和原有媒体标识处理沿用原流程。图片重试不触发发表，用户重新点击后仍走原请求确认与幂等保护。

## Windows 完整门禁与候选包

2026-12-30 01:42 至 02:19 在独立工作树执行 `npm run check:apk -- -TestConcurrency 5`，退出码 0。Android 构建使用 1 个 Gradle worker，关闭并行与常驻守护进程，堆上限为 1536 MiB。应用源码摘要见下节。完整日志保留在本机 `build/writing-gate1.log`，SHA-256 为 `40386840f81a18666588275a89861fb92951a184902ca306a2d7efd26b40b72f`。

- OpenAPI 和固定来源检查通过，重新生成客户端及诊断路由无漂移，线上只读 `GET /meta` 和 `GET /threads?limit=1` 兼容。移动端范围 175/175，按既有规则排除 96 项。
- 全仓格式 1669 个文件无变化。应用与生成客户端分析均为零问题，架构通过，22 个模块文档完整。
- `flutter test --concurrency=5` 覆盖 `test/`，7970 项通过，0 项失败，1 项跳过。未设置 `WENYOU_VALIDATE_SENTRY`，没有执行 `test/core/diagnostics/diagnostic_live_receipt_test.dart` 的真实回执验证。Windows 发布工具 52 项全部通过。
- `build/app/outputs/flutter-apk/app-debug.apk` 于 2026-12-30 02:19:33 生成，114388457 字节，SHA-256 为 `082ac4afdc470b49442e317e0dcf1642e671b613f081e91f3164754f3b61c057`。使用 Android SDK 的 `aapt dump badging` 读取包名 `site.wenyou.app.debug`、应用名“温油站 Debug”、版本 `0.13.0-debug`、构建号 104、最低 API 26，仅含 `arm64-v8a`。
- 构建提示 `flutter_image_compress_common`、`photo_manager` 仍使用 Kotlin Gradle Plugin，另有 SDK XML 版本警告。本切片未修改依赖、构建配置和 SDK。

## 门禁前定向复核

相对公共提交 `759467f9`，文案复核后的 24 个变更应用文件按下文相同方法计算 SHA-256 为 `3747f549aeb4072a099e38c3bbaf4823572043dc0ccb5f89e605a438af0adc56`。图片批量状态经 `media_ui.dart` 公开入口使用，两个单图失败详情改用上传任务的 `resolvedPresentation.message`。本机常用骰子的加载和保存失败统一使用 `UserFacingFailure` 与 `WenyouFailureView`，手动重试。

2026-12-30 在 Windows 独占窗口复测。再次获取远端标签及 `origin/dev`，版本与基线一致。线上只读元信息返回 Markdown 5，固定来源为 4，两者均在应用支持范围内。

- `flutter test --no-pub --concurrency=1` 运行 `test/features/editor/editor_dice_presets_test.dart`、`test/user_facing_copy_test.dart`、`test/features/moments/moment_upload_retry_actions_test.dart`、`test/features/editor/editor_pending_images_test.dart`、`test/features/moments/moment_upload_experience_test.dart`，共 36 项通过，覆盖常用骰子读取失败、修复数据后手动重试与回填、两张明暗截图、全局文案和图片失败操作。
- `npm run architecture:check` 通过，未新增内部跨模块依赖。超过 700 行的变更文件经复核，页面保留已有交互编排，光标、常用骰子、余量和图片状态已独立，未引入超过 1200 行的文件。
- `test/features/editor/thread_compose_page_test.dart` 与 `test/features/moments/moment_pages_test.dart` 使用 `--name '失败.*重试'` 复测 4 项通过。先前含竖线的筛选表达式在 Windows 批处理解析时出错，未计入测试结果。

## 文案复核前的定向验证

相对公共提交 `759467f9`，24 个变更的 `lib/` 文件按路径排序，逐行取相对路径、空格和 Git blob ID，以 LF 连接且末尾无换行，UTF-8 数据的 SHA-256 为 `6dab2401ee0b74d00b82866c1fc33e27abaee4454b57535b124ce8b0e71203c0`。此摘要只标识本轮应用源码，不代表安装包或真机画面。

- 31 个变更 Dart 文件的 `dart format --output=none --set-exit-if-changed` 与 `dart analyze` 均通过，分析零问题。`git diff --check` 通过，七个修改模块保留全部 14 节和共同来源。`dart run tool/check_docs.dart` 核对 22 个模块通过。
- 修改后第一轮 `flutter test --no-pub` 运行 `test/features/editor/writing_length_test.dart`、`test/features/editor/rich_editor_session_test.dart`、`test/features/moments/capability_text_limits_test.dart`，46 项通过。
- 首轮定向分析发现粘贴用例直接调用实验接口及两处代码风格问题。已改用仓库测试助手并调整写法。首次 Golden 生成因内存紧张中止，治理分配测试窗口后改为单进程、单 worker 顺序执行，每轮编译前复核物理可用内存大于 2.2 GiB 和虚拟可用内存大于 3.2 GiB。
- 第一组 `flutter test --no-pub --concurrency=1` 共 39 项通过。范围为 `test/features/editor/writing_length_test.dart`、`test/features/posts/post_local_caret_test.dart`、`test/features/editor/editor_pending_images_test.dart`、`test/features/moments/moment_upload_experience_test.dart`、`test/features/posts/post_identity_composer_bar_test.dart`、`test/features/editor/editor_dice_presets_test.dart`。
- 第二组同一命令运行 204 项，全部通过。范围为 `test/features/drafts/content_drafts_sheet_test.dart`、`test/features/editor/editor_dice_insertion_test.dart`、`test/features/editor/rich_editor_session_test.dart`、`test/features/moments/capability_text_limits_test.dart`、`test/features/drafts/content_drafts_controller_test.dart`、`test/features/posts/post_identity_submission_test.dart`、`test/features/posts/post_composer_local_draft_test.dart`、`test/features/posts/post_replies_page_test.dart`、`test/features/threads/subthread_management_page_test.dart`、`test/features/threads/thread_management_autosave_test.dart`、`test/features/editor/thread_compose_title_keyboard_test.dart`。
- 第三组同一命令运行 127 项，全部通过。范围为 `test/features/editor/writing_length_test.dart`、`test/features/posts/post_local_caret_test.dart`、`test/features/editor/thread_compose_page_test.dart`、`test/features/moments/moment_pages_test.dart`、`test/features/posts/post_identity_composer_lifecycle_test.dart`、`test/features/posts/post_controllers_test.dart`、`test/features/moments/moment_pending_page_test.dart`、`test/features/posts/post_dice_edit_test.dart`、`test/features/threads/thread_management_flat_layout_test.dart`。
- 三组共执行 370 项，前两份测试文件因调整测试代码风格在第三组重复验证了 6 项。去重后覆盖 24 份文件、364 项测试，不含早期单独运行与生成截图的次数。

## 离线画面

- 已逐张查看 320dp 的正文草稿、常用骰子与身份切换明暗图，以及 360dp 键盘弹出时的回复编辑器。首轮测试字体缺少两个字形，修订截图样例后用独立断言保留原 emoji、代码内图片字面量回归。正文草稿图片使用固定历史日期，避免跨年后时间格式变化。

| 组件 | 浅色 | 深色 |
| --- | --- | --- |
| 正文草稿 | [320dp](../../test/features/drafts/goldens/writing_drafts_320_light.png) | [320dp](../../test/features/drafts/goldens/writing_drafts_320_dark.png) |
| 常用骰子 | [320dp](../../test/features/editor/goldens/dice_presets_320_light.png) | [320dp](../../test/features/editor/goldens/dice_presets_320_dark.png) |
| 身份切换 | [320dp](../../test/features/posts/goldens/writing_role_320_light.png) | [320dp](../../test/features/posts/goldens/writing_role_320_dark.png) |
| 回复键盘与骰子 | [360dp](../../test/features/posts/goldens/post_composer_dice_keyboard_360.png) | 未采集 |

## 未覆盖项

- 合入阅读分支后，已在 360dp 同时核对正文首屏和骰子键盘两张图。第一张与阅读分支一致，第二张按实际组合重新生成。回复目标、楼号、身份头像、工具栏及骰子键盘没有互相遮挡。
- 本次仅使用本地假仓储和内存数据。没有执行登录、自动签到、真实业务写入、写入 E2E 或调试设备操作。没有启动独立后端和外部存储，未创建线上测试账号或业务数据。
- 本轮未安装 APK，未获取设备更新时间和设备内哈希。离线测试与 Golden 不能代替负责人对真实输入法、键盘、长回复和上传恢复的验收。

## 负责人复验清单

1. 投稿与回复粘贴含 emoji、组合字符和格式的长文，核对临界余量与超限保留，保存正文草稿后核对多次出现的图片数量和更新时间。动态、评论和标题分别检查 1000、500、40 字上限。
2. 长回复在含 emoji 和图片的中段移动光标，关闭再打开并输入。切换账号、回复对象、正文草稿后检查是否误用旧坐标。
3. 用两个帖内角色和站内身份往返切换，核对头像、名称和短提示。将 `2d6+3` 与 `3d12-5` 保存为常用，重开后回填、插入、移除，切号验证隔离。满 20 个骰子时不得插入。
4. 仅在核验过的隔离环境测试多图乱序完成、中途失败和取消发布。确认已完成图片未重传，重试保留封面、正文和顺序，恢复后不自动发表。另查小屏键盘、暗色、大字号和读屏。

## 登录、阅读与创作集成复核

以已合入的 `038f1c10` 和创作 `1f745ecf` 核对。执行 `npm run check:apk -- -TestConcurrency 5`，8,006 项 Flutter 测试、52 项 Windows 工具测试通过，1 项外部诊断回执按条件跳过。arm64 Debug 包构建成功，未安装，仍待真机验收。

- 门禁日志为 `build/merge-checks/integrated-apk.log`。
- 组合包 `build/app/outputs/flutter-apk/app-debug.apk` 的 SHA-256 为 `443C72DA02D72E069CEA75ED8E6D7C4BDEA0FE3938B0AA9740DD8D0B7F0BEEBB`。
- 原创作候选包的本机留存位置为 `build/merge-checks/1f745ecf-writing-debug.apk`，摘要与首次记录一致。

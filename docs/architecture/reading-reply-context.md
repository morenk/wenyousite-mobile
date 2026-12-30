# 长帖阅读与回复上下文

2026-12-29，开发候选，待负责人验收。分支 `codex/20261229-mobile-reading-flow` 从 Mobile `be9aa9b7200261868ee7a621e3a36eb3e2e16172` 创建，独占 Windows Worktree 为 `D:\codex-worktrees\9ebb\wenyousite-mobile`。

## 版本与范围

- 公网仅匿名读取 `GET /api/v1/meta` 和完整门禁的 `GET /api/v1/threads?limit=1`。部署和后端镜像 `origin/dev` 均为 `62fccd45bd12176c3bf091cb60b3233253c47c78`，API 为 `5.46.0-dev.20261217.1`。相对原记录的后端 `a18ad716`，`contracts/` 及 `docs/mobile-client-guide.md` 无差异。已通过 Git 快进复用公共来源核对提交 `759467f927435e53fad375fabe75742089c7d09c`，未引入后续业务变更。完整门禁以 OpenAPI Generator 7.23.0 重新生成客户端，生成文件和依赖无差异。Markdown 来源版本为 4，部署版本为 5，兼容性检查通过。
- Foundation 只读镜像已执行 `git fetch origin --tags`，正式版 `v7.6.1` 指向 `a225bbcf`，与应用锁定版本一致。复核移动端 profile、元素、图片及等级徽标规则。
- 主楼进度只使用本机 `ThreadReadingHistory` 端口，按登录账号、主题、子贴隔离。读取目标继续使用 `postsFindFloorWindow` 与 `postsFindReplyWindow`。未来楼层收藏需另行交接已发布的权限、创建、取消与列表契约，不能将本机位置当作收藏记录或已读回执。
- `ReplyDestination` 仅传递这次打开的显示身份及编号。查看原文用 `postsFindById` 重新确认归属，沿用阅读正文组件。现有 `parentPostId` 与 `replyToPostId`、草稿规则、发表身份、编辑工具栏及幂等处理保持原义。未加入草稿预览。
- 独立任务 #162、#164 及搜索和编辑工作区未改动。合并评审需关注 `post_composer_sheet.dart` 的标题插槽、`production_overrides.dart` 的仓储注入和模块文档中的并行改动。与写作分支共同改动的 `post_composer_text_first_360.png`、`post_composer_dice_keyboard_360.png` 须在集成时用最终组合界面重新复核，检查回复目标、身份选择和键盘空间。

## 本地检查

在 Windows 本地使用 `flutter pub get --offline`，仅使用 Flutter 测试组件和内存替身。每次开启编译进程前核对可用虚拟内存，按治理安排在超过 2.7 GiB 时以 `--concurrency=1` 串行运行。

定向检查结束时，25 份本次改动的 Dart 文件执行 `dart format` 无变化，`dart analyze` 零问题，`npm run docs:check` 通过 22 个模块，`git diff --check` 通过。已核对下列 15 个测试路径和 10 个新增截图链接。

- 首轮 `discussion_navigation_test.dart`、`post_replies_page_test.dart`、`thread_detail_page_test.dart` 共 40 项通过、5 项失败。已移除临时增加的书签参数和方法，复用原有视口采样。原回复入口移到作者行末尾，给卡片中央保留回复操作。回复编辑器标题和讨论页随功能调整视觉基线。
- 新增测试首次运行发现原文重试把 Future 返回给了 `setState`。现先创建读取请求，再同步切换界面状态。续读按视口与整楼的相对位置校验 24dp 的恢复偏移，避免冻结栏遮住卡片中心时误判。两份新增组件测试重跑共 14 项通过。
- 上次访问已有 100 楼，只读到 20 楼时，续读坐标和新增分界分别验证。置顶和筛选不能替换自然阅读位置，分页只通过未筛选窗口的 `maxNumber` 确认访问上界。当前访问的分界保持固定，下一次进入再使用新上界。

普通模式首批运行 13 个文件，共 263 项通过，1 项快翻截图差异。比对确认原回复链接从时间旁移到作者行末端，正文和快翻滑块未移动。第二批复跑快翻、续读、持久化测试，并补入安全区和颜色键盘两个文件，26 项全部通过。两批均使用 `flutter test --no-pub --concurrency=1 -r expanded`，按文件去重后的 15 个文件合计 275 项均已通过。下列记录不包含更新截图时的运行次数。

- `test/features/posts/post_replies_page_test.dart`
- `test/features/posts/post_edited_time_widget_test.dart`
- `test/features/posts/post_reading_quick_scroll_test.dart`
- `test/features/threads/thread_reading_quick_scroll_test.dart`
- `test/features/threads/thread_detail_page_test.dart`
- `test/features/threads/thread_detail_controller_test.dart`
- `test/features/posts/discussion_window_controller_test.dart`
- `test/features/posts/post_controllers_test.dart`
- `test/features/threads/thread_reading_visit_test.dart`
- `test/features/posts/post_reply_context_test.dart`
- `test/features/threads/thread_reading_history_test.dart`
- `test/core/widgets/discussion_navigation_test.dart`
- `test/features/threads/thread_detail_repository_test.dart`
- `test/features/posts/compose_safe_area_reply_bar_test.dart`
- `test/features/posts/post_composer_text_color_test.dart`

### 视觉复核

Flutter Golden 使用本地样例数据，截图均来自当前 Worktree。观察 320dp 深色与 360dp 浅色下的正文、可点击用户名、历史身份和编号。续读场景上次读到第 4 楼，访问时已有 5 楼，重开后第 6 楼前出现分界。关闭原文后保留正文、选区与焦点。窄屏的“正文草稿”是编辑工具栏原有入口。

| 场景 | 360dp 浅色 | 320dp 深色 |
| --- | --- | --- |
| 继续阅读 | [截图](../../test/features/threads/goldens/reading-continue-light-360.png) | [截图](../../test/features/threads/goldens/reading-continue-dark-320.png) |
| 续读后的新增分界 | [截图](../../test/features/threads/goldens/reading-boundary-light-360.png) | [截图](../../test/features/threads/goldens/reading-boundary-dark-320.png) |
| 定位原回复 | [截图](../../test/features/posts/goldens/reply-reference-light-360.png) | [截图](../../test/features/posts/goldens/reply-reference-dark-320.png) |
| 回复目标 | [截图](../../test/features/posts/goldens/reply-destination-light-360.png) | [截图](../../test/features/posts/goldens/reply-destination-dark-320.png) |
| 临时查看原文 | [截图](../../test/features/posts/goldens/reply-original-light-360.png) | [截图](../../test/features/posts/goldens/reply-original-dark-320.png) |

既有 `test/features/posts/goldens/` 中的 `post_composer_text_first_360`、`post_composer_dice_keyboard_360` 仅调整回复目标标题。另复核了 `post_discussion_text_first_360`、`post_edited_time_light_320` 和 `post_edited_time_dark_320` 中的可点击用户名、编号和编辑时间。未修改骰子、键盘或草稿行为。

同一用户名链接和回复标题也会出现在 `post_quick_scroll_360`、`reply-bar-*` 与 `post_color_*` 的整页截图中。320dp 大字时链接单占一行，最末回复仍在底栏上方。320×568 键盘展开且色板滚到底部时保留可见的三个输入框与应用按钮。共核对 17 张既有基线和 10 张新增基线。续读样例固定往年日期，避免跨年时日期格式变化。

本次相对公共提交改动的 21 份 `lib/` 文件清单 SHA-256 为 `F4B9D3673D1A4F280518B8CFB1A9612DDAEE41ECEFBFE8300449B12B6F589B7C`。按相对路径升序，将每行路径、空格、文件 SHA-256 大写十六进制以 LF 连接，末行不加换行，取 UTF-8 字节计算。此摘要用于识别本次定向测试的源码。

## 完整门禁与候选

2026-12-30，按持久化高风险切片执行。定向验证后按仓库分层规则将阅读记录端口改名为 `thread_reading_history_ports.dart`，同步应用注入、存储、阅读和组件测试的引用。首轮完整门禁在架构检查发现四个跨模块内部引用和一处直接使用 Material 字体。已将跨模块能力收口到 `lib/features/posts/discussion.dart`，分界文案使用应用语义角色 `wenyouCaptionEmphasis`。单独复核 `npm run architecture:check` 已通过。按上述清单算法，第二轮完整门禁的 22 份应用文件摘要为 `15921D578C6478914B906368D6858B9FABEC79E76711EE56AF6AD4DF089D0ED4`。

第二轮通过架构与静态检查，Flutter 测试 7,971 项通过、1 项跳过，`test/user_facing_copy_test.dart` 的旧错误文案数量审计失败。已将两个已删除定位目标的错误改为 `FailureReason.notFound`，页面统一使用 `wenyouFailureMessage`，保留现有阈值与取消时静默的行为。第三轮完整门禁的应用文件摘要为 `90F57D6030A11252D16CBC0C9BAE6AF9ABCB352723CA4825F2333AF68B343075`。

调整后重跑 `test/user_facing_copy_test.dart`、`test/features/threads/thread_reading_visit_test.dart` 和 `test/features/posts/post_reply_context_test.dart`，20 项全部通过。

第三轮使用 Windows `npm run check:apk -- -TestConcurrency 5`。OpenAPI、生成一致性与线上只读兼容检查通过，1,671 个 Dart 文件格式无差异，应用和生成客户端分析均无问题，架构与 22 份模块文档检查通过。移动端范围 175/175 个 API 已覆盖。Flutter 全量测试 7,972 项通过、1 项跳过，未启用 `WENYOU_VALIDATE_SENTRY` 线上诊断回执。Windows 发布工具测试 52 项全部通过。Gradle 只用 1 个工作进程，堆上限 1,536 MiB。

2026-12-30 01:33（北京时间），第三轮 `npm run check:apk -- -TestConcurrency 5` 退出码为 0。本机完整日志位于 `build/reading-flow/gate3.log`，首两轮失败日志保留在相同目录。构建时出现 `flutter_image_compress_common`、`photo_manager` 的 Kotlin Gradle Plugin 迁移提示及 SDK XML 版本提示。核对过 Gradle 参数 `org.gradle.workers.max=1`、`-Xmx1536m`，另观察到由构建工具拉起的 Kotlin 编译守护进程。

| 项目 | 构建证据 |
| --- | --- |
| 本机文件 | `build/app/outputs/flutter-apk/app-debug.apk`，114,412,729 字节 |
| 包名及版本 | `site.wenyou.app.debug`，`0.13.0-debug+104` |
| APK 清单与架构 | `aapt dump badging` 核对 Debug、最低 API 26、目标 API 36、仅 `arm64-v8a` |
| SHA-256 | `51D06CC54F3F06E6C5695996F7CA5874C9875B1F43AF2996F2E899BD1FD6EDDA` |

未安装、未启动应用，未登录真实环境、未运行写入 E2E、未自动签到或重放，未接管 Debug 设备。未分配隔离数据库、缓存或文件资源。此包仅为视觉候选，负责人真机验收待安排。

## 负责人真机验收清单

1. 登录后进入有多屏正文和图片的主题，在长楼内部停稳一秒，查看图片再返回，确认停留位置。退出并重新打开主题，先看到通常入口，点击“继续阅读”才恢复上次楼层及楼内位置。图片加载和手动滑动后不得被强行拉回。
2. 分别读主线与另一子贴，重开并切换，确认两个入口互不覆盖。切换账号或以游客打开相同链接，应无原账号记录。显式楼层链接、数字跳转或滑块操作优先于慢速恢复。
3. 上次访问有 100 楼，只读到第 20 楼，确认继续阅读回到第 20 楼，前 100 楼换页后均无新增标识，新楼从第 101 楼开始。若 101 不可见，检查第一条可访问的新楼。再核对倒序、短帖和只看时隐藏分界。目标删除或撤权后不显示旧原文，普通加载失败可重试。
4. 点击头像仍可查看身份或主页，长按按账号筛选。试用多个 RP 名称，确认同一账号的发言一起出现，再次长按或点“只看”旁关闭可恢复全部。
5. 点内嵌回复中的被回复人名字进入独立讨论，系统返回后核对原位置。独立讨论内跨页定位被回复人，筛选排除目标时核对清除提示及“回到刚才”恢复筛选与位置。
6. 分别回复主楼、内嵌回复及独立讨论回复。核对楼号、回复号与目标历史头像和名字。输入几行并选择文字，点标题查看原文后返回，核对正文、选区、焦点与发表身份。在 320dp、深色、大字和键盘展开状态检查可用空间。无需发帖。

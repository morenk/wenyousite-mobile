# 消息入口与阅读候选

候选，待负责人验收。基础消息体验兼容旧版 OpenAPI `5.46.0-dev.20261217.1`。另以独立提交 `19bac2ff29423ac73784dd59af3d9cf2ee845484` 同步[5.47 候选契约](reading-messages-contract-sync.md)。本人标记、未读筛选、引用回复、未读定位和私有楼层收藏依赖 5.47。[部署后复核](#部署后完整门禁)已通过，保留首轮失败记录。

## 基线与边界

- Windows 独占 Worktree `D:\codex-worktrees\3233\wenyousite-mobile`，分支 `codex/20261229-mobile-personal-flow`，起点 `be9aa9b7200261868ee7a621e3a36eb3e2e16172`。
- 通过 Git 快进复用 Mobile 的独立来源同步提交 `759467f927435e53fad375fabe75742089c7d09c`。5.46 基线的 Backend、当时的只读镜像 `origin/dev` 和公网 `GET https://wenyou.site/api/v1/meta` 均为 `62fccd45bd12176c3bf091cb60b3233253c47c78`。相较原来源 `a18ad716`，`contracts/` 与 `docs/mobile-client-guide.md` 无差异。候选另行固定 Backend `60a4e4e8bb443569377ca55e215c6b292bf3e5c1`。公网返回 Markdown 5，仓库来源属性中的历史值为 4，本次未改动。
- Foundation 已抓取远端标签并核对最新版 `v7.6.1`，锁文件为 `a225bbcff2f09b1b84aa1128079d2d8486f2d1c8`。使用共享按钮、菜单、确认框和底部面板，动效跟随系统设置。
- 验证使用内存会话与离线仓储替身。未登录真实环境、发起自动签到或重放。未执行写入 E2E，无隔离资源与清理项。未接管调试设备。
- 与认证任务的衔接保留 `direct_message_controllers.dart` 中原有 `directConversationListControllerProvider` 定义。列表刷新逻辑只改控制器实现。本次集成已保留认证任务的登录查看者依赖与自动加载条件，游客不启动私聊详情轮询。

## 回归场景

以下均为根据需求与代码构造的离线场景，无真实私聊样本或设备录屏。原实现的五个定向测试文件共 80 项通过、8 项失败。

| 操作 | 原实现 | 候选预期 |
| --- | --- | --- |
| 登录回跳直达已拒绝且不能发起联系的对象，点返回用户主页 | 根路由直接弹出，没有上一级可返回 | 进入原用户主页 |
| 直达会话，撤回本人发出的待接受请求 | 确认后直接弹出根路由 | 回私聊列表，原本有上一页时按原路返回 |
| 从首页首次点消息，通知为 0，普通未读和请求分别为 1/0、1/2、0/2 | 三种情况都打开通知 | 依次为会话、会话、请求 |
| 手选请求，重按底栏消息 | 回到通知 | 继续显示请求 |
| 会话加载第二页后完成独立角标轮询 | 第二页消失 | 保留列表和游标 |
| 已有会话时下拉失败 | 缺少重读首屏的独立入口，页尾操作指向分页 | 保留原内容，重试首屏 |
| 在订阅分类点全部已读 | 立即提交 | 说明所有通知分组及私聊边界，确认才提交 |
| 全部已读和角标校准同时失败 | 本地未读从 1 变为 0 | 恢复为 1，允许重试 |

## 负责人手测

1. 分别准备只有通知、只有会话、只有请求、两栏都有和全零的状态。每次从新会话的其他一级页点消息，核对落位。直达私聊链接、手动切栏后换页返回、再次点消息、等一次轮询，核对栏目和筛选不被切走。
2. 在会话列表中滚动、加载更多、打开会话再返回，确认原位置与第二页仍在。下拉失败后重试刷新，分页失败后重试该页。展开长消息，选择一段文字、复制全文，核对空行和传送门名称。撤回或失去可见性时全文不可再复制。
3. 在单个通知分组点全部已读，先取消再确认。核对全部通知分组、未加载页和私聊角标。仅在授权测试环境中验证写入结果。复查断网恢复、切号、窄屏大字、夜间模式与减少动画。
4. 5.47 隔离环境下，切换分类和仅未读，标读整页末项后继续翻页。对比断网失败时原列表、计数与原始游标。回到 5.46 时检查新入口隐藏。
5. 从已接受会话长按引用消息、取消和发送，分别验证图片、文字与表情。让原文与引用分属不同历史页，另一端撤回，验证可见引用、历史回读、全文面板与退登后的保密。准备超过一页的未读，进入后核对首条位置、按需正向阅读、返回未读起点与历史翻页，不能把未显示的末页直接标读。
6. 首页核对参与、整帖订阅、仅作者订阅和退出后的差异。分别从主楼层、回复预览和独立讨论页收藏，核对个人收藏中的“楼层”页、翻页、主楼或回复定位、失权移除预览及取消收藏。确认公开资料和原有两类收藏夹不受影响。

## 撤回与隐私

5.46 的离线用例打开“周末见”的选字面板，先回读同 ID 的已撤回消息，再让旧正文经最近窗口和增量查询返回。检查内存中仅保留已撤回状态，正文与媒体为空，全文和复制入口不恢复。5.47 的用例分别让撤回先从原文和引用摘要抵达，再读旧页，检查原文和摘要不会恢复。

两处根路由问题来自代码审阅。在本任务临时目录中用 Git 读取 `be9aa9b7` 原版 `new_direct_conversation_page.dart` 和 `direct_conversation_page.dart`，使用相同的假仓储和直达路由用例复现。两次均得到 `GoError: There is nothing to pop`，没有返回用户主页或私聊列表。使用候选页面时两个用例均通过。仅替换页面导入与测试入口，未模拟真实登录，尚无登录回跳的真机记录。

## 检查状态

原实现回归使用 `flutter test --no-pub --concurrency=1 -r expanded`，指定以下文件。完整输出保存在本任务本机 `phase1-red.log`，不提交运行日志。

- `test/features/app_shell/main_tabs_layout_test.dart`
- `test/features/direct_messages/direct_message_controllers_test.dart`
- `test/features/direct_messages/direct_messages_page_test.dart`
- `test/features/notifications/notifications_page_test.dart`
- `test/features/notifications/notification_controllers_test.dart`

候选使用相同的单 worker 参数执行以下定向测试。会话目录含控制器、仓储、可见性、消息时间线、媒体、会话页和新建私聊等测试。

```text
test/core/network/audio_budget_contract_test.dart
test/core/network/reading_messages_contract_test.dart
test/app/production_overrides_test.dart
test/features/app_shell/main_tabs_layout_test.dart
test/features/direct_messages
test/features/notifications/notifications_page_test.dart
test/features/notifications/notification_controllers_test.dart
test/features/notifications/notification_repository_test.dart
test/features/home/home_page_test.dart
test/features/home/home_repository_test.dart
test/features/social/post_bookmark_repository_test.dart
test/features/social/post_bookmarks_test.dart
test/features/social/bookmark_list_page_test.dart
test/features/social/bookmark_folder_management_page_test.dart
test/core/widgets/wenyou_content_action_menu_test.dart
test/features/posts/post_replies_page_test.dart
test/features/threads/thread_detail_page_test.dart
```

首轮 407 项中 406 项通过。楼层收藏的无效游标测试在首屏请求尚未完成时调用翻页，被并发保护拦截。用例改为监听首屏结果并断言可翻页，再触发指定错误。另将楼层收藏的菜单和列表入口移至应用层装配，未增加跨模块依赖或放宽架构清单。

- 复跑 `test/features/social/post_bookmarks_test.dart` 的 4 项均通过，包括失效游标、失权后可取消、切换账号丢弃迟到结果、跳转稳定坐标和两组 Golden。私聊、首页的 4 个修订画面也已单独更新并查看。
- `dart analyze --fatal-infos` 对 54 个变更文件提示一处 `use_null_aware_elements`，已调整私聊引用的语义操作映射，待后续静态分析复核。装配修改后的生产绑定、路由和菜单也待完整门禁复核。以上分次结果不能作为本轮最终源码一次性全绿的证据。
- 54 个变更文件的 `dart format --output=none --set-exit-if-changed`、`git diff --check` 和 `dart tool/check_docs.dart` 通过。22 个模块文档齐全。`dart tool/audit_api_coverage.dart --require-complete` 审核 275 项操作，范围内 179 项全部接入，既有排除 96 项。

## 门禁前复核

复核导入边界和用户文案后，楼层收藏和私聊窗口的新增错误改为分类错误，页面通过 `UserFacingFailure` 展示。补充私聊引用失效、查询条件冲突、收藏写入结果目标不符、权限失效和重新查看只读的回归断言。

2026-12-30，55 个变更文件格式未变，`dart run tool/check_architecture.dart` 通过。私聊控制器 1180 行、其测试 1196 行，已把跨页查询与引用窗口复核拆到 `direct_message_windows.dart`，保留会话状态转换和异步代次的统一管理。没有新增大文件或跨模块豁免。

以下单轮回归以 4 个 worker 运行，173 项全部通过。原始日志在本工作树的 `build/personal-architecture1.log`、`build/personal-recovery1.log`，原版页面的两个预期失败保存在 `build/personal-red-roots.log`。

```text
flutter test --no-pub --concurrency=4 -r expanded
test/user_facing_copy_test.dart
test/features/social/post_bookmarks_test.dart
test/features/social/post_bookmark_repository_test.dart
test/features/direct_messages/direct_message_repository_test.dart
test/features/direct_messages/direct_message_controllers_test.dart
test/features/direct_messages/direct_message_text_test.dart
test/features/direct_messages/direct_message_visibility_test.dart
test/features/direct_messages/direct_conversation_page_test.dart
test/features/notifications/notification_controllers_test.dart
test/features/home/home_page_test.dart
test/app/production_overrides_test.dart
test/features/social/bookmark_list_page_test.dart
test/core/widgets/wenyou_content_action_menu_test.dart
```

## 视觉记录

仅更新名称以“消息候选画面”开头的八个离线画面。深色用例同时打开系统减少动态。复查中调整了首页关系标记的整词换行，收紧了确认提示，替换测试字体缺字的示例，关闭测试角标。截图中不包含真实会话、私人收藏或账号。

| 场景 | 浅色 360dp | 深色 320dp 双倍字号 |
| --- | --- | --- |
| 私聊展开 | [全文](../../test/features/direct_messages/goldens/direct_reading_light_360.png) | [全文](../../test/features/direct_messages/goldens/direct_reading_dark_320_2x.png) |
| 通知全部已读 | [确认范围](../../test/features/notifications/goldens/notification_read_light_360.png) | [确认范围](../../test/features/notifications/goldens/notification_read_dark_320_2x.png) |
| 首页本人状态 | [参与和订阅](../../test/features/home/goldens/home_personal_light_360.png) | [参与和订阅](../../test/features/home/goldens/home_personal_dark_320_2x.png) |
| 楼层收藏 | [主楼与回复](../../test/features/social/goldens/post_bookmarks_light_360.png) | [主楼与回复](../../test/features/social/goldens/post_bookmarks_dark_320_2x.png) |

## 首轮完整门禁与当时的阻塞

2026-12-30 在本任务 Windows 工作树执行 `npm run check:apk -- -ContinueAfterFailure -TestConcurrency 5`。02:23 至 02:56，退出码 1，13 步中有 1 步失败。该轮失败产物仅作历史证据，不能据此合并或安装。 继续收集其他结果没有改变严格校验或断言。

- 公网来源检查 `api:verify:production` 的只读 `GET /meta` 返回 OpenAPI `5.46.0-dev.20261217.1`、构建 `62fccd45bd12176c3bf091cb60b3233253c47c78`。候选要求 `5.47.0-dev.20261229.1`、构建 `60a4e4e8bb443569377ca55e215c6b292bf3e5c1`。实际 Markdown 5 在支持范围内，失败发生在版本和来源核对阶段，没有执行后续公网列表校验。
- OpenAPI 校验、固定来源、生成一致性、1674 个文件格式检查、应用和生成客户端全量分析、架构、22 个模块文档、API 覆盖均通过。移动端范围 179/179，范围外 96。
- Flutter 全量 7993 项通过、1 项按配置跳过、0 项失败。未启用真实 Sentry 回执测试。Windows 发布工具 52 项通过。生成工具对既有 json_serializable 配置给出提示，Android 构建提示现有插件的 Kotlin 兼容问题及 SDK XML 版本差异。
- ARM64 Debug 构建单独通过，Gradle 使用 1 个 worker，堆上限 1536 MiB。用 aapt 读取 `build/app/outputs/flutter-apk/app-debug.apk`，包名 `site.wenyou.app.debug`，版本 `0.13.0-debug`，构建号 104，最低 API 26，仅 `arm64-v8a`，114489525 字节。SHA-256 为 `7A4061485F5028D5C265197EAA9FB00A14CA8F69A29482513BD0D4E56A6EC8BE`。该文件只保留为本地构建证据，未安装。为避免后续构建覆盖，复核 SHA-256 后将这份 APK 另存为 `build/personal-gate1-3c228f11-app-debug.apk`。
- 原始日志位于本工作树 `build/personal-gate1.log`，SHA-256 为 `B45B48E5633D787C65406B0A1B48443E2B3C5BFC8A6390142201F0B75ABB329A`。日志与 APK 均不进 Git。业务源码与此记录同次提交，完整门禁后只更新文档。

该轮依赖的后端尚未上线，负责人真机验收和隔离写入场景均待后续验证。

## 后端合并后复核

2026-12-30，Mobile 以已合并的 Backend `2638a8229362808acc90e0b6cb672fab3e0866eb` 为 5.47 的新核对来源，详见[来源比对](reading-messages-contract-sync.md)。前一轮门禁失败和 APK 记录保留。复核计划为部署后核对公网 `/meta` 的版本、完整构建 SHA 和 Markdown 兼容性，再对集成后的应用执行 `npm run check:apk`。真机验收、隔离写入结果均待单独记录。

## 5.46 开发分支集成复核

- 本地合入 Mobile `02b13c00ab6f08b7003fb6fec3d63de6c6b202b6`。私聊详情保留认证会话与 5.47 能力两项独立条件。楼中楼预览中长按头像按账号筛选，长按其他可用区域进入收藏。主楼和独立讨论的收藏仍按帖子 ID 操作。
- 首页 320dp 深色、两倍字号、置顶且有两项本人标记时，跨年完整日期挤压了昵称。合入初版的截图与基线差异为 11.82%，实测“清风”需要 49dp，只分到 38.29dp。修正后昵称与等级作为一组，时间按实际宽度自动换行。复核[跨年日期](../../test/features/home/goldens/home_personal_dark_320_2x.png)、[相对时间](../../test/features/home/goldens/home_filters_320_dark_2x.png)和[常规浅色](../../test/features/home/goldens/home_personal_light_360.png)后只更新第一张。新增实际文字宽度断言，并覆盖切换账号后同一主题的旧列表迟到场景。
- 13 份文件、160 项定向回归全部通过。命令如下，使用离线替身，原始日志保留在本机 `build/personal-merge-final.log`。

```text
flutter test --no-pub --concurrency=4 -r expanded
test/features/home/home_page_test.dart
test/features/home/home_feed_controller_test.dart
test/features/home/home_repository_test.dart
test/features/auth/auth_guest_test.dart
test/features/threads/thread_reading_visit_test.dart
test/features/search/search_page_test.dart
test/features/direct_messages/direct_message_controllers_test.dart
test/features/direct_messages/direct_messages_page_test.dart
test/features/notifications/notifications_page_test.dart
test/features/social/post_bookmarks_test.dart
test/app/production_overrides_test.dart
test/core/network/audio_budget_contract_test.dart
test/core/network/reading_messages_contract_test.dart
```

## 部署后完整门禁

2026-12-30，北京时间 14:54 至 15:33，在本任务 Windows 工作树执行 `npm run check:apk -- -TestConcurrency 5`，13 步全部通过，退出码 0。验证对象为本地来源提交 `ef3b69ff` 与 Mobile `02b13c00` 的集成树 `0aa2a7ef8e581ea8c15da370d30c3dfbcb122abd`。检查后只更新验收记录和模块来源说明。

- 只读 `GET /meta` 返回 API `5.47.0-dev.20261229.1`、构建 `2638a8229362808acc90e0b6cb672fab3e0866eb`、Markdown 5。契约版本与来源一致，Markdown 在客户端支持范围内，`GET /threads` 结构兼容。首轮公网版本阻塞已解除。
- OpenAPI、固定样例来源和生成客户端一致性检查通过。1,697 个 Dart 文件格式无差异，应用和生成包分析均无问题，架构、22 个模块文档、移动端 API 范围 179/179 通过。
- Flutter 测试 8,057 项通过，真实 Sentry 回执按仓库配置跳过 1 项。Windows 工具 52 项全部通过。保留既有图片插件 Kotlin 迁移和 Android SDK XML 版本警告。
- Debug APK `build/app/outputs/flutter-apk/app-debug.apk`，`site.wenyou.app.debug`、`0.13.0-debug+104`，最低 API 26，仅 `arm64-v8a`，v2 签名验证通过。大小 158,146,014 字节，SHA-256 为 `2AAF79A0A90382A0A55755817D28107ADC6DAB8114A645DF32A1AD64EE0E2AE5`。两份 APK 各有 733 个索引条目，新增体积主要来自原 `kernel_blob.bin` 位置的 43,578,495 字节未索引间隙。保留原始签名包供核验。
- 本机日志 `build/personal-gate2.log` 的 SHA-256 为 `E5D963F173A5D6C3EE430A96AC09DC80B54292D6F9A4FDF75822FE28D5F6B90C`。未安装、启动或发布客户端，未执行真实登录、自动签到或写入 E2E。切号、弱网、不同设备字号和权限变化仍待负责人真机复核。

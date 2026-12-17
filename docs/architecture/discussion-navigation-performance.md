# 帖内定位、返回和页面切换

2026-12-17，负责人确认整合版 `59edd62e` 验收通过。验收范围包括[长帖上下滑动与阅读滑块](discussion-scroll-continuity.md)、帖内定位和返回。当前范围为 Android 讨论阅读和现有入口，未新增离线阅读进度、路由协议或权限。

## 复现和预期

负责人要求在阅读顺滑后改善跳转速度与体验。下列是本地组件测试构造出的竞态，使用模拟数据，不代表负责人在手机上报告过每一种情况。

- 打开全站搜索、主题内搜索或用户最近回复，点开有父楼 ID 的回复。旧路径先开主题再转入楼中楼。预期直接看到目标回复，普通返回恢复来源列表。
- 在独立讨论已经显示、内容不变时，抓取滑块或逐屏翻页会重建整页回复列表。
- 在主楼或独立讨论跳到第 5000 条，点“回到刚才”，让返回请求延迟。继续滑动后再放行，原实现仍拉回第 2 条。预期停在手指选定的新位置。点击“最新发言”后马上换子贴或滑动，迟到的回复同样不能再打开。
- 首屏还在加载时就选择“最新发言”，再取消或让目标失效。原首屏失效后曾显示假空列表。先点最新再返回，以及先返回再点最新，旧结果可能抢走最后一次点击的落点。
- 让补页停在第 4 条，跳到第 5000 条并完成或用系统返回取消。原先两种情况下都不再发起下一次补页。只挂起编号请求时，关闭面板仍可能保持定位中并阻塞预取。
- 让刷新请求保持在途，尝试新定位并依次模拟成功、失败和取消。旧刷新失效后仍可能保留刷新状态，使新目标不能显现。
- 在同一讨论的第 14 条中段再压入相同页面，对新页改成倒序再返回。原来读到第 14 条的位置变成第 27 条，聚焦模式还可能在构建中失效上一页的状态。重复打开同一楼层时第二次校验失败，旧页也被盖住。预期页面间各自保留顺序、窗口和阅读行，已确认的编辑和删除仍需更新。
- 进入同一父楼两次，第二页操作后先返回再收到确认，前页未移除已删除项或未更新置顶。先编辑再快速删除其他回复，编辑后的刷新可能被打断。切换账号后，新权限仍在读取或暂时失败时，会显示原账号的管理入口。
- 从已有入口打开缺少父楼坐标的旧回复链接，返回时曾多停在未加载楼层的主题页。在归属校验就绪的同一帧弹出对话框，关闭后还可能停留在中间页。
- 定位淡出时让目标下方的图变高，目标外框不动，原受末尾限制的偏移仍为 656，实际已能滚到 900。保持楼层高度不变，将书签所在行下移 60，定位仍停在 920，预期 980。

## 定位和返回行为

1. 主楼层用主题加帖子 ID 定位。父楼已知的回复从搜索、通知、最近回复和身份资料入口直达楼中楼，仍由目标页核验原楼和回复归属。旧链接等待核验时保留遮罩，只有路由仍在前台且目标有效时才替换中间页。保留上一个来源页面，无来源时按返回到父楼，再返回到首页。
2. 新跳转接管旧刷新。控制器替换或取消窗口时同步释放旧补页占用的状态，在同一子贴或父楼也能继续预取。用系统返回关闭编号面板会撤销尚未完成的定位。主动拖动、操作滑块、切换子贴或筛选后，过期的结果不能改写窗口。只打开又取消编号面板时保留当前目标。返回使用已有书签，原楼缩短到不能容纳旧偏移时回到楼层开头。
3. 同一主题的帖子查询和同一父楼的回复控制器按页面实例隔离。不同页面重新核验可见性，每页内部合并对同一目标的查询。同父楼的编辑、回复、置顶和删除确认后仅通知其他页面刷新或移除对应回复。通知不保存正文。发起页退出后，仍由同一可见范围内的页面接收迟到的确认。切换账号或内容可见性时旧投影和定位作废，权限和作者列表未就绪时不沿用旧值。
4. 最新发言在查询目标和读取楼层窗口期间共用忙碌状态。与“回到刚才”交替操作时以最后一次点击为准。首屏未就绪时仍可直接定位，定位失败或取消时恢复原首屏。发表楼中楼后，有已核对的父楼坐标就直接打开新回复，主题统计在后台刷新。模拟环境确认仅创建一次。没有对公网自动执行发帖、删除、置顶或其他业务写入。
5. 对齐后连续两帧核对目标的视口内位置和尺寸，稳定后按现有 Foundation 动效显现。淡出中目标移动会重新校准。淡出前后另检查书签与可滚范围，实际落点变化才调整。减少动画时跳过淡出。揭开后交给阅读锚点保留位置。单独操作滑块或逐屏翻阅时不再触发整页重建。遮罩期间保持操作与读屏隔离，退场页面不播报旧目标，等待较久仍有提示和返回。
6. 普通推入与全屏过渡复用当前曲线，返回途中沿当前进度折返。组件测试连续重建 20 次，旧实现累积 20 个父动画状态监听，候选保留 1 个，替换父动画或销毁时释放。

## 定位等待对照

Windows Flutter 组件测试，真实布局和滚动控制器，模拟帧时钟。相同的 900 像素前文、300 像素目标和 1000 像素后文，数据已就绪。以应用挂载为起点，逐帧检查目标按钮首次可点击的时间。旧实现取自 `945deee9`，各自在三种帧间隔、两种动画模式运行。所有用例均到达 900，显现回调只发生一次。

| 帧间隔 | 原普通动效 | 候选普通动效 | 原减少动画 | 候选减少动画 |
| --- | ---: | ---: | ---: | ---: |
| 8 ms | 392 ms | 224 ms | 208 ms | 32 ms |
| 16 ms | 432 ms | 272 ms | 240 ms | 64 ms |
| 32 ms | 480 ms | 352 ms | 288 ms | 128 ms |

这是对固定等待的组件级对照，未计网络、图片下载、完整页面创建或设备渲染时间。手机上已完成的千层 Profile 实验早于本次跳转改动，只作为长列表压力基线。

## 回归范围

```text
test/app/app_router_test.dart
test/core/navigation/internal_link_test.dart
test/core/navigation/wenyou_page_transitions_test.dart
test/core/widgets/discussion_legacy_image_scroll_test.dart
test/core/widgets/discussion_navigation_test.dart
test/core/widgets/discussion_number_sheet_test.dart
test/core/widgets/discussion_scroll_continuity_test.dart
test/core/widgets/discussion_target_cover_test.dart
test/core/widgets/discussion_target_seek_test.dart
test/core/widgets/discussion_target_start_test.dart
test/core/widgets/discussion_target_transition_test.dart
test/core/widgets/discussion_window_prefetch_test.dart
test/core/widgets/reading_markdown_cache_test.dart
test/core/widgets/reading_progress_mapping_test.dart
test/core/widgets/reading_quick_scroll_test.dart
test/core/widgets/reading_text_anchor_test.dart
test/core/widgets/wenyou_discussion_scroll_policy_test.dart
test/core/widgets/wenyou_transient_target_frame_test.dart
test/features/app_shell/background_notification_navigation_test.dart
test/features/moments/moment_comment_navigation_test.dart
test/features/moments/moment_comment_target_page_test.dart
test/features/notifications/notification_contract_test.dart
test/features/posts/discussion_number_page_test.dart
test/features/posts/discussion_window_controller_test.dart
test/features/posts/discussion_window_repository_test.dart
test/features/posts/post_controllers_test.dart
test/features/posts/post_discussion_author_repository_test.dart
test/features/posts/post_identity_profile_preview_test.dart
test/features/posts/post_reading_quick_scroll_test.dart
test/features/posts/post_replies_page_test.dart
test/features/posts/post_replies_resume_test.dart
test/features/posts/post_replies_stacked_change_test.dart
test/features/posts/post_replies_target_geometry_test.dart
test/features/posts/post_repository_test.dart
test/features/posts/post_thread_context_ports_test.dart
test/features/search/search_page_test.dart
test/features/search/thread_post_search_page_test.dart
test/features/threads/thread_deleted_target_test.dart
test/features/threads/thread_detail_bottom_bar_test.dart
test/features/threads/thread_detail_controller_test.dart
test/features/threads/thread_detail_entry_target_coordinator_test.dart
test/features/threads/thread_detail_page_test.dart
test/features/threads/thread_detail_repository_test.dart
test/features/threads/thread_identity_author_navigation_test.dart
test/features/threads/thread_latest_real_window_test.dart
test/features/threads/thread_latest_return_race_test.dart
test/features/threads/thread_legacy_reply_navigation_test.dart
test/features/threads/thread_published_floor_navigation_test.dart
test/features/threads/thread_reading_profile_return_test.dart
test/features/threads/thread_reading_quick_scroll_test.dart
test/features/threads/thread_target_start_page_test.dart
test/features/users/public_user_page_test.dart
```

## 整合版验证与验收

Windows，2026-12-17。滑动候选 `71ee2ac9`，位移统计口径更正 `29665a93`。上列 52 个测试文件一起运行，共 577 项通过。确认主楼和楼中楼旧补页仍在等待时，跳转成功可补新窗口，系统返回取消后可继续补原窗口。旧补页最后返回时不重复读取。滑块按下、移动 12 个逻辑像素、松手和逐屏翻页复用同一讨论列表，偏移实际前进。1,200 层混排用例依次定位第 46、594 和 1,200 楼，每次定位和返回各读取一次窗口，返回时楼层 ID 一致，楼内偏移误差不超过 2 个逻辑像素。连续快速选择“最新发言”和“回到刚才”覆盖两种点击顺序与两种返回顺序。

整合分支 `codex/20261217-reading-navigation`，应用提交 `59edd62ee38a64230f11dfb32ac289c0c20e49b1`。应用 `lib` Git 树 `bda785116f8c6abd38470f4b834a258daccc1c4b`，测试树 `f74b963f41036f4c70aeb85d4922d16bd2493085`。运行 `npm run check:apk -- -TestConcurrency 3` 通过。Flutter 9012 项通过，默认跳过 1 项真实 Sentry 回执。Windows 工具 52 项通过。格式、应用与生成客户端全量分析、架构、文档、契约、生成一致性及 API 覆盖检查通过。

温油站 Debug `site.wenyou.app.debug`，0.12.0-debug (102)，仅 arm64-v8a，114647901 字节。APK SHA-256 `EE12D40987F36D1CE8A2580163BAFEF0DAADC6E8F14C97B999C619279C53E5AE`。已核验签名。设备 2509FPN0BC，序列号尾号 39b5。通过 ADB 保留数据覆盖安装，更新时间 2026-12-17 04:50:09。首次安装时间保持 2026-12-16 13:22:43。重新读取设备内 APK 的 SHA-256，与本次构建一致。

安装核验时未切换前台应用或自动重放手势。原帖四轮复测及离线千层 Profile 均使用较早的滑动候选，源码摘要与复测范围见[长帖连续阅读](discussion-scroll-continuity.md)。

2026-12-17，负责人确认整合包验收通过并同意合入 `dev`。本次记录整体验收结论，未单独记录读屏结果或真机网络耗时。

## 复验路径

- 从搜索结果滚到中段，点主楼、楼中楼并返回。核对关键词、结果位置和返回层数。再从最近回复和通知进入，核对落点。
- 打开长帖，按编号、最新发言和“回到刚才”交替定位，在慢请求期间继续上下滑动、点开再关闭编号面板、切换子贴或退回来源页。观察正文和滑块是否听从最后一次操作。
- 用同一条楼层或回复连续进两层，改变第二页的排序再返回。核对原页位置、排序和上下补页。打开旧回复链接后检查系统返回和左上角返回。
- 在有长图、短尾楼层的帖子和系统减少动画设置下重复。观察目标开头、吸顶栏、正文可操作时机和返回过程中有无空页、闪动或旧目标播报。

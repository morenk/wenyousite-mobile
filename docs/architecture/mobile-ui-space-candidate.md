# 主栏与功能页布局候选

> 本文保留 `db23904e` 当时的检查和截图。首页后续调整见[宽搜索与分类下方筛选](home-search-candidate.md)。个人功能区后续调整见[当前个人中心](../modules/users.md#11-测试场景与验收条件)。

2026-12-16 · 首页排头同排已获负责人确认，其余范围仍为候选

任务分支 `codex/20261216-mobile-ui-space`，对照基线为 `origin/dev` 的 `0cf460b1`。仅修改移动端展示和页面内操作，不改接口、写入策略、权限、持久化和 Android 配置。

## 首屏变化

负责人反馈首页、动态、消息、我的四个主栏排头占用空间较多。没有指定设备、字号或原始截图。下表使用同一测试场景在改动前后的 Flutter Golden 测量，单位为 dp，位置从顶部安全区下缘量到第一张内容卡的外框上缘，数字越小，首屏留给内容的空间越多。

| 场景 | 改前 | 候选 | 多出的内容高度 | 操作位置 |
| --- | ---: | ---: | ---: | --- |
| [首页](https://github.com/morenk/wenyousite-mobile/blob/db23904eda562bc79ae5e1f6ae3dd8fce5b91af6/test/features/home/goldens/home_soft_surfaces_360_light.png?raw=true) | 160 | 104 | 56 | 品牌、排序、招募状态和搜索同排，分类单列一行 |
| [动态](../../test/features/moments/goldens/moment_waterfall_360.png) | 112 | 56 | 56 | 发现、关注和搜索同排 |
| [消息](../../test/features/notifications/goldens/notification_tabs_360.png) | 160 | 56 | 104 | 通知、私聊、筛选和全部已读同排 |
| [我的](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/users/goldens/me_page_360_light.png?raw=true) | 540 | 468 | 72 | 从资料头开始，设置跟随内容页签固定 |
| [收藏](https://github.com/morenk/wenyousite-mobile/blob/db23904eda562bc79ae5e1f6ae3dd8fce5b91af6/test/features/social/goldens/bookmarks_390_light_1x.png?raw=true) | 160 | 104 | 56 | 内容类型、新建及可用的管理操作同排 |
| [子贴管理](../../test/features/threads/goldens/subthread_management_list_360.png) | 152 | 72 | 80 | 添加子贴放到管理页右上角 |

收藏样例宽 390dp，其余宽 360dp，均为默认字号、无公告的独立页面样例。消息启用私聊且有未读，“我的”设置了 2∶1 主页背景和个性签名，子贴管理使用单独的管理页。资料内容、系统安全区、公告、权限、文字缩放与实际分类数量会影响真机位置。大字号下允许额外一行或横向浏览长分类，不缩小系统字号或操作热区。

### 整应用预览

含顶部 24dp、底部 16dp 安全区，使用本地测试数据。这里的个人页没有自定义背景，与上表有背景的测量样例不同。点击图片可看原尺寸。

| 首页 | 动态 | 消息 | 我的 |
| --- | --- | --- | --- |
| [![首页 360dp 默认字号](https://github.com/morenk/wenyousite-mobile/blob/db23904eda562bc79ae5e1f6ae3dd8fce5b91af6/test/features/app_shell/goldens/main_tabs_home_360.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/db23904eda562bc79ae5e1f6ae3dd8fce5b91af6/test/features/app_shell/goldens/main_tabs_home_360.png?raw=true) | [![动态 360dp 默认字号](../../test/features/app_shell/goldens/main_tabs_moments_360.png)](../../test/features/app_shell/goldens/main_tabs_moments_360.png) | [![消息 360dp 默认字号](../../test/features/app_shell/goldens/main_tabs_messages_360.png)](../../test/features/app_shell/goldens/main_tabs_messages_360.png) | [![我的 360dp 默认字号](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/app_shell/goldens/main_tabs_me_360.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/app_shell/goldens/main_tabs_me_360.png?raw=true) |
| [![首页 320dp 双倍字号](https://github.com/morenk/wenyousite-mobile/blob/db23904eda562bc79ae5e1f6ae3dd8fce5b91af6/test/features/app_shell/goldens/main_tabs_home_320_2x.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/db23904eda562bc79ae5e1f6ae3dd8fce5b91af6/test/features/app_shell/goldens/main_tabs_home_320_2x.png?raw=true) | [![动态 320dp 双倍字号](../../test/features/app_shell/goldens/main_tabs_moments_320_2x.png)](../../test/features/app_shell/goldens/main_tabs_moments_320_2x.png) | [![消息 320dp 双倍字号](../../test/features/app_shell/goldens/main_tabs_messages_320_2x.png)](../../test/features/app_shell/goldens/main_tabs_messages_320_2x.png) | [![我的 320dp 双倍字号](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/app_shell/goldens/main_tabs_me_320_2x.png?raw=true)](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/app_shell/goldens/main_tabs_me_320_2x.png?raw=true) |

上排为 360dp 默认字号，下排为 320dp 双倍字号。页面保持原有底部导航及中央发布操作，返回、清除检索、筛选、全部已读等图标保留操作名称。可单独查看[游客消息](../../test/features/notifications/goldens/message_guest_320_2x.png)、[深色大字搜索](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/search/goldens/search_results_320_2x_dark.png?raw=true)、[写主题](../../test/features/editor/goldens/thread_compose_text_first_360.png)、[带图动态](../../test/features/moments/goldens/moment_compose_images_360.png)、[相册选择](../../test/features/media/goldens/photo-albums-narrow-large.png)、[主题管理](../../test/features/threads/goldens/thread_management_rp_light_2x.png)和[工具箱复制操作](https://github.com/morenk/wenyousite-mobile/blob/708ebaaf8dd8e1862d638b5e94790b7fe8ef3eea/test/features/toolbox/goldens/fancy_zalgo_result_320_2x_dark.png)。行为说明见[模块索引](../modules/README.md)。

## 自动回归与边界

- 在基线运行新增布局断言。首页品牌与筛选中心相差 100dp，动态首卡距顶部 112dp，消息筛选比栏目低 48dp，写主题的首行分类文字发生省略。候选把常用操作放到现有首行，并保留完整分类文字或可供查看的选择入口。
- 补测滚动到首页中部再切换排序或招募状态。旧布局中首卡未进入视口，新查询回到列表顶部。保留正常详情返回和刷新时已有的位置处理。
- 320dp 双倍字号下，动态文字封面的三行文字约需 171dp，可用高度曾只有 144dp。根据可用高度调整内边距与完整行数。带返回和两个操作的收藏页签在剩余 152dp 内各占 76dp。
- [写主题的高键盘样例](../../test/features/editor/goldens/compose-title-keyboard-320-2.0-light.png)使用 320 × 568dp、双倍字号和 320dp 模拟键盘。调整前发布设置行超出可见区域约 23dp。检查标题保留焦点、设置行完整且可点、输入标签后可回到正文。截图底部留白为模拟键盘占用区。
- 320 × 568dp、双倍字号并模拟 280dp 键盘的带图动态创作页，调整前出现 18dp 和 96dp 底部溢出。候选的标题与图片区可滚动，保留正文编辑区域。编辑保存、上传和草稿沿用原流程，自动测试使用替身。
- 在 320dp 双倍字号下，检查“主贴发言权限”和“编辑器工具栏”各自显示在一行。主题标签摘要与分区标题的左侧起点一致，操作箭头对齐。另用原有取色测试确认 RGB 输入键盘打开后预览、取消和应用操作仍在视口内。
- 在 320dp 双倍字号下，原游客消息页在登录提示上方重复显示页名。候选保留读屏页名，检查登录按钮可点和登录后回跳。另从主题详情打开消息，确认返回上一级。
- 抽查选中相册标题在截图中的前景实色和底色。浅色大字样例的对比度从约 1.51∶1 提至 5.59∶1，深色样例约为 6.74∶1。此项只覆盖选中相册标题。
- 本轮重新核对锁定的 Foundation `v7.6.0`、后端只读镜像与公网 `/meta`，对应 API `5.45.0-dev.20261215.2`、Backend `4e525c50cb16ee169e82f61f51be81da455e0a59`。未变更契约或生成客户端。

## 负责人真机复验

在 Android ARM64 设备打开 Debug 包 `site.wenyou.app.debug`。个人数据、通知和草稿与正式包各自独立。先用日常字号走一遍，再放大系统字号复查首行、菜单和键盘。勾选项仅代表负责人明确确认的场景。

- [x] 2026-12-16 负责人确认新版首页可见，品牌、排序、状态和搜索同排。

- [ ] 依次打开四个主栏。检查状态栏没有挡住操作，底部发布位置不动。展开、关闭已有公告后检查列表留白与原选择。
- [ ] 在首页点按并左右滑动全部、演绎、国策、安科，滚到中段切换最近活跃及招募中，确认回到第一张卡。进入主题并返回，确认筛选与位置仍合适。
- [ ] 在动态切换发现及关注，检查封面最后一行完整。进入全站搜索和主题内搜索，输入、提交、切换结果、清除、返回，观察键盘和焦点。
- [ ] 打开消息，核对未读标记、筛选和全部已读入口。切到私聊并选择请求，再切换回来核对筛选。无需清除通知或执行全部已读。游客从底栏进入消息时，核对登录引导和回跳。
- [ ] 打开“我的”，核对资料、收藏夹、工具箱及右侧设置。上滑后确认设置仍可点，返回原内容页签。用游客状态核对登录、偏好和帮助。
- [ ] 打开收藏切换主题和动态，在自建收藏夹检查返回、新建和管理按钮。检查标签列表、个人设置的长值和大字换行。
- [ ] 用无重要草稿的测试状态打开写主题、写动态，检查分类、可见范围、标签、选图、封面及键盘弹起后的正文。核对云草稿、邀请和子贴管理已有权限下的入口。工具箱生成示例后复制，检查横竖长结果滚动。复验布局无需发布、上传或删除数据。

## 本地验证范围

在 Windows 的独立任务 Worktree 上使用 Flutter 3.44.8 与 Dart 3.12.2。使用 `npm run candidate:apk` 进行全仓 Dart 格式检查、应用和生成客户端全量静态分析、下列定向测试及 Android ARM64 Debug 构建。另查 `npm run architecture:check`、`npm run docs:check` 和 `git diff --check`。未执行线上写入自动化，也未把截图当作真机验收。

另行运行 `flutter test --no-pub test/features/threads/thread_detail_page_test.dart --plain-name "首页整卡进入详情，返回后保留已加载首页"`，验证系统返回后已加载的主题列表不重复请求。

<details>
<summary>展开候选构建调用与测试路径（PowerShell）</summary>

```powershell
$testPaths = @(
  'test/app_shell_test.dart'
  'test/core/widgets/wenyou_filter_controls_test.dart'
  'test/core/widgets/wenyou_selection_surfaces_test.dart'
  'test/core/widgets/wenyou_settings_body_test.dart'
  'test/core/widgets/wenyou_settings_row_test.dart'
  'test/core/widgets/wenyou_settings_typography_test.dart'
  'test/features/app_shell/main_tabs_layout_test.dart'
  'test/features/app_shell/maintenance_notice_test.dart'
  'test/features/direct_messages/direct_messages_page_test.dart'
  'test/features/editor/editor_image_upload_completion_test.dart'
  'test/features/editor/editor_inline_combination_entry_test.dart'
  'test/features/editor/editor_mixed_format_test.dart'
  'test/features/editor/editor_toolbar_shortcut_test.dart'
  'test/features/editor/remote_thread_drafts_sheet_test.dart'
  'test/features/editor/thread_compose_codec_exit_test.dart'
  'test/features/editor/thread_compose_page_test.dart'
  'test/features/editor/thread_compose_text_color_test.dart'
  'test/features/editor/thread_compose_title_keyboard_test.dart'
  'test/features/editor/thread_mention_position_test.dart'
  'test/features/home/home_feed_controller_test.dart'
  'test/features/home/home_page_test.dart'
  'test/features/home/home_visibility_disposal_test.dart'
  'test/features/media/photo_selection_page_test.dart'
  'test/features/moments/moment_bookmark_folder_page_test.dart'
  'test/features/moments/moment_pages_test.dart'
  'test/features/moments/moment_pending_page_test.dart'
  'test/features/moments/moment_submit_diagnostics_test.dart'
  'test/features/moments/moment_upload_experience_test.dart'
  'test/features/moments/moment_waterfall_sliver_test.dart'
  'test/features/notifications/notification_delivery_test.dart'
  'test/features/notifications/notifications_page_test.dart'
  'test/features/search/search_controller_test.dart'
  'test/features/search/search_page_test.dart'
  'test/features/search/thread_post_search_page_test.dart'
  'test/features/settings/appearance_settings_page_test.dart'
  'test/features/settings/diagnostic_settings_page_test.dart'
  'test/features/settings/editor_toolbar_settings_page_test.dart'
  'test/features/settings/mobile_update_settings_link_test.dart'
  'test/features/settings/thread_font_settings_page_test.dart'
  'test/features/social/bookmark_folder_management_page_test.dart'
  'test/features/social/bookmark_list_page_test.dart'
  'test/features/social/own_relation_lists_page_test.dart'
  'test/features/stickers/sticker_collection_page_test.dart'
  'test/features/tags/tag_threads_controller_test.dart'
  'test/features/tags/tag_threads_page_test.dart'
  'test/features/threads/subthread_management_page_test.dart'
  'test/features/threads/thread_invitation_page_test.dart'
  'test/features/threads/thread_management_flat_layout_test.dart'
  'test/features/threads/thread_management_invite_copy_test.dart'
  'test/features/threads/thread_management_page_test.dart'
  'test/features/threads/thread_management_visual_test.dart'
  'test/features/threads/thread_member_management_page_test.dart'
  'test/features/toolbox'
  'test/features/users/background_reminder_settings_panel_test.dart'
  'test/features/users/me_page_relation_counts_test.dart'
  'test/features/users/me_page_test.dart'
  'test/features/users/me_page_visual_test.dart'
  'test/features/users/public_user_page_test.dart'
  'test/features/users/user_profile_header_visual_test.dart'
)
npm run candidate:apk -- @testPaths -TestConcurrency 2
```

</details>

## 候选核验结果

2026-12-16 在上述任务分支验证，对应应用提交 `db23904eda562bc79ae5e1f6ae3dd8fce5b91af6`。

- 应用源码 Git 树 `27fac4fee08c57e602d15f22cab2f302d124b770`，测试 Git 树 `d650ebbda531d10ebcea1719c1dd20b25c0a160c`。可用 `git rev-parse HEAD:lib HEAD:test` 复核。
- `npm run candidate:apk` 通过。1,690 个 Dart 文件格式检查无变化，应用和生成客户端全量静态分析均为零问题。上列 59 项测试路径共通过 1,805 个用例。独立执行的首页进入详情再返回用例也通过。
- 在 `test/features/app_shell/main_tabs_layout_test.dart` 的同一测试场景补测了 14 组屏幕和字号组合，全部通过。临时脚本位于本地 `build/ui/main_tabs_sweep_test.dart`，使用通知 157 条和私聊 231 条的模拟数据，检查按钮是否在屏幕内、两处 99+ 页签能否点按。宽度 320–720dp，文字缩放 1–2 倍，最小视口 320 × 568dp。此项单独统计。
- 架构和文档检查通过。比对 150 张已有截图，尺寸保持不变。新增 8 张四栏整应用截图、1 张搜索截图和 1 张游客消息截图。
- Android Debug 单 APK `site.wenyou.app.debug`，版本 `0.12.0-debug`，构建号 `102`，仅 `arm64-v8a`，114,626,973 字节。最低 API 26。包名、版本、APK 签名方案 v2、原生库架构和文件摘要已核验。在包内的 `assets/flutter_assets/kernel_blob.bin` 逐一匹配到本次改动的 33 份应用源码正文。
- APK SHA-256 为 `BA6BB8894AE082D88BB5251A6B550F9D8800A1892E2115852EAF80336765EAD4`。
- 构建使用默认 API `https://wenyou.site/api/v1`。首次交付时 `adb devices -l` 未列出设备，随后连接真机完成独立 APK 覆盖安装和复验，未使用热重载。
- 当前版本构建成功。Flutter 报告 `flutter_image_compress_common` 和 `photo_manager` 仍使用 Kotlin Gradle Plugin 的后续兼容性警告。本次未升级依赖。

## 旧界面反馈与复验

- **验收失败／继续排查**。2026-12-16，负责人安装后打开“温油站 Debug”，反馈首页仍是旧界面。预期品牌、排序、招募状态和搜索同排。真机默认字号、宽 400dp，旧界面在品牌行和筛选行之间显示“全部分类”等分类。通过 ADB 检查可访问节点，品牌和“推荐”中心相差 324px，复现首行检查失败。
- **定位**。前台包名确为 `site.wenyou.app.debug`。13:22:43 安装的包为 114,414,821 字节，SHA-256 为 `6E95BB961CC0E236C3218A160BFA67AB746C6E299C3684872E5A5A0A9EDED7E8`，与本机旧构建完全一致。旧包与候选的桌面名称、版本、构建号和签名证书相同。已确认设备运行旧包，未确认旧文件经过哪条路径到达设备。
- **覆盖安装**。沿用同一候选，用提交号与摘要前缀将副本命名为 `wenyou-debug-ui-db23904e-BA6BB889.apk`。核对包名、签名和当前会话后，通过仓库 ADB 保护工具覆盖安装。设备更新时间为 13:26:19，初装时间不变，未卸载或清除数据。重新读取设备内 APK，大小和 SHA-256 与上列候选一致。
- **负责人复验通过**。2026-12-16 负责人在手机上确认“同排了，能看到新版”。本条仅确认旧包问题及首页首行，其他场景继续按清单验收。以上均为北京时间。

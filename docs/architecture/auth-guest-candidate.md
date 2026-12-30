# 认证与游客入口视觉候选

候选，待负责人验收。移动端基线 `be9aa9b7`，Foundation `v7.6.1`，API `5.46.0-dev.20261217.1`。独立提交 `759467f9` 将契约来源对齐到线上 `62fccd45`，后端契约和移动端指南与前一来源一致。

## 原始操作与预期

1. 不登录，依次点底栏“我的”和“消息”。负责人反馈未登录时仍有过多选项。基线“我的”显示游客头像占位、字号、编辑器工具栏、检查更新与故障诊断，“消息”只有登录。预期两页都能直接登录或注册，仅“我的”另保留外观，底栏仍可切换。
2. 打开登录，再点注册。负责人反馈账号切换文案像说明文字。基线使用“没有账号？注册”“已有账号？返回登录”两个文字按钮。预期主操作为实心按钮，切换为独立描边或浅底按钮，找回密码和发码可识别且支持键盘焦点。
3. 由发布、私聊深链或消息页进入认证。预期只恢复安全的站内目标，写入仍需用户主动确认。会话恢复、退出与切换账号时不得显示旧资料或以游客身份请求私有数据。

以上为需求和基线代码核对，未取得原机截图。使用离线组件复现，不在真实环境登录或执行写操作。

## 离线复现与候选行为

基线执行 `test/features/auth/auth_guest_test.dart` 和 `test/features/users/me_page_test.dart` 的对应场景时有四项失败，涉及按钮类型、游客入口、退出后的重复读取、游客头像与称谓。旧实现在底栏两个分支都已加载后退出，会话维度失效时旧页面仍短暂保活，构建新控制器时立即读取数据。离线仓储记录的本人资料、通知、私聊请求计数由 `(1, 1, 1)` 变成 `(2, 2, 1)`。候选只允许已认证会话自动加载私有数据，退出后计数保持 `(1, 1, 1)`，访客仍可看公开资料。

登录、注册、找回和重置复用同一品牌表单。验证码禁用期间显示倒计时，读屏语义标为不可用，按钮没有点击动作，键盘提交也不可重发。游客“我的”保留外观，字号和编辑器工具栏等设备本地选项不再出现在该页，原有公开直达权限不变。游客“消息”保留底栏，隐藏未读数、分类和私聊操作。

## 认证边界复核

1. 已登录会话失效后，点击“账号申诉”。原守卫将公开 `/appeals` 重定向回登录。本次只在失效会话守卫中精确放行该公开入口，正常鉴权规则保留。相似路径和账号安全页仍回登录。
2. 注册发码后点击“修改邮箱”，保持原地址或只改变大小写和首尾空格，再按回车。原逻辑删除冷却，离线请求从 1 次变为 2 次。现在发码成功或投递结果不明都按本次表单内的邮箱保留剩余时间。原地址点“继续验证”回到输入页，不再发码。新地址可主动发送，切回旧地址仍遵守原倒计时。
3. 模拟注册和重置发码返回 429，输入格式正确但被拒绝的验证码后提交。原提示遮住验证码错误。现在显示最新失败原因，保留输入与重试操作，不误报邮件已送达。

## 可查看的离线截图

Flutter Widget 测试使用本地字体和内存仓储。常规为 390 × 844，窄屏为 320 × 640 和 1.5 倍字号。另复核 2 倍字号、键盘遮挡和宽屏布局。

| 页面 | 常规浅色 | 常规深色 | 窄屏大字浅色 | 窄屏大字深色 |
| --- | --- | --- | --- | --- |
| 登录 | [截图](../../test/features/auth/goldens/login_light_390.png) | [截图](../../test/features/auth/goldens/login_dark_390.png) | [截图](../../test/features/auth/goldens/login_light_320_large.png) | [截图](../../test/features/auth/goldens/login_dark_320_large.png) |
| 注册 | [截图](../../test/features/auth/goldens/register_light_390.png) | [截图](../../test/features/auth/goldens/register_dark_390.png) | [截图](../../test/features/auth/goldens/register_light_320_large.png) | [截图](../../test/features/auth/goldens/register_dark_320_large.png) |
| 我的 | [截图](../../test/features/auth/goldens/me_light_390.png) | [截图](../../test/features/auth/goldens/me_dark_390.png) | [截图](../../test/features/auth/goldens/me_light_320_large.png) | [截图](../../test/features/auth/goldens/me_dark_320_large.png) |
| 消息 | [截图](../../test/features/auth/goldens/messages_light_390.png) | [截图](../../test/features/auth/goldens/messages_dark_390.png) | [截图](../../test/features/auth/goldens/messages_light_320_large.png) | [截图](../../test/features/auth/goldens/messages_dark_320_large.png) |

其他状态包括[验证码浅色](../../test/features/auth/goldens/verify_light_390.png)、[验证码深色](../../test/features/auth/goldens/verify_dark_390.png)、[找回浅色](../../test/features/auth/goldens/forgot_light_390.png)、[找回深色](../../test/features/auth/goldens/forgot_dark_390.png)、[错误浅色](../../test/features/auth/goldens/errors_light_320_large.png)与[错误深色](../../test/features/auth/goldens/errors_dark_320_large.png)。

## 自动检查

- 受影响的 28 个 Dart 文件定向分析通过。使用 `flutter test --no-pub -r expanded -j 1` 执行下列文件。首轮返回按钮测试找不到本地化按钮，改用 `BackButton` 定位，并补充恢复中、键盘和非法回跳场景。随后复跑前四个文件的 19 项全部通过。
- 交叉复核的五个测试文件在修订前复现 8 项失败。修订后 `test/app/app_router_test.dart`、`test/app_shell_test.dart`、`test/features/auth/` 下的 `auth_guest_test.dart`、`registration_controller_test.dart`、`password_recovery_page_test.dart`、`password_recovery_controller_test.dart` 和 `auth_visual_test.dart` 共 90 项通过。
- 加入明确失败的重试等待后，单独复跑 `test/features/auth/registration_controller_test.dart` 和 `test/features/auth/auth_guest_test.dart`，18 项通过。
- 首次跑完全量 Flutter 测试时，两条偏好测试仍从游客“我的”查找入口，导致 `Bad state: No element`。测试现以本地会话完成认证，从“我的”打开“账号设置”再验证偏好。本轮定向执行 `test/features/settings/editor_toolbar_settings_page_test.dart`、`test/features/settings/thread_font_settings_page_test.dart`、`test/features/users/me_page_test.dart`、`test/features/users/me_settings_entry_test.dart`，93 项通过。游客隐藏入口和设备本地偏好直达权限均有断言。
- 通过 `--update-goldens` 生成离线截图，再用普通测试比对。未连接调试设备，没有执行真实登录、自动签到、邮件发送或写入型 E2E。

```text
test/features/auth/auth_guest_test.dart
test/features/auth/password_recovery_page_test.dart
test/features/auth/auth_visual_test.dart
test/app/internal_location_test.dart
test/app_shell_test.dart
test/features/direct_messages/direct_messages_page_test.dart
test/features/users/me_profile_refresh_boundary_test.dart
test/features/users/me_page_test.dart
test/features/notifications/notifications_page_test.dart
test/features/users/me_settings_entry_test.dart
test/core/network/audio_budget_contract_test.dart
test/app/app_router_test.dart
test/app/viewer_scope_test.dart
test/features/auth/auth_brand_header_test.dart
test/features/auth/registration_controller_test.dart
test/features/auth/password_recovery_controller_test.dart
test/features/auth/login_controller_test.dart
```

## Windows 完整门禁与安装包

应用源码提交为 `03acec0ce34a121f43e57a0cbe88ab194356c731`。2026-12-30 在本任务独立 Worktree 运行 `npm run check:apk -- -TestConcurrency 5` 通过。契约来源、重新生成一致性、公开只读兼容性、1,665 个 Dart 文件格式、应用及生成包分析、架构、22 个模块文档和 API 覆盖均通过。Flutter 测试 7,970 项通过，显式发送 Sentry 诊断的 1 项跳过。Windows 发布工具测试 52 项通过。构建存在既有 Kotlin 插件迁移和 Android SDK XML 版本警告。

- 候选文件为 `build/app/outputs/flutter-apk/app-debug.apk`，大小 114,369,621 字节。安装包留在 Windows Worktree，不随仓库上传。
- `aapt dump badging` 核对“温油站 Debug”包名 `site.wenyou.app.debug`，版本 `0.13.0-debug`，构建号 `104`，最低 API 26，仅 `arm64-v8a`。`apksigner verify --verbose` 验证 v2 签名通过。
- SHA-256 为 `7C55EFEA8C5D05F4CD6C22C968222177DE596F8BE2E1D994730CDCAB2C278853`。
- 未安装、启动或接管设备。离线组件集成测试和 Golden 不能替代负责人真机验收。隔离环境业务流程及下列原始场景尚待复验。

## 负责人真机复验

1. 在游客态切换首页、搜索、他人公开资料、“我的”和“消息”，核对公开内容可见，后两页只有上述入口，无资料占位、数字角标、签到、钱包或私聊功能。切换外观后再看两页。
2. 登录与注册反复切换，检查系统返回键、键盘、焦点和错误提示。调大系统字号，确认所有按钮可滚动到，找回密码、账号申诉与返回登录容易辨认。会话失效后点击账号申诉，确认能进入申诉表单并返回登录。
3. 仅在已核验隔离环境验证注册与找回密码，检查发码等待和冷却期点按或键盘回车无法重发，到时需主动点击，修改邮箱再回原地址可继续验证且不重发，投递不明时提交错误验证码能看到新错误，重置后仍能返回登录。
4. 在隔离环境由发布或私聊深链进入认证，完成登录或注册后只恢复目标，检查未自动发布或发送。用外部地址、认证页循环和含歧义分隔符的回跳参数检查回到首页。
5. 在隔离环境访问本人的资料和消息，恢复会话、退出再切换账号，检查旧资料、未读数和上一账号的消息均未闪现。确认未登录时没有私有读取。记录验收版本和结果。

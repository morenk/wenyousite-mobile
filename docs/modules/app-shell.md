# 应用壳

2026-12-18 [夜间列表与卡片展开](../architecture/motion-implementation.md#夜间列表与卡片展开)。主栏缓存的页签、列表和诊断面板在日夜切换时跟随主题。保留页面状态和普通直达链接的返回行为。切回消息和恢复前台时延续已加载的通知，私聊页合并同一轮角标引起的重复刷新。

2026-10-27 候选／待负责人验收：设置的主动检查每次重读实际安装版本与最新策略，复用更新说明与安全下载／安装动作，不受自动提示去重影响。没有新建历史浏览页；检查失败、缺少策略和安装包未就绪分别保留重试，不显示为已是最新版。详见[候选与定位调查](../architecture/mobile-update-reply-navigation-candidate.md)。

2026-10-25 组合候选／待负责人真机验收：独立测试分支同时包含 PR #117 的相册宿主／路由保留与 PR #118 的同值元信息保位，实际更新检查与切号边界保留；见[组合记录](../architecture/pr117-118-combined-candidate.md)。

状态：`in_progress`

2026-10-24 动态字体候选／待真机验收：固定 Backend `f1025db4ef0d4986f53a4beffac6514d7ee16357`／API `5.44.0-dev.20261024.2`。解析textFontV2Supported与textFontV2WriteEnabled，缺失按false；读取能力与新字体选择开关独立。字体服务与引擎追加账本跨Provider/账号变化保持，前后台触发状态复核。v1 固定映射、防降级与撤回兼容已接入；本地检查与构建已执行，公网精确兼容随部署复核，产品 Android 同会话验收待完成，见[持续加载记录](../architecture/thread-fonts-mobile-continuous-loading.md)。

2026-09-28 重复空说明弹窗修复已获负责人真机验收通过，绑定正式候选 `0.8.0+97` / APK SHA-256 `401dae520edeadaa51fda47e7556bedb2604b007ecb1e023f5d64eae22643e87`，返回桌面再进及划掉后台重开均不再弹空壳；当前源码相关门禁通过，按负责人最新指令准备合并，详见[一次说明验收](../architecture/mobile-update-once-dialogs-acceptance.md)。

## 1. 模块目标与非目标

提供启动版本/兼容检查、全局亮色/黑夜主题、服务端 capability、Android 站内更新、iOS TestFlight 更新、四分支主导航、游客模式、全局网络/错误状态、统一发布入口、消息中心、剪贴板站内坐标提示和 Android 后台尽力提醒。当前不实现 FCM 或 App Links；后台提醒只复用现有 HTTP API，不注册推送设备。

中央发布入口在所有主导航分支都显示“发布主题帖 / 发布动态”两个目标操作，不根据当前频道直接跳转，也不重复解释内容类型。

普通内容时间遵循 Foundation `v7.1.0`：不足 72 小时显示相对时间，满 72 小时及未来时间按同年 `MM-dd`、跨年 `yyyy-MM-dd` 显示日期；共用时间组件读屏暴露完整日期。安全、审计、温油账务及到期时刻仍使用精确时间。

## 2. 用户角色与使用场景

游客可浏览首页、动态、搜索、公开用户主页和外观设置。“我的”和“消息”保留底部导航，共用登录和注册按钮，只有“我的”另提供外观。游客和恢复中的会话不加载私有资料、通知列表或私聊，不显示未读角标。受保护的发布入口认证成功后只恢复编辑目标。见[认证与游客入口候选](../architecture/auth-guest-candidate.md)。所有用户在启动时先恢复本机外观偏好，再确认当前构建仍受支持且服务端契约可兼容；推荐更新进入应用后直接显示一次可关闭的完整说明，强制更新不可绕过，安装包尚未准备好时停留在可自动重查的等待页。

## 3. 页面、入口和导航关系

游客打开“我的”“消息”“动态 → 关注”会看到对应的场景图标和登录、注册按钮。会话恢复期间不显示旧账号信息或临时登录按钮。“我的”保留外观设置。登录与注册来回切换保留当前栏目，不自动执行原写入。

消息入口候选，待负责人验收。同一登录会话从其他一级页首次点底栏“消息”，按点按时已确认的两组角标进入。仅私聊有计数时进入私聊，有普通未读进入“会话”，只有待处理请求时进入“请求”。仅通知、两边都有、均为零、私聊关闭或计数未就绪时进入通知。深链按指定栏目打开，也计为已访问。手动切换、重复点按、返回和轮询不再自动选栏；重新登录后重新判断。底栏合计和两个栏目各自的未读数仍独立更新。

旧的 `/tools` 和下级地址统一回到“我的” `/me`，不保留子路径和查询参数。没有对应的命名页面、内嵌页面或登录前置步骤。回归覆盖旧目录、四种详情、未知标识和旧嵌入地址。

首批轻表面（2026-10-07 负责人确认合并）：统一收藏目录页只调整为柔和浅色页底，原类型页签、收藏夹菜单及内容切换保持；负责人随后明确把消息页纳入本批，消息中心改为同一柔和页底与连续白色列表，主导航和消息流程不变。详见[首批轻表面候选](../architecture/mobile-soft-surfaces-acceptance.md)。

更新前／升级后一次说明候选／待负责人验收：Android 推荐弹窗直接显示目标版本、构建号、人工摘要、全部纯文本条目和原下载动作，长说明在弹窗内上下滚动；下载／安装与关闭位于固定底部，状态、进度和长错误随正文滚动。可点“暂不更新”、遮罩或系统返回关闭。强制更新由不可关闭的启动门禁弹窗承载，不受任何一次提示或旧忽略记录影响。移除独立“查看更新”按钮、说明／历史页面、账号设置及游客历史入口；旧 `/mobile-releases` 与详情地址安全回到 `/me`。iOS 仅保留原 TestFlight 提示与动作，不读取 Android 说明或新增升级后能力。

个人中心的收藏夹入口位于私人工具区，仍导航到统一主题／动态收藏目录。收藏目录失败操作统一为“重试”；底部导航和发布选择器保持。

主栏布局候选，待负责人真机验收。首页首行放品牌与宽搜索框，先选分类，再在分类下方排序或筛选状态。动态和消息保留各自的首行操作。页面名称保留在底部导航和读屏名称中。“我的”在资料就绪后从资料头开始。需要返回上一级时，共享浏览页顶栏会保留返回按钮。底部的四个分支和中央发布动作保持原位。首页当前布局见[首页搜索与筛选候选](../architecture/home-search-candidate.md)。其他主栏见[主栏与功能页布局候选](../architecture/mobile-ui-space-candidate.md)。

启动门禁包裹 `/home`、`/moments`、`/notifications`、`/me` 四个保状态分支，底栏固定为“首页 / 动态 / 发布 / 消息 / 我的”；中央粉色“发布”是动作而非分支，从首页宽搜索框和动态顶栏进入 `/search` 后可直接输入，公开 `/appearance` 由游客“我的”和登录后的账号设置进入。系统启动层只承担 Flutter 第一帧之前不可避免的过渡，Android 按系统日夜模式显示白色或 Foundation 夜间底色，iOS 保持白底，不显示标识或文案；从 Flutter 首帧开始使用已恢复或跟随系统解析后的主题，品牌加载页、系统状态栏和导航栏同步采用当前语义色。Android 冷启动的零尺寸预热帧只保留空白，拿到有效 viewport 后才构建品牌内容。四个分支与壳容器间瞬时切换并保留状态；Android 真实业务页入栈和返回由应用主题统一提供 180ms 水平位移，不缩放或淡化当前页。门禁结合构建策略、契约兼容性与安装包实际可用性决定继续进入、推荐更新、强制更新或等待新版；Android 先用 `/meta.mobileCompatibility` 的 HTTPS 地址校验下载响应元数据，确认包名、构建、版本名、大小和 SHA-256 后才显示更新动作，下载验证后唤起系统安装器，iOS 外跳 TestFlight。任一主导航分支点击发布都会在按钮上方打开“发布主题帖 / 发布动态”两项锚点气泡，选择后进入受保护的 `/compose/thread` 或 `/compose/moment`；外部点击只关闭气泡，不触发底栏后方页面。入口统一朗读“发布内容”；游客登录或注册成功后恢复创建目标。登录用户的消息图标展示“通知未读 + 私聊未读/请求”的合计角标，进入分支与回前台时分别校准两类服务端事实；该角标使用 Foundation `destructive / onDestructive`，高 16dp、10sp 粗体等宽数字，超过 99 显示 `99+`，零值隐藏。消息中心的“通知 / 私聊”使用共享等宽内容页签，支持点按或在内容区左右滑动切换并通过规范 URL 保存栏目；横滑只作用于页面内部栏目，不切换底部主分支。

首页、动态与消息的相邻栏目内容统一按 Foundation standard 180ms 沿切换方向轻量入场，减少动态效果时瞬时完成；页签保持稳定，动态与消息按需构建并保留已访问栏目，避免切换时整页闪烁或重复读取。

消息中心交互候选待负责人验收。有未读通知时使用可见的「全部已读」文字按钮。窄屏或大字号时筛选和操作移到页签下一行，切换私聊或未读清零保持页签位置。操作范围和二次确认见[通知](notifications.md)。

手机 iOS 共享实现固定竖屏，iPad 保留系统多方向声明；当前只做应用名、相册用途文案、方向和本地化的静态兼容校验，不声称 iOS 签名或真机验收。

Foundation v7.1.0 时间呈现候选／待验收：普通内容不足 72 小时保留相对时间，满 72 小时和未来时间显示同年短日期或跨年完整日期；读屏提供完整日期，不含时分。安全、审计、账务、预约及到期时刻保留精确时间。原始时间戳不变。普通内容时间共用一个前台分钟刷新源，恢复前台立即更新，没有消费者或进入后台时停止；不为每行创建计时器。

## 4. 用户操作流程

主栏只有在首页根页重复点按“首页”时才发送回顶请求。在子页面使用原分支导航。发布按钮按下时有反馈，菜单展开后加号旋转为关闭图形，关闭后复原。登录保护和发布目标不变。

根据启动契约为阅读和消息入口提供能力开关。仅识别 5.47 起的已知 5.x 版本，缺失、异常、5.46 或未知主版本沿用旧入口。登录后，“我的收藏”在主题和动态旁增加独立的楼层页，只在前两类显示新建、重命名和删除收藏夹操作。

维护公告候选／待负责人验收。启动与回到前台复用现有 `GET /meta`，首页下拉时独立复核公告，不额外执行登录或自动签到。仅在首页投放一处，支持展开、收起和关闭。到期自动移除，刷新失败时只保留仍在展示期的公告。公告内容本身不改变注册、阅读或发布权限。

组件统一第一批（2026-09-19，负责人验收通过）：消息中心“全部已读”和收藏夹新建入口改用共享异步操作组件，保留原通知及目录状态；处理中不能重复触发。 入口清单、自动检查及真机步骤见[组件统一验收](../architecture/component-consistency-acceptance.md)。

选择控件修缮（2026-09-19，负责人验收通过）：收藏夹目录的排序入口复用统一选择菜单，按内容收缩，展开项自然换行并提供右侧勾选；目录导航与筛选状态仍由原页面持有。 验收清单见[选择控件修缮](../architecture/selection-controls-acceptance.md)。

通知引导（2026-09-13，负责人验收通过）：登录且设备后台提醒开启后，在已恢复前台的应用壳显示一次可跳过的非阻断提示；未授权时显示“开启消息通知，及时查看私聊和回复”，只有点“允许通知”才弹系统授权框。授权后仅提示开启“新消息提醒”的悬浮通知，不再解释系统提示音或常驻类别；点“去设置”才离开应用。拒绝后保留前往设置的选择，不自动重试，不阻断页面使用。游客、关闭功能、后台或不支持的平台不主动展示。退出/切号使旧引导及其迟到操作结果失效；系统授权框返回的生命周期刷新等待在途申请，不覆盖结果。账号设置长期提供手动申请与频道入口。

收藏页布局候选（2026-09-11，待负责人验收）：统一收藏页保留标题栏新建和主题/动态页签，选夹控件改为内容列内左对齐，与主题及动态列表共用 600dp 最大宽度和页面边距；旁边弱显示当前夹数量，长名称优先省略。目录加载、刷新失败、空目录及新建流程继续复用原控制器，详见[社交关系](social.md)。

冷启动在创建应用根之前读取本地外观偏好；成功则直接使用保存模式，失败则首帧跟随系统并保留可重试提示。随后调用元信息接口并用 `versionCode` / `CFBundleVersion` 比较当前平台策略。低于最低构建或遇到不兼容内容格式时不可绕过：安装包已就绪则展示当前版本、目标版本与更新动作，尚未就绪则显示“新版正在准备中”，前台每 60 秒、恢复前台和用户点“重新检查”时重查。低于推荐构建且安装包已就绪时先恢复会话进入目标页，再择机显示可关闭的完整说明弹窗；按平台与目标构建号一次，旧忽略记录继续有效。进入可用页面和每次回到前台后的首个渲染帧完成时读取系统剪贴板；内容整体为合法的温油站主题、子贴、楼层、讨论、回复或私密邀请传送门且属于新的复制事件时，先询问是否前往。无论选择“暂不”还是“前往查看”，都会持久记录该次复制事件；退出应用再进入不会重复提示，只有用户在站外重新复制后才再次询问，即使文本与上次完全相同。显式「复制链接」入口在系统复制成功时立即登记该事件，返回或重启后不反向提示，不再在离开前台时推断来源；混合文字、站外链接和非法坐标不触发提示。登录会话就绪后由 wallet 自动触发北京时间签到；应用保持前台时跨零点触发新日期检查，后台跨日则在首次恢复时补触发，只有本次真实领取才显示非阻断提示。回到前台时还会静默重查兼容信息，断网不打断正在使用的兼容客户端。Android 失去窗口焦点或进入后台时，Dart 与原生侧都把有效 IME 目标高度归零，不回退到可能仍残留键盘高度的引擎 inset；恢复或重新聚焦后先请求窗口重新应用 Insets，只以当前窗口焦点、Activity 生命周期和 IME 可见性共同确认的新高度避让页面。系统已经隐藏键盘时页面立即恢复完整高度，系统恢复键盘时仍保持输入区在键盘上方，不主动改变输入焦点、选区或未发送内容。

Android 后台消息提醒默认开启，可在账号设置按设备关闭，选择跨重启、退出与切号保留。登录和恢复只读取通知权限，不自动弹系统授权框；Activity 在合法的离开前台启动窗口立即启动 specialUse 前台服务，确认运行后才建立首次基线并按 30 秒检查。常驻卡片静音、无横幅、不振动；新消息走系统“新消息提醒”频道，横幅收起后卡片保留，点击进入原有目标。前一轮未完成则跳过节拍；返回前台、退出、切号、关闭功能或服务失败立即使旧结果失效。划掉任务停止服务，重启手机后需再次打开应用；当前候选尚待负责人复验。

## 5. API operationId 与生成类型

`metaGetMeta` 的可选字段 `ApiMetaResponseDto.maintenanceNotice` 由 `MaintenanceNoticeResponseDto` 解码。公告损坏时仅剔除这一字段后用原生成类型重验，其余必填字段和版本门禁仍生效。按 UTC 比较开始和结束时间，开始时刻包含在内，到期时刻不再展示。

- `metaGetMeta` → `MetaGetMeta200Response`、`ApiMetaResponseDto`、`MobileCompatibilityDto`、`MobilePlatformCompatibilityDto`。
- `mobileReleasesDetail` → `MobileReleasesDetail200Response`、`PublicMobileReleaseDto`，公开读取，不发送登录凭据；业务 404 才视为缺失说明。App 不再调用 `mobileReleasesList`；该已部署 HTTP、历史数据与生成 SDK 保留兼容，移动端 API 覆盖清单明确登记不再提供历史浏览。
- 后台在线提醒复用 `notificationsFindAll`、`directConversationsUnread` 与按需 `directConversationsFindAll`，不新增服务端接口。

## 6. 状态模型和数据流

页面转场性能优化已通过验收。共享推入和全屏过渡在同一次动画中复用曲线与方向状态。父动画更换或页面销毁时释放监听。进入途中返回应从当前进度折返，继续遵循系统减少动画设置和已有平台返回手势。验证见[阅读跳转](../architecture/discussion-navigation-performance.md)。

创作可靠性候选／待负责人验收：系统返回由应用 `WenyouRouterDelegate` 处理空初始化配置，并将连续返回合并为一次在途操作；正常 Navigator／Shell、弹层、PopScope 与根 `onExit` 保留优先级。等待退出期间配置变化时终止旧返回，不返回新页面。诊断遇空配置清空旧路由名称。离线证据与 HONOR 未覆盖边界见[创作候选](../architecture/compose-reliability-candidate.md)。

独立文本颜色能力由 `/meta.capabilities.textColorV1Supported` 与 `textColorV1WriteEnabled` 映射，缺失视为 false。正文读取发送 `X-Text-Color-Version: 1`，与已有 `X-Markdown-Contract-Version: 6` 并存；后端缓存和旧端投影负责隔离有色原文。UI 只在支持时显示颜色区，关闭新写时保留读取并禁用改色。最近色存储按当前账号键隔离，由生产组合根注入编辑器端口。

可选 meta.audioUpload 经真实 JSON 数字 version=1 解析为新上传能力；缺失或未知版本安全关闭入口。此开关不控制已授权正文 mediaAudios 的历史播放。生成客户端对该单一数字枚举使用 wireNumber，避免把数字 1 错当字符串。

可选 `rpIdentityProfileSupported` 从 `/meta` 映射到应用能力，缺失默认 false；资料编辑与读取 UI 按此能力启用，不从版本字符串或现有多角色支持推断。角色提及的支持／新写开关继续独立控制。


角色提及通过 `/meta` 的可选 `roleMentionsV6Supported` 和 `roleMentionsV6WriteEnabled` 分别判断可读写协议与新增写开关，缺失均为 false。全局 Markdown 仍为 5，客户端额外支持 6；API 统一发送读取能力头，关闭新增写不阻塞普通正文和已存节点的编辑。

更新说明使用独立 repository、按平台／版本名／构建号绑定的 FutureProvider 和单一展示协调者。强制优先；应用可用、处于前台且没有其他模态时，先处理实际安装版的待提示，再择后处理推荐。安装版先取得完整说明并重新确认安装身份才打开弹窗，内容缺失或加载失败时静默保留待提示，下一安全前台重新请求；不会反复显示“此版本暂无更新说明”空壳，也不阻挡可用的推荐提示。成功内容快照直接交给弹窗，只有实际可见后消费一次记录。请求途中切后台、被模态遮挡、强制抢占或宿主卸载均不补弹迟到响应。升级后关闭不会立即接弹；下一次安全前台先评估推荐。该重复弹窗修复已于 2026-09-28 负责人验收通过，原真机失败与当前证据见[一次说明验收](../architecture/mobile-update-once-dialogs-acceptance.md)。更新前重新复核 `/meta` 和 APK 元数据，失效目标刷新或退出；说明不能决定下载地址或升级资格。

首次观察先保存实际安装基线；可信旧 build 上升时建立当前实际安装版待提示并显示“已更新”。无本机基线但 Android PackageManager 的有效 `lastUpdateTime > firstInstallTime` 时，仅建立当前版待提示并显示“已安装当前版本”，不推断旧 build；时间相同、缺失、逆序或无效时只建立基线。待提示与基线分开持久化，失败、强制抢占及重启不会提前清空；跨多版只显示实际安装版，降级不补弹。摘要和条目只作纯文本，按负责人字号反馈统一使用已发布 `wenyouCompactBody`（14sp／1.45），保留系统缩放；revision 或版本名修订不重置平台/build 去重。

签到的已领取日期与待展示回执分别保存，按 `SessionScope` 隔离。应用级反馈宿主观察生命周期、根与分支路由、模态弹层和普通操作消息；后台或被遮挡时保留回执，页面就绪后显示“今日签到获得 N 升温油。”，首次实际显示即确认消费，未被打断时仍显示 4 秒。普通操作消息优先，已显示的签到提示被切页、模态弹层、其他操作提示或切后台打断后不再补显；尚未显示的回执继续等待可见时机。跨日丢弃旧回执，退出和切号不保留旧账号消息，补显不重新签到；组件重新挂载复用当前会话的签到状态，进程重启则以钱包状态和流水核对。

客户端兼容集合固定为 Markdown v3/v4/v5；未知版本继续进入不可绕过的更新流程。`AppCapabilities.markdownAlignment` 从元信息声明 v4 起启用普通段落与 H2/H3 对齐，`markdownImageAlignment` 只在声明 v5 时启用独立普通图片块对齐；主题与帖子只消费纯 capability，不直接读取启动控制器，冷启动和回前台静默重查共用同一判定。剪贴板导航只复用 `internal-reference v1` 解析结果与应用根路由，不新增链接解析器或预取请求；原生层以 Android `ClipDescription.timestamp`（本应用显式复制附规范 UUID marker，但仍绑定系统 timestamp）或 iOS `UIPasteboard.changeCount` 标识复制事件，Dart 层持久化最后一次已处理事件和 SHA-256 指纹，恢复后的首帧只处理新的完整目标。

外观偏好状态包含当前选择、写入中、失败目标、读取失败和用户提示；应用根只观察当前选择并映射为 Flutter `ThemeMode.system/light/dark`，复用已缓存的亮/黑夜 `ThemeData`，在下一帧直接换主题而不创建根 `AnimatedTheme`，主题变化不进入业务控制器。启动状态为 checking、ready、updateRequired、updateWaiting、failed；推荐更新作为 ready 的可选展示数据，不阻断应用壳。更新动作另有 idle、checking、downloading、verifying、installing、openingExternalPage、permissionRequired、installerOpened、externalPageOpened、failed。元信息映射为纯 `ContractInfo`，应用根通过 `AppCapabilities` 把 stickers、directMessages、pushNotifications 能力注入业务入口；入口默认关闭并只在服务端明确启用后创建，feature 不反向依赖 app-shell 控制器。元信息读取、安装包可用性预检、更新执行与推荐更新忽略记录均由 `app_shell/application` 端口表达，`main.dart` 组合根绑定 data 实现；application 控制器不直接依赖 Dio、MethodChannel 或 SharedPreferences。签到状态由 wallet 独立管理，不进入启动兼容状态机。生成客户端负责 `/api/v1`；APK 使用不带认证拦截器的独立 Dio，避免向下载地址泄露 Token。

签到调度独立观察登录作用域与应用生命周期：服务端日期确认同日成功后不因 Widget 重建或重复恢复再次调用，前台只保留一个零点计时器和一个有限补试计时器；进入后台、退出或切号立即取消计时，重叠事件合并，旧作用域的迟到结果不进入当前账号。前台未读角标与后台提醒分别使用应用壳唯一计时器和后台协调器；前台按 30 秒校准角标，后台由 BackgroundReminderRuntime 结合设备开关、账号作用域与 BackgroundExecutionGateway 实际状态编排；仅服务确认 running 后准备基线并启动固定 30 秒 Timer，保持原 Flutter isolate 与会话刷新锁，不引入第二份 Token。后台 poller 只保存当前后台时段的通知 ID/内容指纹、会话最后消息指纹和未读基线；每轮先生成候选批次，只有系统卡片全部提交成功后才原子更新指纹和计数，接口或卡片展示失败均保留旧基线供下一节拍重试；批次中已确认展示的相同通知不重复提交到系统，当前批次之外、提交成功或结束后台周期后清除临时确认记录，内容变化仍继续提醒。生命周期 epoch 使回前台后的 HTTP 结果不能再显示或提交；通知点击载荷是本地严格 v1 JSON，只允许通知目标、私聊会话和消息中心三类内部坐标，新站内通知载荷额外携带成对的通知 ID 和接收账号。冷/热启动确认会话后立即交给路由鉴权，同时提交对应单条已读并校准列表/角标，不等待网络才导航；旧载荷和汇总仅保留导航，不猜测或批量标记。

全局 `WenyouInstantKeyboardInsets` 观察应用生命周期：Android 非 resumed 状态把有效底部高度固定为零，恢复后继续等待新的前台原生回调，后台迟到结果不会覆盖；iOS 等其他平台继续使用引擎 `MediaQuery`。`MainActivity` 从根视图实际应用的 `WindowInsetsCompat` 读取 IME 可见性和高度，只有 Activity 已恢复且窗口聚焦时才发布正值；IME 动画仍只发布最终目标，不转发逐帧进度，恢复和聚焦则先发布零值并请求重新分发 Insets。

现场诊断由编译期 `WENYOU_ENABLE_FIELD_DIAGNOSTICS` 控制且默认关闭；普通用户 Debug 与 Release 包不安装异常捕获、不显示右上角入口，也不调度帖子渲染事件或真实几何探针。需要异地排障时，从同一提交使用 `--dart-define=WENYOU_ENABLE_FIELD_DIAGNOSTICS=true` 生成专用 Debug 包，不维护会与主线漂移的诊断分支。启用后入口独立于具体业务页面和 Navigator；打开可复制原始物理窗口指标、逻辑 `MediaQuery`、帖子渲染事件、真实渲染树几何、Flutter/平台异常类型与最多 120 行堆栈。几何事件只使用固定节点名并记录尺寸、约束、屏幕坐标、可见比例、变换矩阵及滚动范围；非有限约束以字符串导出，保证 JSON 可复制。异常消息正文不会写入缓冲区；导出文本明确排除正文、内容 ID、账号、Token、私聊和请求 URL。缓冲区仅在当前诊断 Debug 进程内保留最近 40 条。Android Manifest 默认明确启用 Impeller，仅诊断构建可通过受校验的 Gradle 参数覆写为 Skia/OpenGLES，导出的 `renderer` 与 `rendererVariant` 可区分 A/B 包。

## 7. 鉴权、权限和隐私规则

Android Manifest 明确关闭全量备份，Android 11 及以下和 Android 12+ 备份/设备迁移规则均排除应用文件、数据库、SharedPreferences 和外部文件；会话、本地草稿与偏好不通过系统备份跨设备复制。

壳层不假定游客有写权限。剪贴板邀请 token 只用于用户确认后的路由；去重记录只保存系统复制事件标识与链接文本的 SHA-256 指纹，不保存链接原文、邀请 token、目标坐标或账号，并且不写入日志、诊断或预取请求，最终访问仍由路由鉴权和服务端权限复核。升级与错误页不得展示 Token、响应正文、契约版本或完整下载 URL。更新地址及重定向终点只接受 HTTPS。显示 Android 更新动作前的 HEAD 预检与随后下载响应都必须具有 Android APK 类型、合理且一致的长度、`.apk` 附件名、`site.wenyou.app` 应用 ID、目标 `versionCode`、非空 `versionName` 和 64 位 SHA-256；文件字节再按声明哈希校验。Android 原生通道只接受应用 cache 的 `wenyou_updates/` 内 `.apk`，并在授权或打开安装器前通过系统 PackageManager 再校验包名、目标构建高于当前构建且签名与已安装应用相容；通过不可导出的 `FileProvider` 临时授予系统安装器只读权限，安装未知应用权限由系统设置页确认。

后台消息提醒声明 POST_NOTIFICATIONS、FOREGROUND_SERVICE 与 FOREGROUND_SERVICE_SPECIAL_USE；服务不导出，使用 START_NOT_STICKY 和 stopWithTask，不申请唤醒锁、开机启动、精确闹钟、悬浮窗或电池优化豁免。静音低重要性常驻频道为 wenyou_background_reminders_v1，既有高重要性消息频道 wenyou_messages_v1 原 ID 保留。全局通知、消息频道或常驻频道被关闭时停止拉取；降低消息重要性或关闭横幅/声音不视为完全关闭。用户频道设置始终由系统保存，不删除或换 ID 强制恢复。常驻服务每 30 秒检查权限，Dart 每轮及展示前核对实际服务状态。站内通知仅显示安全摘要；私聊仅显示用户名和通用提示，不显示正文。点击载荷保持严格 v1 内部坐标，重新校准未读且由原路由鉴权。

## 8. 本地存储、缓存及失效规则

日常 Debug 不再使用预览批次命名空间；原有账号分区、偏好键和缓存路径保持不变。旧预览数据保留待显式导出，不导入普通环境。见 [Debug 开发](../live-debug.md)。

下载网关 429/503 的 `Retry-After` 整数秒只在当前进程按 origin 保存，HEAD 和 GET 共用等待期限，同源切换构建不能绕过；缺失或非法时等待 60 秒。每日次数耗尽时使用服务端返回的到北京时间次日的秒数，不按手机所在时区自行缩短。等待到期不主动发请求，由下一次既有检查或用户操作恢复；已验证 APK 继续安装不受网络等待影响。

当前原生下载器不保存或生成浏览器 Cookie，也不增加 info 前置调用；直接无 Cookie HEAD→GET 仍兼容，受服务端 IP 每日总限额。浏览器每天 3 次、IP 每天 10 次均跨构建计数；签名 Cookie 只是可清除的浏览器标识，不是硬件身份。计次、持久化和北京时间日界由 Backend 维护，Mobile 不维护可绕过后台限制的本地次数。

通知引导使用设备级 SharedPreferences 布尔键 `notifications.guidance.handled.v1`，不保存账号、消息或权限结果；先保存再显示，切号/重启/拒绝/跳过不重复引导。读取或保存失败时保守跳过本次自动提示，手动设置入口不受影响。升级不会删除旧消息频道以重新取得横幅或声音权限。

外观显式选择以 SharedPreferences 保存，跟随系统不保存覆盖值；偏好与账号无关且跨冷启动保留。契约结果只在本次进程缓存；每次冷启动和回前台重新检查。推荐继续读取旧 `dismissed_recommended_build_<platform>` 键；新的 `mobile_update_notice_v1_<platform>`（预览环境带环境前缀）JSON 独立保存安装基线、首次安装时间、待提示及其迁移原因、更新前／后已展示 build 集合，不按账号分组或随退出清理。观察与展示确认串行写入，避免旧快照覆盖；仅正确完整说明在前台入场动画结束后实际可见才记账，后台响应、加载、错误或排队均不算。写入失败保留进程内收据供下次补写，不宣称跨进程保存成功。剪贴板导航只额外保存最后一次已处理的复制事件标识和 64 位 SHA-256 指纹；显式复制、取消与跳转共用壳层协调器，内存先记账、落盘串行；迟到的读取和旧弹窗选择不能覆盖新复制。存储失败保留本进程去重，不把成功复制误报失败，但不宣称跨进程保存成功。APK 以“目标构建 + 哈希前缀”暂存于应用 cache，先写 `.part`、通过长度与 SHA-256 后原子改名；新目标会清理旧 APK/partial，冷进程重新验证缓存，本次已验证文件只在内存记录并可供未知来源授权返回后直接继续。cache 可由系统清理；Token 仍由认证模块安全存储管理。

设备开关由 BackgroundReminderPreferenceController 管理，SharedPreferences 键为 background.reminder.enabled.v1，缺省开启；读取失败先关闭并提供重试，写入中停止提醒且禁止重复操作，写入失败恢复原选择。后台消息指纹只存当前进程；退出/切号清除基线但不清除设备选择。

## 9. 加载、空数据、错误、重试和冲突状态

本模块加载与下拉刷新复用公共进度组件：未知进度不伪造百分比，系统减少动画时保留静态忙碌反馈和请求生命周期。全项目入口及候选验证范围见[动效实现与复用边界](../architecture/motion-implementation.md)。

后台网络恢复候选／待负责人验收：传输失败或 5xx 后，后台基线／轮询与自动会话续期共享 30、60、120、240、300 秒失败冷却，附加有限抖动且总上限五分钟，既有 30 秒计时器在冷却期间跳过网络工作。成功后继续正常节拍，前后台切换不绕过冷却；普通前台操作可立即尝试并继续共享在途续期。账号变化清空冷却，旧周期不更新新账号状态。系统通知展示、权限、本地解析和非传输未知异常不进入网络退避；无响应 Dio unknown 包装的 HttpException 仅增加调度退避，保留原诊断。已展示卡片的去重与提交规则保持。具体故障注入及真机步骤见[网络恢复候选](../architecture/sentry-network-recovery-candidate.md)。

楼中楼恢复前台保位候选保留每次 `resumed` 的元信息及更新检查，继续处理真实强制升级与未知兼容版本；静默检查失败仍保留可用页面。帖子消费者按实际使用的四项支持能力比较，元信息对象更新不再无条件重建讨论状态。会话与可见性失效规则保持，进程回收后的阅读恢复不在本轮范围。证据与未验收项见[候选记录](../architecture/post-replies-resume-candidate.md)。

收藏夹目录首次读取失败使用共享错误面板，保留收藏类型与原重试回调。 通用失败内容保留问题编号，取消请求不展示错误。2026-10-18 负责人真机验收通过，见[错误重试与瀑布流验收](../architecture/error-retry-waterfall-acceptance.md)。

私有下载适配候选／待验收：429 的 `X-Download-Limit-Reason=device_daily_limit` 显示“此设备今日下载次数已用完，请在北京时间次日零点后重试。”，`ip_daily_limit` 显示“当前网络今日下载次数已用完，请在北京时间次日零点后重试。”；字节预算、频率、并发、带宽以及未知／缺失原因仍显示“下载请求较多，请稍后重试。”。503 继续显示“安装包暂时无法下载，请稍后重试。”，不因附带原因头改判。原因只读响应头，HEAD 无正文和 GET 空 429 均可处理。

下载前目标复核保留该提示，强制更新继续留在等待页，不能误判已是最新或解除门禁。等待页通用文案不再推断正在发布。期限内自动重查、回前台和手动操作可重读策略，但不向该下载 origin 再发 HEAD/GET；不自动重试下载或回退对象桶。当前仅请求完整 APK，HEAD/GET 都只接受 HTTP 200，未请求的 206 即使携带完整字节也拒绝安装。HEAD 不计次且不预留额度，HEAD 成功后的 GET 仍可能被限额拒绝；拒绝时保留错误提示、清理临时文件、不进入安装器。

自动诊断 v2 候选：路由监听只提供固定页面 name，不提供 URI、查询或实体 ID；释放路由时取消监听。启动采集应用包名/构建模式与原生 Android 版本/API/厂商机型和渲染器选择，错误发生时附带生命周期；详细边界见[故障诊断](../architecture/failure-diagnostics.md)。

启动在初始化其余插件与应用状态前安装脱敏 Flutter/Dart 错误入口，诊断初始化或发送失败不阻断启动；回到前台尝试补发已保存的脱敏记录。退出与切号清除诊断会话，旧请求结果不重新生成记录。详见[故障诊断](../architecture/failure-diagnostics.md)。

全模块错误遵循[网络与会话](../architecture/networking.md)统一分级：可操作的预期失败只给恢复提示；本机、网络连接、温油站服务与内容处理异常才标注问题环节，只有可核对的服务/内容异常及结果待核对写入显示问题编号。普通页面不展示 HTTP、业务或内部诊断码，Debug 现场诊断可复制安全技术字段。

检查期间显示明确进度；首次断网可手动重试，前台静默重查失败则保留当前可用页面。Android 分别展示发布信息检查、下载进度、完整性校验和安装器打开状态；强制更新或未知格式遇到地址缺失、对象 404、元数据缺失/错配时统一显示“暂时无法更新”，不暴露服务端、契约、对象存储或兼容版本，实现前台 60 秒自动重查、恢复前台重查与手动重查。文件超限、哈希失败、包名/版本/签名失败均 fail-closed，partial 或不可信缓存会删除。拒绝未知来源权限、下载或安装器唤起失败均可重试；授权返回复用本次已验证 APK。强制更新不可绕过；推荐只在安装包预检通过后出现可关闭弹窗；推荐和升级后说明失败均可重试或关闭，关闭后本次前台不循环，后续安全前台可重试。仅明确 404 显示“此版本暂无更新说明”；失败不记展示、不禁用原有效下载动作、不解除强制门禁。

## 10. 跨模块约束

全局临时消息统一通过 `showWenyouSnackBar`，以 Foundation 面板色、细边框、12dp 面板圆角和浮层层级 2 显示；信息、成功和失败由调用处明确选择语义图标及色彩。正文完整换行，可操作消息把按钮放到正文下方，避免大字号挤窄正文；原有替换队列、2.5/4 秒节奏及重试/撤销行为保留。全局 Scaffold 处理键盘、安全区和底栏避让；评论 modal 内的单图限制短提示复用 `buildWenyouSnackBar` 外观，通过归属弹层的 OverlayPortal 即时显示，取实际 FlutterView 安全区和弹层位置，关闭时清除，不进入全局队列。私聊继续保留输入区额外净空；关键失败与待确认写入仍留在原操作区域，不仅靠临时消息表达。

Android 的 Debug、Profile 和 Release 均仅支持 `arm64-v8a`，使用 ARM64 设备开发和验收。所有构建保持单 APK，原包名、签名、构建号和站内更新比较规则不变；正文与品牌文字使用系统字体。正式构建与上传入口在本地校验 ABI、引擎和字体条目，拒绝混入其他架构、缺失引擎或包含已移除 UI 字体的制品。构建验证和真机检查见[全构建 ARM64 验证](../architecture/all-builds-arm64-acceptance.md)。

本模块页面排版统一遵循[移动端视觉基线](../architecture/visual-baseline.md)中的 Foundation v6.9.0 语义文字角色，不自定义字号或直接依赖 Material 字体槽位。

遵循[导航](../architecture/navigation.md)、[网络与会话](../architecture/networking.md)、[依赖边界与架构门禁](../architecture/dependencies.md)和[Foundation v7.6.1 Flutter profile](https://github.com/morenk/wenyousite-foundation/blob/v7.6.1/docs/platforms/mobile.md)。app 组合层只连接 capability、全局外观与跨 feature 缓存失效等接口，不持有业务页面状态。亮色与黑夜只使用中央 `WenyouThemeTokens`、Foundation 语义色/等级/图标及全局 `ColorScheme`；图片内容与布局结构保持一致。原生图标与启动图只同步 Foundation 平台资产，Flutter 页面只消费 `WenyouBrandContract` 和 `WenyouBrandMark`；更新页复用中央 Token、语义图标、共享面板、状态横幅和 Foundation 最小触控目标的主按钮，以“当前构建 → 可用构建”作为版本识别元素。Android 竖屏优先；iOS 不下载 IPA，只交给 TestFlight。

## 11. 测试场景与验收条件

- [ ] [阅读与消息候选](../architecture/personal-messages-candidate.md)待负责人验收。检查未登录与切号时楼层入口消失，私聊和通知的主动选择、深链、轮询不相互覆盖。

- [ ] [消息入口与阅读候选](../architecture/personal-messages-candidate.md)。首次进入、仅请求、混合未读、直达链接、重复点按和迟到计数均保留预期栏目。参见 `test/features/app_shell/main_tabs_layout_test.dart`。

- [ ] 候选待真机复验。带顶部和底部安全区依次打开首页、动态、消息、我的，确认发布入口始终可用，返回首页仍是原分类。见 `test/features/app_shell/main_tabs_layout_test.dart`。

- [ ] 候选待负责人复验。检查首页展开、关闭与到期，下拉刷新和恢复前台无重复提示，旧版及公告异常时仍可启动。Android 站务提醒在账号匹配前不跳转关联主题，详见[通知模块](notifications.md)。

下载网关隔离 HTTP 回归覆盖固定构建 URL、private/no-store、无 Cookie HEAD→整包 GET、空正文 429 的六种原因及未知／缺失回退、服务端长 Retry-After 跨北京时间零点的等待与显式恢复、503 状态优先、跨构建限额、缓存预检不能绕过等待、已验证文件继续安装、非预期 206 拒绝和元数据完整性；应用壳与目标复核测试固定错误提示及不可绕过的强制门禁。本次非视觉增补不增加字体或样式测试。原生签名、旧正式 APP 和真实网关联调仍待隔离环境／负责人验收，见[适配记录](../architecture/private-apk-download-acceptance.md)。

更新提醒候选的定向回归覆盖首次安装／迁移／同构建覆盖／跨版／降级、持久化读写失败、旧忽略、按平台/build去重、完整说明真实可见、入场打断、强制抢占、晚响应身份变化、推荐顺延、无叠窗、旧地址回退与 iOS 原路径。360 宽明暗及两倍字号组件画面已生成；真机与负责人结果独立记录在[一次弹窗候选验收](../architecture/mobile-update-once-dialogs-acceptance.md)。

- [ ] Android 更新说明候选：推荐摘要 → 完整说明 → 下载、强制说明失败重试、忽略后的公开历史、当前版标记、长文与大字号由负责人真机复验。自动化和候选画面记录见[更新说明验收](../architecture/mobile-release-notes-acceptance.md)。

- 自动签到提示单次显示候选／待负责人验收：首次可见即消费，同会话同日被打断或重新挂载不再弹出；未显示回执仍等待前台就绪。回归与真机步骤见[候选记录](../architecture/checkin-once-acceptance.md)。
- 扩展候选覆盖首次可见同帧替换宿主、根/分支底部弹层与对话框、迟到回调及其他一次性引导；见[提示重复排查矩阵](../architecture/transient-feedback-repeat-audit.md)。

- [ ] 常驻与系统横幅候选的 30 分钟双消息、锁屏/勿扰、划掉停止与休眠恢复真机验收，见[验收记录](../architecture/background-reminders-acceptance.md)。

- [x] 冷启动兼容检查接受 Markdown v3/v4/v5、拒绝更旧或未知版本；v4 映射文字块对齐能力，v5 再映射图片块对齐能力，v3 保持入口隐藏。
- [x] 兼容元信息进入四分支应用壳，游客无需登录。
- [x] 启动前恢复外观偏好，系统/亮色/黑夜可即时切换；游客公开可达，读写失败回退与重试完整。
- [x] 亮暗 ThemeData、系统栏、语义 Token 对比度及黑夜外观页具有自动化回归；Android 原生启动层跟随系统明暗模式。
- [x] 主版本未知时进入不可绕过的更新流程；安装包未就绪时显示等待页且不暴露契约版本，网络失败可重试且有请求 ID。
- [x] 低于最低构建时显示不可跳过的强制更新；低于推荐构建时先进入应用再显示轻量横幅，可忽略并记住目标构建。
- [x] 强制更新会预检 APK 对象；地址缺失、404 或发布元数据不完整时每 60 秒、恢复前台和手动操作重查，从等待态可无重启切换到更新入口并展示目标版本名与构建号。
- [x] Android 更新覆盖 RainS3 HEAD/GET 元数据、长度、SHA-256、损坏缓存重下、原子落盘、未知来源权限复用与原生包名/版本/签名校验；异步原生异常映射为可操作错误；iOS 使用外部 TestFlight URL。
- [x] 会话失效进入带原因的登录页，并可回到游客首页。
- [x] 登录用户底栏以 Foundation danger 计数角标展示通知与私聊合计，零值隐藏、超过 99 显示 `99+`；可进入包含“通知 / 私聊”共享等宽页签的消息中心，点按或内容区左右滑动均以 180ms 方向反馈切换栏目、保持已访问内容与规范 URL，减少动态效果时瞬时完成。
- [x] 私聊 capability 映射到业务入口，登录用户回前台时同步私聊未读与请求角标。
- [x] 后台消息基线、30 秒节拍、不重叠、去重重试、私聊隐私和超过三条汇总有自动回归；常驻服务、设备开关及横幅候选新增状态桥接与生命周期回归。Release 资源压缩保留动态通知小图标，原问题仍待负责人按上述候选清单复验。
- [x] 四分支使用 IndexedStack 保留页面状态；底栏中央发布动作在任一分支都先显示稳定类型选择，首页与动态顶栏可进入全站搜索。
- [x] Android 普通页面进入与返回只使用 180ms 水平位移，不叠加缩放或淡化；主分支和无来源栈兜底瞬时切换，减少动态效果时全部零时长。
- [x] 根主题切换不做全树插值；独立 Profile 包在 60 Hz 真机对外观、导航、动态流和 Markdown 时间线三轮采样并全部达到帧预算。
- [x] 登录会话就绪、前台跨过北京时间零点及后台跨日恢复后自动签到；同日重复构建/恢复不重复触发，临时失败只在前台有限补试，切号迟到结果不会污染新账号且失败不阻断应用壳。
- [x] Android 带键盘或不带键盘切到后台再返回时，即使 Flutter 引擎仍保留旧 `viewInsets`，后台与恢复等待期也保持零高度；后台迟到回调、仅失焦恢复和系统恢复键盘均不会留下空白或重复避让。
- [x] 冷启动或回前台首帧稳定后发现新的完整主题、子贴、楼层、讨论、回复与私密邀请传送门时先询问再进入准确路由；取消与跳转都跨重启记住同一次复制，站外重新复制相同链接会因复制事件变化再次提示，应用内复制、混合文字、非法链接和站外链接不误触发，持久记录不含链接或邀请 token。
- [x] Xiaomi Android 16 真机通过公网契约检查、冷启动与进程存活冒烟。
- [x] 应用壳、启动状态在 360、400、600dp 宽度无溢出，关键控件满足 48dp 触控区。
- [x] Android adaptive/monochrome/legacy 图标与 iOS AppIcon 均与 Foundation v6.9.0 哈希一致；Android 12+ 和旧版 Android 的启动窗口跟随系统使用明暗底色，iOS 保持白底，Flutter 品牌首帧的整体居中、尺寸、文案、字体、实际可见最短停留时间、零尺寸预热帧和快速就绪切换均有回归。
- [x] Android 全量备份与设备迁移明确关闭；iOS 应用名、相册用途文案、iPhone 竖屏和应用本地化声明有静态回归。
- [ ] Android 8+ 模拟器通过启动冒烟。

## 12. 已知限制和后续功能

本次提醒候选未改变 `0.8.0-dev.2+97`、Android 原生配置、包名、签名、下载校验或依赖。首次迁移的系统时间只能证明曾覆盖安装，同 build 覆盖也可能提示一次；已有本机记录后同 build 覆盖不重弹。清数据可能保留系统时间，不能保证跨清数据／卸载去重。当前没有连接真机，新交互只交付组件候选，旧历史画面或旧 APK 不能作为本轮实际呈现证据。

当前 `/meta.mobileCompatibility` 只提供最低/推荐构建与更新地址，没有独立的安装包发布阶段字段；移动端因此通过 HTTPS HEAD 和对象元数据把缺失、404 或尚未完整发布统一收敛为等待态。后续若后端正式契约增加明确发布阶段，应先同步 OpenAPI 与生成客户端，再用服务端声明替代这层兼容推断。

当前已完成构建策略门禁、全局亮色/黑夜外观、推荐更新忽略、Android HTTPS 在线下载、双层完整性/身份校验与系统安装器、iOS TestFlight 外跳、本地一键发布入口；后台常驻与横幅提醒为候选／待负责人验收。Debug 构建使用独立 `site.wenyou.app.debug` 包名，Profile 性能构建使用 `site.wenyou.app.profile`，两者都避免占用正式更新链；完整门禁与发布入口均会核对线上契约、后端 revision 和 Markdown 版本。自动测试以伪 APK 固定下载与缓存状态机，Android 原生包解析、系统覆盖和后台尽力轮询仍需用 Android 8+ 真机完成最终验收；iOS 构建与上传必须在配置签名的 macOS 上执行。后台 30 秒节拍依赖当前 Flutter 进程与系统调度，留在最近任务不代表 Dart isolate 会持续运行；Doze、厂商省电、网络中断或进程终止都可能延迟/停止检查，不承诺实时送达。V1 不申请豁免、不做 App Links、FCM、WebSocket 或开机恢复。Profile 基线只覆盖固定离线关键交互，不能替代全部真实业务路径的人工手感验收。Android 原生启动层仅能读取系统模式，应用单独指定的外观从 Flutter 首帧生效。

## 13. 最近审查的契约版本和后端提交

2026-12-30 对齐已合并的 Backend `2638a8229362808acc90e0b6cb672fab3e0866eb`，API `5.47.0-dev.20261229.1`。公网 `/meta` 的版本与构建提交均已核对，`/threads` 兼容性检查通过。

初次同步 5.47 候选契约时，Backend `60a4e4e8bb443569377ca55e215c6b292bf3e5c1` 尚未部署。个人收藏增加独立的私有楼层资源，原有主题和动态收藏不变。见[阅读与消息契约同步](../architecture/reading-messages-contract-sync.md)。

2026-12-29 复核已部署 Backend `62fccd45bd12176c3bf091cb60b3233253c47c78`，API `5.46.0-dev.20261217.1`。维护公告仍可缺省，旧版启动响应保持兼容。

2026-12-17 复核已部署 Backend `1ab27fa3766de7b812c872108b1d9ff555044202`，API `5.45.0-dev.20261215.2`。本次后端更新未改变移动端契约、样例与指南。

2026-12-14 复核 Backend `c60c45bc2192b4b33270ef7be7f32e2bbd1b80f7`，API `5.44.0-dev.20261024.3` 与本模块契约均未变化。

复核 Backend `937c4a28d305f0866115f69b6fbbb855932ab40d`，API `5.45.0-dev.20261215.2`。公开 meta 新增可选维护公告。通知标题不改变移动推送协议与权限。

2026-12-13 对照 Backend `74385a5dfbf79c25308f1d3ab027ad25bd5d0785` 的 `5.45.0-dev.20261207.1` 契约。此次接口变化集中在[帖子导出](../../contracts/thread-export.md)。

2026-11-01 来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`。机器契约与生成客户端无变化，来源同步不改变本模块业务；见[已部署来源核对](../architecture/backend-contract-source-20261101.md)。

2026-10-27 来源复核：固定已部署 Backend `d54313346681eae8f62584d63d07f3315e42381b`／API `5.44.0-dev.20261024.3`。两项任务的来源同步均只更新来源身份与后端字体验证说明，机器契约及生成客户端不变；各自应用行为和验收状态见对应章节。来源证据见[创作可靠性来源核对](../architecture/backend-contract-source-20261027.md)及[更新与回复来源复核](../architecture/mobile-update-reply-contract-source-review.md)。

本轮字体样张契约来源：Backend `8a5d21858e04c69832c90e5a3a10f1e70fdcb545`／API `5.44.0-dev.20261024.3`。HTTP 形状不变，仅统一后台自动样张文案；本模块运行逻辑不变。离线格式验证范围见[验证说明](../architecture/font-format-offline-probe.md)。

2026-10-24 相册候选来源复核：已部署 Backend `33574ae73d88123aa216a93f9cc81eab60fb9ee9`／API `5.44.0-dev.20261024.2`，其第一父提交为原固定 `31f39ff317e56d6eb49b4c5e60ecdb93dfc9ec06`。机器契约及消费者指南零差异，仅同步来源与导出运维说明；本模块行为和已有验收边界保持，详见[来源同步](../architecture/compose-gallery-contract-source-sync.md)。

2026-10-24 交付前来源复核：线上更新至 Backend `31f39ff317e56d6eb49b4c5e60ecdb93dfc9ec06`／API `5.44.0-dev.20261024.2`。机器契约零差异，仅字体 Worker 运维说明新增 8 行；同步来源与说明，应用及构建源码不变。完整门禁和窄复核分别见[集成验收记录](../architecture/alignment-font-integration-acceptance.md)。

2026-10-24 行距合并集成：保留已合并 PR #114 的完整字体能力与本次标题间距修复。固定 Backend `c80f015402e22647bbc85aecc9513d3d1a026096`／API `5.44.0-dev.20261024.2`；相对字体基线 `f1025db4`，同步脚本全部导出契约及说明字节无变化，仅来源 SHA 更新。历史候选的旧端无字体能力说明不再代表集成后客户端。详见[集成验收记录](../architecture/alignment-font-integration-acceptance.md)。

2026-10-24 契约兼容同步：固定 Backend `bc1135b72557eb6025a541dbd10119cf528ff989`／API `5.43.0-dev.20261022.3`，完整同步机器契约、字体资源契约与生成客户端。新增字体能力均为可选；本候选不声明字体读写能力，服务端安全投影旧端正文并拒绝降级覆盖，拒绝时保留编辑内容。字体选择与缓存继续由独立 PR 114 验收，详见[兼容同步记录](../architecture/alignment-contract-compatibility-sync.md)。

2026-10-22 28 款字体与进度超时契约同步：Backend `f27898ec3b168b9e027b5d5abef43a0d3dafa242`／API `5.42.0-dev.20261022.1`。目录更新为 1.2.0，28 款（中文 12／日文 10／英文 6）；历史小城 ID 与旧 v1 解析保留。v2 明确 15 秒无进度和 600 秒总上限，并移除原件专属字段。此提交仅同步契约与生成客户端，持续加载行为仍待候选验证。

2026-10-22 字体运行策略契约同步：Backend `d86734e5aa229c5401a092096b8845b3d17546b0`／API `5.42.0-dev.20261021.1`。新增公开 `textFontsGetRuntimePolicy` 与 v2 固定策略、schema 和夹具；旧正文、目录、manifest 字节与资源不变。此提交仅同步契约与生成客户端，持续加载行为仍待候选验证。

2026-10-21 字体候选固定 Backend `102b825379eb5da462f0ff765b29dc8fd7fb93ad`／API `5.41.0-dev.20261021.2`。读取 `textFontV1Supported` 与 `textFontV1WriteEnabled` 到 `AppCapabilities`，缺失均为 false。全局 UI 继续使用系统字体，正文资源按需加载，见[字体 revision 5 候选记录](../architecture/thread-fonts-mobile-r5-candidate.md)。

2026-10-18 合并来源同步：Backend PR #55 已合并，固定最终提交 `6e00c4031a8f970609eef8cbf6fdefe3e6b12126`／API `5.40.0-dev.20261018.1`。契约字节与先前候选 `da68203a` 一致，本次只更新来源元数据；消费者验证和部署核验分别记录，不改变本模块既有范围。

2026-10-18 契约来源复核：固定 Backend `da68203a494c6d0f6d377c23399390c2cee397f3`／API `5.40.0-dev.20261018.1`。本次只增加主题详情可选真实收藏与官方订阅总数，不改变本模块既有操作契约；消费者接入与验证见[统计契约同步](../architecture/thread-action-counts-contract-sync.md)。

契约复核：固定已部署 Backend `08bbf5dbcd791270764fc2152fe9b61f683d7fa1`／API `5.39.0-dev.20261017.1`，合并音频预算错误与独立文本颜色能力。主题链正文保留颜色读取头、写入声明、保存校验和取色入口；音频上传、媒体展示与可定制工具栏继续保留。Foundation 固定正式 `v7.5.0`；独占空段、相邻彩色标题与对齐边界新增共享用例，OpenAPI 与合并基线一致。

2026-10-15 Android 直连契约同步：固定 Backend `882889c5d8dc4a47893cb4fe913a0f68e536ce2f`／`5.37.0-dev.20261015.1`，新增 Web 下载信息接口；本模块既有行为保持，Mobile 继续由 `/meta` 下载策略驱动更新。来源尚未合并部署，见[直连契约同步](../architecture/android-direct-download-contract-sync.md)。

2026-10-10 合并来源复核：通过官方同步入口固定到实际部署 Backend `b5f0e3bb0b99a3f9763b31e3080cb4d4f2e64045`，OpenAPI 仍为 `5.36.0-dev.20261005.1`。相对退役实施提交，机器契约、共享语料、生成客户端及本模块行为不变；仅来源登记更新，详见[退役验收记录](../architecture/retire-development-preview-acceptance.md)。

本轮共享契约复核：OpenAPI `5.36.0-dev.20261005.1`，Backend `a624bed0eb2b118701bd593fbce2aabf3dea7321`。新增帖内多角色集合及可选发表 identityId，Markdown 5 与本模块既有消费保持；实际部署与设备验收另行登记，相关行为见[帖内身份](thread-identity.md)。


2026-10-05 逐条身份补充契约：固定 Backend `ff1a84178b37fabd7f8fd77e53989b4842b4d42f`／`5.33.0-dev.20261005.1`。四个新发言／首次正文写入增加可选 `identityMode: ACCOUNT|RP`；ACCOUNT 明确沿用站内资料，RP 需本人确认，旧正文编辑保留原身份。此 chore 只同步固定契约和生成 SDK，产品接入与验收另行记录。

2026-10-05 帖内身份契约同步：Backend `473738d25405828932f2e307f38ff82bbf50c2a4`／`5.33.0-dev.20261004.1`，新增五个可选身份操作及历史显示投影。本 chore 仅同步固定来源和生成 SDK，原模块行为及验收边界保持；后续业务接入另行记录，见[契约同步](../architecture/rp-identity-contract-sync.md)。

2026-10-04 部署来源审查：Backend `3748cc8c85a73f400fa4e237a8d7dd6eecd1853e` 已合并并部署，契约仍为 `5.32.0-dev.20261003.1`；33 个导出文件及受限发布 CLI 与原候选一致，仅 revision 更新。Mobile 公网来源与主题列表兼容门禁通过，本模块实现与原有验收边界不变，见[同步记录](../architecture/private-apk-contract-sync.md)。

2026-10-03 每日下载次数契约同步：Backend `10b7819ad4a15777490dad5ab9abb7ae961422fc`／`5.32.0-dev.20261003.1`，238 个操作；仅下载 429 原因头、可选 Cookie 与计次说明兼容扩展，原生无 Cookie HEAD/GET 继续保留。本模块其他行为及原验收边界不变，见[契约同步](../architecture/private-apk-contract-sync.md)。

2026-10-03 下载最终来源整合：Backend `1857d60fe3af309149eb5c1846be221d3a45fb86`／`5.31.0-dev.20261003.1`；相对 `27dc3ff7` 只修正隔离预览响应头，机器契约与受限发布入口逐字不变。已合入 Mobile `dev` 的讨论定位切片 `4a52274c`，保留其实现和验收边界，移除两项窗口接口的临时排除，API 范围为 164 项。

2026-10-03 下载运行时契约同步：Backend `27dc3ff7eeb51334ff024feb8494e78eb7ae7fc8`／`5.31.0-dev.20261003.1`，完整保留下载接口与已合入的讨论窗口、可选 replyNumber。受限发布新增前置 `--gateway`；讨论定位能力留给独立切片，既有列表保持兼容，本模块其他行为与验收不因来源同步改变。见[同步记录](../architecture/private-apk-contract-sync.md)。

2026-10-03 下载网关契约同步：Backend `c7060867fc938e002a14bff596886aea83279b1c`／`5.30.0-dev.20261002.2`，新增匿名下载 JSON 与固定构建文件 GET/HEAD；`/meta` 和既有 APP 元数据／安装校验不变。SDK 新类型先保持生成可用，实际 APK 继续走独立下载 Dio，见[契约同步记录](../architecture/private-apk-contract-sync.md)。此处不代表已部署或已通过旧 APP 真机验收。

2026-10-03 已部署讨论窗口来源：Backend `2b803a8e4bc73bc01bd046142e6f9005f92aa411`／`5.30.0-dev.20261001.1`。经正式同步入口仅更新来源 SHA，OpenAPI、固定语料、生成 SDK 与应用代码不变；保留现有行为及未覆盖的真机验收边界。

2026-10-02 讨论窗口契约同步：Backend `62083784e27f697af3799e392011bf8f6dd825d2`／`5.30.0-dev.20261001.1`，兼容新增固定回复编号及双向窗口；本次 chore 仅同步契约和生成客户端，posts / threads 后续接线，其余模块行为与验收结论不变。

2026-10-02 已部署来源登记：Backend `edd0b23d870d533df5f4ac787eb22df9a822981f`，API `5.29.0-dev.20261001.1`。官方同步入口仅更新来源SHA；OpenAPI、固定语料、消费者指南和生成客户端内容不变，本模块行为不变。

2026-10-01 邀请交互文档同步：Backend `4db0cdf2c079fc8b66545c67849053cd74945f8a`／`5.29.0-dev.20261001.1`，仅更新邀请只复制的消费者说明；OpenAPI、DTO 与生成客户端不变。threads 界面由同任务后续候选更新，其余模块行为不变。

2026-10-01 私密邀请契约同步：Backend `cfe9621c39f9d9c8c7f764bf45293be43bab1af7`／`5.29.0-dev.20261001.1`，新增幂等取得当前邀请链接的 PUT。本次生成同步也携带此前兼容新增的可选 `PostBaseResponseDto.editedAt`；除后续 threads 独立消费外，不改变本模块行为或验收结论。

2026-09-28 固定关系计数候选来源：Backend `e807a3aa0cb15a626e5601eedc93f23c72d2e6c4`／`5.27.1-dev.20260928.1`。OpenAPI 仅补充已注销账号与查看者可见性的计数说明并递增 PATCH，无字段、类型或接口变化；本模块运行时代码与既有验收状态保持。候选来源不代表已部署，详见[关系数量排查](../architecture/profile-follow-counts-investigation.md)。

本轮交互按 Foundation 文档提交 `72d4785860d96ff0e2b336bc3f0f355ff908f77e`（PR #24）实现；仅交互文档，无新 Token 或 Tag，依赖仍固定远端最新正式 `v7.2.1`。Backend 文档同步候选 `3624a5723f40358a6a637999004d0a50a63e615f` 未改 HTTP／SDK；运行契约继续使用下列已部署来源。

2026-09-27 更新说明已部署契约复核：Backend `1d43b85f7aa8cd1ab03f6ab34f1851462e1a0021`、契约 `5.27.0-dev.20260927.1`。新增公开说明与管理类型，既有接口和 `/meta` 保持兼容；新能力由 app-shell 独立接入，不代表本模块其他行为或负责人验收变化。详见[契约同步](../architecture/mobile-release-contract-sync.md)。

2026-09-25 来源更新复核：公网 Backend `124fb4e8aa395440f7a2156de98b642ec87f7583`，较上次来源 `0bc9c45e213fa4dcbde8a3bcf2c466dc88ceb256` 仅有管理员邀请邮件本机链接修复；契约、移动端指南、OpenAPI 版本和生成客户端内容不变，本模块接口行为不变。

2026-09-25 发布前来源复核：已部署 Backend `0bc9c45e213fa4dcbde8a3bcf2c466dc88ceb256`、OpenAPI `5.26.0-dev.20260922.3`；与前一来源的契约和生成客户端一致，本次只更新精确来源，不改变本模块接口行为。

候选契约复核：OpenAPI `5.26.0-dev.20260922.3`，Backend `92b030a81f8957386e324fed477bd1e46faf65ea`。新增图集为独立消费切片；管理会话、内容与关系基线保持兼容，本模块既有行为不因生成同步改变。来源及排除范围见 [图集契约同步](../architecture/image-gallery-contract-sync.md)。

2026-09-23 关系候选整合复核：固定已部署 Backend `92b030a81f8957386e324fed477bd1e46faf65ea`、OpenAPI `5.26.0-dev.20260922.3`。兼容新增图集读取与管理端记住设备字段，既有关系 path 和投影 Schema 不变；本模块原行为与验收状态保持。图集新入口由独立媒体切片接入，本轮仅同步生成类型。

2026-09-22 合并来源同步：Backend `4850e2f456ccc452c763853641e3b2136901e237`（PR #26），OpenAPI `5.25.0-dev.20260922.1`；与此前候选契约逐字节一致，本模块接口及应用代码未变。部署后的精确来源核验见[关系管理候选验收](../architecture/relations-management-acceptance.md)，真机验收仍待负责人完成。

2026-09-22 候选契约兼容审查：Backend `ea1ff7e2c6baeae6bf0316e87812ba37bc823d7a`，OpenAPI `5.25.0-dev.20260922.1`；新增关系管理及综合管理类型不改变本模块已有接口流程，不代表本模块新功能或真机验收。本次消费者基线固定正式 Foundation `v7.1.0`。

2026-09-23 契约同步复核：Backend `92b030a81f8957386e324fed477bd1e46faf65ea`、OpenAPI `5.26.0-dev.20260922.3`，与公网 `/meta` 一致；本模块既有行为不变。

2026-09-21 能力盘查基线：Backend `fc88ea09a808af9c54c1f5b971e116b3be4a471b` / API `5.24.0-dev.20260920.1`，与公网 `/meta` 一致。新增三个管理接口不属于移动端 V1；现有非管理 API 行为不变。Foundation 锁定正式 `v7.1.0`，普通内容读屏时间迁移为完整日期；业务能力盘查与候选验收单独记录。

2026-09-20 已部署来源复核：主契约来源同步为 Backend `4b133355c14198506e4a4380fd741cccd19d844d`，API `5.23.0-dev.20260913.1`，与远端 `origin/dev` 和公网 `/meta` 一致。HTTP/OpenAPI、生成客户端与已有 fixtures 无变化；新增行内组合语料与既有独立固定来源相同。本模块行为不变，详见[来源复核](../architecture/contract-source-review-20260920.md)。

2026-09-13 契约版本登记：当前移动端固定 OpenAPI `5.23.0-dev.20260913.1` 与 Backend revision `df4682548e3fc0291fc2cd19c7111b5f0fa53746`；本模块未因本次收藏夹端点扩展变更行为。

2026-09-19 诊断切片契约复核：Backend `e214fd18637cb10d79576c5ab5a4cf42340fef71`，OpenAPI `5.23.0-dev.20260913.1`，与本次公网 `/meta` 一致；仅兼容新增主题/动态收藏夹重命名与删除端点，现有消费行为不变，新能力由独立收藏夹候选接入。

此前行内组合切片审查记录（主契约已由上段更新）：2026-09-19 来源复核：主契约固定已部署 Backend `602f57324256f358aea27d204937f9e15644f9c7`，相对 `6fdfa00eaf1f3056ba30f2ffbc529d12eed1c823` 的契约及移动端指南逐字相同，API `5.22.0-dev.20260912.2`；本模块行为无变化。新增行内组合测试语料另以独立 manifest 固定候选来源，不代表后端已部署该候选。

2026-09-19 来源复核：API `5.22.0-dev.20260912.2`，后端 `602f57324256f358aea27d204937f9e15644f9c7`，与公网 `/meta` 一致。相对此前 `6fdfa00e`，契约文件与客户端指南无差异；重新生成客户端无差异，固定 editor-list 语料来源保持不变。

本轮展示契约来源：API `5.22.0-dev.20260912.2`、Backend `6fdfa00eaf1f3056ba30f2ffbc529d12eed1c823`；新增display／mediaDisplays，消费者接入与真机验收另行记录。仅既有 `markdown-editor-list-v1-fixtures.json` 保留 `062412601b3a8dbf4f64494115a2445d312dd53d` 来源与SHA-256，见 contracts/markdown-editor-list-v1-source.json；不将该独立语料误标为本轮主来源。

2026-09-11 列表契约候选同步：Backend `062412601b3a8dbf4f64494115a2445d312dd53d`，OpenAPI `5.20.1-dev.20260911.1`；新增 editor-list v1 revision 2，夹具最初固定于 `aa1bcbd4d087f03a17817e9eca8bcd1f92bb53da`。同时同步收藏夹计数按当前用户可见性统计的契约说明；字段形状、块边界 v1 revision 2 与既有消费代码保持；列表消费者及真机验收仍待完成，见[列表统一排查](../architecture/editor-list-unification-investigation.md)。

2026-09-11 契约审查：同步 Backend `b785336c5b31cb228f3021650b9de1c39ade02e5`、`5.20.1-dev.20260911.1`，收藏夹数量明确为当前用户可见总数。仅契约说明、生成字段文档与版本变化；本模块既有行为及单独验收状态保持。此时公网仍为 `8bf370f`／5.20.0，部署核验单独记录。

2026-09-11 合并来源同步：Backend `8bf370f6ef5357535683aa6d3f8c03bd2d08d108`，包含发布权限修复；通过既有脚本重新导出后仅来源元数据变化，OpenAPI、块边界 v1 revision 2 及其他共享契约字节不变。模块行为与候选验收状态保持，前次部署回滚、公网核验及安装包溯源见[块边界验收](../architecture/markdown-block-boundaries-acceptance.md)。

2026-09-11 契约来源登记：Backend `a91cbb8b605223c596af299be22c5547f69e25b9`，块边界 v1 revision 2。HTTP OpenAPI 未变化，本模块既有接口行为与验收状态保持；富文本消费者候选见[块边界验收](../architecture/markdown-block-boundaries-acceptance.md)。

2026-09-11 增量登记：契约 `5.20.0-dev.20260909.1`，后端及公网 `0ee2c0de1d9c570e495e778be6661b074b7a4bef`。本次仅兼容新增列表封面媒体及预览变体生成模型，本模块行为与已列明的验收状态保持原样；下列记录保留历史审查范围。

契约 `5.18.0-dev.20260905.1`；公网 Markdown v5、客户端兼容 `{3, 4, 5}`；后端 `3338028459561565c788d5236fb64db84a2ae538`；Foundation `v6.9.0`（`5888132`）。签到经验遵循实际 `experienceAwarded`，日活奖励可能已由其他有效行为领取。

本轮从固定候选提交同步富文本行为 v1 测试契约；既有 newline/v7/clipboard 与 HTTP/OpenAPI 内容不变，不据此推断候选已部署。新增行为执行与历史保护仍在专项实施中；既有负责人验收保持原范围。

## 14. 相关代码与架构文档

一次提醒入口：`mobile_update_notice_host.dart`、`mobile_update_notice_dialog.dart`、`mobile_update_notice_tracker.dart`、`mobile_update_notice.dart` 与 `mobile_update_notice_store.dart`（均位于 app_shell 对应层）；公开说明保留 `mobile_release_controller.dart` 和 `mobile_release_repository.dart`。原历史控制器与页面已移除，生成 SDK 保留。

根 router 与签到生命周期分别位于 `lib/app/app_router.dart`、`lib/app/app_session_bootstrap.dart`，主壳、认证、内容和账号路由组位于 `lib/app/routes/`。

后台执行入口：`lib/core/application/background_execution.dart`、`lib/core/platform/android_background_execution_gateway.dart`、`lib/features/app_shell/application/background_reminder_runtime.dart`，Android 原生实现为 `BackgroundExecutionChannel.kt` 与 `WenyouBackgroundReminderService.kt`；设备偏好为 `lib/core/application/background_reminder_preference.dart`，候选验收见[常驻与横幅记录](../architecture/background-reminders-acceptance.md)。

代码入口：`lib/app/app_theme.dart`、`lib/app/app_router.dart`、`lib/app/wenyou_app.dart`、`lib/core/application/background_online_reminders.dart`、`lib/features/app_shell/application/background_online_poller.dart`、`lib/features/app_shell/application/background_online_reminder_coordinator.dart`、`lib/features/app_shell/presentation/app_scaffold.dart`、`lib/features/app_shell/presentation/startup_gate.dart`、`lib/core/platform/android_background_notification_gateway.dart`、`lib/main.dart`、`android/app/src/main/`、`ios/Runner/Assets.xcassets/`、`test/features/app_shell/`、`integration_test/performance_test.dart`、`tool/windows/Measure-WenyouAndroidPerformance.ps1`、`tool/release-mobile-from-local.sh`。参见[设置](settings.md)、[私有发布运维](../../contracts/mobile-release-operations.md)、[Foundation v7.6.1 Flutter profile](https://github.com/morenk/wenyousite-foundation/blob/v7.6.1/docs/platforms/mobile.md)、[移动端性能基线](../architecture/performance.md)、[语义图标](../architecture/icons.md)、[导航](../architecture/navigation.md)、[网络与会话](../architecture/networking.md)、[温油钱包](wallet.md)和[站内私聊](direct-messages.md)。

复制链接后恢复前台提示的候选与定向回归见[验收记录](../architecture/clipboard-own-link-acceptance.md)，原问题仍待负责人真机复验。

5.33 单身份兼容由已读取的精确契约系列识别，映射到内部 legacySingleThreadIdentity；未知契约不猜测支持，不以集合端点错误或 roleMentions 新写关闭替代版本事实。

2026-10-31 发布来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`；机器契约和客户端行为不变，见[0.12.0 来源复核](../architecture/backend-contract-source-20261031.md)。

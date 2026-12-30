# 认证与账号生命周期

2026-10-19 验证码冷却内部重构候选：三个发码入口共用 ResendCooldown 计时与取消，保留发送条件、60 秒未知结果冷却、Retry-After、邮箱规范化及会话处理。冷却到零不自动重发，详见[公共流程验收](../architecture/shared-flows-acceptance.md)。


移动端刷新会话显式携带 `X-Client-Platform: mobile` 并消费轮换后的双 Token；受保护请求会在 Access Token 到期前一分钟自动完成静默续期，网络或服务暂时不可用时保留本地会话，只有明确的 401 会话失效响应才要求重新登录。

后台恢复退避候选／待负责人验收：后台／定时读取触发的续期在连续传输失败或 5xx 后共享会话冷却，前台明确操作与退出仍可立即尝试并加入唯一在途刷新。成功读取或续期恢复调度，退出／切号清除旧失败预算；不变更安全存储和业务请求重放规则。具体边界见[网络与会话](../architecture/networking.md)及[候选验收](../architecture/sentry-network-recovery-candidate.md)。

状态：`in_progress`

## 1. 模块目标与非目标

实现注册、登录、双 Token 轮转、找回/修改密码、改邮箱、会话管理、退出和注销，并为被暂停/封禁账号提供不依赖普通会话的申诉入口。当前注册在创建用户之前完成邮箱验证码校验，不再存在“已注册但邮箱未验证”的账号状态；已交付账号/密码登录、找回与重置密码、双 Token 安全落库、鉴权回跳、并发刷新、改密、换邮箱、活跃终端管理、当前终端退出与账号注销；V1 不接入第三方登录。

## 2. 用户角色与使用场景

游客注册或登录；已登录用户管理安全信息与终端会话；被锁定、注销或 Token 撤销的用户安全退出本地会话。

## 3. 页面、入口和导航关系

“我的”“消息”和“动态 → 关注”均提供 `/auth/login` 登录与 `/auth/register` 注册入口。受保护操作先进入登录页。登录与注册互相切换时替换当前表单并保留 `returnTo`，找回页 `/auth/forgot-password` 继承同一目标。回跳拒绝外部地址、认证页循环及含歧义分隔符的路径，失败回到首页。找回页发送验证码后替换为 `/auth/reset-password`，邮箱仅通过内存路由数据传递，重置页也可独立进入并重新发送验证码。创建主题入口登录或注册成功后恢复 `/compose/thread`；重置成功只返回登录并继续保留原目标。“我的”通过受保护的 `/me/security/sessions`、`/me/security/password`、`/me/security/email` 与 `/me/security/delete-account` 分别进入终端管理、修改密码、更换邮箱和账号注销。注销成功后统一进入 `/home` 游客态，不保留返回破坏性表单的目标。

登录页还常驻公开 `/appeals` 入口，使收到 `40108/40109` 的账号不需要先建立普通会话即可查看治理决定并申诉；登录、注册、找回和重置密码页共用 Foundation 48dp 品牌标识及相邻可见“温油站”名称。每页只保留一个表单标题，实心主按钮下方是描边「注册账号」或「返回登录」。找回密码使用表单标题旁带钥匙图标的浅底按钮，公开申诉入口独立放在表单外。注册、找回流程各用两个步骤显示进度。邮箱验证码输入和重发按钮优先同行，窄屏或大字体时上下排列。密码提示随输入减少未达成的条件，提交时定位首个错误字段，验证码与用户名的服务端错误靠近对应输入，保留已填内容。申诉页面的账号密码和专用凭据由 moderation 独立管理。

## 4. 用户操作流程

2026-09-21 能力一致性候选／待负责人验收：本模块输入边界、附件生命周期或权限入口与固定后端契约对齐；已证实偏差、逐入口证据、回归及未验证边界见[能力一致性盘查](../architecture/capability-consistency-audit.md)。长度按后端 Unicode 码点计算，编辑光标仍使用原有 UTF16 偏移；密码保持原始内容，用户名与标签白名单不扩展。

组件统一第一批（2026-09-19，负责人验收通过）：重置密码的验证码发送按钮接入共享描边异步按钮，保留冷却、验证码发送与提交条件；输入、认证和重放规则不变。 入口清单、自动检查及真机步骤见[组件统一验收](../architecture/component-consistency-acceptance.md)。

[认证与游客入口候选](../architecture/auth-guest-candidate.md)待负责人验收。注册和找回验证码在请求中及冷却期间同时禁用按钮和键盘提交。倒计时结束只恢复操作，不自动发送。注册页修改邮箱时，按去除首尾空白并忽略大小写的地址匹配本次流程内尚未过期的投递，原地址可“继续验证”，新地址可主动发送。离开注册流程销毁倒计时。提交注册或重置密码时结束上一轮“邮件可能已经发出”提示，操作失败保留输入并展示最新错误。会话失效时仍可打开公开申诉页，私有路由仍需登录。

注册第一步调用 `authRequestCode` 发送邮箱验证码，使用 60 秒重发冷却。明确成功后按接口返回的有效期独立倒计时，倒计时到期前可返回原地址继续验证。冷却结束只开放手动重发，有效期结束后提示重新发送，不能再提交过期码。发码不自动重放；超时、断线、429 或 5xx 造成结果不明时，直接进入验证步骤并显示“邮件可能已发出”、剩余冷却和请求 ID，不猜测有效期。若服务端要求等待更长时间，以较长的 `Retry-After` 为准。第二步本地校验 6 位验证码、2–24 位用户名及 8–100 位字母数字密码，调用 `authVerifyAndComplete` 并显式发送 mobile 头，只有同时返回 access/refresh token 才建立会话并恢复目标。

登录表单校验账号与密码，防止重复提交；`authLogin` 显式发送 mobile 头，响应必须同时含 access/refresh token 才原子保存并恢复目标。受保护请求发送前发现 Access Token 将在一分钟内到期时，会共享一次 `authRefresh` 并携带轮换后的 Token 直接发送本次请求，正常续期无需用户重试。并发 `40101` 也共享刷新，双 Token 原子轮转后可安全重放的原请求只重放一次；再次过期进入失效登录页。

忘记密码先规范化邮箱并调用 `authForgotPassword`，无论邮箱是否注册都只展示相同的安全提示；明确成功或发码结果不明都进入重置页并开始至少 60 秒的重发冷却。发码结果不明且服务端返回更长 `Retry-After` 时跨页保留较长冷却。找回接口不返回验证码有效期，因此不显示推测的剩余有效时间。投递不明时保留请求 ID 并使用中性“可能已发出”文案。重置页默认以脱敏摘要展示刚发送的邮箱，并提供“修改邮箱”和紧凑重发入口；只有明确成功或结果不明时才收起邮箱编辑，明确失败继续保留当前编辑字段，且不会把旧邮箱的投递成功状态误显示给新邮箱。页面本地校验邮箱、6 位数字验证码和 8–100 位字母数字密码，调用 `authResetPassword`；后端确认后所有 refresh 会话均被撤销，客户端不建立会话，只返回登录页提示使用新密码。失效会话可进入找回和重置公开路由，不会被守卫循环送回登录。

修改密码调用 `authChangePassword`；更换邮箱先调用 `authRequestChangeEmailCode`，再用 6 位验证码调用 `authVerifyChangeEmail`。两类凭据变更成功后后端都会撤销全部 refresh 会话，移动端随即原子清除本机双 Token 并进入带 `/me` 回跳的登录页。登录终端页调用 `authListSessions`，当前终端不可远程撤销，其他终端确认后调用 `authRevokeSession`。用户从“我的”确认退出后调用 `authLogout` 撤销当前 refresh token，Access Token 已过期时先刷新再重试一次。

账号注销页先明确告知不可恢复、所有终端失效、身份字段移除、已发布内容以“已注销用户”匿名保留，以及本地未发布草稿不会自动上传或删除且注销后无法由原账号恢复。用户必须输入固定短语“注销账号”并通过第二次破坏性确认，才调用 `usersDeleteMe`。后端确认后移动端只执行本机双 Token 清理并回到首页；若安全存储清理失败，状态机只允许重试本地清理，绝不再次调用注销端点。

## 5. API operationId 与生成类型

- `authRequestCode`、`authVerifyAndComplete`、`authLogin`、`authRefresh`。
- `authChangePassword`、`authForgotPassword`、`authResetPassword`。
- `authRequestChangeEmailCode`、`authVerifyChangeEmail`、`authLogout`、`authListSessions`、`authRevokeSession`。
- `usersDeleteMe`。
- 主要生成类型：`AuthResponseDto`、`LoginDto`、`RefreshDto`、`ForgotPasswordDto`、`ResetPasswordDto`、`MessageResponseDto`、`UserSessionResponseDto`、`SessionResponseDto`、`UsersDeleteMe200Response`。

## 6. 状态模型和数据流

`SessionState` 为 guest、restoring、authenticated、invalidated；`LoginState` 与 `LogoutState` 均为 idle、submitting、failed。`RegistrationState` 区分 email/verify 步骤、验证码请求/注册提交操作、有效期和重发剩余秒数；只有 `authVerifyAndComplete` 同时完成验证码校验、创建用户并返回双 Token 后才建立注册用户会话。`PasswordRecoveryState` 保存唯一在途动作、最近请求邮箱、重发秒数和安全错误；找回与重置页面复用同一个 autoDispose family，但不同路由种子不会共享密码或验证码。登录/注册和密码恢复控制器只依赖 `auth/application` 端口，`main.dart` 组合根绑定 API data 适配器；适配器映射 `RequestCodeDto`、`VerifyAndCompleteDto`、`LoginDto`、`ForgotPasswordDto` 与 `ResetPasswordDto`。独立会话远端通过生成客户端处理 `RefreshDto`、`LogoutDto`；请求拦截器在业务请求前触发到期预检，`SessionController` 复用唯一刷新 Future 并串行发布安全存储与路由状态。终端管理使用 settings 的 loading/ready/failed 状态和唯一在途撤销 ID，成功后按稳定终端 ID 原地移除；改密使用 idle/submitting/failed，换邮箱状态额外保存 request/verify 步骤、当前动作、规范化目标邮箱和重发剩余秒数。`AccountDeletionState` 区分 idle、submitting、failed，并用 `remoteDeletionConfirmed` 固定远端已完成、本地待清理的单向边界。

## 7. 鉴权、权限和隐私规则

密码、验证码和双 Token 不进入日志、Drift、SharedPreferences、查询参数或持久化认证状态；找回到重置只在内存路由数据中携带规范化邮箱，页面销毁即释放验证码和新密码。未验签 JWT 的 `exp` 只决定提前刷新时机，不能作为权限或会话有效性的事实。注册和找回发码成功文案保持反枚举，不根据邮箱是否存在做差异展示。离开换邮箱页会释放验证码、当前密码和目标邮箱，返回第一步会清空验证码。终端页只消费稳定 ID、平台、是否当前及时间字段，不读取已废弃的原始设备标识。`40103` 至 `40106`、刷新失败或重放仍为 `40101` 时清会话；契约 4.14 已移除 `EMAIL_NOT_VERIFIED`，任何已登录注册用户都不再因邮箱状态进入只读会话。改密和换邮箱仅在后端确认成功后清本机会话；失败保留认证状态供用户修正。退出与注销请求都不记录凭据；注销页不持久化确认短语，也不承诺删除匿名保留的已发布内容或账号隔离的本地草稿。

`40108/40109` 不伪装登录成功，登录页明确引导到 moderation 的专用申诉通道；`40120` 属于申诉凭据而非普通会话，只能由 moderation 清除该临时凭据。

## 8. 本地存储、缓存及失效规则

普通 Debug 使用原有 Token、偏好、Drift 草稿／待确认操作、图片草稿和缓存路径。专用隔离开发预览已退役；旧批次数据保留在原键／文件，不自动读取、导入或删除。详情见 [Debug 开发](../live-debug.md)。

登录与注册完成的迟到结果必须同时通过页面存活和发起时会话代次校验，才可安装凭据；验证码请求释放后不回写状态或重建冷却计时器。退出确认不依赖页面存活，但完成后不再写已释放的表单状态。

登录开始即结束旧会话归属，安全存储成功后再建立新账号边界；存储写入和清理串行，迟到操作必须通过代次校验才可发布状态。普通业务请求绑定发起时的会话代次，切号后不重试、不应用旧响应，也不能被旧错误退出新账号。安全存储清理失败不会恢复内存 Token；错误交给原操作处理，允许再次清理。刷新中的 Future 按会话隔离，不跨账号复用。

双 Token 仅进安全存储；Access Token 可在内存缓存。登录和刷新成功先完成安全存储写入再发布 authenticated 状态；服务端确认退出、凭据修改成功、账号注销或明确返回会话失效后删除。瞬时退出失败保留会话供重试；用户明确二次确认“仅清除本机登录”时允许本地删除，并提示稍后检查服务端终端。注销远端一旦成功即不可回滚，本地清理失败只重试安全存储与会话归一化，不重放 API。注册、找回邮箱、验证码、新密码和本人账号安全表单仅存在于当前 autoDispose 页面状态，不写入 Token 存储或持久化缓存；应用终止后需重新进入流程。

## 9. 加载、空数据、错误、重试和冲突状态

全模块错误遵循[网络与会话](../architecture/networking.md)统一分级：可操作的预期失败只给恢复提示；本机、网络连接、温油站服务与内容处理异常才标注问题环节，只有可核对的服务/内容异常及结果待核对写入显示问题编号。普通页面不展示 HTTP、业务或内部诊断码，Debug 现场诊断可复制安全技术字段。

注册、登录、找回、重置、改密、换邮箱、当前终端退出、其他终端撤销与账号注销均防重复提交；`40110` 使用稳定的“账号或密码错误”提示，`40116` 使用“当前密码不正确”，`40111`～`40114`、`40901`、`40902` 分别显示验证码和账号占用专用提示。验证码请求成功后 60 秒内不可重发；`42900` 显示稳定限流提示，验证码场景再按 `Retry-After` 倒计时。注册或重置错误保留当前输入供修正并展示请求 ID；成功响应缺少必要 `data` 时不建立会话或跳转，不伪装完成。终端读取和撤销失败均保留请求 ID，撤销失败不移除条目；任一凭据写入响应缺少必要 data 时不伪装成功。当前终端退出失败保留认证状态并允许重试，仅本机退出需要单独风险确认。注销失败保留确认短语、会话和请求 ID；远端已注销但本地清理失败时只显示本机清理重试，不允许重新确认远端操作。

## 10. 跨模块约束

本模块页面排版统一遵循[移动端视觉基线](../architecture/visual-baseline.md)中的 Foundation v7.6.1 语义文字角色，不自定义字号或直接依赖 Material 字体槽位。

遵循[网络与会话](../architecture/networking.md)与[Foundation v7.6.1 Flutter profile](https://github.com/morenk/wenyousite-foundation/blob/v7.6.1/docs/platforms/mobile.md)；所有受保护模块通过统一鉴权回跳，不自行读取 Token。登录、注册、找回与账号安全表单复用验证码字段、凭据校验策略、状态提示和异步主按钮，业务页不得复制输入约束、错误卡片或提交加载样式。

## 11. 测试场景与验收条件

- 候选待真机验收。检查浅色、深色、320dp 放大字号、键盘遮挡与系统返回。切换邮箱再切回、回车继续验证、验证码过期及较长的 `Retry-After` 均不得触发自动重发，输入失败时能直接修改。

- [x] 账号/密码登录显式发送 mobile 头，双 Token 原子写入，创建入口鉴权回跳通过。
- [x] 重启恢复和当前终端服务端退出闭环通过，失败可重试或明确选择本机退出。
- [x] 临近到期的并发受保护请求在发送前只发起一次刷新并直接使用新 Token；并发 `40101` 同样共享刷新，已返回请求最多重放一次。
- [x] 邮箱验证码注册显式发送 mobile 头，双 Token 原子写入并恢复受保护目标。
- [x] 登录、注册、找回与重置在 320、360、400、600dp 宽度无溢出，输入框语义图标保持默认 20dp 并在 48dp 前缀区域居中，同时保留 Widget Key、无障碍错误语义和 48dp 主操作。
- [x] 登录与注册复用 Foundation 48dp 装饰品牌标识和可见名称，TalkBack 不重复朗读标识。
- [x] 契约 4.14 移除 `emailVerified`、登录后验证端点和 `EMAIL_NOT_VERIFIED` 分支；注册完成后直接按统一注册用户身份恢复原目标。
- [ ] 撤销与锁定进入正确状态。
- [x] 注销要求固定短语和二次确认，远端成功后清除本机双 Token，局部清理失败不会重放破坏性端点。
- [x] 终端查看、隐私降级、当前终端保护、其他终端确认撤销和失败恢复可操作。
- [x] 改密和改邮箱可操作，失败保留会话与请求 ID，成功后清除本机双 Token 并要求重新登录。
- [x] 找回及重置密码可操作，反枚举、脱敏邮箱摘要、修改邮箱、重发冷却、明确失败保留编辑态、错误恢复、全端退出提示及原目标回跳均固定。

- [x] 登录页对暂停/封禁账号提供公开申诉入口，`40108/40109` 与 `40120` 使用稳定且不混淆普通会话的提示。

## 12. 已知限制和后续功能

当前完成邮箱验证码注册、账号/密码登录、找回/重置密码、创建入口回跳、会话恢复/刷新、修改密码、更换邮箱、活跃终端管理、当前终端退出及账号注销，并将相关页面接入 Foundation 主题与共享组件。注册验证码有效期由服务端响应展示；忘记密码端点不返回有效期，客户端不猜测倒计时。应用退出或页面销毁后不持久化注册、找回、换绑及注销确认进度。仅本机退出无法确认服务端 refresh token 已撤销，后续登录后应通过终端管理检查。不做第三方登录、生物识别登录和多账号切换；破坏性注销的端到端真机验收只允许使用一次性测试账号。

## 13. 最近审查的契约版本和后端提交

2026-12-30 对齐已合并的 Backend `2638a8229362808acc90e0b6cb672fab3e0866eb`，API `5.47.0-dev.20261229.1`。公网 `/meta` 的版本与构建提交均已核对，`/threads` 兼容性检查通过。

初次同步 5.47 候选契约时，Backend `60a4e4e8bb443569377ca55e215c6b292bf3e5c1` 尚未部署。见[阅读与消息契约同步](../architecture/reading-messages-contract-sync.md)。

2026-12-29 复核已部署 Backend `62fccd45bd12176c3bf091cb60b3233253c47c78`，API `5.46.0-dev.20261217.1`。本次帖子导出增量不改变本模块接口。

2026-12-17 复核已部署 Backend `1ab27fa3766de7b812c872108b1d9ff555044202`，API `5.45.0-dev.20261215.2`。本次后端更新未改变移动端契约、样例与指南。

2026-12-14 复核 Backend `c60c45bc2192b4b33270ef7be7f32e2bbd1b80f7`，API `5.44.0-dev.20261024.3` 与本模块契约均未变化。

复核 Backend `937c4a28d305f0866115f69b6fbbb855932ab40d`，API `5.45.0-dev.20261215.2`。站务通知和公告增量不改变本模块接口。

2026-12-13 对照 Backend `74385a5dfbf79c25308f1d3ab027ad25bd5d0785` 的 `5.45.0-dev.20261207.1` 契约。此次接口变化集中在[帖子导出](../../contracts/thread-export.md)。

2026-11-01 来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`。机器契约与生成客户端无变化，来源同步不改变本模块业务；见[已部署来源核对](../architecture/backend-contract-source-20261101.md)。

2026-10-27 来源复核：固定已部署 Backend `d54313346681eae8f62584d63d07f3315e42381b`／API `5.44.0-dev.20261024.3`。两项任务的来源同步均只更新来源身份与后端字体验证说明，机器契约及生成客户端不变；各自应用行为和验收状态见对应章节。来源证据见[创作可靠性来源核对](../architecture/backend-contract-source-20261027.md)及[更新与回复来源复核](../architecture/mobile-update-reply-contract-source-review.md)。

本轮字体样张契约来源：Backend `8a5d21858e04c69832c90e5a3a10f1e70fdcb545`／API `5.44.0-dev.20261024.3`。HTTP 形状不变，仅统一后台自动样张文案；本模块运行逻辑不变。离线格式验证范围见[验证说明](../architecture/font-format-offline-probe.md)。

2026-10-24 相册候选来源复核：已部署 Backend `33574ae73d88123aa216a93f9cc81eab60fb9ee9`／API `5.44.0-dev.20261024.2`，其第一父提交为原固定 `31f39ff317e56d6eb49b4c5e60ecdb93dfc9ec06`。机器契约及消费者指南零差异，仅同步来源与导出运维说明；本模块行为和已有验收边界保持，详见[来源同步](../architecture/compose-gallery-contract-source-sync.md)。

2026-10-24 交付前来源复核：线上更新至 Backend `31f39ff317e56d6eb49b4c5e60ecdb93dfc9ec06`／API `5.44.0-dev.20261024.2`。机器契约零差异，仅字体 Worker 运维说明新增 8 行；同步来源与说明，应用及构建源码不变。完整门禁和窄复核分别见[集成验收记录](../architecture/alignment-font-integration-acceptance.md)。

2026-10-24 行距合并集成：保留已合并 PR #114 的完整字体能力与本次标题间距修复。固定 Backend `c80f015402e22647bbc85aecc9513d3d1a026096`／API `5.44.0-dev.20261024.2`；相对字体基线 `f1025db4`，同步脚本全部导出契约及说明字节无变化，仅来源 SHA 更新。历史候选的旧端无字体能力说明不再代表集成后客户端。详见[集成验收记录](../architecture/alignment-font-integration-acceptance.md)。

2026-10-24 契约兼容同步：固定 Backend `bc1135b72557eb6025a541dbd10119cf528ff989`／API `5.43.0-dev.20261022.3`，完整同步机器契约、字体资源契约与生成客户端。新增字体能力均为可选；本候选不声明字体读写能力，服务端安全投影旧端正文并拒绝降级覆盖，拒绝时保留编辑内容。字体选择与缓存继续由独立 PR 114 验收，详见[兼容同步记录](../architecture/alignment-contract-compatibility-sync.md)。

2026-10-24 字体管理契约审查：Backend `f1025db4ef0d4986f53a4beffac6514d7ee16357`／API `5.44.0-dev.20261024.2`。新增管理字体提交、分页和顺序接口；公开字体v2协议与本模块业务操作不变，Mobile不新增管理入口。产品候选已完成本地检查与构建，公网精确兼容随部署复核，真机验收未完成，见[持续加载记录](../architecture/thread-fonts-mobile-continuous-loading.md)。

2026-10-22 28 款字体与进度超时契约同步：Backend `f27898ec3b168b9e027b5d5abef43a0d3dafa242`／API `5.42.0-dev.20261022.1`。目录更新为 1.2.0，28 款（中文 12／日文 10／英文 6）；历史小城 ID 与旧 v1 解析保留。v2 明确 15 秒无进度和 600 秒总上限，并移除原件专属字段。此提交仅同步契约与生成客户端，持续加载行为仍待候选验证。

2026-10-22 字体运行策略契约同步：Backend `d86734e5aa229c5401a092096b8845b3d17546b0`／API `5.42.0-dev.20261021.1`。新增公开 `textFontsGetRuntimePolicy` 与 v2 固定策略、schema 和夹具；旧正文、目录、manifest 字节与资源不变。此提交仅同步契约与生成客户端，持续加载行为仍待候选验证。

2026-10-21 来源同步：固定 Backend `102b825379eb5da462f0ff765b29dc8fd7fb93ad`／API `5.41.0-dev.20261021.2`，本次新增正文字体能力、目录与正文写入版本；本模块既有业务操作不变，共享网络声明字体读取版本。未将候选契约当作已部署状态，字体消费者与验收见[字体 revision 5 候选记录](../architecture/thread-fonts-mobile-r5-candidate.md)。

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

2026-10-03 下载契约同步：Backend `c7060867fc938e002a14bff596886aea83279b1c`／`5.30.0-dev.20261002.2` 仅新增匿名下载信息与固定文件接口，本模块接口、状态及验收结论不变。SDK 和来源记录见[契约同步](../architecture/private-apk-contract-sync.md)；候选来源不代表已部署。

2026-10-03 已部署讨论窗口来源：Backend `2b803a8e4bc73bc01bd046142e6f9005f92aa411`／`5.30.0-dev.20261001.1`。经正式同步入口仅更新来源 SHA，OpenAPI、固定语料、生成 SDK 与应用代码不变；保留现有行为及未覆盖的真机验收边界。

2026-10-02 讨论窗口契约同步：Backend `62083784e27f697af3799e392011bf8f6dd825d2`／`5.30.0-dev.20261001.1`，兼容新增固定回复编号及双向窗口；本次 chore 仅同步契约和生成客户端，posts / threads 后续接线，其余模块行为与验收结论不变。

2026-10-02 已部署来源登记：Backend `edd0b23d870d533df5f4ac787eb22df9a822981f`，API `5.29.0-dev.20261001.1`。官方同步入口仅更新来源SHA；OpenAPI、固定语料、消费者指南和生成客户端内容不变，本模块行为不变。

2026-10-01 邀请交互文档同步：Backend `4db0cdf2c079fc8b66545c67849053cd74945f8a`／`5.29.0-dev.20261001.1`，仅更新邀请只复制的消费者说明；OpenAPI、DTO 与生成客户端不变。threads 界面由同任务后续候选更新，其余模块行为不变。

2026-10-01 私密邀请契约同步：Backend `cfe9621c39f9d9c8c7f764bf45293be43bab1af7`／`5.29.0-dev.20261001.1`，新增幂等取得当前邀请链接的 PUT。本次生成同步也携带此前兼容新增的可选 `PostBaseResponseDto.editedAt`；除后续 threads 独立消费外，不改变本模块行为或验收结论。

2026-09-28 固定关系计数候选来源：Backend `e807a3aa0cb15a626e5601eedc93f23c72d2e6c4`／`5.27.1-dev.20260928.1`。OpenAPI 仅补充已注销账号与查看者可见性的计数说明并递增 PATCH，无字段、类型或接口变化；本模块运行时代码与既有验收状态保持。候选来源不代表已部署，详见[关系数量排查](../architecture/profile-follow-counts-investigation.md)。

2026-09-27 更新说明已部署契约复核：Backend `1d43b85f7aa8cd1ab03f6ab34f1851462e1a0021`、契约 `5.27.0-dev.20260927.1`。新增公开说明与管理类型，既有接口和 `/meta` 保持兼容；新能力由 app-shell 独立接入，不代表本模块其他行为或负责人验收变化。详见[契约同步](../architecture/mobile-release-contract-sync.md)。

2026-09-25 来源更新复核：公网 Backend `124fb4e8aa395440f7a2156de98b642ec87f7583`，较上次来源 `0bc9c45e213fa4dcbde8a3bcf2c466dc88ceb256` 仅有管理员邀请邮件本机链接修复；契约、移动端指南、OpenAPI 版本和生成客户端内容不变，本模块接口行为不变。

2026-09-25 发布前来源复核：已部署 Backend `0bc9c45e213fa4dcbde8a3bcf2c466dc88ceb256`、OpenAPI `5.26.0-dev.20260922.3`；与前一来源的契约和生成客户端一致，本次只更新精确来源，不改变本模块接口行为。

候选契约复核：OpenAPI `5.26.0-dev.20260922.3`，Backend `92b030a81f8957386e324fed477bd1e46faf65ea`。新增图集为独立消费切片；管理会话、内容与关系基线保持兼容，本模块既有行为不因生成同步改变。来源及排除范围见 [图集契约同步](../architecture/image-gallery-contract-sync.md)。

2026-09-23 关系候选整合复核：固定已部署 Backend `92b030a81f8957386e324fed477bd1e46faf65ea`、OpenAPI `5.26.0-dev.20260922.3`。兼容新增图集读取与管理端记住设备字段，既有关系 path 和投影 Schema 不变；本模块原行为与验收状态保持。图集新入口由独立媒体切片接入，本轮仅同步生成类型。

2026-09-22 合并来源同步：Backend `4850e2f456ccc452c763853641e3b2136901e237`（PR #26），OpenAPI `5.25.0-dev.20260922.1`；与此前候选契约逐字节一致，本模块接口及应用代码未变。部署后的精确来源核验见[关系管理候选验收](../architecture/relations-management-acceptance.md)，真机验收仍待负责人完成。

2026-09-22 候选契约兼容审查：Backend `ea1ff7e2c6baeae6bf0316e87812ba37bc823d7a`，OpenAPI `5.25.0-dev.20260922.1`；新增关系管理及综合管理类型不改变本模块已有接口流程，不代表本模块新功能或真机验收。本次消费者基线固定正式 Foundation `v7.1.0`。

2026-09-23 契约同步复核：Backend `92b030a81f8957386e324fed477bd1e46faf65ea`、OpenAPI `5.26.0-dev.20260922.3`，与公网 `/meta` 一致；管理端会话字段不适用于移动端，本模块既有行为不变。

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

契约 `5.18.0-dev.20260905.1`；Markdown v5；后端 `3338028459561565c788d5236fb64db84a2ae538`；Foundation `v6.9.0`（`5888132`）。

本轮从固定候选提交同步富文本行为 v1 测试契约；既有 newline/v7/clipboard 与 HTTP/OpenAPI 内容不变，不据此推断候选已部署。新增行为执行与历史保护仍在专项实施中；既有负责人验收保持原范围。

## 14. 相关代码与架构文档

代码入口：`lib/features/auth/application/auth_ports.dart`、`lib/features/auth/data/`、`lib/core/widgets/wenyou_access_scaffold.dart`、`lib/main.dart`、`lib/core/network/session_remote.dart`；找回/重置由 `password_recovery_*` 承载，终端管理与注销由 `lib/features/settings/` 下的 `account_deletion_*` 等切片承载。参见[Foundation v7.6.1 Flutter profile](https://github.com/morenk/wenyousite-foundation/blob/v7.6.1/docs/platforms/mobile.md)、[语义图标](../architecture/icons.md)、[网络与会话](../architecture/networking.md)、[导航](../architecture/navigation.md)。

2026-10-31 发布来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`；机器契约和客户端行为不变，见[0.12.0 来源复核](../architecture/backend-contract-source-20261031.md)。

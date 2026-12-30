# 治理决定与申诉

状态：`in_progress`

## 1. 模块目标与非目标

让普通登录用户和被暂停/封禁而无法建立普通会话的账号，都能查看本人近 30 天治理决定并对仍生效、尚未申诉的决定提交一次复核说明。移动端不承载举报审核、治理案件队列、处罚执行、申诉裁决或完整管理员站务产品；契约已提供管理员在内容现场直接隐藏的窄能力，但当前尚未接入可见入口。

## 2. 用户角色与使用场景

普通有效会话直接读取本人决定；暂停或封禁账号从登录页进入公开申诉入口，验证账号密码后使用 15 分钟专用凭据。游客若没有对应账号只能看到验证表单。管理员审核和最终处理在独立站务产品完成；后端 4.9.0 提供普通 Bearer 下的内容隐藏端点，移动端需先可靠投影 `ADMIN / SUPER_ADMIN` 角色并完成现场确认与状态刷新，不能向普通用户猜测或暴露该能力。

## 3. 页面、入口和导航关系

治理决定页不重复顶部标题，保留申诉期限与次数约束。申诉表单使用共享 Sheet 和可滚动内容，键盘出现后提交仍可达，权限、凭据与重复提交保护不变。

公开路由 `/appeals` 使用标题“治理决定与申诉”。登录页常驻带图标的“账号申诉”按钮，会话失效后也只放行此公开申诉路径，私有目标仍需认证，普通登录用户也可从“我的 → 账号设置 → 治理决定与申诉”进入。该路由不要求先建立普通登录会话，避免受处罚账号被鉴权守卫送回登录；普通会话存在时仍优先使用普通 Bearer。

设计统一后三批候选／待负责人验收：治理决定与申诉通道到期使用 Foundation 精确时间，直接显示完整本地年月日及时分；凭据到期不再只显示 HH:mm。安全行为、凭据清除和提交规则保持。 交付及手测见[三批统一验收](../architecture/design-unification-completion.md)。

## 4. 用户操作流程

2026-09-21 能力一致性候选／待负责人验收：本模块输入边界、附件生命周期或权限入口与固定后端契约对齐；已证实偏差、逐入口证据、回归及未验证边界见[能力一致性盘查](../architecture/capability-consistency-audit.md)。长度按后端 Unicode 码点计算，编辑光标仍使用原有 UTF16 偏移；密码保持原始内容，用户名与标签白名单不扩展。

组件统一第一批（2026-09-19，负责人验收通过）：申诉入口及表单提交接入共享异步按钮，保持原提交锁、隐私凭据和退出保护。 入口清单、自动检查及真机步骤见[组件统一验收](../architecture/component-consistency-acceptance.md)。

普通登录进入后自动读取决定。受限账号输入邮箱或大小写敏感用户名与密码，调用专用签发端点；成功后清空密码并读取决定。列表显示生效/撤销状态、处置类型、时间、公开说明、规则代码和目标稳定 ID。仍生效且没有申诉的决定可打开底部表单，输入 10～2000 字事实和理由；提交成功后权威重读列表并展示“待复核”。已有申诉显示说明、状态和可选站务复核备注，不再出现重复提交入口。

## 5. API operationId 与生成类型

- 专用凭据：`userModerationAppealsIssueToken`，使用 `IssueAppealTokenDto`、`AppealAccessTokenResponseDto`。
- 本人决定：`userModerationAppealsMine`，使用 `ModerationDecisionPublicResponseDto`。
- 提交申诉：`userModerationAppealsAppeal`，使用 `CreateModerationAppealDto`、`ModerationAppealResponseDto`、`ModerationAppealDecisionResponseDto` 与 `ModerationAppealAppellantResponseDto`。
- 待接入管理员现场隐藏：`clientContentModerationHide`，使用普通 Access Token、`ModerateContentDto` 与 `AdminContentModerationResponseDto`；当前仅生成客户端并登记计划，不在页面调用。

## 6. 状态模型和数据流

`ModerationAppealController` 使用 credential/loading/ready/failed 四阶段，专用凭据只保存在 autoDispose 控制器私有字段，状态仅暴露过期时间。申诉仓储接口位于 `moderation/application`，`main.dart` 组合根绑定 API data 适配器；普通会话由 `SessionController` 提供，适配器根据是否存在专用凭据选择普通 Bearer 或显式 `Authorization`。提交按 decisionId 串行，成功后重新调用本人决定接口，不乐观拼装申诉对象。

## 7. 鉴权、权限和隐私规则

请求策略区分匿名签发与 `explicitCredentials` 专用凭据。匿名签发移除现有 Authorization；专用凭据请求保留显式头，两类请求的鉴权失败均不触发普通会话刷新或清理。

签发请求显式 `skipAuth`，避免现有普通 Access Token 覆盖账号密码恢复流程。专用凭据请求同时显式设置该 Bearer 和 `skipAuth`，因此普通会话拦截器不会替换它；凭据只能被后端 AppealAuth 接受，不能访问其他接口。账号、密码、专用 JWT 和申诉正文不写日志、不进查询参数、不持久化。`40120 APPEAL_TOKEN_INVALID` 只清专用凭据并回到验证表单，不清普通会话或触发刷新；目标归属、30 天期限和一次申诉约束均由服务端最终确认。

## 8. 本地存储、缓存及失效规则

账号表单、密码、专用凭据、决定列表和申诉正文只存在当前页面内存。离开 `/appeals` 后 autoDispose 清除专用凭据和列表；应用重启或 15 分钟到期必须重新验证。普通会话 Token 继续只由认证模块的安全存储管理，本模块既不读取持久化 Token，也不写入替代会话。

## 9. 加载、空数据、错误、重试和冲突状态

本模块加载与下拉刷新复用公共进度组件：未知进度不伪造百分比，系统减少动画时保留静态忙碌反馈和请求生命周期。全项目入口及候选验证范围见[动效实现与复用边界](../architecture/motion-implementation.md)。

治理决定首次读取失败复用共享错误面板与原重试回调；凭据过期、身份恢复和申诉提交状态保持原流程。2026-10-18 负责人真机验收通过，见[错误重试与瀑布流验收](../architecture/error-retry-waterfall-acceptance.md)。

全模块错误遵循[网络与会话](../architecture/networking.md)统一分级：可操作的预期失败只给恢复提示；本机、网络连接、温油站服务与内容处理异常才标注问题环节，只有可核对的服务/内容异常及结果待核对写入显示问题编号。普通页面不展示 HTTP、业务或内部诊断码，Debug 现场诊断可复制安全技术字段。

加载、近 30 天无决定、读取失败和显式重试均有独立状态。账号密码错误 `40110`、账号锁定 `40105`、暂停/封禁普通会话 `40108/40109`、专用凭据失效 `40120` 使用稳定文案；所有失败可展示请求 ID。`40417` 表示决定不可用，`40921` 表示已提交，`40922` 表示期限结束。POST 不自动网络重试；结果不明确时保留说明并由用户显式重试，后端唯一约束负责收敛重复提交。

## 10. 跨模块约束

本模块页面排版统一遵循[移动端视觉基线](../architecture/visual-baseline.md)中的 Foundation v6.9.0 语义文字角色，不自定义字号或直接依赖 Material 字体槽位。

auth 只提供登录页入口和普通会话；settings 只提供已登录入口；moderation 独立拥有凭据、决定与申诉状态，不能把专用 JWT 写入 `SessionController`。core/network 提供 `skipAuth`、请求 ID 与稳定错误映射。页面复用 Foundation v6.9.0 Token、语义图标、共享面板/状态组件、48dp 操作目标和单列最大宽度，不复制 Web 管理端样式。

## 11. 测试场景与验收条件

- [x] 签发 DTO 裁剪账号，密码原样发送，且显式 `skipAuth`；返回空 token 时 fail-closed。
- [x] 专用凭据读取和提交显式隔离 Authorization，普通登录读取不添加专用头。
- [x] 提交成功必须同时确认 typed decision 与 appellant，避免旧响应结构伪装成功。
- [x] 游客验证后只用专用凭据读取/提交；普通登录直接读取；`40120` 只清专用凭据并返回验证页。
- [x] 360dp 完成账号验证、决定展示、10 字校验、提交和权威重读，无布局溢出。
- [x] 登录页和账号设置均有可发现入口，公开路由不会要求受限账号先建立普通会话。
- [ ] 使用公网专用受限测试账号验证 15 分钟过期、已申诉和站务处理结果；禁止对真实用户施加处罚。

## 12. 已知限制和后续功能

移动端不展示 30 天之外的历史决定，不支持撤回或补充已提交申诉，也不做后台到期提醒。公开决定 DTO 的既有 `appeal` 仍是开放 map，仓储只在必需字段完整时显示；后端未来应将其收敛为 typed DTO。管理员申诉列表、案件处置和审计继续保持移动端产品范围外；现场隐藏能力在角色投影、二次确认、成功后的内容失效和 `40308` 降级全部闭环前保持隐藏。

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

2026-09-23 契约同步复核：Backend `92b030a81f8957386e324fed477bd1e46faf65ea`、OpenAPI `5.26.0-dev.20260922.3`，与公网 `/meta` 一致；新增管理内容整理接口不适用于移动端，本模块既有社区举报行为不变。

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

契约 `5.18.0-dev.20260905.1`；后端 `3338028459561565c788d5236fb64db84a2ae538`；Foundation `v6.9.0`（`5888132`）。

本轮从固定候选提交同步富文本行为 v1 测试契约；既有 newline/v7/clipboard 与 HTTP/OpenAPI 内容不变，不据此推断候选已部署。新增行为执行与历史保护仍在专项实施中；既有负责人验收保持原范围。

## 14. 相关代码与架构文档

代码入口：`lib/features/moderation/application/moderation_appeal_repository_ports.dart`、`lib/features/moderation/data/`、`lib/main.dart`；登录入口：`lib/features/auth/presentation/login_page.dart`；设置入口：`lib/features/users/presentation/me_page.dart`。参见[认证](auth.md)、[设置](settings.md)、[社区举报](reports.md)、[网络与会话](../architecture/networking.md)、[导航](../architecture/navigation.md)与[API 生成和覆盖审计](../architecture/api-generation.md)。

2026-10-31 发布来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`；机器契约和客户端行为不变，见[0.12.0 来源复核](../architecture/backend-contract-source-20261031.md)。

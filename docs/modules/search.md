# 搜索

2026-12-18 [夜间列表与卡片展开](../architecture/motion-implementation.md#夜间列表与卡片展开)。全站搜索中的主题、楼层、动态和用户主操作从结果卡片展开，子操作仍单独响应。

2026-10-19 映射内部重构候选：动态作者与图片 DTO 共用 MomentDtoMapper；搜索和信息流各自的错误标签、诊断码、封面及互动权限校验不变。详见[公共流程验收](../architecture/shared-flows-acceptance.md)。


2026-10-19 公共流程候选：普通单向分页的请求完成、过期响应和失效游标分支共用协调函数；业务状态、权限、筛选与刷新策略保留。范围、定向回归和未验收项见[公共流程验收](../architecture/shared-flows-acceptance.md)。


状态：`in_progress`

## 1. 模块目标与非目标

提供动态、主题帖、楼层内容、用户四个按需加载 Tab，以及主题详情内的正文、楼层与楼中楼搜索入口，并让结果落到稳定的移动端详情目标。V1 不做搜索历史云同步或高级查询语法。

## 2. 用户角色与使用场景

游客和登录用户搜索服务端返回的公开资源；权限与可见性由服务端结果决定。搜索保留已注销楼主的公开历史主题与正文，与首页发现的主动过滤语义区分。

## 3. 页面、入口和导航关系

首批轻表面（2026-10-07 负责人确认合并）：全站搜索及主题内搜索仅使用柔和浅色页底与原白色结果表面，保留输入、分类、惰性加载和跳转；不改搜索流程。详见[首批轻表面候选](../architecture/mobile-soft-surfaces-acceptance.md)。

搜索布局候选，待负责人真机验收。全站和主题内搜索把返回、查询框及提交放在同一顶栏。滚动后仍可改词或按键盘搜索键提交。清空时清除当前结果并恢复输入焦点。全站搜索的结果分类也固定在列表上方。结果仍保持既有惰性请求、分页、失败重试和稳定目标路由；新查询与不同分类使用独立滚动键。

点按首页搜索框任意位置或动态顶栏搜索按钮，进入独立 `/search` 页面并自动聚焦输入框。首页默认「主题」，动态列表通过 `?tab=moments` 默认「动态」。每条路由独立保留所属查询及分类，详情返回后沿用当前列表位置。只有主动提交才发起查询。返回后保留原主栏和列表位置。主题内搜索保持原来的聚焦方式。页面包含输入框和“动态 / 主题 / 楼层 / 用户”四个等宽文字页签，320dp 双倍字号下也能同时使用，只响应明确点按，不提供横滑换页。动态、主题帖、楼层内容和用户结果统一占满单列可用宽度，不得随标题、正文或用户名长度收缩；主题帖结果直接复用首页与标签页的整宽主题卡片，并完整呈现服务端投影的状态、作者等级、摘要、封面、标签、玩家/回复/加油计数与默认子贴活跃时间。动态结果进入 `/moments/:momentId`，主题帖结果进入 `/threads/:threadId`，标签进入 `/tags/:tagId`，用户结果进入 `/users/:userId`，正文结果进入 `/threads/:threadId?subthread=:subthreadId`，主楼层结果进入 `/threads/:threadId?post=:postId`，已带父楼 ID 的楼中楼结果直接进入 `/threads/:threadId/posts/:parentPostId/replies?post=:postId`。主题详情工具栏进入公开 `/threads/:threadId/search`，其楼层结果同样固定为单列全宽，并继续用稳定帖子 ID 回到同一详情定位目标上下文。

## 4. 用户操作流程

帖内身份候选／待验收：帖子搜索使用服务端授权的历史 RP 作者投影，并以站内账号作为辅助；用户搜索及主题全站列表保持站内资料。正文摘要仅对结构化提及按 userId 加原标签应用显示映射，不替换普通同名文字，不改变原正文及导航账号。关闭功能后的新投影恢复账号显示，旧字段缺失时沿用既有账号结果。

首页及动态页面进入搜索后，标题下保留「动态 / 主题 / 楼层 / 用户」四个短标签。「楼层」的无障碍名称和查询框提示包含正文。在动态或楼层分类下提交单个码点，显示「搜主题」「搜用户」，点按后用原词搜索对应分类。帖内搜索仍限定在主题内，至少需要两个码点，可点「补充关键词」回到输入框。

去掉关键词首尾空白，提交只加载当前分类，切换时再请求其他分类。新查询清空旧分页，较早的请求不能覆盖新结果。动态、主题、楼层及帖内搜索共用显式「加载更多」和「重试」操作。

手动删空和点按清空都会立即清除查询及结果，保留当前分类与输入焦点。点按最近搜索可再次提交，尾部关闭按钮单删，清空需确认且只影响全站或本帖。全站空结果可沿用关键词改搜其他有效分类，帖内可直接选中原词修改。正文结果先显示所属主题或子贴，再显示带命中的正文摘要、作者与楼层。

## 5. API operationId 与生成类型

- 全站搜索：`searchSearch`、`searchSearchMoments`、`searchSearchThreads`、`searchSearchUsers`、`searchSearchPosts`。
- 主题内搜索：`threadSearchSearchPosts`。
- 主要生成类型：`SearchResultResponseDto`、`MomentSearchResponseDto`、`SearchThreadResponseDto`、`SearchUserResponseDto`、`SearchPostResponseDto`。

## 6. 状态模型和数据流

正文摘要统一候选／待验收：综合接口、全局楼层搜索和主题内楼层搜索均从完整 `content` 调用 `MarkdownContent.toPlainTextPreview`，与最近回复、正文草稿共用结构化解析；解析颜色、字体和提及后，在可见文字中按字面量查找首个命中，根据可用宽度和系统字号截取附近内容，保留完整字素。代码、转义和损坏标记保留字面，结构化提及继续应用身份显示映射。普通尖括号保留可见文字；有效对齐标记被消费，无效或孤立标记先转为字面，避免被引用定义解析静默吞掉。列表只展示摘要，原始 Markdown 保留在结果模型中，不修改服务端正文或搜索条件。

帖子结果的可选 mediaAudios 经过统一校验随领域正文传递，不根据扩展名猜测音频；摘要行为不变，不在结果列表自动加载音频。

完整展示（负责人已验收）：搜索用户头像优先 avatarDisplay；SearchPost 授权 mediaDisplays 映射保留在展示模型，既有文本摘要不新增加载图片。主题封面复用共享 display／preview 选择。见[全场景验收记录](../architecture/animation-webp-all-surfaces.md)。

四个用户可见 Tab 独立保存 idle/loading/ready/failed 状态；动态、主题和楼层内容额外保存不透明 cursor、hasMore、加载更多和局部错误。搜索仓储接口位于 `search/application`，`main.dart` 组合根绑定 API data 适配器，两个搜索控制器不直接导入 data。主题结果直接映射为 thread_feed 的共享主题卡模型，只消费 `coverImages` 的唯一安全 HTTP(S) 首图，并保留搜索端点自己的相关度排序。控制器共享 query 与请求代次，只有最新代次可写回状态。`ThreadPostSearchController(threadId)` 隔离每个主题的关键词、分页和请求代次；所有列表按稳定 ID 去重。后端综合搜索读模型继续保留兼容映射，但移动端不把它暴露为结果类型或入口。

搜索结果不把 `categorySlug` 交给卡片。进程内共享的公开分类目录合并并发读取，卡片只接收强类型展示值；首次目录加载失败时显示“分类暂不可用”且不遮断搜索结果，下拉刷新或重试会同时刷新目录。

主题搜索显式使用 `limit=20`，消费 `meta.cursor` 与 `meta.hasMore`。加载更多时保留原列表，按主题 ID 去重，失败保留原游标。

## 7. 鉴权、权限和隐私规则

切换账号清空输入和全部结果。公开分类固定匿名读取，动态与主题内搜索使用 OptionalAuth，按服务端可见范围展示。仅记录有效的主动搜索词，未提交输入、作者、摘要和结果均不写入历史。日志不记录完整关键词。

## 8. 本地存储、缓存及失效规则

聚合搜索和主题内搜索依赖统一 `ViewerScope`；切号或拉黑关系变化清空当前查询和结果，同账号 Token 刷新保持搜索状态。

结果和列表状态只在当前页面保留。游客或身份未知时，最近搜索只保留在当前会话内存。已识别账号使用设备安全存储，按账号隔离，全站与各主题分别去重，按最近使用排序，每个范围至多 8 项，每账号合计至多 32 项。切换身份立即更换历史，旧读取不能回填。删除失败保留记录并提示重试，不把历史同步到服务端。

## 9. 加载、空数据、错误、重试和冲突状态

本模块加载与下拉刷新复用公共进度组件：未知进度不伪造百分比，系统减少动画时保留静态忙碌反馈和请求生命周期。全项目入口及候选验证范围见[动效实现与复用边界](../architecture/motion-implementation.md)。

全站和主题内搜索失败使用共享错误面板；原关键词、分页重试标签和回调不变。 通用失败内容保留问题编号，取消请求不展示错误。2026-10-18 负责人真机验收通过，见[错误重试与瀑布流验收](../architecture/error-retry-waterfall-acceptance.md)。

全站搜索与主题内搜索均使用可选身份：登录时携带会话，匿名仍可搜索。拉黑或解除后清除旧搜索投影，避免继续显示不再可见的结果。仅全站楼层及主题内搜索声明 `includeBody=true`。正文使用 `kind=BODY`，须带有效主题及子贴 ID 且无楼层号或父楼；未知类型、异常正文和跨主题结果按可重试错误处理。综合搜索维持原边界。503 沿用可恢复失败与显式重试。

全模块错误遵循[网络与会话](../architecture/networking.md)统一分级：可操作的预期失败只给恢复提示；本机、网络连接、温油站服务与内容处理异常才标注问题环节，只有可核对的服务/内容异常及结果待核对写入显示问题编号。普通页面不展示 HTTP、业务或内部诊断码，Debug 现场诊断可复制安全技术字段。

未输入时只展示搜索表单和结果 Tab，不再附加功能教学；无结果空态也只保留当前状态。

未输入、关键词过短、无结果、首次加载、加载更多和单 Tab 错误分别展示；首次加载使用结果列表结构 Skeleton，动态、主题与两类正文加载更多失败保留已有结果与重试入口；`40007 INVALID_CURSOR` 丢弃当前分类旧列表并从第一页恢复。主题内结果若返回其他主题 ID、动态封面枚举/数量/URL 不安全、分页缺少 cursor 或同页重复 ID，均 fail-closed 而不导航到错误目标。

## 10. 跨模块约束

字体摘要候选：搜索仓储保留完整原始 Markdown/fontId，搜索列表只呈现共享纯文本摘要，不显示字体标记、不应用自定义字体或请求字库。回归覆盖同时带字体、颜色、粗体、链接及代码的真实仓储到列表路径。 具体边界与待验收证据见[作用域候选](../architecture/thread-fonts-mobile-scope-candidate.md)。

浏览结果中的独立主题、动态、用户和正文卡片遵循 Foundation v7.1.2 的 10dp 圆角与 8dp 卡间距；列表骨架保持同尺寸；独立卡片和连续分隔线列表仍按各自规则排版。

所有主题封面统一复用[只读主题信息流](thread-feed.md)的首帧、停稳中心单张播放、省流量与生命周期规则；本模块不另建动画调度器，点击继续进入详情。


本模块页面排版统一遵循[移动端视觉基线](../architecture/visual-baseline.md)中的 Foundation v6.9.0 语义文字角色，不自定义字号或直接依赖 Material 字体槽位。

用户搜索结果头像缺图或加载失败时显示用户名首个可读字符，不使用无法区分具名用户的统一人物占位。

正文摘要按 Markdown 安全策略转为有限长度纯文本，保留图片与骰子的可理解语义；动态搜索 DTO 映射为 moments 共享卡片模型并复用 Foundation 图片呈现。详情地址只含稳定 ID，不携带服务端 DTO。点击正文、楼层及楼中楼时，仅通过本次路由 `extra` 携带帖子 ID、匹配词与卡片来源，不进入 URL 或分享链接。主楼层和缺少父楼坐标的旧链接由 threads 核验目标，已知父楼的回复由 posts 读取父楼及目标窗口，用户资料由 users 模块只读展示；编辑器提及只消费 `usersMentionCandidates` 的主题授权候选，不复用搜索页状态或全站用户搜索。

## 11. 测试场景与验收条件

- [ ] [首页搜索候选](../architecture/home-search-candidate.md)待负责人真机验收。点按搜索框右侧留白能直接输入，关闭搜索后键盘收起，原分类、排序与列表位置保留。

- [x] [阅读跳转](../architecture/discussion-navigation-performance.md)已通过验收。全站和主题内搜索滚动到较后面的回复，进入独立讨论后返回，应保持查询、结果列表及点击行的位置。已知父楼的回复不经过空主题页。

- [ ] 长列表按需构建候选，待负责人验收。全站四类结果及主题内楼层只构建可视范围和附近缓存区内的卡片。全站搜索滚到底部切换分类再返回，应保留该分类的浏览位置。动态、主题、楼层内容和主题内楼层到达末尾后仍需点按加载更多，失败重试保留已有结果。

- [x] 四个共享纯文字页签全部可见、仅点按并按需加载，动态/楼层内容分页不会触发其他页签请求。
- [x] 快速改词时旧响应不能覆盖新结果。
- [x] 动态、主题帖、用户和楼层内容结果使用稳定详情路径；楼层内容可切换子贴并补齐目标上下文。
- [x] 主题搜索只展示首图，超契约多图响应也不显示额外计数；已注销作者的公开历史结果不在客户端过滤。
- [x] 主题结果将 `DEDUCTION` 解析为“演绎”，目录失败与原始 slug 都有防泄露回归。
- [x] 主题详情进入主题内搜索，私密访问由服务端复核，跨主题结果被拒绝。
- [x] 未输入、关键词过短、空、错、重试、加载更多、竞态与无效 cursor 状态有自动测试。
- [x] 全站与主题内页面在 360dp、400dp、600dp 的布局和 48dp 主操作有 Widget 测试。
- [x] 动态、主题帖、楼层内容、用户及主题内楼层结果在 360dp、400dp、600dp 均占满内容列，不随文字长度改变宽度。
- [x] [搜索请求与分页](../../test/features/search/search_controller_test.dart)、[目标映射](../../test/features/search/search_repository_test.dart)、[全站入口](../../test/features/search/search_page_test.dart)、[主题内入口](../../test/features/search/thread_post_search_page_test.dart)、[命中与阅读](../../test/features/search/search_match_test.dart)覆盖游标、重试、正文路由、字号和命中定位。
- [ ] 搜索交互候选待负责人验收。验证键盘删空与清空按钮一致、无结果切换、近期词回填、单删和分范围清空。自动化覆盖[账号与会话边界](../../test/features/search/search_history_test.dart)。
- [ ] 待负责人真机复验。主题翻页后切换分类再返回、弱网重试、单字改搜、同词命中主贴和不同子贴、楼层、楼中楼，返回时检查点击行位置。核对窄屏放大字号下昵称、时间和命中摘录。

## 12. 已知限制和后续功能

不做语音搜索、云历史、结果离线缓存和全文高亮编辑。综合端点只保留兼容读模型。动态仅在接口返回的标题和节选内匹配。阅读页等待已有目标定位完成，首个命中只自动定位一次。命中后显示当前序号和总数，支持上一处、下一处循环切换及关闭。手动滚动不被重新定位。关闭后本次页面不再高亮。高亮不修改 Markdown、富文本结构、复制或选区。仅在同一段落内匹配，跨段、媒体属性或已编辑掉的关键字不强制高亮。

## 13. 最近审查的契约版本和后端提交

2026-12-30 对齐已合并的 Backend `2638a8229362808acc90e0b6cb672fab3e0866eb`，API `5.47.0-dev.20261229.1`。公网 `/meta` 的版本与构建提交均已核对，`/threads` 兼容性检查通过。

初次同步 5.47 候选契约时，Backend `60a4e4e8bb443569377ca55e215c6b292bf3e5c1` 尚未部署。见[阅读与消息契约同步](../architecture/reading-messages-contract-sync.md)。

2026-12-29 复核已部署 Backend `62fccd45bd12176c3bf091cb60b3233253c47c78`，API `5.46.0-dev.20261217.1`。本次帖子导出增量不改变本模块接口。

搜索候选沿用上述已部署的固定版本及 Foundation `v7.6.1`。本轮 `origin/dev` 与公网只读 `/meta` 的版本一致，和上次来源 `a18ad716` 相比，契约与移动端指南无差异。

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

2026-10-21 编辑器候选整合复核：merge 基线 `6f0064507a77e2034250ee4fd9f1d382e0a063a9`，固定及公网 Backend `6e00c4031a8f970609eef8cbf6fdefe3e6b12126`／`5.40.0-dev.20261018.1`。保留基线的颜色、音频、链接来源与公共发布流程，HTTP／Markdown／数据库及依赖契约不变；本轮测试、APK 和未覆盖场景单独记录，见[整合验收](../architecture/editor-angle-integration-20261021.md)，不沿用历史候选作为本轮证据。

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

2026-09-23 契约同步复核：Backend `92b030a81f8957386e324fed477bd1e46faf65ea`、OpenAPI `5.26.0-dev.20260922.3`，与公网 `/meta` 一致；本模块既有行为不变。

2026-09-21 能力盘查基线：Backend `fc88ea09a808af9c54c1f5b971e116b3be4a471b` / API `5.24.0-dev.20260920.1`，与公网 `/meta` 一致。新增三个管理接口不属于移动端 V1；现有非管理 API 行为不变。Foundation 锁定正式 `v7.1.0`，普通内容读屏时间迁移为完整日期；业务能力盘查与候选验收单独记录。

2026-09-20 已部署来源复核：主契约来源同步为 Backend `4b133355c14198506e4a4380fd741cccd19d844d`，API `5.23.0-dev.20260913.1`，与远端 `origin/dev` 和公网 `/meta` 一致。HTTP/OpenAPI、生成客户端与已有 fixtures 无变化；新增行内组合语料与既有独立固定来源相同。本模块行为不变，详见[来源复核](../architecture/contract-source-review-20260920.md)。

2026-09-13 契约版本登记：当前移动端固定 OpenAPI `5.23.0-dev.20260913.1` 与 Backend revision `df4682548e3fc0291fc2cd19c7111b5f0fa53746`；本模块未因本次收藏夹端点扩展变更行为。

2026-09-19 诊断切片契约复核：Backend `e214fd18637cb10d79576c5ab5a4cf42340fef71`，OpenAPI `5.23.0-dev.20260913.1`，与本次公网 `/meta` 一致；仅兼容新增主题/动态收藏夹重命名与删除端点，现有消费行为不变，新能力由独立收藏夹候选接入。

此前行内组合切片审查记录（主契约已由上段更新）：2026-09-19 来源复核：主契约固定已部署 Backend `602f57324256f358aea27d204937f9e15644f9c7`，相对 `6fdfa00eaf1f3056ba30f2ffbc529d12eed1c823` 的契约及移动端指南逐字相同，API `5.22.0-dev.20260912.2`；本模块行为无变化。新增行内组合测试语料另以独立 manifest 固定候选来源，不代表后端已部署该候选。

2026-09-19 来源复核：API `5.22.0-dev.20260912.2`，后端 `602f57324256f358aea27d204937f9e15644f9c7`，与公网 `/meta` 一致。相对此前 `6fdfa00e`，契约文件与客户端指南无差异；重新生成客户端无差异，固定 editor-list 语料来源保持不变。

本轮展示契约来源：API `5.22.0-dev.20260912.2`、Backend `6fdfa00eaf1f3056ba30f2ffbc529d12eed1c823`；新增 display／mediaDisplays；消费者已获负责人验收，检查与合并整合见本任务 PR 和全场景记录。仅既有 `markdown-editor-list-v1-fixtures.json` 保留 `062412601b3a8dbf4f64494115a2445d312dd53d` 来源与SHA-256，见 contracts/markdown-editor-list-v1-source.json；不将该独立语料误标为本轮主来源。

2026-09-11 列表契约候选同步：Backend `062412601b3a8dbf4f64494115a2445d312dd53d`，OpenAPI `5.20.1-dev.20260911.1`；新增 editor-list v1 revision 2，夹具最初固定于 `aa1bcbd4d087f03a17817e9eca8bcd1f92bb53da`。同时同步收藏夹计数按当前用户可见性统计的契约说明；字段形状、块边界 v1 revision 2 与既有消费代码保持；列表消费者及真机验收仍待完成，见[列表统一排查](../architecture/editor-list-unification-investigation.md)。

2026-09-11 契约审查：同步 Backend `b785336c5b31cb228f3021650b9de1c39ade02e5`、`5.20.1-dev.20260911.1`，收藏夹数量明确为当前用户可见总数。仅契约说明、生成字段文档与版本变化；本模块既有行为及单独验收状态保持。此时公网仍为 `8bf370f`／5.20.0，部署核验单独记录。

2026-09-11 合并来源同步：Backend `8bf370f6ef5357535683aa6d3f8c03bd2d08d108`，包含发布权限修复；通过既有脚本重新导出后仅来源元数据变化，OpenAPI、块边界 v1 revision 2 及其他共享契约字节不变。模块行为与候选验收状态保持，前次部署回滚、公网核验及安装包溯源见[块边界验收](../architecture/markdown-block-boundaries-acceptance.md)。

2026-09-11 契约来源登记：Backend `a91cbb8b605223c596af299be22c5547f69e25b9`，块边界 v1 revision 2。HTTP OpenAPI 未变化，本模块既有接口行为与验收状态保持；富文本消费者候选见[块边界验收](../architecture/markdown-block-boundaries-acceptance.md)。

2026-09-11 契约增量审查：同步 `5.20.0-dev.20260909.1`，后端及公网 `0ee2c0de1d9c570e495e778be6661b074b7a4bef`。新增可空 `coverMedia` 与 `previewVariants` 的生成模型；现有页面读取行为不变，封面播放消费留在独立切片。表情接口、正文语料及 Foundation v6.9.0 不变。下列历史审查记录保留其当时范围。

契约 `5.18.0-dev.20260905.1`；Markdown v5；后端 `3338028459561565c788d5236fb64db84a2ae538`；Foundation `v6.9.0`（`5888132`）。

本轮从固定候选提交同步富文本行为 v1 测试契约；既有 newline/v7/clipboard 与 HTTP/OpenAPI 内容不变，不据此推断候选已部署。新增行为执行与历史保护仍在专项实施中；既有负责人验收保持原范围。

## 14. 相关代码与架构文档

代码入口：`lib/features/search/application/search_repository_ports.dart`、`lib/features/search/data/`、`lib/features/search/presentation/search_page.dart`、`lib/features/search/presentation/search_query_bar.dart`、`lib/main.dart`。参见[导航](../architecture/navigation.md)、[楼层与回复](posts.md)、[用户与资料](users.md)、[语义图标](../architecture/icons.md)、[Foundation v7.6.1 Flutter profile](https://github.com/morenk/wenyousite-foundation/blob/v7.6.1/docs/platforms/mobile.md)。

2026-10-31 发布来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`；机器契约和客户端行为不变，见[0.12.0 来源复核](../architecture/backend-contract-source-20261031.md)。

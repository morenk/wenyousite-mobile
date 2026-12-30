# 表情包

状态：`in_progress`

## 1. 模块目标与非目标

实现服务端 capability 控制的用户私有表情收藏：面向用户的入口统一命名为“表情包”，支持读取收藏与最近使用、从相册、私聊、帖子、动态正文和动态评论图片导入、查询异步处理、完整排序、移除，以及在私信和 Markdown 编辑器中使用。当前不做本机表情包文件夹、离线收藏、第三方表情市场或后台通知。

从相册添加收藏表情时，裁剪确认后在收藏格内显示临时本地图，上传及加入收藏的等待都使用图内遮罩；临时格不参与拖动，完成后由正式收藏替换。重进页面只有服务端待处理记录时显示无本地图的占位格；失败图点按处理，重复收藏才给简短结果提示，普通新增不弹成功文案。

## 2. 用户角色与使用场景

已登录用户可维护最多 200 个收藏表情，从本人相册上传图片，或收藏有权访问的帖子、私聊、动态正文与动态评论图片；随后在私信中作为独占消息发送，或插入主题、楼层、回复与子贴正文。游客和 capability 关闭状态不读取私有收藏。

## 3. 页面、入口和导航关系

2026-10-24 候选／待负责人验收：收藏表情导入统一从应用内相册单选，确认后沿用静态图取景、GIF 原样确认及 STICKER_SOURCE 上传，不改变来源收藏和容量约束。 选图权限、系统备用入口、验证与未验收边界见[编辑器与应用内相册候选](../architecture/compose-gallery-candidate.md)。

2026-10-19 负责人真机热重载验收通过：表情包管理页及顶栏复用个人区柔和外底，收藏网格置于白色内容面板，暗色使用既有 Token。顶部保留简短的“长按排序”和容量计数，移除重复间距；网格列数按面板内可用宽度自适应，保留最小触控尺寸和添加入口。离线视觉使用合成缩略图验证窄屏、暗色和大字；负责人另行在真实 Debug 会话确认界面效果。

收藏表情加载失败操作统一为“重试”；个人中心入口位于独立工具区并继续受能力开关控制。

“我的”在 capability 开启时于资料卡底部显示“表情包”透明图标操作，进入受保护路径 `/me/stickers`；入口不再占用顶栏。私信输入器、主题/帖子编辑器打开同一收藏选择面板；面板内“收藏 / 最近”复用共享等宽内容页签，只响应点按，不再维护独立分段控件。帖子、动态正文、动态评论和私聊图片轻触进入共享原图页后，从顶栏“图片操作”按需收藏，不在阅读画布上永久覆盖按钮；已明确展示的私聊图片继续提供快速收藏。陌生消息请求图片在用户点按查看或接受请求前不显示收藏入口。

## 4. 用户操作流程

帖子渲染包装向共享 Markdown 阅读器透传结构化提及的授权标签映射；身份模式和标签展示不改变表情授权、添加收藏、图片菜单或原文保存。RP 关闭后同一正文可重新投影为站内用户名。

正文与动态全屏图集的收藏动作绑定当前显示图片的真实来源；正文使用 sourceId 与原 URL，动态/评论使用 sourceId 与 mediaId。图集未完成身份确认时不显示收藏入口，账号切换后丢弃迟到反馈。见[图片图集](../architecture/image-gallery-acceptance.md)。

管理页读取收藏夹版本、容量、收藏、最近使用和处理中任务。从相册选择一张图片后进入单图准备，静态图确认取景、GIF 原样确认后由 media 共享任务以 `STICKER_SOURCE` 用途完成预签名上传、确认与完成态轮询；只有安全完成的 `mediaId` 才以稳定 UUID v4 导入。上传可取消，失败可在当前页面复用同一输入重试；私聊、帖子、动态正文和动态评论来源直接提交稳定来源标识。PROCESSING 任务每 2 秒读取状态，完成或失败后重读收藏夹。管理页使用紧凑等宽图片网格，列数按内容面板宽度自适应，添加入口固定在首格；图片 contain 保持完整比例，不显示静态／动态分类或像素尺寸。长按表情抬起后随手指移动，跨格／跨行时其他表情滑动让位，靠近视口上下边缘自动滚动，松手后落位。原位放下、手势取消、拖到视口外放下、切入后台或布局尺寸改变均不提交。排序提交当前版本和完整收藏 ID 列表；正常界面隐藏删除按钮，顶栏“管理”展开各格移除入口，移除仍需二次确认。读屏提供向前／向后移动及移除操作。

在 Markdown 编辑器中选择收藏表情时，工具栏先固定正文选区，选择完成后把资产 ID 与安全 URL 写入无富文本属性的原子节点；普通正文与表情允许同段混排并作为完整 Markdown 保存。私信仍使用 `stickerAssetId` 独占消息，不与正文混合。

## 5. API operationId 与生成类型

- `stickersGetCollection`、`stickersGetImport`。
- `stickersImportMedia`、`stickersImportDirectMessage`、`stickersImportPostImage`、`stickersImportMomentImage`、`stickersImportMomentCommentImage`。
- `stickersReorder`、`stickersRemove`。
- 主要生成类型：`StickerCollectionResponseDto`、`UserStickerResponseDto`、`StickerAssetResponseDto`、`StickerImportResponseDto`、五种 Import DTO 与 `ReorderStickersDto`。
- 相册上传复用 `mediaGetUploadUrl`、`mediaConfirmUpload`、`mediaGetMedia`。

## 6. 状态模型和数据流

确认移除收藏表情后立即从收藏及最近使用列表移除，并重新编号展示位置；保留已确认版本，禁止同一集合写入并发。明确失败恢复两份列表及位置；结果不明读取完整收藏，只有确认目标不存在才判定完成，读取失败保留最近确认集合和操作失败提示。已实现的连续拖动乐观排序保持原行为。本次移除已于 2026-09-13 获负责人确认通过并授权合并，见 [乐观更新验收](../architecture/optimistic-interactions-acceptance.md)。

完整展示（负责人已验收）：StickerAsset 携带完整 display，插入正文／编辑器、动态回复和私聊后使用完整 WebP；收藏导入参数与 markdown 仍为原资产身份。选择／管理面板保持既有静态 thumbnail 策略，不因格式选择开启动画。见[全场景验收记录](../architecture/animation-webp-all-surfaces.md)。

`StickerCollectionController` 保存收藏夹、唯一在途写动作、动作目标、失败幂等来源和后台处理轮询。拖动落位立即更新共享收藏顺序并校准 position，后台串行保存；请求中允许继续拖动，只保留最新待保存顺序，下一请求使用上一次确认的版本。成功仅合并已确认版本，不回放旧顺序、不展示排序成功提示；管理页添加／移除成功也直接通过网格变化反馈，不插入成功横幅。排序期间阻止刷新和其他写操作，已在途的读取通过 epoch 失效，轮询不能覆盖乐观顺序；账号作用域销毁后丢弃迟到回调。收藏表情端口位于 `stickers/application`，API 适配器由 `main.dart` 组合根绑定，控制器不导入具体 data 仓储。相册选择、上传阶段、进度、取消与同文件重试属于每个管理页实例独立的 `media/application` autoDispose 任务，不进入收藏夹状态；上传成功后才把 `mediaId` 交给 `StickerCollectionController`。它显式依赖 capability 和仓储的 scoped provider，确保 `WenyouApp` 内层覆盖服务端能力时控制器在同一作用域创建，不触发 Riverpod 依赖断言。data 适配器把生成 DTO 映射为独立领域模型，应用贴纸专属错误目录，并校验正整数版本/尺寸、连续位置、唯一 ID、安全 HTTP(S) URL、最近列表属于收藏和 pending 仅含 PROCESSING。导入 POST 成功后立即重读收藏；处理中任务完成后再次校准。

## 7. 鉴权、权限和隐私规则

九个端点均要求当前账号；客户端不猜测私聊参与权、帖子/动态访问权、评论作者拉黑关系、媒体所有权或表情资产权限，全部由服务端复核。收藏夹、最近使用和导入任务不跨账号共享。客户端不记录完整帖子图片 URL、预签名 URL、私聊正文或服务端处理失败详情；只按稳定 failureCode 显示安全文案。

## 8. 本地存储、缓存及失效规则

收藏控制器直接依赖 `SessionScope`，不只监听是否登录；账号直接切换也重建私有收藏和导入任务，同账号 Token 刷新不重建。

收藏、版本、最近使用、导入任务和幂等失败来源只保存在进程内 Riverpod 状态，不写 Drift、SharedPreferences 或文件。相册原始字节只在 media 上传任务内短暂存在，上传失败时仅供当前页面重试，成功、取消或页面释放后清除。退出、切号或进程结束后释放；进入页面、打开选择器、发送表情、导入完成和下拉刷新都会重新采用服务端事实。图片只使用共享安全 HTTP(S) 缓存。

## 9. 加载、空数据、错误、重试和冲突状态

本模块加载与下拉刷新复用公共进度组件：未知进度不伪造百分比，系统减少动画时保留静态忙碌反馈和请求生命周期。全项目入口及候选验证范围见[动效实现与复用边界](../architecture/motion-implementation.md)。

收藏表情首次读取失败使用共享错误面板；上传、导入及排序恢复仍走原有业务状态。 通用失败内容保留问题编号，取消请求不展示错误。2026-10-18 负责人真机验收通过，见[错误重试与瀑布流验收](../architecture/error-retry-waterfall-acceptance.md)。

全模块错误遵循[网络与会话](../architecture/networking.md)统一分级：可操作的预期失败只给恢复提示；本机、网络连接、温油站服务与内容处理异常才标注问题环节，只有可核对的服务/内容异常及结果待核对写入显示问题编号。普通页面不展示 HTTP、业务或内部诊断码，Debug 现场诊断可复制安全技术字段。

页面与选择器分别覆盖加载、空、首屏失败、局部失败、处理中、满额和 capability 关闭；管理页首屏使用静态网格 Skeleton，选择器保持适合弹层尺寸的紧凑加载反馈。上传失败在 media 任务中保留同一文件并明确“重试上传”；上传成功后的导入不明确失败则由 stickers 保留同一 `clientRequestId` 和来源，管理页可“使用原请求重试”。两类重试不重复前面已完成的阶段；`40006`、`40413`、`40415`、`40910` 显示固定安全提示。排序失败立即回退到最近一次已确认顺序并清空待保存意图，仅显示失败提示；收到 `40911` 后在写锁内校准最新收藏夹，保留冲突提示，不覆盖其他设备的新版本。校准失败保留回退结果并允许显式刷新。后台轮询短暂失败保留当前可用收藏。

## 10. 跨模块约束

`StickerPostMarkdown` 只在匹配的搜索详情中接入[阅读命中提示](search.md)。文字高亮不改写正文、图片点击、收藏表情来源或权限。

正文包装组件的字体作用域候选：StickerPostMarkdown 默认关闭自定义字体，不创建字体加载作用域；完整主题／子贴／楼层／展开回复的调用点显式传入 enableTextFonts。表情行为及源 Markdown 不变。 具体边界与待验收证据见[作用域候选](../architecture/thread-fonts-mobile-scope-candidate.md)。

共享 StickerPostMarkdown 正文门面透传可信 mediaAudios 给普通 Markdown 播放器；收藏、插入、拖动和表情权限本身不变。

本模块页面排版统一遵循[移动端视觉基线](../architecture/visual-baseline.md)中的 Foundation v6.9.0 语义文字角色，不自定义字号或直接依赖 Material 字体槽位。

media application 负责相册选择、格式校验、`STICKER_SOURCE` 用途和安全上传，stickers presentation 只消费完成的 `mediaId`，不导入 media data 或 Dio；direct_messages 负责 `stickerAssetId` 独占载荷和消息展示；editor 只插入 Codec 已支持的 sticker embed；posts/threads 传入真实 postId 与 Markdown 图片 URL；moments 分别传入动态/评论 ID 与图片 mediaId。视觉只使用 Foundation v6.9.0 Token、语义图标、面板、状态和最小触控目标，不维护平行审美规范。

## 11. 测试场景与验收条件

- [x] 9 个 operationId 的生成 DTO、空响应和领域映射有仓储测试；五种导入来源均固定 DTO 与幂等策略。
- [x] 异步状态轮询、完成刷新、稳定幂等重试和完整排序约束有控制器测试。
- [x] 不安全 URL、异常位置、最近列表越界与未知状态采用 fail-closed。
- [x] capability 关闭、应用内 scoped capability 覆盖、相册选图裁剪后导入、上传失败同裁剪文件重试、上传中取消和 360/400/600dp 管理页布局有 Widget 测试。
- [x] 相册导入上传固定传入 `STICKER_SOURCE`，静态图归一化为 WebP，GIF 原样校验且不进入裁剪。
- [x] 私信选择独占表情、图片快速收藏和陌生请求图片隐藏入口有集成 Widget 测试。
- [x] 私聊、动态正文与动态评论图片的共享原图页收藏入口均有集成 Widget 测试，并只对登录且 capability 开启状态出现。
- [x] 表情选择器“收藏 / 最近”使用共享点按页签，管理页首屏使用网格 Skeleton。
- [x] 回复、主题创建和主题正文管理的真实选择器链路覆盖正文与原子表情共同保存；待应用行内样式不会污染 embed，取消选择仍保留原选区和正文。
- [x] 紧凑网格、跨行拖动及中间动画帧、连续排序串行保存、错误回退、刷新竞态、40911 校准、取消、边缘滚动、200 个收藏的图片挂载范围、销毁回调与减少动态效果有自动测试；360/400/600dp、黑夜大字管理态有 Golden。
- [x] 2026-09-11，负责人安装候选后确认表情网格与共享排序动画体验通过，并授权合并；未提供逐项手测日志或 Profile 帧时间采样，见[网格验收](../architecture/sticker-grid-acceptance.md)。
- [ ] 使用公网专用账号完成相册导入、帖子/私聊收藏、排序、删除、私信发送与编辑器发布真机联调。

## 12. 已知限制和后续功能

拖动反馈使用共享 `WenyouReorderFeedback` 和 Foundation 180ms 标准曲线，减少动态效果时取消抬起缩放和位移插值；不引入桌面图标持续摇晃。图片 Widget 在手势帧复用，抬起绘制沿用稳定 child 与独立 RepaintBoundary；离屏图片按视口缓冲范围释放，缩略图按格子尺寸解码。滚动 Ticker 仅在可滚动边缘启动，停在中间或到达尽头后不空转。自动 Golden 仅使用加载占位，不能替代真实图片和 Profile 真机流畅度验收。

移动端相册入口当前一次选择一张，未实现 Web 的最多十张并发批量导入；动画只在发送或正文实际图片 URL 中播放，收藏网格使用缩略图。处理任务依靠前台轮询，不做后台通知；进程终止后重新进入即从服务端 pending 列表恢复观察。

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

跨模块调用统一通过 `lib/features/stickers/stickers.dart` 的显式导出入口；本次仅为阅读页拆分整理引用，业务行为与状态模型不变。

端口、控制器与状态：`lib/features/stickers/application/`；API 适配器：`lib/features/stickers/data/`；页面：`lib/features/stickers/presentation/`。参见[导航](../architecture/navigation.md)、[网络与会话](../architecture/networking.md)、[媒体](media.md)、[编辑器](editor.md)与[站内私聊](direct-messages.md)。

2026-10-31 发布来源复核：固定已部署 Backend `19a6c4ed48829a781182527faaafce6e788e9e2e`／API `5.44.0-dev.20261024.3`；机器契约和客户端行为不变，见[0.12.0 来源复核](../architecture/backend-contract-source-20261031.md)。

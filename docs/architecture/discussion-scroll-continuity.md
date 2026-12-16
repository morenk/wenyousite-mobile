# 长帖上下滑动与阅读滑块

## 原问题和复现

2026-12-17，候选／待负责人验收。负责人反馈楼层较多时上下滑动卡顿、偶尔倒退一段、阅读滑块也不连贯。期望慢拖、快速甩动和折返时正文跟随手势，加载和图片出现时不抢走阅读位置，右侧滑块与正文同向连续移动。

- 起点为手机上已打开的独立楼中楼，第 3 楼下第 81 条回复附近。设备 2509FPN0BC，ARM64，1200 × 2608，DPR 3。原应用 `site.wenyou.app.debug` 0.12.0-debug (102)，更新时间 2026-12-16 13:26:19。原包没有可确认的源码摘要。
- 在正文中央从 (525, 580) 拖至 (525, 2100)，每次 275 ms，连续 4 次。保持阅读方向，画面从第 78 条跳回第 80 条。再以 172 ms 连续滑动 5 次，第 72 条附近相邻画面的正文先向下 28 像素，再向上 117 像素，又向下 27 像素。以上位移按 600 × 1304 录屏计。反向从 (525, 2100) 拖至 (525, 580)，每次 190 ms，连续 7 次，正文前进时滑块仍多次反向跳动。
- 公开只读核对第 69 至 88 条回复，长度和排版差异明显，19 张图均无展示尺寸，其中第 76 条含 5 张。复现不涉及发帖、回帖、上传或其他业务写入。不提交原文、图片、链接、账号信息和设备录屏。

## 原因和处理

真机画面能确认跳动。下面各项通过可控制的布局变化、真实图片解码、Flutter 调试异常与帧采样分别复核。没有给每个原始跳点指定唯一原因。

- 原版在手指和惯性期间不保留阅读锚点。将前一条回复缩短 420 个逻辑像素时，正文额外移动同样的距离。现在以本帧包含真实滚动量的视口为准，在 Sliver 布局阶段补偿同一行的高度差。在一条长回复内部，只补偿无尺寸图片已经越过阅读线的部分。旧图解码测试使用本地生成的 800 × 400 PNG，初始占位 420，解码后高度 200。正常回收离屏行，保留两屏缓存范围。
- 向窗口前方补页时，Flutter 可能多次校正偏移。首次布局完成前始终复用原行，扣除框架已经补偿的部分。图片同时收缩或增高超过缓存区时，在回收前记录行坐标。手指抓着滑块时相应更新抓取基准，惯性期间不调用跳转强停。
- 原版以瞬时估计的列表总长重算整个滑块位置。单帧拖动 18 个逻辑像素时比例可突变约 7.8 个百分点，追加内容时由 48.6% 变到约 22.9%。现在以可见滑块和最新真实位移为基准，估算变化后只调整剩余行程。有相邻页的方向保留一屏余量，滑块拖到端点仍按已加载范围处理。触摸、惯性、方向键及辅助功能使用一致的相对位移。
- 普通滚动只读取当前可见行，顶栏只根据编号和入口可见性更新。停稳或显式保存书签才读取段落字符。真机重进原帖曾触发未完成布局的 RenderParagraph 读取断言，字符校正改在布局完成后执行。内部校正不计为读者折返，慢速小位移累计判断方向。换子贴、筛选和会话后不等待旧预取，游标推进但没有新条目时仍允许继续。
- 普通文字在规范换行和恢复旧空段后提前分流。富文本跳过只在存在特定标记时才有意义的重复分析。连续汉字和无语法含义的全角标点按段扫描，保留文字节点边界，以及颜色、字体、空段、引用、图片、链接等语义。当前页面只复用非纯文字的预处理字符串，按最近使用顺序保留至多 24 条，原文与结果合计至多 49,152 个 UTF-16 代码单元。超限不存，窗口数据、账号或筛选改变及销毁时清除。没有增加全局缓存，不持久化正文，不复用图片流、组件、语法树、权限或手势回调。

## 验证范围

旧实现先运行 5 个连续性场景，双向拖动、惯性、长短交替和补页均失败。后续独立复现同楼旧图解码、抓取后微调、正文到临时页尾、反复折返、键盘翻页、紧贴首行补页和回收阅读行。覆盖原楼层／子贴正文两种位置的解码测试采用等价阅读组件和本地图片，真机原场景为独立回复。

首轮全仓检查还未覆盖的 5 个边界用例在补充修改前均失败。上方图片变矮 420 时，在入口定位完成、尚未再次触屏的情况下，累计阅读位移由 9500 错记为 9080。停在图中点时，占位高 420 变成 200 或 680，旧偏移仍为 210。最后一页没有新增条目且游标关闭时，滑块停留在 29.17% 或 70.83%。现在校正前保留实际位移基准，同一帧内由图片位置校正接管原书签，真实首尾在游标关闭时归位。图下有文字和无文字都核对首次布局及停稳后的同一点。

定向执行的 Flutter 测试路径如下。共享正文解析会影响编辑器和其他阅读入口，候选验证另走全仓门禁。

```text
test/core/markdown
test/core/widgets/discussion_legacy_image_scroll_test.dart
test/core/widgets/discussion_reading_anchor_test.dart
test/core/widgets/discussion_scroll_continuity_test.dart
test/core/widgets/discussion_window_prefetch_test.dart
test/core/widgets/markdown_font_paragraph_layout_test.dart
test/core/widgets/markdown_image_decode_budget_test.dart
test/core/widgets/markdown_paragraph_spacing_test.dart
test/core/widgets/markdown_parse_reuse_test.dart
test/core/widgets/markdown_reader_text_run_test.dart
test/core/widgets/reading_adaptive_scroll_test.dart
test/core/widgets/reading_markdown_cache_test.dart
test/core/widgets/reading_progress_mapping_test.dart
test/core/widgets/reading_quick_scroll_test.dart
test/core/widgets/reading_text_anchor_test.dart
test/core/widgets/wenyou_markdown_alignment_compatibility_test.dart
test/core/widgets/wenyou_markdown_empty_paragraphs_test.dart
test/core/widgets/wenyou_markdown_image_actions_test.dart
test/core/widgets/wenyou_markdown_leading_whitespace_test.dart
test/core/widgets/wenyou_markdown_lifecycle_test.dart
test/core/widgets/wenyou_markdown_text_color_test.dart
test/features/moments/moment_reading_quick_scroll_test.dart
test/features/posts/discussion_number_page_test.dart
test/features/posts/discussion_window_controller_test.dart
test/features/posts/post_reading_quick_scroll_test.dart
test/features/posts/post_replies_resume_test.dart
test/features/threads/thread_reading_profile_return_test.dart
test/features/threads/thread_reading_quick_scroll_test.dart
```

## 原帖只读复测

使用同一台手机、相同的回复入口与三组手势，普通 Debug 指向 `https://wenyou.site/api/v1`。相邻录屏帧的滑块均有足够可见像素时，以反向超过 12 个录屏像素为大跳变。正文对照通过中部画面匹配，再检查可辨认的楼号和文字，排除遮挡与匹配不可靠的画面。首轮原包三组分别观察到 7、15、16 次滑块大跳变。后续四轮在相同入口重测，均未观测到此类跳变和可确认的正文反向位移。录屏的采样间隔、触摸和图片缓存会影响结果，无法排除更小或更短的抖动。

第四轮为本任务 Debug 会话 2026-12-17 01:49 热重启后的源码，`lib` Git 树为 `832a5473198e3aa3274a89717099d693d2c08a20`。按 Flutter 帧事件计，排除历史事件及开始手势前的空闲，24.266 秒共 1,965 帧。构建 P50 / P95 / P99 为 2.704 / 4.771 / 22.294 ms，最长 62.632 ms，34 帧超过 16.667 ms。光栅化 P95 为 2.255 ms，最长 15.502 ms。原包无同条件帧数据，不能从这组数推算提速比例。Debug 仍有耗时较长的帧。

## 离线千层真机 Profile

经负责人同意，临时覆盖 `site.wenyou.app.profile` 0.12.0-profile (102)。设备 2509FPN0BC，序列号尾号 39b5。测试包的 `lib` Git 树与原帖第四轮相同。测试入口为 `integration_test/reading_profile_test.dart` 和 `test_driver/reading_profile_test.dart`，仅本机合成仓储与回环图片。此轮包含滑动、滑块与位置补偿，未包含根据本轮结果后加的中文连续读取和后续的跳转调整。

- 01:58:51 核验设备测试包 SHA-256 `95CB29581F9B0579DA2F34E42644D8C27FAF1FEE6F5A37F8719F77F0EAEAC0E1`。02:19:00 覆盖恢复原始备份，设备与备份 SHA-256 均为 `66EE3A807011CDF615ED189F56241081BDA6922D034D50634472CE3FC1A58C6D`。首次安装时间和应用 UID 保持不变，未卸载、清数据或改动正式版。
- 1,200 层，1,204 秒，共 397 轮滑动、67 次跳号和 67 次返回。每次跳号只读一次目标窗口。返回楼层 ID 全部一致，楼内偏移绝对差最大约 1 个逻辑像素。含输入、固定等待和模拟网络的整次跳号 P50 / P95 为 1,814 / 2,618 ms，含约 1,200 ms 的测试脚本定时等待和后续稳定轮询，不能用作点击至可读的延迟。
- 共 183 次窗口请求，最多一个在途，含 23 次模拟断网、54 次慢响应。请求 P50 / P95 为 122 / 901 ms。本机图片请求 152 次，采样缓存峰值 97.54 MiB，挂载锚点 2–11，带监听的 provider 数一直为 5，页面卸载后活动图片为 0。
- 第 5–1,193 秒共 39 个采样窗口，累计记录 139,679 帧。窗口内构建 P95 的中位数为 1.721 ms，光栅化为 1.646 ms。构建超过 8.333 / 16.667 ms 的帧各 635 / 283 个，光栅化各 114 / 0 个。最长构建 87.971 ms、光栅化 14.481 ms。计数含测试驱动的等待帧，不能用于推算单独滚动的掉帧率。最后不足一组的帧没有计入。
- RSS 最低 336.98 MiB，最高 433.31 MiB，首末三次采样的中位数为 348.80 / 414.82 MiB。开启短时 CPU 采样后观测到内存台阶，后半段在约 396–433 MiB 间波动。单轮不能区分采样器、图片缓存及其他分配各自的影响。

## 长文耗时定位和预处理对照

在本轮离线真机测试中额外采样了独立的 180 秒帧事件，共 21,059 帧，构建 P95 为 1.79 ms。超过 16.667 ms 的构建帧有 43 个，最长约 82.82 ms。另开约 42 秒 Dart CPU 采样检查 8 个慢帧，能看到原生段落布局、Markdown 构建、行内规则试探、格式边界修正等开销。额外采样会影响进程内存与耗时。不能从这些栈推出某个函数占整段滚动的比例。

后续再调整中文读取、格式边界扫描和无传送门正文的预处理。长段回归的探针在旧实现被访问 1,442 次，新实现低于 25 次。Windows 下对 80 段中文加粗正文交替执行 42 轮，前 10 轮预热，Dart JIT 行内规则解析中位数 29.695 → 7.864 ms，独立的强调边界处理 10.087 → 2.970 ms。该组比较使用简化的行内扩展集合，不包含 Flutter 绘制和排版。

用固定种子 13839，组合中文、标点、强调、转义、链接、代码、实体、表情和不完整语法等片段，直接比较规范化结果与解析树。4 万组输入中，39,990 组新旧节点一致，10 组均在原始 Markdown 库解析阶段抛出同类异常，未作为通过用例。这个对照不等同于已发布正文或真实页面复现。另一个提前提交文字节点的实验方案产生 373 组分段差异，已排除。

另在 Windows Flutter 测试中用新 Key 反复挂载 `WenyouMarkdown`。每组 27 轮，排除前 6 轮后统计首次构建整棵测试组件树的中位耗时。短回复没有测出稳定的提速。测试包含测试框架、布局和绘制开销，不能当作真机帧时长。

| 内容 | 正文调整前 | 初次分流后 | 增加中文连续读取后 |
| --- | ---: | ---: | ---: |
| 两段短回复 | 26.722 ms | 24.036 ms | 27.844 ms |
| 80 段普通正文 | 196.243 ms | 103.186 ms | 115.304 ms |
| 8 段加粗混排 | 46.379 ms | 34.379 ms | 34.414 ms |
| 80 段加粗混排 | 239.178 ms | 130.229 ms | 119.834 ms |

## 滑动候选验证

Windows 工作树 `codex/20261217-reading-scroll`，`lib` Git 树 `467ebb3a77103e96446ac08b800c0150544e741b`，测试树 `07b033b835943d44f5fffa2009b639b5770a4a67`。定向边界回归最终一轮通过 168 项。2026-12-17 完成 `npm run check:apk -- -TestConcurrency 3`。两处静态分析、格式、架构、文档、契约及生成一致性等检查通过。Flutter 通过 8966 项，按默认配置跳过 1 项真实 Sentry 回执，Windows 工具通过 52 项。

独立 APK 为 `site.wenyou.app.debug` 0.12.0-debug (102)，仅 arm64-v8a，158318986 字节，SHA-256 `00AD59C215F7A515BEC06067514C74C8FCE12F5CA56A43A0721DD13488070C31`。已核验包名和签名，未单独安装该包。原帖调试和离线压力测试均早于最后的边界改动。负责人复验使用叠加定位优化后的温油站 Debug，仍待确认原帖的连续滑动体验。

## 负责人复验

1. 在温油站 Debug 打开同一帖子第 3 楼的独立讨论，从第 81 条附近开始，慢拖再连甩到第 76 条多图区域。图片显示前后，观察当前正在读的一行是否突然离开手指或倒退。
2. 向前连续读到补页，再反向回读。观察滑块是否跟随正文，有无折返、瞬移或在可继续翻页时提前卡在端点。抓住滑块小范围来回移动后松手，留意是否继续自行移动。
3. 在子贴长正文、长短楼层交错和独立回复分别快速折返。跳到另一楼，再点“回到刚才”，核对楼号和原阅读行。切换子贴后确认新窗口可继续向两侧加载。

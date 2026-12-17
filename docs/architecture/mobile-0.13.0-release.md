# Android 0.13.0+104 发布记录

## 更新说明

新增帖子导出，优化阅读、编辑和夜间模式。

- 帖子可导出为 HTML、TXT 或 Markdown，方便离线阅读。
- 点击帖子、动态和消息卡片，详情从原处展开，返回时收回。
- 修复夜间模式下动态和消息的白底，刷新消息时保留列表。
- 优化长帖滚动和楼层跳转，返回时保留阅读位置。
- 插入链接时可自定义显示文字，也能直接修改已有链接。
- 设置移至“我的”功能区，温油工具箱已移除。

## 来源和验收

2026-12-18 负责人在正式签名的 Android 104 上确认动态和消息日夜切换、卡片进出、横划与刷新、帖子默认 HTML 及三种格式的保存均通过，随后授权向用户发布。目标为推荐更新，保留现有最低支持策略。没有安排强制升级、iOS 推送或单独发送站内通知。

- [#157](https://github.com/morenk/wenyousite-mobile/pull/157) 和 [#158](https://github.com/morenk/wenyousite-mobile/pull/158) 合入 `dev` 后基线为 `7a6951e75881b8936d45e7058f2f328b5ac46974`。相对验收源码 `1c492e3bd38891e42fcdb46d2be008f7624a4e92` 只追加了验收文档，本次发布准备仅更新版本号和文档。
- [原机验收](../CHANGELOG.md#2026-12-18-android-104-原机验收通过)使用 `site.wenyou.app`，构建时已传入 `0.13.0` 与 `104`。验收包 SHA-256 为 `1097e7a200b19625d446c65cc1353ce8220dd53b33d926fe62f7e3d19e63d31e`。该摘要仅标识原机验收包，正式分发以发布清单和公网回读为准。
- 组合应用通过 Windows 完整检查。Flutter 7953 项通过，默认关闭的线上 Sentry 回执跳过 1 项。Windows 工具 52 项通过。模拟过渡与离线截图只验证展示和行为，未据此推断真机帧率。
- 依赖后端 [#68](https://github.com/morenk/wenyousite-backend/pull/68) 已部署的 `5.46.0-dev.20261217.1` 契约，源提交 `a18ad7162d1d26de596c57c039a9d882dac50aec`。Markdown 版本为 5，Foundation 为 `v7.6.1`。

## 发布约束

后台 Android `0.13.0`、构建号 `104` 的说明已确认修订 1，并通过网关预检。签名、上传与晋级执行[发布运维流程](../../contracts/mobile-release-operations.md)，发布前后核对版本、修订、签名和下载摘要，保留 [0.12.0 的发布记录](mobile-0.12.0-release.md)。

## 正式发布结果

2026-12-18 02:59（北京时间）已向 Android 用户提供推荐更新。最低支持构建号仍为空。新版说明修订 1 已公开，6 条更新内容与后台确认内容一致。

| 核对项 | 结果 |
| --- | --- |
| 版本准备 | [#159](https://github.com/morenk/wenyousite-mobile/pull/159) 合入 dev，提交 `5df37a85d5523f539fd2a1863a739202cc8d5f78` |
| 正式晋级 | [#160](https://github.com/morenk/wenyousite-mobile/pull/160) 合入 main，提交 `b5cbf6467ac519e93697938e223ebf6250cf7581`。正式标签为 [v0.13.0](https://github.com/morenk/wenyousite-mobile/tree/v0.13.0) |
| 应用 | `site.wenyou.app`，`0.13.0+104`，ARM64，Android 8 起，正式签名 |
| 签名证书 SHA-256 | `4b19f9ba1890480d1e1ac72450f00027a635be57958b702ba3a8e80f2db24839` |
| APK SHA-256 | `20efb845380caaf2c0d1f6761ab76e59a597932943050120b2306b1e5b031149` |
| 公开下载 | [Android 104](https://wenyou.site/api/v1/app-downloads/android/104/file)，37063593 字节。完整下载后与本地正式制品逐字节比对通过 |
| 公开说明 | [Android 104 更新说明](https://wenyou.site/api/v1/mobile-releases/android/104)，修订 1 |

正式版本对应的文件树为 `88fd6908b56c7105766edef4d4187bc3f535cfbb`。首次发布检查因 README 版本字段格式不符而中止。按固定格式修正文档后，Windows 完整检查从头执行通过。重新验签及核对原生库、ZIP 16 KiB 对齐和夜间启动资源。两包的正式签名证书、版本和大小相同。解包后的 578 个文件中，576 个内容一致。`libdartjni.so` 仅构建标识不同，`libapp.so` 的 AOT 指令和数据存在差异。应用源码和锁定依赖相同，两个包的摘要分别留档。原机验收对应验收包。发布记录只补入 dev，保留正式标签指向的 main 提交。

用公开接口的实际返回值在本机执行客户端更新判断。已装 102、103 时推荐更新，104 和 105 无升级提示。HEAD、GET 与下载信息的包名、版本、大小和摘要一致。未在用户设备上自动安装或发起写入测试。

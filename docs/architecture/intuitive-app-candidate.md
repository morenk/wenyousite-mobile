# 移动端操作与界面候选

本轮在 Mobile 基线 `afe68a54` 上迭代。沿用 Backend 5.47 与 Foundation v7.6.1，未新增接口或依赖。未加入草稿预览。画面来自离线 Flutter Widget 测试，使用示例内容。负责人真机及视觉验收待完成。

## 查看画面与复验

| 场景 | 代表画面 | 操作和预期 |
| --- | --- | --- |
| 登录与注册 | [登录](../../test/features/auth/goldens/login_light_390.png) · [注册](../../test/features/auth/goldens/register_dark_390.png) · [验证码](../../test/features/auth/goldens/verify_dark_320_large.png) | 从登录切到注册、找回、返回，检查主次按钮、错误定位、密码规则与两步进度。重发冷却结束后仍可继续原验证流程。 |
| 游客 | [我的](../../test/features/auth/goldens/me_light_390.png) · [消息](../../test/features/auth/goldens/messages_dark_390.png) · [关注](../../test/features/auth/goldens/following_light_320_large.png) | 三处都有登录、注册。未登录时不加载私有模块，只有“我的”另保留外观。 |
| 首页与动态 | [首页](../../test/features/home/goldens/home_soft_surfaces_320_dark.png) · [筛选](../../test/features/home/goldens/home_filters_400_light.png) · [动态](../../test/features/moments/goldens/moment_waterfall_360.png) | 切换分类再重置，向下阅读再点一次首页，选择“回到刚才”。检查发布按钮开合、系统返回与减少动态效果。 |
| 阅读 | [排版](../../test/features/threads/goldens/reading-layout-light-320.png) · [专注阅读](../../test/features/threads/goldens/reading-immersive-dark-320.png) · [命中切换](../../test/features/threads/goldens/reading-match-dark-320-2x.png) | 逐项调整排版与进度显示，进入专注阅读后系统返回先退出专注。临时定位后回原处，文内高亮手动关闭。编号上界作为楼层进度参考，可能包含已删除的编号。新内容提示不自动滚动。 |
| 回复 | [本人回复](../../test/features/posts/goldens/reply-destination-light-360.png) · [角色回复](../../test/features/posts/goldens/reply-role-dark-320-2x.png) | 输入一段话，点“查看原文”后返回。草稿、回复目标和发言身份都应保持。 |
| 搜索 | [搜索历史](../../test/features/search/goldens/search_history_320_dark_2x.png) · [正文结果](../../test/features/search/goldens/search_posts_320_light.png) | 键盘逐字删空与清除按钮效果一致，迟到响应不可复现旧结果。无结果时切换范围，验证单删、清空和切换账号。 |
| 消息 | [通知](../../test/features/notifications/goldens/notification_tabs_360.png) · [私聊引用](../../test/features/direct_messages/goldens/direct_quote_320_light.png) | 进入会话查看未读位置，点击可访问的引用返回原消息。每次最多补三页，更早内容可继续查找。核对失败消息原地重试、时间分组和通知“更多”中的删除确认。 |
| 我的与收藏 | [个人页](../../test/features/app_shell/goldens/main_tabs_me_360.png) · [楼层收藏](../../test/features/social/goldens/post_bookmarks_dark_320_2x.png) · [触感设置](../../test/features/settings/goldens/appearance_settings_dark_360.png) | 左滑、长按或点主题与动态收藏的“更多”，应打开相同的管理面板。点头像或昵称进入编辑，检查足迹清空确认。收藏检索每轮最多补五页，未走完游标时可继续，失败保留列表。检查备注增删与开关触感。 |

## 数据和验收边界

- 账号搜索历史和楼层备注使用本机安全存储。游客搜索历史只保留在会话内。清空搜索记录按当前账号和搜索范围生效。足迹使用原有本机阅读坐标，清空也会移除该账号本机的续读和新增标记。触感默认关闭，按设备保存。
- 自动化只使用替身或本机测试数据。独立调试包使用默认 `https://wenyou.site/api/v1`，连接真实业务环境。未用候选包运行真实账号、自动签到或写入验收。认证、发布、通知修改、收藏写入及私聊发送等自动化端到端复验须使用另行核验的隔离环境。
- 人工复验重点包括软键盘和系统返回、窄屏大字号、暗色对比度、读屏名称、长列表滚动、原生安全存储和触感。通过定向回归或完整门禁均不代替负责人验收。

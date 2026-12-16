# 等级徽标与经验条配色

2026-12-17 · 移动端候选，待负责人验收

原先从 5 级到 6 级时，徽标突然换成高饱和底色，最高档还会反转文字与底色。现在各级从灰白逐渐过渡到柔粉，深色主题采用相应的灰粉色。保留原有的数字、尺寸和五个等级区间。档位、颜色和对比度规则由 [Foundation 元素契约](https://github.com/morenk/wenyousite-foundation/blob/v7.6.1/docs/elements.md) 维护。

## 组件与实际页面

![亮色、深色的标准和紧凑等级徽标](../../test/core/widgets/goldens/level_badge_steps.png)

每个主题的上排为普通尺寸，下排为紧凑尺寸。图片由真实 Flutter Widget 在固定测试字体下渲染。以下为同一版本的页面示例。

| 新版首页 | 作者行，窄屏大字 | 个人资料与经验条 |
| --- | --- | --- |
| [360dp 的完整首页](../../test/features/app_shell/goldens/main_tabs_home_360.png) | [320dp 深色双倍字号](../../test/features/threads/goldens/post_author_320_dark_2x.png) | [400dp 亮色](../../test/features/users/goldens/user_profile_header_400_light.png) |
| [招募筛选后](../../test/features/home/goldens/home_filters_400_light.png) | [320dp 亮色双倍字号](../../test/features/threads/goldens/post_author_320_light_2x.png) | [320dp 深色双倍字号](../../test/features/users/goldens/user_profile_header_320_2x_dark.png) |

## 范围与基线

- 负责人指定以新版首页为基础。移动端分支 `codex/20261217-level-badge-mobile` 基于[首页分支的同步提交](https://github.com/morenk/wenyousite-mobile/commit/b4c9e7d83dc2843f5582cadb0c676ed95628177a)，保留宽搜索、分类下方排序、工具箱下线、设置入口和长帖跳转。首页 PR 与本次配色分开评审。
- `pubspec.yaml` 和锁文件固定 [Foundation v7.6.1](https://github.com/morenk/wenyousite-foundation/releases/tag/v7.6.1)，解析为 `a225bbcff2f09b1b84aa1128079d2d8486f2d1c8`。只升级这一个依赖。移动端不持有单独的调色板。
- 个人资料显示经验进度时读取当前等级的文字色，轨道使用主题的中性表面。经验数值、满级判断、个人资料权限和通用进度条不变。未改 Android 配置、主题字体或 API。
- 后端固定来源、只读镜像 `origin/dev` 和公网 `/meta` 一致，均为 `1ab27fa3`，契约版本 `5.45.0-dev.20261215.2`。未执行公网业务写入。
- 负责人选择保留手机上的首页候选 `56c57b8f`。本次只做 Windows 本地构建与自动验证，不覆盖手机，不将已安装首页版本计为配色验收。

## 回归与验收

- 经验进度的亮色和深色回归在旧资料头上均失败，填充未读取档位前景。新实现按不同等级及未来等级核对进度色、轨道、数值和等级文字。
- 同一套真实组件分别渲染了升级前、升级后的 1 至 9 级。应用侧测试入口为 [等级徽标](../../test/core/widgets/wenyou_level_badge_test.dart)、[用户资料](../../test/features/users/user_profile_header_test.dart)及[个人资料截图](../../test/features/users/user_profile_header_visual_test.dart)。
- 初次排查基于原始 `dev`，涉及的 15 条路径共 264 项通过。随后切到负责人指定的新版首页基础上，重新生成重叠区域与主栏截图。`home_page_test.dart`、`main_tabs_layout_test.dart`、`bookmark_list_page_test.dart` 和 `me_page_visual_test.dart` 共 70 项通过。第一次运行仅用于识别受影响页面，最终验证以新版首页分支上的完整检查为准。
- 从同步后的首页提交逐像素对照 85 张已存在的页面截图。尺寸完全一致，175 处变化中 163 处为徽标及其可见部分、12 处为资料经验条。12 张收藏操作菜单的差异都位于遮罩后的主题作者区。旧验收文档中的相关截图已固定到原提交。
- 首次完整检查另发现 11 张旧基线，涉及 `compose_safe_area_reply_bar_test.dart`、`post_composer_text_color_test.dart`、`search_page_test.dart`。逐像素核对 22 处变化，均在等级徽标范围内。更新基线后，这组回归共 24 项通过。
- 首页排序按钮的内部标识改用枚举名，避免展示层引用请求字段。三个控件标识、排序请求和无障碍名称保持不变。首页分支上的文案、布局、页面与控制器回归 51 项通过。
- 当前应用 `lib` 目录摘要为 `44635083bd1db23044cf02a339254f76ddb682cf`，测试 `test` 目录摘要为 `c4bb6a747718b307c0c1b6207e6f342ed9fe3a12`。`pubspec.lock` 对应 Git 对象为 `ed0d29caa3d33f492dbfb6136ec956b43c2b7e89`。
- [ ] 真机对照主题卡片、帖子作者行、收藏页和“我的”，确认 5 到 6 级、7 到 8 级没有突变。切换深色和大字号后，等级数字依然清楚。
- [ ] 有经验进度的账号应能看清填充和底轨，数值与升级前一致。普通加载、上传及招募状态色不变。

# 测试专用字体

`WenyouGoldenText-Variable.ttf` 是 Noto Sans SC Variable 的测试子集，只由 Widget/Golden 的 `loadDeterministicTestFonts` 加载，不在 pubspec 资源中，不进入 APK。运行时继续继承平台系统字体。

测试子集沿用已发布 Foundation v6.11.0 的历史 Noto Sans SC 字体（提交 `ba9a237040de3969525ad814f08ef343a5de902d`），源文件 SHA-256 为 `a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da`。使用 fontTools 4.66.1 子集选项，layout_features、name_IDs、name_languages 均为 `*`，notdef_outline 为 true，其余默认。当前保留 1277 个 Unicode 映射。

字体许可见同目录 `LICENSE.txt`。新增文案的 Golden 出现方框时应先核查测试字形覆盖，不能把缺字画面当成验收结果。

`WenyouGoldenLatin.ttf` 由 `test/tool/font_format_probe_test.dart` 用作缺少汉字的对照字体。来源为 [NotoSans-Regular.ttf](https://github.com/notofonts/noto-fonts/blob/ffebf8c1ee449e544955a7e813c54f9b73848eac/hinted/ttf/NotoSans/NotoSans-Regular.ttf)，许可见 [LICENSE.NotoAdditional.txt](LICENSE.NotoAdditional.txt)。源文件与子集摘要、精确码点见 [latin-font-source.json](latin-font-source.json)。使用相同 fontTools 子集选项，name ID 1/4/6 取输出文件名（不含后缀）。该字体只在测试中加载。

音频候选使用独立 `WenyouGoldenAudioText.ttf` 和 `audio_test_fonts.dart`，基于相同历史 Noto Sans SC 来源及 fontTools 4.66.1 参数，保留原 1277 个 cmap 并加入音频控件与本轮正文 Golden 所需字形，现为 1282 个。原测试字体与其他模块 Golden 不变；此测试资源不进入 pubspec 或 APK。

# 阅读与消息契约同步

## 2026-12-30 后端合并来源

- Backend #76 合并提交 `6d956aaaba0ad4761208e372ea44f2d6579a0d80` 与原候选 `60a4e4e8` 的 Git 文件树相同。#77 合并后，`origin/dev` 的 `2638a8229362808acc90e0b6cb672fab3e0866eb` 相比原候选只变更 `pnpm-lock.yaml` 和 `pnpm-workspace.yaml`。契约、移动端指南和 Android 直链说明均无差异。
- 在 Windows 通过 `tool/sync_backend_contract.ps1` 指定 `-Branch dev` 和完整 `-Revision` 同步。契约目录仅 `backendRevision` 变化，规范化后的 OpenAPI SHA-256 与初次同步一致。公网版本和完整检查见[后端合并后复核](personal-messages-candidate.md#后端合并后复核)。
- 部署后复核公网版本和提交均匹配。通过 `git show` 读取此提交的原始 OpenAPI，两个 POST（管理端字体版本撤回和申诉处理）和一个 PATCH（管理端用户角色）各有一个重复的 `X-CSRF-Token` 参数。仅去除这三项完全重复的定义，整份 JSON 与 Mobile 严格相等。原始摘要和移动端规范化摘要均与下方初次同步记录一致。详见[部署后门禁](personal-messages-candidate.md#部署后完整门禁)。

## 初始候选

2026-12-29 的候选来源为 Backend `codex/20261229-reading-messages-api` 的提交 `60a4e4e8bb443569377ca55e215c6b292bf3e5c1`，OpenAPI `5.47.0-dev.20261229.1`。父提交、只读镜像 `origin/dev` 及公网只读 `/meta.buildSha` 均为 `62fccd45bd12176c3bf091cb60b3233253c47c78`，公网版本仍为 `5.46.0-dev.20261217.1`。此次契约同步不代表部署、功能上线或真机验收。

## 来源与核对

- Windows 任务分支基于共享来源提交 `759467f9`。通过后端只读镜像抓取任务分支并核对原始 OpenAPI 的 SHA-256 为 `018b5329c94f7d9fb1f703d412c37a1a1842a4d649e5001ea624ff2d1ecae138`。
- 使用 `tool/sync_backend_contract.ps1`，传入上述分支和完整 `-Revision`。现有规范化只消除三个管理端完全重复的 CSRF 请求头，移动端 OpenAPI SHA-256 为 `f21f3492f30dbde09ff84637582de8738aa448134a038091d6de39dd6df026d9`。
- 同步 `mobile-v1-golden-fixtures.json` 的五个阅读和消息场景及 `mobile-v1-operation-coverage.json`。275 项操作的标识、方法和路径均与 OpenAPI 一致，其中后端列为 V1 的有 130 项。移动端覆盖审计不排除四项新操作，业务消费由后续提交补齐。
- Windows 本地依次运行 `npm ci`、`npm run api:validate`、`npm run api:generate`，均成功。OpenAPI Generator 7.23.0 校验未报问题，生成差异包括可选参数与 DTO、收藏接口、序列化和四条诊断路由，依赖锁文件未变。npm 报告 13 项依赖风险，生成器忽略既有 json_serializable 构建选项，本切片未更改工具链。
- 新增 `test/core/network/reading_messages_contract_test.dart`，同步 `test/core/network/audio_budget_contract_test.dart` 的版本断言。测试、完整门禁、真机复验随业务切片记录。

## 兼容边界

1. 私有楼层收藏以稳定的楼层或回复 ID 操作，独立于原有主题、动态收藏与公开资料。列表和状态按当前访问权读取，失效后仍可取消。
2. 首页本人参与和整帖订阅为可选标记，游客与旧版返回缺失时隐藏。作者订阅不等于整帖订阅。
3. 通知仅未读可叠加分类，切换重置游标，读后分页仍回传原始游标。全部已读继续作用于全部通知分组。
4. 已接受会话允许引用同一会话的未撤回消息。引用只展示一层，撤回或不可访问时不能沿用缓存摘要。首条未读仅由详情提供，正向查询包含锚点，和历史、增量参数互斥。已读位置以实际展示为准。
5. 未部署时保留既有 5.46 请求，不发送新参数，不请求新资源，不用旧正文或旧计数推断新字段。

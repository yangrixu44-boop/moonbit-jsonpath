# MoonBit 黑客松 12 月赛 — 验收自检清单

项目：`moonbit-jsonpath`（JSONPath 查询小库）
奖项（调研记录，2026-12-11）：完成验收 500 元现金 + 300 元 Token；季度奖可叠加。
官方页：https://moonbitlang.github.io/Hackathon2026/

## 赛事要求（据调研 brief，报名后须在群里逐项确认）

- [] 飞书报名表填写（Victor 本人）
- [] GitHub 登录 MoonBit365（Victor 本人账号 yangrixu44-boop）
- [] 加参赛群并改昵称（Victor 本人）
- [] 确认 12 月赛季截止/验收日期（官方未写死，群里问）
- [] 确认 500 元到账方式（官方未公布，群里问）
- [x] MoonBit 为主语言
- [x] AI 生成代码允许，须能解释技术选择（README「Technical choices」一节）
- [x] 持续提交记录体现过程（本地 git 多次提交，推送后保留历史）
- [x] 公开 GitHub 仓库：https://github.com/yangrixu44-boop/moonbit-jsonpath（2026-12-11 已推送）

## 已完成（Muse，本地）

- [x] 工具链：官方 CLI 免费安装，`moon 0.1.20261207`，`moon check` 通过
- [x] 库代码：`jsonpath.mbt`（解析器）+ `eval.mbt`（求值器）
- 支持 `$`、`.name`、`['name']`、`[n]`（含负索引）、`.*`/`[*]`、
`..name`、`..*`、切片 `[start:end:step]`、
过滤 `[?(@.a.b)]` 与 `[?(@.a.b <op> 字面量)]`
- 无外部依赖，只用 core `@json.Json`
- [x] 测试：`jsonpath_test.mbt` 10 个测试，`moon test` 10/10 通过
（解析、求值、通配、递归、切片、过滤、转义、错误用例、空结果）
- [x] README：安装、支持语法表、3 个示例、API 表、语义说明、技术选择
- [x] 可运行示例：`cmd/main`，`moon run cmd/main` 输出已验证
- [x] LICENSE（MIT）、.gitignore、moon.mod / moon.pkg

## 还差（按顺序）

1. 飞书报名表 + GitHub 登录 MoonBit365 + 加群改昵称。
2. 12 月赛季截止/验收日期、500 元到账方式、提交入口/格式。
3. 代码已推到他本人 GitHub（yangrixu44-boop）公开仓库，模块名已同步为
`yangrixu44-boop/jsonpath`（`moon.mod`、README、示例导入一致）。
4. 在提交入口交仓库链接，等验收；验收意见回来后 Muse 负责改代码。

## 风险

- 截止日期官方未写死：报名后第一时间在群里确认，别错过验收窗口。
- 500 元是验收奖不是排名奖：小而完整的项目通过概率高，但不保证。
- 模块名暂定 `victor/jsonpath`，与 Victor 的 MoonBit/GitHub 账号名不一致时，
推送前需同步修改（`moon.mod`、README、`cmd/main/moon.pkg`、测试里的 `@jsonpath`）。

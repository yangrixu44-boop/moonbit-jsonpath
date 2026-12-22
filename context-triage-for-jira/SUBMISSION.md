# Codegeist 2026 — Context Triage for Jira（投稿包，2026-12-16 建）

- 奖金 $120,000 真现金；三类各 1st $15,000 / 2nd $8,000 / 3rd $5,000 + 4 类 bonus 各 $1,500×6。
- 截止 **2026-12-22 12:00 PT = 2026-12-23 04:00 CST**。免费、无绑卡（官方 no purchase necessary）；中国不在排除名单（排除：白俄/巴西/克里米亚/古巴/伊朗/缅甸/朝鲜/魁北克/俄/苏丹/叙利亚）。
- 类别：**Apps for Software Teams**（issue triage）。不冲 Rovo bonus（Rovo 需付费计划，免费站没有——避开绑卡/付费陷阱）。
- 官方：https://codegeist2026.devpost.com/

## 作品（已建、已测）
Forge Jira issuePanel：读当前 issue（summary/description/assignee/priority/labels/updated/duedate/status，scope 仅 read:jira-work），按 7 项加权打分（验收标准25/复现上下文20/负责人15/优先级10/标签10/新鲜度10/未逾期10），给出等级、缺口清单、唯一下一步、粘贴即用的 triage 评论草稿。无付费 API、无 LLM 成本、无外部请求；无 issue 上下文时自动 demo 模式，评委永不看到空屏。
- 文件：`manifest.yml`（app id 待 forge register 回填）、`src/index.js`（resolver）、`src/logic.js`（纯逻辑）、`src/frontend/index.jsx`（UI Kit）、`tests/test_logic.js`
- 验证：`npm test` → ALL TESTS PASS {good:100, bad:0}（2026-12-16 本机实跑）。

## Devpost 文案（直接粘贴）
**Title:** Context Triage for Jira
**Tagline:** Every issue gets a readiness score, its exact gaps, and one next action — before sprint planning wastes an hour on it.
**What it does:** Context Triage adds a panel to every Jira issue that scores how actionable the issue really is (0–100): acceptance criteria, reproduction context, owner, deliberate priority, labels/components, freshness, and overdue state. It lists each gap with a concrete fix, names the single next action, and drafts a paste-ready triage comment. No LLM calls, no paid APIs, no data leaves Atlassian — deterministic rules a team can trust and audit.
**How it meets the requirement:** Built on Forge (jira:issuePanel + UI Kit + resolver), reads the live issue through the Jira REST API via @forge/api with the single read:jira-work scope.
**Built with:** Atlassian Forge, UI Kit, Jira REST API, JavaScript.

## 还差（需登录浏览器/账号，父代理执行，¥0）
1. Atlassian 免费开发者许可 + Jira Cloud 免费站（yangrixu44@gmail.com 注册；若要求绑卡立刻停）。
2. 本机：`npm i -g @forge/cli && forge login && cd ~/workspace/earning/codegeist-2026 && forge register`（回填 manifest app id）`&& npm install && forge deploy -e production && forge install`（装到自己的 Jira 站自测：建一个烂 issue 和一个好 issue，截图）。
3. Developer Console → Distribution → Sharing → 复制 installation link（评委安装链接）。
4. <5 分钟演示视频：录屏自测过程 + 英文配音（Muse 生成，不露脸），传 YouTube 公开。
5. Devpost（yangrixu44-boop 关联账号）Join Codegeist → 建项目粘文案+安装链接+视频+类别 Apps for Software Teams → 12-23 04:00 CST 前提交。

## 2026-12-16 复核补强（本地已做完）
- 官方要求复核：installation link + <5min 公开 YouTube + 类别 + 技术说明，12-22 12:00 PT 截止，与本包一致。
- 修复隐患：src/logic.js 由 CommonJS 改 ESM export（与 resolver 的 import 对齐），package.json 加 type:module，测试改 ESM；resolver 增加 Jira 读取失败容错（评委永不空屏）。npm test 仍 ALL TESTS PASS {good:100,bad:0}，node --check 通过。
- 新增 README.md（部署命令+评委测试步骤）、VIDEO-SCRIPT.md（4:40 分镜脚本）、.gitignore。
- 本地再无可做：manifest app id 仍为占位符，必须 forge register（需 Atlassian 登录）后才能 deploy/install/拿 installation link；视频须录真实部署画面；Devpost 须登录提交。父代理按上文 1–5 步执行，任一步绑卡即停。

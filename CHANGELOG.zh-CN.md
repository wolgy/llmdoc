<!--
  本文件是面向人类维护者的发布说明。
  刻意不被任何 llmdoc 运行时表面引用：不要在 llmdoc/index.md、startup.md、must/、
  skills/、commands/、agents/ 中引用或索引本文件，也不要让 recorder 将其纳入知识库。

  英文版(CHANGELOG.md)为默认与权威版本;本文件是其同步翻译,每个发布条目须与英文版保持一致。
-->

# 变更日志

[English](CHANGELOG.md)

## 2.5.0-team.5 — 2026-12-08

### 变更:关联 worktree 读取主 worktree 中被 git-ignore 的 `.llmdoc.conf`

git 不会把被忽略的文件复制到新 worktree,所以在隔离 worktree 中运行的 agent(Claude Code `isolation: "worktree"`、Codex、`git worktree add`)会丢失只存在于配置文件中的设置:主语言(没有镜像时就是文档的书写语言)、已声明但尚未翻译的镜像、同步方式覆盖,以及 `default-read`。

- **`llmdoc-lang.sh` 增加回退。** 当 worktree 没有 `.llmdoc.conf` 且其分支也不跟踪该文件时,若主 worktree 中的副本未被跟踪,helper 就读取它。worktree 自己的配置仍然优先;被跟踪的配置属于分支内容,从不借用;主仓库为 bare 时跳过;任何 git 失败都回到原有行为。
- **来源可见。** `resolve` 输出 `config_from=<主 worktree>`,SessionStart 的语言行会点名借用的文件(配置有错时也指明要修的文件)。
- **只读。** 借用的配置算作已有语言配置,因此 `init`/`team-init` 不会往关联 worktree 写配置;`languages.md` 要求到主 worktree 修改。
- `verify-lifecycle-hooks.sh` 覆盖借用配置、本地覆盖和分支已跟踪三种情况。

## 2.5.0-team.4 — 2026-12-08

### 变更:`/llmdoc:review` 只审变更集

- **移除文档影响 pass。** review 不再报告 llmdoc 是否已随变更更新，不再建议运行 `/llmdoc:update`，也不再列出文档缺陷（`D1, D2, …`）。它只把 llmdoc 当作规范遵从 pass 的规约来源。报告只有三部分：原生 finding、遵从 finding、清单结果。
- 团队基线声明格式错误时，改为在报告首行说明（遵从 pass 仍标记为未完成），不再放在文档影响一节。
- review 不再标记“改了翻译镜像却没改主文档”；`/llmdoc:translate` 和 `/llmdoc:prune` 已经会报告被人工改过的镜像文件。
- `/llmdoc:update` 的信号分诊不再把 review 的文档缺陷列为来源。

## 2.5.0-team.3 — 2026-12-08

### 变更:`/llmdoc:update` 边写边收敛

此前稳定知识门只是一节参考文档，update 工作流并不执行它：第 6 步只要求更新受影响的文档、创建新文档、“积极拆分而不是追加”，于是每次运行都在加内容，事后再靠 `/llmdoc:prune` 删。现在写入规则直接约束 update。

- **`doc-structure.md` 新增“Write discipline”一节**，紧跟稳定知识门。默认不写。每条候选结论单独过门，没过的直接丢弃，不记为 doc-gap。结论在拥有它的文档里原地改写；不追加小节，不追加带日期或“现在 / 之前”的说明，也不把同一事实再写一遍。只有没有任何文档拥有的概念或工作流才新建文档。本次有正文改动的文档，顺带删掉其中过不了门、已过时或与其他文档重复的内容；核对后无需改动的文档不碰。
- **增长可度量。** update 在第 6 步之前和第 7 步之后记录被跟踪文档的字节数，删掉说不出“为什么难以重建”的新增内容，并报告增减量、每条净新增的理由和删掉的内容。
- **拆分不再增加体积。** “积极拆分”改为：只拆分包含多个概念或工作流的文档，且先删掉过不了门的内容；拆分只移动文字，不新增文字。
- **各入口规则一致**：`commands/update.md`、`skills/llmdoc-update/SKILL.md`、`agents/recorder.md`、`.codex/agents/llmdoc-recorder.toml`。investigator 的“Promotion Notes”只是候选，`recorder` 会再过一次门。
- **`/llmdoc:prune` 的范围收窄。** 它只处理按范围运行的 update 看不到的部分：近期范围未触及的文档之间的重叠、孤儿文档、失效路由行，以及本版本之前写下的文档。如果每隔几次 update 就要跑一次 prune，说明 update 写得太多。

迁移：无。旧版本写下的文档，要等某次 update 编辑到它或运行 `/llmdoc:prune` 时才会被清理。

## 2.5.0-team.2 — 2026-12-03

### 变更:精炼翻译,`.llmdoc.conf` 可只留在本地

- **精炼而忠实的翻译。** 翻译规则(`languages.md`、`translator`、`llmdoc_translator`)不再要求直译。镜像保留每一条结论、条件、例外、限定词、否定词、保留性措辞和数字(一律用阿拉伯数字),但采用目标语言最短的写法:技术语体、不丢信息时使用短语、标题用简短名词短语。只有读者会 grep 的原文词(日志、UI 文案、错误信息)才括注原文。理由:agent 每次冷启动都要为镜像的每个字节付费,而高密度中文的英文直译比中文启动包大约 10%。
- **在 94 篇 zh-CN 主文档上的实测。** 与直译版相比，镜像体积 689 KB → 624 KB（−9.4%），散文部分 −12.6%，估算 token −9.5%（比中文原文多约 6%，直译版多 17%）。启动包降幅较小（23,656 → 22,609 字节，−4.4%），因为其中约一半是路由 glob 和路径，必须原样保留。对 12 篇（约 900 条事实）逐条审查：精炼版没有严重缺陷，有 20 处轻微缺陷，主要是丢失限定词和代码片段未加注释，均已修复并写入下面的规则。直译版有 3 处严重缺陷：把调用方和日志检索要匹配的日志、返回文案翻成了英文。
- **原文字符串与限定词。** 日志、UI 文案、错误和返回信息、指向未镜像文件的键，以及含源语言文字的行内代码，都保留原文并在括号里附简短注释。范围说明保留“只”，基线保留“应”，箭头不能代替“必须”。非中日韩语言的镜像里，含中日韩文字的代码片段没有注释时 lint 会告警。
- **数字保留 lint。** `llmdoc-lang.sh lint` 现在会在源文散文(代码块、行内代码、链接目标之外)中的数字在镜像里缺失时告警。这是压缩丢失事实时最廉价的信号;限定词被删掉仍然查不出来。
- **镜像自描述。** `record` 现在把 `- source-lang:` 和 `- sync:` 写入 manifest 头部。没有 `.llmdoc.conf` 时,`llmdoc-lang.sh resolve` 会从 `*/state/mirror.md` 发现镜像(`config=discovered`),所以没有该文件的队友也会得到同样的漂移排除、update 防循环、`auto` 刷新和 `LLMDOC_LANG` 读取根。因此该文件可以提交,也可以 git-ignore;只有在首次翻译前声明镜像、修改同步方式或设置 `default-read` 时才需要它。命令、skill 和参考文档的启用条件从"存在该文件"改为"存在语言配置"(配置文件或已发现的 manifest)。
- **翻译细节。** 文档的 H1 翻译自身的 H1,而不是其他文档引用它时的链接文字;重译时,源标题未变的地方沿用镜像现有标题;代码片段里引用的其他仓库路径保持不变。
- `verify-lifecycle-hooks.sh` 覆盖了无配置时的发现、新的 manifest 字段和数字 lint。

迁移:2.5.0-team.1 记录的镜像没有 `- sync:` 行,在下一次 `record` 重写头部之前,发现机制按 `auto` 处理。

## 2.5.0-team.1 — 2026-12-02

### 新增:翻译镜像——一个主文档根,任意多种语言

项目现在可以用一种语言维护 llmdoc,同时为使用其他语言的人发布翻译副本。仓库根目录下可选、纳入版本控制的 `.llmdoc.conf` 声明一个**主文档根**(`primary: llmdoc zh-CN`)和零个或多个**镜像**(`mirror: llmdoc-en en [auto|manual|off]`),以及默认同步方式和默认读取语言。任何语言都可以做主语言;没有 `mirror` 行就不做任何翻译;完全没有该文件时,行为与之前完全一致(已验证 hook 输出逐字节相同)。

- **单向派生。** 知识只用主语言写入主文档根,即使会话读的是镜像。`recorder` 从不触碰镜像;新增的 `translator` agent(Claude `agents/translator.md`,Codex `llmdoc_translator`)是镜像文档的唯一写入者。`state/` 与 `memory/` 只存在于主文档根。理由:同一事实的两份可编辑副本没有裁判,必然漂移。
- **每人自选读取根。** 每个人在仓库之外设置 `LLMDOC_LANG`(Claude Code 用 `.claude/settings.local.json` 的 env,Codex 用 shell)。SessionStart hook 加载对应文档根的 startup pack,在每条生命周期消息里点名该目录,并提醒镜像读者只往主文档根写。
- **确定性的过期判定。** 每个镜像维护 `state/mirror.md`,记录每个源文件与译文的 git blob 哈希。状态有:`ok`、`missing`、`stale`、`edited`(镜像被人工改过)、`stale-edited`、`orphan`。落后的文档会把镜像读者引回主版本;读主文档根的人能看到每个镜像落后多少。
- **新增 `/llmdoc:translate`**(Codex 侧 `llmdoc-translate`):首次生成、刷新、修复,以及 `--full` 全量重译。只翻译过期或缺失的文件,删除孤儿文件,人工改动只报告不覆盖,每份译文都做结构校验,写入清单;超过约 20 个文件先询问。`--dry-run` 只报告计划。
- **`/llmdoc:update` 刷新 `auto` 镜像**,作为新的最后一步(第 9 步),在水位线步骤之后执行且与之独立。`--no-translate` 可跳过。刷新失败绝不回滚主文档根或水位线,只把结果上限压到 `incomplete`,下次刷新按哈希接着做剩余部分。loop-breaker 现在排除所有文档根和 `.llmdoc.conf`,翻译提交属于纯文档提交。
- **init、team-init、prune、review。** `init`/`team-init` 会询问主语言和镜像,写入 `.llmdoc.conf`,并在验收通过后生成 `auto` 镜像。`prune` 报告镜像的人工改动、孤儿文件、落后程度和各镜像的启动包预算,且从不修改镜像。`review` 从会话的读取根读规则,但引用主文档根路径,并标记"改了镜像却没改对应主文档"的变更。
- **翻译规则。** 路径、链接目标、代码、标识符、路由 glob 和 `- key:` 行原样保留。文档根路径改写为镜像目录,但 `state/` 与 `memory/` 继续指向主文档根。团队基线链接不动:基线的语言由它自己的检出决定(例如 `en` 分支)。
- **辅助脚本** `skills/llmdoc/scripts/llmdoc-lang.sh` 承载所有确定性步骤(`resolve`、`pathspecs`、`status`、`record`、`lint`)。`verify-lifecycle-hooks.sh` 现在还会构造一个中英文 fixture,检查读取根解析、过期判定和 hook 的语言提示行。

契约:`skills/llmdoc/references/languages.md`。

迁移:无需迁移。要给现有项目加镜像:添加 `.llmdoc.conf`,运行 `/llmdoc:translate`(首次运行会翻译整棵树,因此会先询问),并让镜像读者设置 `LLMDOC_LANG`。如果项目的 `CLAUDE.md`/`AGENTS.md` 把 `llmdoc/index.md` 写死为入口,请改为指向 SessionStart 消息里点名的文档根。

## 2.4.0-team.5 — 2026-11-02

### 修复:简洁输出风格下 review finding 被压成一行标签(oc-app 发现)

在设置了 `"outputStyle": "Concise"` 的项目里,`/llmdoc:review` 的每条 finding 只剩严重度、位置和寥寥几个词,没有证据也没有触发场景,对代码审查毫无用处。输出契约只列了 finding 字段却从未要求深度,于是会话级的简洁倾向占了上风。两份 review 契约现在都带有 Finding Detail Contract:每条 `N`/`C` finding 必须包含引用的问题代码(遵从 finding 还要引用规约原文)、具体触发场景、影响和具体修复方案;简洁偏好只作用于结论摘要与段落框架。给不出具体场景的 finding 降级为显式 `note` 或丢弃。新增 `--brief` 参数可显式选择每条 finding 一行的紧凑报告,这是唯一能去掉 finding 细节的方式。

## 2.4.0-team.4 — 2026-09-29

### 修复:惰性 glob 迁移在遗留格式路由文档上被跳过(dogfood 测试发现)

在真实项目上测试 `/llmdoc:update`(oc-app,其 `doc-routing.md` 是遗留的"任务→文档链"自由格式表,没有 Code paths 列)时,run 更新了路由行内容却完全跳过了 glob 回填:没有表结构可填,模型就把迁移当作不适用。两份 update 契约现在明确迁移是惰性但**主动**的——Subsystem Routing 表不存在时就创建它(模板见 `templates.md`),并为本范围触及的子系统添加带 glob 的行;触及子系统本身就是建行的时机。批量迁移未触及的子系统仍被禁止。

## 2.4.0-team.3 — 2026-09-29

### 新增:`/llmdoc:prune` —— 报告优先的收敛工作流(Codex 侧 `llmdoc-prune`)

新的命令/skill 同形对,用于削减累积的文档重量。默认运行是只读报告,以 `dry_run` 结束:重复与重叠(注明保留方与合并方向)、碎片文档、过不了稳定知识门的内容、范围排除违规、从 index/startup/路由表均不可达的孤儿文档、失效路由行、启动包预算状态、过期 doc-gaps。执行需要 `--apply` 或明确确认,只执行确认过的动作清单,并强制移动卫生:每次合并、改名、删除都同步改写全部引用(含路由表的行与 glob)——悬空引用即失败的 prune。

边界:`.llmdoc-tmp/` 的 GC 归 update/init;`llmdoc/state/sync.md` 永不作为目标、水位线永不移动(下次 update 经 loop-breaker 快进纯文档提交);团队基线、`must/team-standards.md`、`reference/team-overrides.md` 永不作为删除候选——可疑的 override 行只上报给 review/update 跟进。两份 README 已记载该工作流;`repo-surfaces.md` 与 `doc-routing.md` 已接入路由。

## 2.4.0-team.2 — 2026-09-29

### 新增:经路由 glob 的文件→文档反查

`must/doc-routing.md` 新增 Subsystem Routing 表(模板加入 `templates.md`),其 `Code paths` 列每行携带仓库根相对 glob。`/llmdoc:update` 现在先确定性地解析候选影响文档集——任一 glob 使 `git diff --name-only ... -- ":(glob)<glob>"` 非空即该行受影响——再用判断修正,并在同一 run 内回填缺失的 glob。`/llmdoc:review` 用同一批 glob 解析受影响子系统。存量文档树惰性迁移:本次范围触及哪个子系统就补哪个的 glob,绝不做一次性批量补齐。本仓自己的 `doc-routing.md` 已携带该表。

### 新增:init 检索验收——context floor

两份 init 契约在宣告成功前新增验收步骤:对调查浮现的子系统建 scratch owner 矩阵(`documented` / `intentionally reconstructable` / `gap`);每个 documented 子系统须通过 2–3 个自然语言检索命中归属文档,且经路由 glob 反查能从一个入口文件和一个叶子文件到达该文档;过宽的 glob 须收窄。未解决且无 doc-gaps 条目的 gap,或双检索均失败的 documented 子系统,把结果态封顶为 `incomplete`。

### 新增:SessionStart 漂移状态行

`session-start.sh` 在冷启动与 resume 上下文中追加只读、fail-open 的漂移提示:HEAD 超出水位线多少提交、多少源码文件变更、存在路由 glob 时约多少路由代码区受影响,并建议 `/llmdoc:update`。纯文档漂移、水位线缺失、历史分叉各有准确的一行提示而非沉默。无网络、无新依赖;任何输入缺失都降级为空提示。

## 2.4.0-team.1 — 2026-09-29

2.4.0-team 系列把上游 llmdoc V3 中不依赖 CLI 的概念回灌进本 V2 fork。所有改动停留在提示词/模板/shell 层:不引入 npx 钩子、不引入 TypeScript 运行时、不做 V3 存储格式迁移。

### 变更:变更集命中是复核义务,不是改写义务

`/llmdoc:update` 与 `llmdoc-update` 现在明确 verified-unchanged 语义:受影响文档对照批次末端状态复核后若论断仍成立,记为**已验证无变化**,不做正文改动;所有受影响文档均验证无变化的 run 仍是成功的 run,仍推进水位线。这消除了"每次 update 都得改点什么"的隐性编造压力。共享引用 `update-and-memory.md` 记载同一规则。

### 新增:检索路由门

`operating-protocol.md` 新增按意图的路由门,在会话首次大范围探索前、以及进入每个新子系统时应用——每种意图只选一个入口(术语 → grep 文档;手上有具体文件 → 经 `must/doc-routing.md` 反查;冷启动 → `index.md`;已知主题 → 子系统索引;已定位文档 → 直接读),之后转用原生工具查精确事实。

### 新增:统一工作流结果态

每个显式工作流(init、team-init、update、review 及即将加入的 prune)结束时必须报告 `success / no_change / dry_run / incomplete / failed` 五态之一,定义集中在 `operating-protocol.md`。四个命令契约及其 Codex 同形 skill 在报告步骤接入各自适用的子集;禁止混合态与静默收窄目标。

### 新增:稳定知识门

`doc-structure.md` 新增写入前判据——这条知识从仓库重建是否昂贵?——附明确的值得写/不值得写清单。可廉价重建的内容被定性为维护负债,成为 update 与 prune 的删除候选。

### 变更:init 先确认版本形态,team 项目移交 team-init

`/llmdoc:init` 与 `llmdoc-init` 现在在动手之前先做一次强制的版本形态确认:询问用户该项目是受共享团队基线仓库管辖(team 版)还是独立项目。选择 team 版则 init 立即停止且不做任何改动,移交给 `/llmdoc:team-init` / `llmdoc-team-init`——后者在同一基础契约之上叠加团队接线。

由于 team-init 的"初始化或改造"步骤会回跳进完整的 init 流程,回跳进入的 run 会跳过该提问——两份 team-init 契约现已明确写出这一点,双向闭合防止循环。init 其余步骤相应重新编号。

目的:team 项目若经普通 init 引导,会静默缺失 fail-closed 基线门禁、`must/team-standards.md` 与偏差登记表;事后改造的代价高于开头多问一个问题。

## 2.3.0-team.5 — 2026-09-09

### 变更:review 上报的每个问题都有编号

`/llmdoc:review` 与 `llmdoc-review` 现在为上报的每个问题分配报告内唯一 ID:原生 finding 为 `N1, N2, …`,遵从 finding 为 `C1, C2, …`(stale-override 共用 `C` 序列),移交给 `/llmdoc:update` 分诊的文档影响信号为 `D1, D2, …`。清单行沿用既有的条目 ID。ID 在各小节内按严重程度排序分配,仅对当次报告有效——跨 run 不稳定。

目的:针对 review 报告的后续指令("修 C2"、"解释 N3"、"把 D1 带进 update")不再依赖位置指代,消除歧义。两份 README 的 review 小节同步记载了该编号方案。

## 2.3.0-team.4 — 2026-09-08

### 修复:`/llmdoc:init` 不再产出 `guides/`(范围排除被过度泛化)

自 2.3.0-team.2 起,`commands/init.md` 中唯一包含 "guide" 一词的句子是开发环境禁令("不得以任何名义创建 project-setup / getting-started / how-to-run-locally 指南"),而 recorder 步骤的产出清单从未正面列出 guides。模型将该禁令过度泛化到整个 `guides/` 类别,导致目录始终为空。`/llmdoc:team-init` 不受影响,因为团队规约会正面要求工作流文档——这正是该缺陷暴露的方式。

两份 init 契约(`commands/init.md`、`skills/llmdoc-init/SKILL.md`)现在明确:guides 是一等产出——每个工作流一篇文档;该排除只移除机器本地的 setup/build/run 内容,绝不移除 `guides/` 类别本身。

### 修复:同一形态的另外三处契约缺口

对所有 command、skill、agent、reference 表面做了同形态审计(有消费方却无正面生产方的工件;可被过度泛化的禁令;command↔skill 平行漂移),发现并修复:

- **`must/doc-routing.md` 没有生产方。** `/llmdoc:review` 的合规检查经由它路由,startup 模板也列出它,但 init 只说"创建少量 MUST 文档"而从未点名。两份 init 契约现在显式创建它,并说明其子系统→文档的路由职能。
- **Codex 侧 `llmdoc-init` 从未收到 2.3.0-team.2 的范围排除。** Claude 命令拿到了禁令(引发 guides 回归),Codex skill 两者皆无,因此 Codex 侧 init 仍可能产出 getting-started 指南。该排除现已镜像写入其调查与文档生成两个步骤。
- **`/llmdoc:update` 只说"仅更新受影响文档",从未说创建文档。** 当变更范围引入尚无归属文档的概念或工作流时,"仅更新"会被读成"不新增文件"。两份 update 契约现在定义"受影响"包含为无归属知识创建新稳定文档(含 guides)。

另将 `llmdoc-review` 与 `/llmdoc:review` 的 guide 路由对齐(经由 `must/doc-routing.md` 与 `llmdoc/index.md`)。

## 2.3.0-team.3 — 2026-08-25

### 修复:SessionStart hook 在 Claude Code 下执行失败(`/skills/...: No such file or directory`)

`hooks/hooks.json` 通过 `$PLUGIN_ROOT` 引用插件目录,但该变量只有 Codex 会导出;Claude Code 导出的是 `CLAUDE_PLUGIN_ROOT`。于是变量展开为空字符串,所有 SessionStart hook(startup/clear、resume、compact)都会去执行 `/skills/llmdoc/templates/session-start.sh` 并以非阻塞方式失败——llmdoc 的启动/恢复上下文被静默丢弃,始终未注入。

现在每条 hook 命令在运行时探测插件目录,兼容两个运行时的新老版本:

```sh
ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$ROOT" ] || ROOT="$PLUGIN_ROOT"; "$ROOT"/skills/llmdoc/templates/session-start.sh <mode>
```

无论运行时是把 `CLAUDE_PLUGIN_ROOT` 注入为环境变量(当前 Claude Code)、对 `${CLAUDE_PLUGIN_ROOT}` 做字面文本替换(旧版 Claude Code),还是导出 `PLUGIN_ROOT`(Codex),该写法均可正常工作。

## 2.3.0-team.2 — 2026-08-24

### 变更:开发者本机环境改为明确的收录范围排除项

`llmdoc` 不再记录「如何在开发者自己机器上搭建、构建、启动项目」。`skills/llmdoc/references/doc-structure.md` 新增 `Scope exclusions` 一节——这是一个刻意留白、后续可继续追加排除项的分类,首条明确排除:

- 工具链位置与本机路径(SDK/JDK home、包管理器 settings 文件、凭据存储);
- 构建 / 测试 / 运行命令行及其参数集;
- 本地启动配置(环境变量、JVM 或 CLI 参数、profile 开关、本地端口、配置中心地址);
- 任何名字的「getting started」/「项目搭建」/「本地怎么跑」指南。

**理由。** 这些取值因机器、因个人偏好而异,写成 tracked 文档天然对多数读者是错的。更糟的是它并非惰性内容:一份被记录下来的搭建方式会持续施加「向某一个人的环境收敛」的压力——想用不同启动配置的开发者,要么与文档对抗,要么花 context 去和它调和。与此同时每个读者都要为它付冷启动预算,而已经有可用环境的读者一无所得。团队真正共享的部分属于项目自己的 `README`/`CONTRIBUTING`;本机部分属于个人工具(shell profile、IDE 启动配置、个人 agent skill)。llmdoc 两者都不引用——**留一个指针也仍然是一条需要维护的断言**。

**边界。** 排除的是操作步骤与本机取值,不是构建文件本身。构建文件承载的架构事实仍完全在范围内:模块图与依赖方向、权威配置源是谁、产出物、部署拓扑。判据是**记录事实,不记录操作**——「运行期配置从 X 加载,而非仓内 resources」在内;「export Y 然后跑 Z」在外。

**逐阶段落地**(规则只定义一次,其余位置引用而非复述):

- `commands/init.md`:调研不得切出「开发者环境」主题,不得花预算推导搭建步骤、命令行或启动参数;第 4 步不得以任何名字创建搭建指南;
- `commands/update.md`:要求补充构建/启动文档的信号走 **discard** 出口,不进 doc-gap——排除项之下不存在需要关闭的缺口;`recorder` 在变更范围命中这类存量文档时执行删除,而不是刷新其本机取值;
- `agents/investigator.md` + `.codex/agents/llmdoc-investigator.toml`:根本不去收集这类证据——它永远无法被提升为文档,收集本身就是纯 context 消耗;
- `agents/recorder.md` + `.codex/agents/llmdoc-recorder.toml`:不写、不链接到它所在的位置,并在同一次运行中连同 index 与交叉引用一起删除存量文档;
- `llmdoc/architecture/init-investigation-orchestration.md`:新增不变量——覆盖度检查不得把「缺搭建指南」判定为盲区。

同步更新:两份 README(结构一节下新增「明确不收录:开发者本机环境」子节)。

## 2.3.0-team.1 — 2026-08-21

### 新增:`/llmdoc:review` 两层代码审查(command + Codex skill)

新增 `commands/review.md`(Claude Code command `/llmdoc:review`)与 `skills/llmdoc-review/SKILL.md`(Codex helper skill `llmdoc-review`),在原生 review 之上叠加 llmdoc 规范遵从审查:

- **两层审查**:原生 pass(正确性 / 并发 / 错误处理 / 安全 / 测试,正常判断力)+ 规范遵从 pass(对照项目 llmdoc 规约与团队基线);
- **遵从 finding 必须引用成文规约**(文件 + 小节或条目 ID),给不出引用的降级为原生 finding 或意见——与本版本的可证伪性原则同构;
- **团队基线感知**:`llmdoc/must/team-standards.md` 存在**且**含机读行 `- team-baseline-path:` 即视为已声明基线;基线声明了但不可读时审查可继续(只读),但报告开头必须声明「未加载团队规约」且遵从层标记为不完整,严禁凭记忆重构团队规约;文件存在但缺机读行 = 畸形声明,作为文档缺陷上报;
- **偏离登记豁免**:`reference/team-overrides.md` 已登记的偏离不报违规,但登记原因不再成立时报 `stale-override`;未登记的偏离一律算违规(即使存量代码同样偏离);
- **清单逐条判定**:存在适用自检清单(如团队 T 项 / 项目 A 项)时按条目 ID 输出 pass / fail / not-applicable;
- **只读不变量**:审查永不改文件;发现的文档缺陷作为分诊输入交给 `/llmdoc:update`;
- 范围解析复用 update 的 git plumbing 约定:默认审未提交改动,`--against REF`(基于 merge-base,排除上游提交)、`--range`、`--commits`(拒绝 merge commit)、`--staged`、`--working-tree`。

同步更新:两份 README、`skills/README.md`、`llmdoc/reference/repo-surfaces.md`、`llmdoc/must/doc-routing.md`、`.codex-plugin/plugin.json`(defaultPrompt 增加 review 入口;Codex 插件按 `skills/` 目录自动发现新 skill)。

### 新增:`/llmdoc:team-init` 团队规约 init(command + Codex skill)

新增 `commands/team-init.md`(`/llmdoc:team-init`)与 `skills/llmdoc-team-init/SKILL.md`(`llmdoc-team-init`)。标准 `/llmdoc:init` 保持纯净不变;团队项目改用 team-init,它在标准 init 契约之上叠加团队接线:

- **询问而非猜测**:init 时询问用户团队规约仓的位置(也可作为参数传入),不做探测;询问时提醒**同级约束**——规约仓必须克隆为项目根的同级目录,因为所有引用都是相对项目根的 `../<目录名>/...` 路径,只接受同级形式;仓库现居他处时要求先克隆/移动到同级再继续。fail-closed:声明路径的 `index.md` 不可读时整个命令停止、零改动;严禁在基线缺席时凭记忆或通用模板脚手架团队文件;
- **团队接入脚手架**:生成 `must/team-standards.md`(fail-closed 门禁 + 机读声明行 `- team-baseline-path: <同级路径>` + 团队必读清单 + 团队↔项目对照表)与 `reference/team-overrides.md`(偏离登记表),内容取自团队仓自带 `templates/`(`references/templates.md` 的通用模板仅作无模板基线的兜底);门禁写为 `startup.md` 第 0 步;
- **双模式**:无 `llmdoc/` 时执行完整 init 工作流 + 团队增强;已有 `llmdoc/` 时仅 retrofit 团队接线,不重新生成已正确的文档;
- **调研顺序约束**:investigator 先读基线规约再看代码,且每个 investigator prompt 都携带该上下文——否则会把偏离当成项目风格记录下来;
- **增量原则**:项目文档只写项目专有增量,团队规约按相对路径引用、不复制;核实过的偏离(引用规约条目 + 当前仍成立的原因)落入偏离登记表,存疑的写成带关闭条件的 doc-gap;项目清单条目遵循基线的 ID 分域约定;
- **基线只读不变量**:`doc-structure.md` 新增 "Team baseline layer" 一节定义双层知识模型;recorder(agent + Codex TOML)新增规则——声明的基线仓永远只读,其相对路径引用不算悬空引用,门禁文案不算过时断言,防止 `/llmdoc:update` 误伤团队接线;worker 新增门禁继承——即使调用方引用了具体文档,也必须先遵守 fail-closed 门禁。

机读声明行 `- team-baseline-path:` 同时是 `/llmdoc:review` 遵从层的解析锚点。全部表面保持通用,不硬编码任何团队仓名称;`hmbird-llmdoc` 仅作为示例出现。

### 新增:`.llmdoc-tmp/` 确定性清理机制

上游对临时产物只有"可以删"的许可,没有任何主动清理。本版本加入三条确定性规则(零模型成本):

- **update 终末 GC**:`/llmdoc:update` 成功推进水位线后,删除 `.llmdoc-tmp/investigations/` 下 recorded `Range:` tip 已是新水位线祖先的报告(证据已消费),以及 recorded revision 已不存在于仓库的报告;未推进水位线的运行完全跳过 GC;
- **init 重建清场**:`/llmdoc:init` 修复既有骨架时,删除按自身元数据判定过期(revision 缺失、Reuse Conditions 不再成立)的调查报告;
- **stop.sh 日志自清理**:写入新日志前 `find ... -mtime +7 -delete`,清掉 `.llmdoc-tmp/hooks/` 下 7 天以上的 `stop-*.json`。

`.llmdoc-tmp/` 从不被 git 跟踪,删除即终态,无归档负担。update 报告项新增 tmp-GC 结果。

### 破坏性变更:移除叙事性过程记忆(reflection / decision / lessons-learned)

llmdoc 不再存储任何叙事性过程记忆。`llmdoc/memory/` 收敛为唯一文件 `doc-gaps.md`。

**动机。** 稳定文档的断言可以对照仓库现状证伪,而"关于一段已消失过程的叙事"(reflection)不可证伪:写下时就错的归因会永远错下去,且旧协议要求把 reflection 当作质量输入来读,错误叙事会持续污染后续任务。decision 文档同理——仍然成立的决定本质是系统的现状事实,应写进对应稳定文档的正文("X 刻意不存在,因为 Y"),而不是独立的决策档案。反思这个**动作**保留,但它的产出只允许是可验证的修改。

**新机制:过程信号三出口分诊(signal triage)。** `/llmdoc:update` 第 5 步由"写 reflection"改为分诊。信号来源包括 worker 的 `Process Signals` 上交、`/llmdoc:review` 上报的文档缺陷、失败的命令/测试、用户纠正、返工痕迹、与文档断言矛盾的证据。每个信号进入且仅进入一个出口:

1. **fix now** — 能对照当前仓库核实的文档缺陷(断言错误、路由缺失、契约含糊),当场修复;
2. **doc-gap** — 真实但本次修不了,写入 `memory/doc-gaps.md`,必须带可验证的关闭条件;
3. **discard** — 无法归因到可验证文档缺陷的一律视为噪声,不允许"先存着以后看"。

**移除的表面:**

- `agents/reflector.md`、`.codex/agents/llmdoc-reflector.toml`(reflector agent 整体移除)
- `skills/llmdoc/references/lessons-learned.md` 及 `/llmdoc:update` 原第 7 步 "active-memory archive check"(count>5 触发的 lessons-learned 蒸馏 + archive/ 搬迁机制整体移除)
- `llmdoc/memory/reflections/`、`llmdoc/memory/decisions/` 从目录骨架与所有契约中移除
- 本仓库 dogfood 的两篇既有 reflection(其晋升候选早已全部落进 `context-lifecycle.md` 等稳定文档,剩余价值为零;git 历史即归档)

**修改的表面:**

- `commands/update.md` / `skills/llmdoc-update/SKILL.md`:第 5 步改为信号分诊,原第 7 步删除并重新编号,报告项由 reflection/archive 改为分诊结果
- `skills/llmdoc/references/update-and-memory.md`:Reflection protocol 段替换为 Process-signal triage 段;Memory ownership 收敛为 doc-gaps 单文件,并写入"memory 无永久居民"不变量
- `skills/llmdoc/references/doc-structure.md`、`templates.md`、`operating-protocol.md`、`design-goals.md`、`codex-cli-hooks.md`、`skills/llmdoc/SKILL.md`:同步移除 reflection/decision/lessons 相关协议
- `agents/worker.md` / `llmdoc-worker.toml`:输出字段 `Reflection Handoff` 更名为 `Process Signals`,交由调用方分诊
- `agents/investigator.md`、`agents/recorder.md` 及对应 TOML:移除 reflection 阅读要求;recorder 的 memory 所有权收敛为 doc-gaps.md
- `skills/llmdoc/templates/stop.sh`:count>5 归档提醒改为"memory/ 出现 doc-gaps.md 以外文件"的污染告警
- `skills/llmdoc/templates/session-start.sh`:冷启动指引不再要求读取 lessons-learned.md / reflections
- `commands/init.md` / `skills/llmdoc-init/SKILL.md`:骨架由 `memory/reflections/` + `memory/decisions/` 改为 `memory/doc-gaps.md`
- `README.md`、`README.zh-CN.md`、`AGENTS.example.md`、`CLAUDE.example.md`、`skills/README.md`:公开叙述同步
- 本仓库 dogfood `llmdoc/` 文档全量同步(index、startup、must/、architecture/、guides/、reference/)

### 既有项目迁移指引

1. 对每篇现存 reflection 做一次终审分诊:教训已被稳定文档吸收或已失效的直接删除;仍然有效但未落地的,把结论翻译成对应稳定文档的现状陈述,或写成带关闭条件的 doc-gap。
2. `memory/decisions/` 下的决定:仍然成立的写进相关稳定文档正文;前提已失效的直接删除。
3. 删除 `memory/lessons-learned.md` 与 `memory/archive/`(先把其中仍有效的规则按第 1 条处理)。
4. 完成后 `llmdoc/memory/` 应只剩 `doc-gaps.md`。所有删除无需另行备份——git 历史即归档。

### 版本与版本号方案

- `.claude-plugin/plugin.json`、`.codex-plugin/plugin.json`:`2.3.0` → `2.3.0-team.1`。
- 本分叉采用**上游锚定式版本号** `<上游基线版本>-team.<分叉迭代号>`,不再使用独立主版本号(曾短暂命名为 3.0.0,已弃用)——独立版本号会与上游未来的版本序列冲突,无法从版本号读出对应的上游基线。
- 规则:分叉自身迭代只递增末位(`2.3.0-team.2`、`.3`…);rebase 到新的上游版本后重置为 `<新基线>-team.1`(如上游发布 2.4.0 → `2.4.0-team.1`)。
- 判别:版本号**带 `-team` 后缀 = 本分叉,纯上游版本号 = 上游原版**。安装与切换 SOP 中的版本核对均以此为准。
- 注意 semver 语义:按严格 semver 比较,`2.3.0-team.1` 的优先级**低于** `2.3.0`(预发布后缀规则)。当前 Claude Code / Codex 插件市场按源安装、不做跨源版本比较,无实际影响;但未来引入任何自动版本比较的工具链之前,需先处理这一点。

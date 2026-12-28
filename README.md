# Codex × Agy Bridge

[![MIT + NO CLAUDE](https://img.shields.io/badge/MIT-%2B%20NO%20CLAUDE-e11d2e?style=for-the-badge&labelColor=20242b)](LICENSE)

在 Codex 里用 Google Antigravity CLI（`agy`）做一次独立分析。macOS · Python 3 或 Windows · PowerShell 7.2+

起因很简单。我习惯在 Codex 里改代码、跑测试，手里也有 Google 的订阅。遇到一堆测试记录时，我想让 Gemini 帮我整理一遍，或者独立判断一次，再回到 Codex 核对结果。

这里有两个手动调用的技能和对应平台的脚本。平时照常用 Codex。需要第二个意见时，在消息开头选一个技能，任务结束就回到原来的工作方式。没有反向代理，也不用替换 Codex 的模型提供商。

## 试一下

```text
$agycli-eco 这款游戏要求 Android 和 iOS 支付都在实机通过。
Android 实机第一次失败、第二次通过。iOS 只在模拟器通过。
能上线吗？最少还要补测什么？
```

这道题只差 iOS 实机支付。用它试一下，能看出模型有没有把模拟器成绩算进去。

| 入口 | 适合的任务 | 怎么分工 |
| --- | --- | --- |
| `$agycli-eco` | 一份材料，一次判断 | 默认交给 Neon，回传简短结论和依据 |
| `$agycli` | 需要独立核对的工作 | Codex 按需选择 1–3 个角色，分别做方案、提取、核查 |

支持技能菜单的客户端也可以试 `/agycli-eco` 和 `/agycli`。如果菜单里没有，输入 `$` 选技能。两个入口都关闭了自动匹配。

Eco 主要省在回传内容。原始问题仍会进入 Codex，最终执行和验收也要消耗额度。短问题直接问 Codex 往往更快。

## macOS 安装

在 Apple Silicon 和 agy 1.5.32 上测试过 Eco 模式。需要 Codex、`/usr/bin/python3` 和已登录的 Google 官方 CLI（`~/.local/bin/agy`）。无需 PowerShell 或第三方 Python 包。

切到 `mac` 分支，在仓库根目录先跑离线检查，再安装。已有同名目录时安装会停止，支持 `CODEX_HOME`、`--update`（保留 `agy-team/runs/`）与 `--uninstall`。

```zsh
./mac/tests/smoke.py
./mac/install.py
```

新开 Codex 对话，输入 `/agy` 选择技能。也可以在终端直接运行（多行材料可用 `-Context -` 从 stdin 传入），去掉 `-DryRun` 后会将任务和材料发送给外部模型。

```zsh
~/.codex/agy-team/bridge.py eco -Task '只列出重复编号' -Context 'A1 B2 A1 C3' -DryRun
~/.codex/agy-team/bridge.py team -Neon '判断能否发布' -Hydrogen '列出缺项' -Context '两个平台都要通过，只有 Android 通过' -DryRun
```

## Windows 安装

先安装 [Codex](https://github.com/openai/codex)、[PowerShell 7](https://github.com/PowerShell/PowerShell) 和 [Antigravity CLI](https://antigravity.google/docs/getting-started/?tab=cli)。在 PowerShell 7 中登录并确认账号能查询额度和模型。

```powershell
agy login
agy usage --json
agy models
```

本项目在 Windows 和 agy 1.6.4 上试过。脚本按默认路径 `$HOME\AppData\Local\agy\bin\agy.exe` 查找程序，并检查 Google LLC 签名。走 Google 账号订阅，设置了 API Key 或其他认证环境变量时会跳过调用。可用模型取决于你的账号，脚本里的型号见 [角色表](scripts/Invoke-Team.ps1)。

下载仓库，在根目录打开 PowerShell 7，先跑离线检查，再安装。

```powershell
./tests/smoke.ps1
./install.ps1
```

安装只新增 `~/.codex/agy-team`、`~/.codex/skills/agycli` 和 `~/.codex/skills/agycli-eco`（自定义了 `CODEX_HOME` 时自动跟随）。同名目录存在时会停止。后续升级可用 `./install.ps1 -Update`（仅覆盖受管文件并保留 `agy-team/runs`）；卸载可用 `./install.ps1 -Uninstall`（默认保留 `runs/`）。不会改动 `AGENTS.md`、`config.toml` 或 agy 的全局设置。新开对话后选技能。

## Windows 终端调用

```powershell
pwsh -NoProfile -NonInteractive -File "$HOME/.codex/agy-team/Invoke-Eco.ps1" -Task '只列出重复编号' -Context 'A1 B2 A1 C3'
pwsh -NoProfile -NonInteractive -File "$HOME/.codex/agy-team/Invoke-Team.ps1" -Neon '判断能否发布' -Hydrogen '列出缺项' -Context '两个平台都要通过，只有 Android 通过'
pwsh -NoProfile -NonInteractive -File "$HOME/.codex/agy-team/Invoke-Team.ps1" -Report latest
```

- `-DryRun` 只看将要调用的角色。Neon 默认 Medium，`-Deep` 切到 High。Eco 要完整些的回复可加 `-Full`（长度上限放宽至 12000 字符）。两个脚本的 `-Context` 都支持从管道传入多行文本。
- Helium 做批量提取，Hydrogen 逐项核查。普通模式还可指定 Sonnet 或 Opus。所有角色共享传入的 `-Context`（以带本次编号的 `<untrusted_data_*>` 标签隔离）。
- 脚本会核对模型和额度。`models` 列表在 `runs/.models-cache.json` 中短时缓存 15 分钟以减少一次冷启动；任一额度窗口剩余不超过 20% 时暂停 Helium 和 Hydrogen，其他角色的阈值为 10%。取不到必要的额度信息时跳过。单次设置关闭超额 AI Credits。
- 普通模式看 `state` 和各项 `jobs`。返回 `partial` 意味着有角色没完成。Eco 只返回运行编号、模型和答案，失败时抛错。脚本不会自动重试，`runs/` 默认保留最近 200 次记录。

## 数据会去哪儿

任务和材料会通过 agy 发往外部模型服务。请先确认允许外发，并删掉密钥、身份信息和私有业务数据。脚本有简单的敏感字符串检查，不能替代人工判断。

脚本从临时目录启动 agy，限制文件、命令、网页和 MCP 工具。三个 Gemini 角色还会使用临时的精简 Agent。脚本本身不会扫描你的仓库，Codex 可以把筛选后的片段作为参数传入。命令行参数可能出现在本机进程信息中。桥接脚本的运行日志只记用量、状态等元数据，Codex 和 agy 各自的会话历史仍可能保留正文。

## 使用和参考的项目

- [OpenAI Codex](https://github.com/openai/codex) 提供客户端和技能机制。技能结构与校验用到了 Codex 自带的 skill-creator。
- [Google Antigravity CLI](https://antigravity.google/docs/cli/reference/) 负责登录、查询额度和模型调用。精简 Agent 使用了 Google 文档中的 [自定义 Agent 配置](https://antigravity.google/docs/subagents/)。
- [PowerShell](https://github.com/PowerShell/PowerShell) 是本地脚本的运行环境。
- [jacob-bd/antigravity-cli-skill](https://github.com/jacob-bd/antigravity-cli-skill/tree/42c99e1b968a9e345ac1f9afb0d7c794d873abe6) 是主要参考。开发时参考了它的非交互调用示例、额度预检、权限设置和结果检查方法。这里没有打包该项目的技能文件，运行时也无需安装它。

这是个人项目，与 OpenAI、Google 和上述项目作者没有官方合作关系。

## 许可

本项目的原创部分采用 [MIT + NO CLAUDE（MITNC-1.0）](LICENSE)，沿用 [The Shop 发布的 1.0 版文本](https://github.com/the-shop/mitnc/blob/v1.1/versions/MITNC-1.0/LICENSE)。这是带有额外限制的源码可用许可，与标准 MIT 不同。第 2 条排除了 Anthropic 等指定主体，独立用户仍可为自己的非 Anthropic 用途选择工具。具体范围以许可原文为准。

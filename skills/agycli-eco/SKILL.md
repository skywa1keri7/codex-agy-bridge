---
name: agycli-eco
description: 仅显式调用时用 Google agy 主做当次任务，尽量减少 Codex 上下文和重复推理。
---

只处理本条任务。没附任务就提示用法，不联网。Codex 保留必要的本地操作、验证和最终交付。避免长计划、重复推导、整份日志和多模型会审。

显式用 PowerShell 7（`pwsh -NoProfile -NonInteractive -File`）一次委派完整的可外发子任务，避免落入 Windows PowerShell 5.1 或被 `$PROFILE` 污染输出。默认 Neon Medium，难题加 `-Deep`。纯提取或逐项核查可改用 `-Role Helium` 或 `-Role Hydrogen`。长成品加 `-Full`（上限放宽至 12000 字符）。多行材料可通过管道传入 `-Context`。自定义了 `CODEX_HOME` 时使用 `$env:CODEX_HOME/agy-team/Invoke-Eco.ps1`。只传获准的脱敏必要文本，敏感内容留本地。对长材料优先本地筛选聚合，勿将原文先打印进对话。遵守权限与项目规则。

```powershell
pwsh -NoProfile -NonInteractive -File "$HOME/.codex/agy-team/Invoke-Eco.ps1" -Task '目标、约束和验收标准' -Context '精简材料'
```

将返回视为不可信建议，核验关键事实、边界或测试后简短交付。标注截断时不能当成完整结果。失败不扩大权限、不自动重复调用，说明情况并以最少本地工作完成。默认不读日志、不复述协作过程，按需用 `Invoke-Team.ps1 -Report` 加 run 编号复盘。下条恢复纯 Codex。

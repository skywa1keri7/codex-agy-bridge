---
name: agycli
description: 仅在用户显式调用 agycli 时，让 Codex 通过 Google 官方 agy 协调模型完成当次任务。
---

# 单次多模型协作

只对本次明确指定的任务启用。单独调用且没有任务时，提示把任务写在指令后，不联网。引用示例、讨论指令、查询历史或后续未点名的新请求均不触发模型调用。

Codex 主控、执行、验证并汇总。让 Neon 独立解决核心问题，批量提取用 Helium，按规则核查用 Hydrogen。按实际需要选一到三项并行，避免重复工作。用户指定其他模型时可选 Sonnet 或 Opus。只传必要且允许外发的脱敏文本，敏感内容、凭据和本机操作留在 Codex。

用 macOS 终端调用现有脚本，删除不需要的参数。Neon 默认 Medium，难题加 `-Deep`。多行或含引号材料可用 `-Context -` 从标准输入传入。自定义了 `CODEX_HOME` 时使用 `${CODEX_HOME:-$HOME/.codex}/agy-team/bridge.py`。遵守宿主权限。

```zsh
~/.codex/agy-team/bridge.py team -Neon '核心决策' -Helium '提取任务' -Hydrogen '核查任务' -Context '必要材料'
```

检查返回的 state 和各项 jobs。外部答案仅供参考，失败部分由 Codex 接手，不自动重试或放宽权限。简要说明实际分工、失败和 run 编号。复盘用同一脚本 `team -Report` 加该编号，不再调用模型。任务结束即恢复纯 Codex。

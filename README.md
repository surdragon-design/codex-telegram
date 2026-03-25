# codex-telegram

把 Telegram bot 接到 OpenClaw，并让指定 bot 走 `codex-cli/gpt-5.4`。

这套方案已经在我的环境里跑通，最终架构是：

`Telegram bot -> OpenClaw -> codex-cli/gpt-5.4`

不是 `codex-acp`。

原因：

- OpenClaw 当前版本对 Telegram 的持久 ACP 绑定主要支持 topic/thread 场景。
- Telegram 私聊 DM 场景下，直接把 bot 绑到 `codex-acp` 不适合当前这套部署。
- 对 Telegram 私聊来说，`codex-cli` 是更稳的落地方式。

## 当前方案

- `default` Telegram bot 继续走主 OpenClaw agent（`main`）。
- 第二个 Telegram bot（例如 `codex-bot`）单独绑定到 `codex` agent。
- `codex` agent 不走 ACP，直接使用 `codex-cli/gpt-5.4`。

## 目录

- [`examples/openclaw.telegram.codex-cli.json`](examples/openclaw.telegram.codex-cli.json): 可直接参考的 OpenClaw 配置片段

## 前提

- 已安装 OpenClaw
- 已安装 Codex CLI
- `codex` 命令可用，或你知道它的绝对路径
- 至少两个 Telegram bot token

## 推荐接法

1. 保留现有主 bot 给 `main`
2. 新建第二个 bot 专门给 `codex`
3. 在 OpenClaw 里配置 `agents.defaults.cliBackends.codex-cli.command`
4. 新增 `codex` agent，模型设为 `codex-cli/gpt-5.4`
5. 给 Telegram `accounts.codex-bot` 配第二个 token
6. 用 `bindings` 把 `telegram/codex-bot` 路由到 `codex`

## 关键配置

### 1. CLI backend

```json
{
  "agents": {
    "defaults": {
      "cliBackends": {
        "codex-cli": {
          "command": "/absolute/path/to/codex"
        }
      }
    }
  }
}
```

### 2. Codex agent

```json
{
  "agents": {
    "list": [
      {
        "id": "codex",
        "workspace": "/workspace/path",
        "model": {
          "primary": "codex-cli/gpt-5.4"
        },
        "identity": {
          "name": "Codex"
        }
      }
    ]
  }
}
```

### 3. Telegram 多 bot 路由

```json
{
  "bindings": [
    {
      "agentId": "main",
      "match": {
        "channel": "telegram",
        "accountId": "default"
      }
    },
    {
      "agentId": "codex",
      "match": {
        "channel": "telegram",
        "accountId": "codex-bot"
      }
    }
  ],
  "channels": {
    "telegram": {
      "enabled": true,
      "botToken": "${TELEGRAM_BOT_TOKEN}",
      "dmPolicy": "pairing",
      "groupPolicy": "open",
      "streaming": "partial",
      "accounts": {
        "codex-bot": {
          "botToken": "${TELEGRAM_CODEX_BOT_TOKEN}",
          "dmPolicy": "pairing",
          "groupPolicy": "open",
          "streaming": "partial"
        }
      }
    }
  }
}
```

## 验证

重启 OpenClaw 后，日志里应看到两个 provider：

- `@<main bot username>`
- `@<codex bot username>`

然后给 `codex-bot` 发一句：

`你现在底层模型是什么`

如果配置正确，它应该不再自称 Gemini，而会落到 `codex-cli/gpt-5.4`。

## 已踩坑

- 不要把 Telegram 私聊 DM 当成 `codex-acp` 持久 binding 来配。
- 不要只把 agent 命名成 `codex` 就以为它真的在跑 Codex。
- 如果 systemd 环境下 `codex` 找不到，给 `cliBackends.codex-cli.command` 写绝对路径。

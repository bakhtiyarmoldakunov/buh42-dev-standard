---
name: mr-description-no-claude-attribution
description: Buh42 просил не ставить строку «🤖 Generated with Claude Code» в описания запросов на слияние (GitLab buh42-crm)
metadata:
  type: feedback
  modified: 2026-11-30T15:36:12.803Z
---

В описания запросов на слияние (overview) в GitLab buh42/buh42-crm не добавлять строку «🤖 Generated with Claude Code» и ссылку на сессию под ней. Пользователь Buh42 попросил убрать её из !114 30.11.2026 («В overview убери 🤖 Generated with Claude Code»).

**Why:** запросы читает и проверяет ревьюер пользователя; причину он не назвал.
**How to apply:** описание запроса заканчивать содержательным текстом без хвоста атрибуции. Про сообщения коммитов пользователь не говорил (моя трактовка: там строки окружения остаются, пока он не скажет иначе). См. [[buh42-crm-mcp-migration]].

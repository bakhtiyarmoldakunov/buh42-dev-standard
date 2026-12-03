# Тестовый стенд

## Два стенда

1. **TARDIS** (`C:\projects\tardis`): база `C:\Users\user\Documents\tardis`, исходники `1c-config`, тестовое расширение ТардисТесты (`tests/cfe`, префикс ТТ_). Настройки базы — `tardis/v8-project.json.example` (скопировать в `.v8-project.json`). Инструкция ИИ проекта — `tardis/CLAUDE.md`.
2. **Бух42.CRM локально** (`C:\Бух42\mcp-local`): база CRM, базы БП/УТ/УНФ/ЗУП/КА для MCP, IIS-публикация.
   - Эталонная тестовая база: `scripts/download-baseline.ps1` (качает baseline.1CD из пакетов GitLab, проверяет SHA256; токен берётся из хранилища git).
   - Публикация баз в IIS: `scripts/setup-iis.ps1`, откат `scripts/rollback-iis.ps1`.
   - Развёртывание CRM: `scripts/crm-setup.ps1`, изоляция от внешних сервисов: `scripts/isolate-crm.ps1` (очищает токены и адреса в копии), проверка изоляции `scripts/isolation-audit.ps1`.
   - Юнит-тесты: `scripts/run-ut.ps1`, настройки YAxUnit `scripts/yax.json`.
   - Проверка стенда: `scripts/stand-check.ps1`, `stand-check2.ps1`.

Скрипты написаны под пути основного компьютера (`C:\Бух42\mcp-local`); на новом компьютере держать те же пути.

## Правила

- Тесты — с `/AllowExecuteScheduledJobs -Off`.
- Перед тестами база изолирована (`isolate-crm.ps1`), иначе уйдут реальные письма и сообщения.
- Безопасный режим расширений снимает пользователь сам.

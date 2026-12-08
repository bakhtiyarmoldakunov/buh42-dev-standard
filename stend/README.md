# Тестовый стенд

## Два стенда

1. **TARDIS** (`C:\projects\tardis`): база `C:\Users\user\Documents\tardis`, исходники `1c-config`, тестовое расширение ТардисТесты (`tests/cfe`, префикс ТТ_). Настройки базы — `tardis/v8-project.json.example` (скопировать в `.v8-project.json`). Инструкция ИИ проекта — `tardis/CLAUDE.md`.
2. **Бух42.CRM локально** (`C:\Бух42\mcp-local`): база CRM, базы БП/УТ/УНФ/ЗУП/КА для MCP, IIS-публикация.
   - Эталонная тестовая база: `scripts/download-baseline.ps1` (качает baseline.1CD из пакетов GitLab, проверяет SHA256; токен берётся из хранилища git).
   - Публикация баз в IIS: `scripts/setup-iis.ps1`, откат `scripts/rollback-iis.ps1`.
   - Развёртывание CRM: `scripts/crm-setup.ps1`, изоляция от внешних сервисов: `scripts/isolate-crm.ps1` (очищает токены и адреса в копии), проверка изоляции `scripts/isolation-audit.ps1`.
   - Юнит-тесты: `scripts/run-ut.ps1`, настройки YAxUnit `scripts/yax.json`.
   - Проверка стенда: `scripts/stand-check.ps1`, `stand-check2.ps1`.
   - Базы MCP и расширение MCP 1.0.0.86 одной командой: `scripts/get-bases.ps1` (список в `bases.json`: ut, unf, zup, ka и `mcp-ext` — файл .cfe в `C:\Бух42\mcp-local\releases`). Демо-БП в реестре нет.
   - Дальше по порядку: `update86.ps1` (расширение 1.0.0.86 в базы; в выложенных базах прежняя версия), `setup-iis.ps1`, `set-mcp-pass.ps1 -CrmUser claude -McpLogin <логин>` (служебный пользователь MCP во всех базах и константа CRM; пароль случайный, не выводится; без БП — `set-mcp-pass-one.ps1` по одной базе), `link-catalog-user.ps1`, `crm-ka.ps1` (база ka в CRM), проверка `mcp-ping.ps1`.
   - Прочее для MCP: `tech-user.ps1`, `rotate-mcp-pass.ps1` (смена пароля), `tpl-list.ps1`/`tpl-add.ps1` (сервисные операции в копии CRM), `log-tail.ps1` (журнал CRM), `orgs.ps1` (организации через MCP).

Скрипты написаны под пути основного компьютера (`C:\Бух42\mcp-local`); на новом компьютере держать те же пути.

## Компьютер с малым диском C: или без прав администратора

Проверено на 42BISH-001008 (04.12.2026): на C: 10 ГБ свободно, учётная запись без прав администратора, проекты на D:.

- Папки кладутся на D:, а на C: делаются ссылки-переходы (права администратора не нужны), чтобы скрипты работали без правок:
  ```
  mkdir D:\Tools, D:\Бух42
  cmd /c mklink /J C:\Tools D:\Tools
  cmd /c mklink /J C:\projects D:\projects
  cmd /c mklink /J C:\Бух42 D:\Бух42
  ```
- Навыки и агенты: сначала создать `%USERPROFILE%\.claude\skills` и `agents`, потом копировать каждую папку навыка отдельно (`Copy-Item <src>\* <dst>\` в несуществующую папку сваливает файлы в одну кучу).
- Java 21: архив Temurin (`https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jdk/hotspot/normal/eclipse`) распаковать в `C:\Tools\jdk`, `JAVA_HOME` и `PATH` пользователя.
- Python 3.11.9: установщик python.org без прав администратора падает (код 3, 0x80070642). Ставить переносимый пакет NuGet: `https://www.nuget.org/api/v2/package/python/3.11.9`, папку `tools` из архива — в `C:\Tools\python311`. venv и pip в нём работают.
- gh: архив `gh_*_windows_amd64.zip` с GitHub в `C:\Tools\gh`.
- Answer42 0.5.13 с патчем для файловой базы собирается на месте по `docs/clean-machine.md` из onec-ai-dev-bootstrap (патч лежит там же, в `patches/`), копировать с другого компьютера не нужно. Вместо `py -3.11` — `C:\Tools\python311\python.exe`.
- Навыки 1С: `cc-1c-skills` на ревизии `c9a551b8`, `switch.py claude-code --runtime powershell --project-dir <staging>`, из staging копировать выбранный список в `<проект>\.claude\skills`.
- Платформу 1С, EDT и лицензии ставит пользователь с правами администратора.
- Новая файловая база TARDIS из `1c-config` не проходит `/UpdateDBCfg`: «Длина ключа индекса превышает максимально допустимую» (регистр ЧатБоты_Файлы, индексируемый ресурс ID строка 500 вместе с измерениями). Размер страницы 32k не помогает. Для стенда исходники копируются в `C:\Бух42\stand-src\tardis-1c-config`, и в копии у ресурса ID ставится `DontIndex` (по согласию пользователя 04.12.2026). Репозиторий и прод не меняются.
- Тесты TARDIS без METR: `1cv8c ENTERPRISE /F <база> /AllowExecuteScheduledJobs -Off /C"RunUnitTests=<yax.json>"`, в `yax.json` все модули `tests/cfe/ТардисТесты/CommonModules`, отчёт jUnit.

- Эталон CRM: GitLab-вход git (OAuth) не читает реестр пакетов (403). Работает `glab auth login --web` (один раз подтверждает пользователь), затем `glab api projects/buh42%2Fbuh42-crm/packages/generic/buh42-crm-test-baseline/<версия>/baseline.1CD > baseline.1CD`. Пользователь базы `claude`, пароль пустой, платформа 8.5.1.1522. В эталоне `/UpdateDBCfg` с регистром ЧатБоты_Файлы проходит, поэтому стенд TARDIS лучше собирать из эталона, а не из пустой базы.
- COM-соединение (`V85.COMConnector`) для скриптов стенда регистрирует администратор один раз: `regsvr32 "C:\Program Files (x86)\1cv8\8.5.1.1522\bin\comcntr.dll"`; скрипты запускать 32-битным PowerShell.
- `Тест_УборкаНеТрогаетЧужое` и `Тест_ОчередьРосбанк` падают с «требуется абсолютный путь» даже с заполненной константой `Тест_КаталогФайлов` (они в списке известных падений). Лог YAxUnit в файл не включать: «ошибка совместного доступа» обрывает модули.

## Настройки компьютера для скриптов проверки и стенда

Скрипты `proverka/scripts` (check-before-commit, run-modules, prove-failing, tormozit, make-prod-names) и `stend/scripts` (crm-setup, ext-active, tech-user) по умолчанию рассчитаны на основной компьютер. На другом компьютере до запуска задать переменные окружения (в сессии или у пользователя Windows); без них значения прежние:

| Переменная | Что задаёт | По умолчанию | На 42BISH-001008 |
|---|---|---|---|
| `BUH42_CRM_IB` | папка файловой базы CRM для проверок | `C:\Users\user\Documents\tardis` | своя копия эталона на задачу, например `C:\Бух42\bases\crm-<задача>` |
| `BUH42_CRM_USER` | пользователь этой базы | `Andrey_D_Beta` | `claude` |
| `BUH42_V8_BIN` | папка `bin` платформы | `...\8.5.4.1306\bin` | `C:\Program Files (x86)\1cv8\8.5.1.1522\bin` (эталон создан этой версией) |
| `BUH42_JAVA` | java.exe для BSL LS | `C:\Tools\jdk\jdk-21.0.12.1+1\bin\java.exe` | не нужна, если сделана ссылка `mklink /J C:\Tools\jdk\jdk-21.0.12.1+1 C:\Tools\jdk` |
| `BUH42_YAX_NOLOG` | `1` — не писать журнал YAxUnit в файл | журнал пишется | `1`: с журналом клиент 1С зависает на «ошибке совместного доступа» |

На 42BISH-001008 каждой задаче — своя копия базы (`Copy-Item C:\Бух42\cache\bases\buh42-crm-test-baseline-*-baseline.1CD <папка>\1Cv8.1CD`). На основном компьютере прогоны идут на общем стенде `C:\Users\user\Documents\tardis` только с ключом `/AllowExecuteScheduledJobs -Off`, стенд не изолируется и отдельная копия не заводится (решение пользователя 08.12.2026, process.md №47). Общую `C:\Бух42\mcp-local\crm` проверками не трогать.

`setup-iis.ps1` добавляет привязки 127.0.0.1:8042/8443/443 к имеющимся и не снимает чужие (на 42BISH-001008 в IIS уже есть публикации Demo и base_ka1 на порту 80). `rollback-iis.ps1` отключает IIS целиком — на компьютере с чужими публикациями его не запускать.

## Правила

- Тесты — с `/AllowExecuteScheduledJobs -Off`.
- Тесты без ключа `/AllowExecuteScheduledJobs -Off` не запускаются: регламентные задания стартуют вместе с клиентом и могут отправить реальные письма и сообщения. Копия базы на задачу изолируется `isolate-crm.ps1`; общий стенд основного компьютера не изолируется (№47).
- Безопасный режим расширений и защиту от опасных действий на тестовых базах и копиях агент снимает сам (№27); на рабочих, клиентских базах и проде — только по словам пользователя (№15).

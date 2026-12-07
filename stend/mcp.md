# MCP-серверы

Регистрировать в локальной области проекта (`claude mcp add --scope local ...` из папки проекта). Логины, пароли и токены — только из хранилища пользователя, в репозиторий не записываются.

| Сервер | Для чего | Где |
|---|---|---|
| bsl-language-server (stdio) | анализ BSL: `analyze_file` по изменённым файлам | C:\Tools\1c-ai, корень проекта зарегистрировать |
| bsl-context | контекст платформы 1С | C:\Tools\1c-ai |
| answer42 | UI-smoke тесты | C:\Tools\answer42, проект C:\projects\tardis |
| tardis-mcp-prod | чтение прод-базы TARDIS (только чтение, только по команде пользователя) | настраивает пользователь |
| 42clouds-core | API облака 42Clouds | настраивает пользователь |

Точные команды регистрации — в onec-ai-dev-bootstrap (github tarasov46) и в выводе `claude mcp list` на основном компьютере (без токенов).

## Команды регистрации (основной компьютер, 08.12.2026)

Из папки `C:\projects\tardis`; пути — как на основном компьютере (Java 21 Temurin в `C:\Tools\jdk`, jar-файлы в `C:\Tools\1c-ai`):

```
claude mcp add --scope local bsl-language-server -- C:\Tools\jdk\jdk-21.0.12.1+1\bin\java.exe -jar C:\Tools\1c-ai\bsl-language-server-1.1.0-rc.5-exec.jar mcp
claude mcp add --scope local bsl-context -- C:\Tools\jdk\jdk-21.0.12.1+1\bin\java.exe -Dfile.encoding=UTF-8 -jar C:\Tools\1c-ai\mcp-bsl-context-0.3.2.jar --mode stdio --platform-path "C:\Program Files (x86)\1cv8\8.5.1.1522\bin"
claude mcp add --scope local answer42 -- C:\Tools\answer42\.venv\Scripts\answer42.exe --tool-profile core
```

Переменных окружения и заголовков у этих трёх серверов нет. `tardis-mcp-prod` и `42clouds-core` в локальных файлах Claude Code не записаны (подключены через приложение Claude как коннекторы аккаунта): на новом компьютере проверить их в настройках коннекторов после входа в тот же аккаунт.

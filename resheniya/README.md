# Журналы решений

Один файл на фичу, плюс файл решений о процессе. Как вести:

- Одна строка на решение: №, дата, решение, почему, кто решил, статус.
- Кто решил: «вы» или «вы (карточка)» — решение пользователя; «Claude» — решение агента, его можно пересмотреть. Подтверждение решения Claude — новая строка «вы», у прежней статус «заменено №N».
- Статус: «действует» (возможно с уточнением: «действует, уточнено №N»), «заменено №N», «ждёт вас» (до ответа применяется записанный вариант, если в строке не сказано иначе).
- Строки не удаляются и не переписываются. Изменили решение — новая строка, у старой статус «заменено №N».
- Решение записывается в том же ответе, где оно принято.
- Без данных клиентов и секретов.

| Файл | Фича | Решений | Ждёт вас |
|---|---|---|---|
| [process.md](process.md) | Процесс разработки | 84 | 0 |
| [mcp-perenos.md](mcp-perenos.md) | Перенос сервисных операций Бух42.CRM на MCP | 70 (54 ваших, 16 Claude) | 22 (15 вопросов + 7 решений Claude на подтверждение) |
| [mcp-00113-kontrol-trebovaniy.md](mcp-00113-kontrol-trebovaniy.md) | 00113 «Контроль получения требований» и общие шаги Т-1/Т-2 через MCP | 11 (2 ваших, 9 Claude) | 0 |
| [mcp-nalogovaya-nagruzka-priznaki.md](mcp-nalogovaya-nagruzka-priznaki.md) | «Налоговая нагрузка»: признаки MCP вместо текста ошибки | 3 (1 ваше, 2 Claude) | 0 |
| [mcp-strogie-polya.md](mcp-strogie-polya.md) | Строгая проверка полей при чтениях MCP | 15 (8 ваших, 7 Claude) | 0 |
| [bazy-i-organizacii-pravilo-inn.md](bazy-i-organizacii-pravilo-inn.md) | «Базы и организации»: одно правило ИНН/КПП, удаление записей, причины в формах | 4 (3 ваших, 1 Claude) | 0 |
| [mcp-put-sluzhby.md](mcp-put-sluzhby.md) | Путь службы MCP в константе | 12 (6 ваших, 6 Claude) | 0 |
| [tokeny-avtoproverka.md](tokeny-avtoproverka.md) | Автопроверка сертификатов: какие ключи проверять | 25 | 0 |
| [mcp-00111-osobennosti-ucheta.md](mcp-00111-osobennosti-ucheta.md) | 00111 «Особенности учета» через MCP | 14 (1 ваше, 10 Claude, 3 вопроса) | 5 (3 вопроса + 2 решения Claude) |
| [mcp-00097-udovletvorennost-klienta.md](mcp-00097-udovletvorennost-klienta.md) | 00097 «Удовлетворённость клиента» через MCP | 16 (3 ваших, 13 Claude) | 0 |
| [mcp-00046-ekspress-proverka.md](mcp-00046-ekspress-proverka.md) | 00046 «Экспресс-проверка ведения учёта» через MCP | 26 (3 ваших, 18 Claude, 5 вопросов) | 12 (5 вопросов + решения Claude 2, 3, 5, 13, 14, 23, 24) |
| [mcp-00059-scheta-i-akty.md](mcp-00059-scheta-i-akty.md) | 00059 «Формирование счетов и актов» через MCP | 28 (15 ваших, 7 Claude, 7 вопросов — все решены) | 0 (постановка подтверждена 09.12) |
| [mcp-00107-fajl-nalogovoj-nagruzki.md](mcp-00107-fajl-nalogovoj-nagruzki.md) | 00107 «Заполнение файла налоговой нагрузки» через MCP | 19 (2 ваших, 17 Claude) | 0 (код ждёт п. 8 заявки MCP) |
| [00106-analiz-zadolzhennosti.md](00106-analiz-zadolzhennosti.md) | 00106 «Анализ задолженности по покупателям» через MCP | 24 | см. файл |
| [mcp-isporchennye-otvety.md](mcp-isporchennye-otvety.md) | Набор испорченных ответов MCP для общих функций чтения | 12 (6 ваших, 6 Claude) | 0 (И1 слита в test; И2 в работе) |
| [directbank-akkaunty.md](directbank-akkaunty.md) | ДиректБанк и пересылка СМС для других аккаунтов (БухБалтик) | 9 (4 ваших, 5 Claude) | 0 |
| [google-auth-admin-akkaunta.md](google-auth-admin-akkaunta.md) | Авторизация Google администратором аккаунта | 2 (1 ваше, 1 Claude) | 0 |
| [mcp-i6-korotkie-prichiny.md](mcp-i6-korotkie-prichiny.md) | И6: в CRM только короткая причина или бизнес-текст операции | 2 (1 ваше, 1 Claude) | 0 |

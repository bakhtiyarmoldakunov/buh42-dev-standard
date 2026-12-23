# Проверка до коммита: feature/mcp-release-2-cost

- Рабочая копия: D:\projects\buh42-crm-cost
- База: 49652d48
- Дата: 2026-12-10 14:47
- Хеш состояния: 46e05d59ecf32c648ae7ee836898f806da075605267cb890be81cd946c096600
- BSL LS: bsl-language-server-1.1.0-rc.5-exec.jar, правила - bsl-language-server.json рядом со скриптом (предел параметров метода 4), остальное по умолчанию
- Итог: **не готово**

| Шаг | Результат |
|---|---|
| а. Файлы | пройден |
| б. BSL LS | НЕ пройден |
| Загрузка в локальную CRM | НЕ пройден |
| в. CheckModules и CheckConfig | НЕ пройден |
| г. Тесты YaXUnit | НЕ пройден |
| д. Запрещенное в диффе | НЕ пройден |
| ж. Интеграционные тесты | НЕ пройден |
| е1. Тест падает на старом коде | НЕ пройден |
| е2. Независимое ревью | НЕ пройден |
| е3. Реальный стенд | НЕ пройден |

## а. Файлы

изменено файлов: 23, удалено: 0, .bsl: 18

## б. BSL LS

файлов: 18; новых замечаний: 598, блокирующих: 10
MagicNumber: 274; NestedFunctionInParameters: 68; MissingParameterDescription: 46; NumberOfValuesInStructureConstructor: 40; MissingReturnedValueDescription: 35; LineLength: 35; DuplicateStringLiteral: 25; DeprecatedMethodCall: 16; LatinAndCyrillicSymbolInWord: 12; Typo: 11; NestedConstructorsInStructureDeclaration: 9; IfConditionComplexity: 7; IfElseIfEndsWithElse: 5; MissingTemporaryFileDeletion: 3; WrongUseOfRollbackTransactionMethod: 2; AssignAliasFieldsInQuery: 2; UnusedLocalVariable: 2; PairingBrokenTransaction: 2; PublicMethodsDescription: 1; QueryNestedFieldsByDot: 1; UsingFindElementByString: 1; NumberOfParams: 1
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2295 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2328 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2662 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2769 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2357 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:3667 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:3713 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_MCPТранспорт/Ext/Module.bsl:1139 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2310 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2344 WrongUseOfRollbackTransactionMethod (Error)

## Загрузка в локальную CRM

основная конфигурация: ошибка загрузки; Buh42_CRM_Agent: загрузка , обновление -2; Buh42_CRM_Tests: загрузка , обновление -2

## в. CheckModules и CheckConfig

основная: ошибки, код ; Buh42_CRM_Agent: ошибки, код ; Buh42_CRM_Tests: ошибки, код ; CheckConfig расширений: новых сообщений 0 (блокирующих 0), известных в измененных модулях 0

## г. Тесты YaXUnit

пропущены (-SkipTests)

## д. Запрещенное в диффе

данные клиентов и секреты: 0; только пробелы/переводы строк: 0; смена переводов строк: 1; файлы вне src: 0; список имен баз прода не задан (prod-names.sha256)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl (меняются переводы строк)

## ж. Интеграционные тесты

не запускались локально: модулей 545, из них обращаются к измененным объектам 65. Причина: локальная CRM - копия прода; полный набор идет только на тестовой базе, собранной из ветки, как на CI.

## е1. Тест падает на старом коде

не отмечено (-FailingTest): напоминание - тест должен падать без правки

## е2. Независимое ревью

не отмечено (-Review "<раунд>:чисто") - не готово

## е3. Реальный стенд

не отмечено (-RealStand "<стенд>; <базы и версии>; <что вызвано>; <сверка с базой>") - не готово


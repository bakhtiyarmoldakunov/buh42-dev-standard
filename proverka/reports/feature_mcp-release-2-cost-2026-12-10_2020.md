# Проверка до коммита: feature/mcp-release-2-cost

- Рабочая копия: D:\projects\buh42-crm-cost
- База: 49652d48
- Дата: 2026-12-10 20:20
- Хеш состояния: ffe3b5fdf8d87683145861f79a40ed3d52b241ca16b23be4ae526b8b0cfbcaf2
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

файлов: 18; новых замечаний: 647, блокирующих: 11
MagicNumber: 288; NestedFunctionInParameters: 81; MissingParameterDescription: 52; NumberOfValuesInStructureConstructor: 49; MissingReturnedValueDescription: 38; LineLength: 37; DuplicateStringLiteral: 25; DeprecatedMethodCall: 16; LatinAndCyrillicSymbolInWord: 12; Typo: 11; NestedConstructorsInStructureDeclaration: 9; IfConditionComplexity: 7; IfElseIfEndsWithElse: 6; MissingTemporaryFileDeletion: 3; WrongUseOfRollbackTransactionMethod: 2; AssignAliasFieldsInQuery: 2; UnusedLocalVariable: 2; PairingBrokenTransaction: 2; NumberOfParams: 1; PublicMethodsDescription: 1; QueryNestedFieldsByDot: 1; SetPrivilegedMode: 1; UsingFindElementByString: 1
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2342 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2375 PairingBrokenTransaction (Error)
  - src/configuration/CommonModules/ВыполнениеРегламентныхЗаданий/Ext/Module.bsl:16195 SetPrivilegedMode (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2709 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2816 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2404 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4051 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4097 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_MCPТранспорт/Ext/Module.bsl:1139 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2357 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2391 WrongUseOfRollbackTransactionMethod (Error)

## Загрузка в локальную CRM

основная конфигурация: ошибка загрузки; Buh42_CRM_Agent: загрузка 0, обновление 0; Buh42_CRM_Tests: загрузка 0, обновление 0

## в. CheckModules и CheckConfig

основная: ошибок нет; Buh42_CRM_Agent: ошибок нет; Buh42_CRM_Tests: только известное (ЮТИсполнительСлужебныйКлиент); CheckConfig расширений: новых сообщений 953 (блокирующих 4), известных в измененных модулях 0
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPВидыБаз.Модуль Возможно ошибочное свойство: "Базы"
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPТранспорт.Модуль Возможно ошибочное свойство: "VPS"
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPШаблоны.Модуль Возможно ошибочное свойство: "Аккаунты"
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPШаблоны.Модуль Возможно ошибочный параметр: "СправочникСсылка.Базы"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "EFSOL_ServiceToken"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "HTTP_Core"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "Аккаунты"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "Пользователи"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "РабочаяБаза"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "РазрешитьСинхронизациюСЯдром"
  - Buh42_CRM_Tests ОбщийМодуль.CiПодготовкаТестовойБазы.Модуль Возможно ошибочное свойство: "АдресПубликацииТардис"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "КаталогСлужебныхФайлов"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "КонтактныеЛица"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ПериодОбработкиБанковскихВыписок"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ВидыГруппКонтактов"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ВидыТем"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ГруппыКонтактов"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_Почта"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ТипыСообщений"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_Файлы"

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


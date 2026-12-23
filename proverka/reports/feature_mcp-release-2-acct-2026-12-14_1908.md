# Проверка до коммита: feature/mcp-release-2-acct

- Рабочая копия: D:\projects\buh42-crm-acct
- База: 49652d48
- Дата: 2026-12-14 19:08
- Хеш состояния: 5a01f55b35fc8b1a595dac69baa199684d48f242cc6defe0ed1906f4d792728b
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
| е1. Тест падает на старом коде | пройден |
| е2. Независимое ревью | пройден |
| е3. Реальный стенд | НЕ пройден |
| е4. Порча строк | НЕ пройден |
| е5. Покрытие | НЕ пройден |

## а. Файлы

изменено файлов: 46, удалено: 0, .bsl: 33

## б. BSL LS

файлов: 33; новых замечаний: 844, блокирующих: 20
MagicNumber: 305; NestedFunctionInParameters: 100; LineLength: 92; MissingParameterDescription: 83; MissingReturnedValueDescription: 58; NumberOfValuesInStructureConstructor: 52; DuplicateStringLiteral: 33; DeprecatedMethodCall: 17; LatinAndCyrillicSymbolInWord: 13; Typo: 13; IfElseIfEndsWithElse: 12; NestedConstructorsInStructureDeclaration: 9; QueryNestedFieldsByDot: 8; NestedStatements: 8; IfConditionComplexity: 8; NumberOfParams: 6; LogicalOrInTheWhereSectionOfQuery: 4; PublicMethodsDescription: 3; SetPrivilegedMode: 3; MissingTemporaryFileDeletion: 3; DuplicatedInsertionIntoCollection: 2; CommitTransactionOutsideTryCatch: 2; AssignAliasFieldsInQuery: 2; WrongUseOfRollbackTransactionMethod: 2; UnusedLocalVariable: 2; PairingBrokenTransaction: 2; UsingFindElementByString: 1; NestedTernaryOperator: 1
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:225 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:250 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:323 NumberOfParams (Information)
  - src/configuration/CommonModules/ВыполнениеРегламентныхЗаданий/Ext/Module.bsl:16150 SetPrivilegedMode (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2359 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2393 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2711 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2818 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2344 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2377 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_MCP/Ext/Module.bsl:6792 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2406 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4185 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4232 MissingTemporaryFileDeletion (Error)
  - src/configuration/InformationRegisters/ЧатБоты_Почта/Ext/ManagerModule.bsl:3260 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Почта_Сценарий_ПересылкаВедущему/Ext/Module.bsl:10 SetPrivilegedMode (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Почта_Сценарий_ПересылкаВедущему/Ext/Module.bsl:246 SetPrivilegedMode (Warning)
  - src/configuration/InformationRegisters/ЧатБоты_Почта/Ext/ManagerModule.bsl:2538 CommitTransactionOutsideTryCatch (Error)
  - src/configuration/InformationRegisters/ЧатБоты_Почта/Ext/ManagerModule.bsl:2835 CommitTransactionOutsideTryCatch (Error)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_MCPТранспорт/Ext/Module.bsl:1139 NumberOfParams (Information)

## Загрузка в локальную CRM

основная конфигурация: ошибка загрузки; Buh42_CRM_Agent: загрузка 0, обновление 0; Buh42_CRM_Tests: загрузка 0, обновление 0

## в. CheckModules и CheckConfig

основная: ошибок нет; Buh42_CRM_Agent: ошибок нет; Buh42_CRM_Tests: только известное (ЮТИсполнительСлужебныйКлиент); CheckConfig расширений: новых сообщений 959 (блокирующих 3), известных в измененных модулях 0
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPВидыБаз.Модуль Возможно ошибочное свойство: "Базы"
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPТранспорт.Модуль Возможно ошибочное свойство: "VPS"
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPШаблоны.Модуль Возможно ошибочное свойство: "Аккаунты"
  - Buh42_CRM_Agent ОбщийМодуль.bca_MCPШаблоны.Модуль Возможно ошибочный параметр: "СправочникСсылка.Базы"
  - Buh42_CRM_Agent ОбщийМодуль.bca_ПроверкаРасчетногоСчета.Модуль Возможно ошибочное свойство: "Базы"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "EFSOL_ServiceToken"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "HTTP_Core"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "Аккаунты"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "Пользователи"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "РабочаяБаза"
  - Buh42_CRM_Tests HTTPСервис.Эмулятор_Core.Модуль Возможно ошибочное свойство: "РазрешитьСинхронизациюСЯдром"
  - Buh42_CRM_Tests ОбщийМодуль.CiПодготовкаТестовойБазы.Модуль Возможно ошибочное свойство: "АдресПубликацииТардис"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "КаталогСлужебныхФайлов"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "КонтактныеЛица"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ОрганизацииБаз"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ПериодОбработкиБанковскихВыписок"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ВидыГруппКонтактов"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ВидыТем"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_ГруппыКонтактов"
  - Buh42_CRM_Tests ОбщийМодуль.ВыполнениеРегламентныхЗаданий.Модуль Возможно ошибочное свойство: "ЧатБоты_Почта"

## г. Тесты YaXUnit

область: unit; модулей в прогоне: 18, тестов: 350, упало новых: 23, не подтверждено (падают в локальной копии прода во всех ветках, ждут базового прогона на test): 2
  не подтверждено: Тест_ОчередьРосбанк; Тест_УборкаНеТрогаетЧужое
  - 13. Сервисные операции через MCP - признак аккаунта [Сервер]
  - 14.11 Смещение не поддерживается
  - Вид базы в карточке, З4: база КА - отказ расширения, карточка ka, записей нет
  - Вид базы в карточке, Ч22н: bp у аккаунта с флажком и пустая у другого - bp
  - ИсполняемыеСценарии
  - Очередь сообщений: хеши [Сервер]
  - Покрытие организаций, М5: 00071 - организации прочитаны, вид базы не получен - ответ с ошибкой
  - Проверка после КОРП: явный Removed помечает карточку
  - Синхронизация: ПовторУдаления
  - Синхронизация: Свойства500
  - Синхронизация: СервисОтключен
  - Синхронизация: Удален
  - Совместимость: Активный
  - Совместимость: Восстановление
  - Совместимость: Отключение
  - Совместимость: ОшибкаСвойств
  - Совместимость: ОшибкаСтатуса
  - Совместимость: Свойства
  - Совместимость: Статус
  - Совместимость: Удаление
  - Тест_УборкаМессенджераУдаляетПочту
  - Тест_Юнит_MCP [Сервер]
  - Успешный ответ статуса по-прежнему читается

## д. Запрещенное в диффе

данные клиентов и секреты: 0; только пробелы/переводы строк: 0; смена переводов строк: 1; файлы вне src: 4; список имен баз прода не задан (prod-names.sha256)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl (меняются переводы строк)
  - .gitlab-ci.yml
  - ci/maintenance/README.md
  - ci/test-maintenance-pipeline.py
  - docs/mail-lead-forwarding.md

## ж. Интеграционные тесты

не запускались локально: модулей 546, из них обращаются к измененным объектам 97. Причина: локальная CRM - копия прода; полный набор идет только на тестовой базе, собранной из ветки, как на CI.

## е1. Тест падает на старом коде

новые тесты падали на старом коде: порчи «старый код» (T1, A1, C-серия) в таблице порчи

## е2. Независимое ревью

раунд и итог: 2:чисто

## е3. Реальный стенд

не отмечено (-RealStand "<стенд>; <базы и версии>; <что вызвано>; <сверка с базой>") - не готово

## е4. Порча строк

файл: D:\Temp\crm-r2\r14\mt\acct.md; строк порчи: 7; выжило: 0; метка состояния @5a01f55b: НЕТ (таблица снята на другом состоянии или без метки)

## е5. Покрытие

нет скрипта D:\projects\buh42-dev-standard\proverka\scripts\coverage\coverage-check.ps1


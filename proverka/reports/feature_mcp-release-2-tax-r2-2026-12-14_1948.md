# Проверка до коммита: feature/mcp-release-2-tax-r2

- Рабочая копия: D:\projects\buh42-crm-tax
- База: 9259c0d8
- Дата: 2026-12-14 19:48
- Хеш состояния: 998b59b2d016482e2fbd4c459dc26d52057fef25ec1a21647fb5cb649845f142
- BSL LS: bsl-language-server-1.1.0-rc.5-exec.jar, правила - bsl-language-server.json рядом со скриптом (предел параметров метода 4), остальное по умолчанию
- Итог: **не готово**

| Шаг | Результат |
|---|---|
| а. Файлы | пройден |
| б. BSL LS | НЕ пройден |
| Загрузка в локальную CRM | пройден |
| в. CheckModules и CheckConfig | НЕ пройден |
| г. Тесты YaXUnit | НЕ пройден |
| д. Запрещенное в диффе | НЕ пройден |
| ж. Интеграционные тесты | НЕ пройден |
| е1. Тест падает на старом коде | пройден |
| е2. Независимое ревью | пройден |
| е3. Реальный стенд | НЕ пройден |
| е4. Порча строк | пройден |
| е5. Покрытие | НЕ пройден |

## а. Файлы

изменено файлов: 48, удалено: 0, .bsl: 33

## б. BSL LS

файлов: 33; новых замечаний: 1343, блокирующих: 23
MagicNumber: 439; NestedFunctionInParameters: 170; LineLength: 135; MissingParameterDescription: 130; MissingReturnedValueDescription: 96; Typo: 93; NumberOfValuesInStructureConstructor: 90; DuplicateStringLiteral: 49; DeprecatedMethodCall: 27; LatinAndCyrillicSymbolInWord: 16; PublicMethodsDescription: 16; NestedConstructorsInStructureDeclaration: 16; IfElseIfEndsWithElse: 15; IfConditionComplexity: 8; UnusedLocalVariable: 7; NumberOfParams: 6; QueryNestedFieldsByDot: 5; LogicalOrInTheWhereSectionOfQuery: 4; MissingTemporaryFileDeletion: 3; DuplicatedInsertionIntoCollection: 2; CommentedCode: 2; EmptyCodeBlock: 2; AssignAliasFieldsInQuery: 2; PairingBrokenTransaction: 2; WrongUseOfRollbackTransactionMethod: 2; NestedStatements: 2; DeprecatedFind: 1; SetPrivilegedMode: 1; UsingFindElementByString: 1; NestedTernaryOperator: 1
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:225 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:250 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:323 NumberOfParams (Information)
  - src/configuration/CommonModules/ВыполнениеРегламентныхЗаданий/Ext/Module.bsl:16222 SetPrivilegedMode (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2359 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2393 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Эмулятор_Clouds42MCP/Ext/Module.bsl:1424 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2711 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2818 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2344 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2377 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_MCP/Ext/Module.bsl:8331 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Эмулятор_Clouds42MCP/Ext/Module.bsl:1226 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ОтборБазПоВидам/Ext/Module.bsl:331 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ОтборБазПоВидам/Ext/Module.bsl:810 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Эмулятор_Clouds42MCP/Ext/Module.bsl:291 EmptyCodeBlock (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Эмулятор_Clouds42MCP/Ext/Module.bsl:1386 EmptyCodeBlock (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2406 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4185 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4232 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_MCP/Ext/Module.bsl:7049 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_MCP/Ext/Module.bsl:7395 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_MCPТранспорт/Ext/Module.bsl:1162 NumberOfParams (Information)

## Загрузка в локальную CRM

основная конфигурация: загружена; Buh42_CRM_Agent: загрузка 0, обновление 0; Buh42_CRM_Tests: загрузка 0, обновление 0

## в. CheckModules и CheckConfig

основная: ошибок нет; Buh42_CRM_Agent: ошибок нет; Buh42_CRM_Tests: только известное (ЮТИсполнительСлужебныйКлиент); CheckConfig расширений: новых сообщений 966 (блокирующих 3), известных в измененных модулях 0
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

область: unit; модулей в прогоне: 18, тестов: 761, упало новых: 24, не подтверждено (падают в локальной копии прода во всех ветках, ждут базового прогона на test): 2
  не подтверждено: Тест_ОчередьРосбанк; Тест_УборкаНеТрогаетЧужое
  - 12.181 Проверяет, что счет в дополнительной базе при неопрошенной основной - основную проверить не удалось
  - 12.201 Проверяет, что помеченные на удаление организации в ответе MCP - ошибка, а не организации базы
  - 12.314 Проверяет, что счет без поля ПометкаУдаления в ответе MCP - ошибка сверки, а не «счет найден»
  - 12.38 Проверяет, что запись MCP без ссылки дает исключение
  - 12.439 Стоимость УНФ: ОбъектНалогообложения не доходы и не расходы - ошибка с именем поля
  - 8.3 Проверяет, что контакт вместо группы дает нулевой ID темы
  - Базы и организации: база организации по ИНН - только БП (и база без карточки), УНФ, УТ, ЗУП не берутся
  - Проверка после КОРП: явный Removed помечает карточку
  - Проверка стоимости: срез результатов по организациям отбора - граница «уже обработано» как раньше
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
  - Тест_Граница(C:/tests, C:/tests2/Mail/one, Нет)
  - Тест_УборкаМессенджераУдаляетПочту
  - Успешный ответ статуса по-прежнему читается

## д. Запрещенное в диффе

данные клиентов и секреты: 0; только пробелы/переводы строк: 0; смена переводов строк: 3; файлы вне src: 0; список имен баз прода не задан (prod-names.sha256)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_MCP/Ext/Module.bsl (меняются переводы строк)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ВидыКонфигурацийБаз/Ext/Module.bsl (меняются переводы строк)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl (меняются переводы строк)

## ж. Интеграционные тесты

не запускались локально: модулей 546, из них обращаются к измененным объектам 80. Причина: локальная CRM - копия прода; полный набор идет только на тестовой базе, собранной из ветки, как на CI.

## е1. Тест падает на старом коде

новые тесты падали на старом коде: порчи «старый код» (T1, A1, C-серия) в таблице порчи

## е2. Независимое ревью

раунд и итог: 5:чисто

## е3. Реальный стенд

не отмечено (-RealStand "<стенд>; <базы и версии>; <что вызвано>; <сверка с базой>") - не готово

## е4. Порча строк

файл: D:\Temp\crm-r2\r14\mt\tax.md; строк порчи: 14; выжило: 0; метка состояния @998b59b2: есть

## е5. Покрытие

не отмечено (-CoverageXml <genericCoverage XML>) - не готово


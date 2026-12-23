# Проверка до коммита: feature/mcp-release-2-acct

- Рабочая копия: D:\projects\buh42-crm-acct
- База: 9259c0d8
- Дата: 2026-12-14 19:31
- Хеш состояния: 5ef6e22f0aad90b15e83aadc7c9da65f54a8748861b6f0d5c5cad20a6e8f85c9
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

изменено файлов: 28, удалено: 0, .bsl: 22

## б. BSL LS

файлов: 22; новых замечаний: 801, блокирующих: 15
MagicNumber: 300; NestedFunctionInParameters: 97; LineLength: 89; MissingParameterDescription: 78; MissingReturnedValueDescription: 55; NumberOfValuesInStructureConstructor: 52; DuplicateStringLiteral: 33; DeprecatedMethodCall: 16; LatinAndCyrillicSymbolInWord: 12; Typo: 11; IfElseIfEndsWithElse: 11; NestedConstructorsInStructureDeclaration: 9; IfConditionComplexity: 7; NumberOfParams: 5; QueryNestedFieldsByDot: 5; MissingTemporaryFileDeletion: 3; NestedStatements: 2; WrongUseOfRollbackTransactionMethod: 2; DuplicatedInsertionIntoCollection: 2; PairingBrokenTransaction: 2; AssignAliasFieldsInQuery: 2; LogicalOrInTheWhereSectionOfQuery: 2; UnusedLocalVariable: 2; UsingFindElementByString: 1; NestedTernaryOperator: 1; SetPrivilegedMode: 1; PublicMethodsDescription: 1
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2344 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2377 PairingBrokenTransaction (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_MCP/Ext/Module.bsl:6792 NumberOfParams (Information)
  - src/configuration/CommonModules/ВыполнениеРегламентныхЗаданий/Ext/Module.bsl:16150 SetPrivilegedMode (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2711 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2818 UnusedLocalVariable (Warning)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:225 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:250 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_ПроверкаРасчетногоСчета/Ext/Module.bsl:323 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2406 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4185 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:4232 MissingTemporaryFileDeletion (Error)
  - src/extensions/Buh42_CRM_Agent/CommonModules/bca_MCPТранспорт/Ext/Module.bsl:1139 NumberOfParams (Information)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2359 WrongUseOfRollbackTransactionMethod (Error)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl:2393 WrongUseOfRollbackTransactionMethod (Error)

## Загрузка в локальную CRM

основная конфигурация: загружена; Buh42_CRM_Agent: загрузка 0, обновление 0; Buh42_CRM_Tests: загрузка 0, обновление 0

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

область: unit; модулей в прогоне: 18, тестов: 665, упало новых: 23, не подтверждено (падают в локальной копии прода во всех ветках, ждут базового прогона на test): 2
  не подтверждено: Тест_ОчередьРосбанк; Тест_УборкаНеТрогаетЧужое
  - 12.124 Проверяет, что отправка запроса MCP берет адрес из размещения базы, а не из кода ядра
  - 12.93 Проверяет, что успех между отказами сбрасывает счетчик, а три отказа подряд - остановка
  - 13.20 Проверяет описание базы для вызова агента при обновлении регистра «Базы и организации»
  - 8.3 Проверяет, что контакт вместо группы дает нулевой ID темы
  - Вид базы в карточке, В4: у регистра «Базы и организации» нет реквизита «Конфигурация»
  - Проверка после КОРП: явный Removed помечает карточку
  - Проверка стоимости: ответ базы ЗУП - месяц без сотрудников и с нулем, ТО факт ноль
  - Проверка стоимости: результат другого запуска после старта обновления - свой отказ пишется, в письме только он
  - Проверяет листание документов шаблона 00060 по ключу «Дата,Номер» без notIn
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
  - Успешный ответ статуса по-прежнему читается

## д. Запрещенное в диффе

данные клиентов и секреты: 0; только пробелы/переводы строк: 0; смена переводов строк: 1; файлы вне src: 0; список имен баз прода не задан (prod-names.sha256)
  - src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Юнит_ПараметрыПроверкиСтоимости/Ext/Module.bsl (меняются переводы строк)

## ж. Интеграционные тесты

не запускались локально: модулей 546, из них обращаются к измененным объектам 69. Причина: локальная CRM - копия прода; полный набор идет только на тестовой базе, собранной из ветки, как на CI.

## е1. Тест падает на старом коде

новые тесты падали на старом коде: порчи «старый код» (T1, A1, C-серия) в таблице порчи

## е2. Независимое ревью

раунд и итог: 2:чисто

## е3. Реальный стенд

не отмечено (-RealStand "<стенд>; <базы и версии>; <что вызвано>; <сверка с базой>") - не готово

## е4. Порча строк

файл: D:\Temp\crm-r2\r14\mt\acct.md; строк порчи: 7; выжило: 0; метка состояния @5ef6e22f: есть

## е5. Покрытие

не отмечено (-CoverageXml <genericCoverage XML>) - не готово


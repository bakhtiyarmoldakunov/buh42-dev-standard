# Тест №198: привилегированный режим, который требует постановка, проходит шаг «б» только по решению пользователя
# в журнале фичи. Блок читается из check-before-commit.ps1. Запуск: pwsh -File test-priv.ps1; код 0 - все проверки прошли.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
$blk = [regex]::Match($src, '(?s)# <прив-начало>[^\r\n]*\r?\n(.*?)# <прив-конец>').Groups[1].Value
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'блок найден в скрипте' ([bool]$blk.Trim())
$Worktree = Join-Path ([IO.Path]::GetTempPath()) ('t-priv-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$f = 'src/configuration/InformationRegisters/Н/Ext/ManagerModule.bsl'
New-Item -ItemType Directory -Force (Split-Path (Join-Path $Worktree $f)) | Out-Null
[IO.File]::WriteAllLines((Join-Path $Worktree $f), @(
    'Функция А()',
    '	// привилегированный режим: постановка п. 4.2, решение пользователя №12',
    '	УстановитьПривилегированныйРежим(Истина);',
    '	УстановитьПривилегированныйРежим(Истина); // привилегированный режим: постановка п. 5, решение пользователя №13',
    '	УстановитьПривилегированныйРежим(Истина); // привилегированный режим: постановка п. 6, решение пользователя №14',
    '	УстановитьПривилегированныйРежим(Истина);',
    '	УстановитьПривилегированныйРежим(Истина); // привилегированный режим: постановка п. 4.2, решение пользователя №12',
    '	УстановитьПривилегированныйРежим(Истина);',
    'КонецФункции'), (New-Object Text.UTF8Encoding $true))
$FeatureJournal = Join-Path $Worktree 'j.md'
[IO.File]::WriteAllLines($FeatureJournal, @('| № | Дата | Решение | Основание | Кто | Статус |',
    '| 12 | 26.12 | чтение настроек в привилегированном режиме | п. 4.2 | вы | действует |',
    '| 13 | 26.12 | чтение в привилегированном режиме | п. 5 | Claude | действует |',
    '| 14 | 26.12 | что-то другое | п. 6 | вы | действует |'), (New-Object Text.UTF8Encoding $true))
function Run() {
    $script:blocking = @(3, 4, 5, 6, 7, 8 | ForEach-Object { [pscustomobject]@{ File = $f; Line = $_; Code = 'SetPrivilegedMode'; Severity = 'Warning' } }) +
        @([pscustomobject]@{ File = $f; Line = 3; Code = 'CognitiveComplexity'; Severity = 'Warning' })
    . ([scriptblock]::Create($blk)); $script:pa = $privAccepted
    return @($blocking | ForEach-Object { "$($_.Code):$($_.Line)" })
}
$r = Run
Check 'решение пользователя в журнале с «привилегирован» - не блокирует' ($r -notcontains 'SetPrivilegedMode:3')
Check 'решение Claude - блокирует' ($r -contains 'SetPrivilegedMode:4')
Check 'строка журнала не о привилегированном режиме - блокирует' ($r -contains 'SetPrivilegedMode:5')
Check 'хвост комментария у соседнего вызова не засчитывается' ($r -notcontains 'SetPrivilegedMode:7' -and $r -contains 'SetPrivilegedMode:8')
Check 'без комментария - блокирует' ($r -contains 'SetPrivilegedMode:6')
Check 'другое замечание той же строки - блокирует' ($r -contains 'CognitiveComplexity:3')
Check 'принятое названо в отчёте' (@($pa).Count -eq 2 -and $pa[0] -match 'Module\.bsl:3 .*№12')
$FeatureJournal = ''
$r = Run
Check 'без журнала фичи - блокирует' ($r -contains 'SetPrivilegedMode:3')
# №200: пустое «Исключение» по решению пользователя - тот же порядок (комментарий у строки, выше или ниже; журнал - «исключени»).
$f = 'src/configuration/CommonModules/П/Ext/Module.bsl'
New-Item -ItemType Directory -Force (Split-Path (Join-Path $Worktree $f)) | Out-Null
[IO.File]::WriteAllLines((Join-Path $Worktree $f), @(
    'Процедура П()',
    '	Попытка',
    '		Сделать();',
    '	Исключение',
    '		// пустое исключение: сбой уборки не мешает ответу, решение пользователя №15',
    '	КонецПопытки;',
    '	Попытка',
    '		Сделать();',
    '	Исключение',
    '		// пустое исключение: сбой уборки не мешает ответу, решение пользователя №13',
    '	КонецПопытки;',
    '	Попытка Сделать(); Исключение КонецПопытки;',
    'КонецПроцедуры'), (New-Object Text.UTF8Encoding $true))
$FeatureJournal = Join-Path $Worktree 'j.md'
[IO.File]::AppendAllLines($FeatureJournal, [string[]]@('| 15 | 26.12 | пустое исключение при уборке оставить | п. 7 | вы | действует |'))
$script:blocking = @(4, 9, 12 | ForEach-Object { [pscustomobject]@{ File = $f; Line = $_; Code = 'EmptyCodeBlock'; Severity = 'Warning' } })
. ([scriptblock]::Create($blk))
$r = @($blocking | ForEach-Object { "$($_.Code):$($_.Line)" })
Check 'пустое исключение: решение пользователя строкой ниже - не блокирует' ($r -notcontains 'EmptyCodeBlock:4')
Check 'пустое исключение: решение Claude (№13) - блокирует' ($r -contains 'EmptyCodeBlock:9')
Check 'пустое исключение без комментария - блокирует' ($r -contains 'EmptyCodeBlock:12')
Check 'принятое пустое исключение названо в отчёте' (@($privAccepted | Where-Object { $_ -match ':4 EmptyCodeBlock .*№15' }).Count -eq 1)
Remove-Item -Recurse -Force $Worktree
if ($fail) { exit 1 }
'все проверки прошли'

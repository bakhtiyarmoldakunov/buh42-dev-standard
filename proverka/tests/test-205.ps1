# Тест №205: меры по проверке !237 - старая сложность задетого метода, повторная отправка, имена в комментариях,
# недостижимый код в исключениях покрытия. Блоки читаются из check-before-commit.ps1. Запуск: pwsh -File test-205.ps1.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
function Blk([string]$n) { [regex]::Match($src, "(?s)# <$n-начало>[^\r\n]*\r?\n(.*?)# <$n-конец>").Groups[1].Value }
$bCx = Blk 'сложность-старая'; $bRs = Blk 'повтор-отправки'; $bCm = Blk 'комм-имена'; $bCv = Blk 'покрытие-недостижимое'
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'блоки найдены в скрипте' ([bool]$bCx.Trim() -and [bool]$bRs.Trim() -and [bool]$bCm.Trim() -and [bool]$bCv.Trim())
Check 'старая сложность идёт в вопросы ревьюеру' ($src -match '\$script:bslAsk = @\(\$script:bslAsk\) \+ @\(\$cxOld\)')
Check 'недостижимое в исключениях роняет е5' ($src -match '\$cvOk = \(.*\) -and \$cvUnreach\.Count -eq 0')
Check 'повторная отправка включает блок условий' ($src -match '\$condBlock = -not \$OldBranch186 -or \$resend')
$Worktree = Join-Path ([IO.Path]::GetTempPath()) ('t-205-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$f = 'src/configuration/CommonModules/М/Ext/Module.bsl'; $t = 'src/extensions/Buh42_CRM_Tests/CommonModules/Т/Ext/Module.bsl'
New-Item -ItemType Directory -Force (Split-Path (Join-Path $Worktree $f)), (Split-Path (Join-Path $Worktree $t)) | Out-Null
$lines = @('Функция Сложная()', '	Х = 1;', '	Возврат Х;', 'КонецФункции', 'Функция Другая()', '	Возврат 2;', 'КонецФункции',
    '// ИмяПервойЧасти - только в комментарии', 'Процедура ИмяВКоде()', '	// ИмяВКоде и ПропавшееИмя, ИмяПервойЧасти', 'КонецПроцедуры')
[IO.File]::WriteAllLines((Join-Path $Worktree $f), $lines)
& git -C $Worktree init -q; & git -C $Worktree add -A; & git -C $Worktree -c user.email=t@t -c user.name=t commit -q -m base
# (1) сложность была и до правки (не новая), задета строка 2 внутри первого метода; второй метод не задет; новая не дублируется
$k1 = "$f|CognitiveComplexity|Когнитивная сложность # больше #"
$diag = @{ 'new' = @{ $k1 = @([pscustomobject]@{ Line = 1; Code = 'CognitiveComplexity'; Msg = '' }, [pscustomobject]@{ Line = 5; Code = 'CognitiveComplexity'; Msg = '' }) } }
$touchB = @{ $f = New-Object 'Collections.Generic.HashSet[int]' }; [void]$touchB[$f].Add(2)
$new = New-Object Collections.ArrayList
. ([scriptblock]::Create($bCx))
Check 'старая сложность задетого метода - вопрос' ($cxOld.Count -eq 1 -and $cxOld[0] -match ':1 CognitiveComplexity' -and $cxOld[0] -match 'ответ ревьюера обязателен')
[void]$new.Add([pscustomobject]@{ File = $f; Line = 1; Code = 'CognitiveComplexity' })
. ([scriptblock]::Create($bCx))
Check 'новая сложность не дублируется вопросом' ($cxOld.Count -eq 0)
$touchB = @{ $t = New-Object 'Collections.Generic.HashSet[int]' }; [void]$touchB[$t].Add(1); $new = New-Object Collections.ArrayList
$diag = @{ 'new' = @{ "$t|CognitiveComplexity|x" = @([pscustomobject]@{ Line = 1; Code = 'CognitiveComplexity' }) } }
. ([scriptblock]::Create($bCx))
Check 'в тестах старая сложность не вопрос' ($cxOld.Count -eq 0)
# (2) повторная отправка: ветка есть на origin
& git -C $Worktree checkout -q -b Bahtiyar/proba
$branch = 'Bahtiyar/proba'; $OldBranch186 = $true
. ([scriptblock]::Create($bRs))
Check 'первая отправка ветки до №186 - условия не блокируют' (-not $condBlock)
& git -C $Worktree update-ref refs/remotes/origin/Bahtiyar/proba HEAD
. ([scriptblock]::Create($bRs))
Check 'повторная отправка - условия блокируют' ($condBlock -and $resend)
$OldBranch186 = $false; & git -C $Worktree update-ref -d refs/remotes/origin/Bahtiyar/proba
. ([scriptblock]::Create($bRs))
Check 'новая ветка - условия блокируют' ($condBlock -and -not $resend)
# (3) имя в комментарии, которого нет в коде (вне комментариев)
$added = New-Object Collections.ArrayList
[void]$added.Add(@($f, 10, $lines[9])); [void]$added.Add(@($t, 1, '// ТестовоеИмя'))
$warn6 = New-Object Collections.ArrayList
. ([scriptblock]::Create($bCm))
$cmText = $warn6 -join "`n"
Check 'пропавшее имя - предупреждение' ($cmText -match "${f}:10 комментарий называет ПропавшееИмя")
Check 'имя только в других комментариях - предупреждение' ($cmText -match 'называет ИмяПервойЧасти')
Check 'имя из кода не предупреждение' ($cmText -notmatch 'называет ИмяВКоде')
Check 'комментарии тестов не проверяются' ($cmText -notmatch 'ТестовоеИмя')
Check 'ровно два предупреждения' ($warn6.Count -eq 2)
# (4) недостижимый код в исключениях покрытия
$CoverageExceptions = 'a.bsl:5 вызов прода; b.bsl:7 недостижимая ветка; c.bsl:9 Unreachable'
. ([scriptblock]::Create($bCv))
Check 'недостижимое найдено в исключениях' ($cvUnreach.Count -eq 2 -and $cvUnreach[0] -like 'b.bsl:7*')
$CoverageExceptions = "${f}:4 недостижима после Возврат; ${f}:2 ветка не выполняется; ${f}:11 недостижима"
. ([scriptblock]::Create($bCv))
Check 'Конец… после Возврат допустим; «не выполняется» и Конец… без Возврат выше - нет' ($cvUnreach.Count -eq 2 -and $cvUnreach[0] -like "*:2 *" -and $cvUnreach[1] -like "*:11 *")
$CoverageExceptions = 'a.bsl:5 вызов прода'
. ([scriptblock]::Create($bCv))
Check 'обычное исключение допустимо' ($cvUnreach.Count -eq 0)
# (5) №207: смена окончаний строк не делает строки задетыми - все diff задетых строк и размера с --ignore-cr-at-eol
$dU = [regex]::Escape("@('diff', '-U0', '--no-color', '--ignore-cr-at-eol', `$Base)"); $dOld = [regex]::Escape("@('diff', '-U0', '--no-color', `$Base)")
$dN = [regex]::Escape("@('diff', '--numstat', '--ignore-cr-at-eol', `$mb")
Check 'задетые строки и размер - без учёта окончаний строк' ([regex]::Matches($src, $dU).Count -eq 2 -and [regex]::Matches($src, $dN).Count -eq 2 -and [regex]::Matches($src, $dOld).Count -eq 0)
$crlf = @('Процедура А()', '	Х = 1;', '	У = 2;', 'КонецПроцедуры') -join "`r`n"
[IO.File]::WriteAllText((Join-Path $Worktree $f), $crlf + "`r`n"); & git -C $Worktree add -A; & git -C $Worktree -c user.email=t@t -c user.name=t commit -q -m crlf
[IO.File]::WriteAllText((Join-Path $Worktree $f), (($crlf -replace "`r`n", "`n") -replace 'У = 2', 'У = 3') + "`n")
$hunks = @(& git -C $Worktree diff -U0 --no-color --ignore-cr-at-eol HEAD | Where-Object { $_ -match '^\+[^+]' })
Check 'git diff --ignore-cr-at-eol: задета только изменённая строка' ($hunks.Count -eq 1 -and $hunks[0] -match 'У = 3')
Remove-Item -Recurse -Force $Worktree
if ($fail) { "провалов: $fail"; exit 1 } else { 'все проверки прошли'; exit 0 }

# Тест №189: (1) путь файла из отчёта анализатора узнаётся при двух корнях и запуске не из корня;
# (2) во всех скриптах проверки и стенда результат конвейера, у которого берут .Count, обёрнут в @() -
# в Windows PowerShell 5.1 у одиночного объекта нет Count, и одиночное замечание терялось.
# Запуск: pwsh -File test-bsl-put.ps1 (или powershell.exe -File); код 0 - все проверки прошли.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$src = Get-Content -LiteralPath (Join-Path $root 'proverka/scripts/check-before-commit.ps1') -Raw -Encoding UTF8
$fn = [regex]::Match($src, '(?s)# <путь-бсл-начало>[^\r\n]*\r?\n(.*?)# <путь-бсл-конец>').Groups[1].Value
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'функция найдена в скрипте' ([bool]$fn.Trim())
. ([scriptblock]::Create($fn))
$set = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
$cfg = 'src/configuration/CommonModules/М/Ext/Module.bsl'; $ext = 'src/extensions/Buh42_CRM_Agent/CommonModules/М/Ext/Module.bsl'
[void]$set.Add($cfg); [void]$set.Add($ext); [void]$set.Add('src/configuration/Catalogs/К/Ext/ManagerModule.bsl')
$wt = 'D:/projects/crm/'
Check 'обычный путь от рабочей копии' ((Get-BslRelPath "D:/projects/crm/$cfg" $wt 'src/configuration/' $set) -eq $cfg)
Check 'запуск не из корня: путь от каталога исходников у текущего каталога' ((Get-BslRelPath 'D:/Бух42/mcp-local/tools/CommonModules/М/Ext/Module.bsl' $wt 'src/configuration/' $set) -eq $cfg)
Check 'два корня с одинаковым модулем: корень расширения' ((Get-BslRelPath 'C:/x/CommonModules/М/Ext/Module.bsl' $wt 'src/extensions/Buh42_CRM_Agent/' $set) -eq $ext)
Check 'модуль менеджера в конфигурации' ((Get-BslRelPath 'C:/x/Catalogs/К/Ext/ManagerModule.bsl' $wt 'src/configuration/' $set) -eq 'src/configuration/Catalogs/К/Ext/ManagerModule.bsl')
Check 'неизменённый файл корня - не в отчёт' ($null -eq (Get-BslRelPath 'C:/x/CommonModules/Другой/Ext/Module.bsl' $wt 'src/configuration/' $set))
Check 'копии файлов: путь src/... внутри каталога копий' ((Get-BslRelPath "C:/tmp/bsl-new/$ext" 'C:/tmp/bsl-new/' '' $set) -eq $ext)
Check 'копии файлов: каталог копий с другим написанием' ((Get-BslRelPath "c:/TMP/w/bsl-new/$ext" 'C:/tmp/bsl-new/' '' $set) -eq $ext)

# (2) .Count у результата конвейера без @()
$bad = @()
$files = @(Get-ChildItem -Recurse -File -Path (Join-Path $root 'proverka'), (Join-Path $root 'stend') -Filter *.ps1)
foreach ($f in $files) {
    $t = $null; $e = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$t, [ref]$e)
    $assigns = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and "$($n.Operator)" -eq 'Equals' -and
            $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $n.Right -is [System.Management.Automation.Language.PipelineAst] -and $n.Right.PipelineElements.Count -gt 1 }, $true)
    foreach ($a in $assigns) {
        $v = $a.Left.VariablePath.UserPath
        $uses = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.MemberExpressionAst] -and
                $n.Expression -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Expression.VariablePath.UserPath -eq $v -and "$($n.Member)" -eq 'Count' -and
                $n.Extent.StartOffset -gt $a.Extent.EndOffset }, $true)
        if (@($uses).Count) { $bad += "$($f.Name):$($a.Extent.StartLineNumber) `$$v" }
    }
}
Check ("Count у конвейера без @(): " + ($(if ($bad.Count) { $bad -join ', ' } else { 'нет' }))) ($bad.Count -eq 0)
if ($fail) { exit 1 }
'все проверки прошли'

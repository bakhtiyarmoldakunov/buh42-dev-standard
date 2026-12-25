# Разовый поиск обрезки без маски номеров по всему рабочему коду (№174): то же правило, что шаг д7 check-before-commit.ps1
# (блок между метками «<д7-начало>» и «<д7-конец>»), но каждая процедура считается задетой. Только чтение, ничего не блокирует.
# Список - для долга №22 (перевод старых мест на единую функцию маски и обрезки).
# Запуск: pwsh -File poisk-obrezki.ps1 -Worktree <копия buh42-crm> [-Path 'src/extensions/Buh42_CRM_Agent/']
param(
    [Parameter(Mandatory = $true)][string]$Worktree,
    [string]$Path = 'src/'
)
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'check-before-commit.ps1') -Raw -Encoding UTF8
$m = [regex]::Match($src, '(?s)# <д7-начало>[^\r\n]*\r?\n(.*?)# <д7-конец>')
if (-not $m.Success) { throw 'в check-before-commit.ps1 нет блока д7 между метками' }
$added = New-Object Collections.ArrayList
foreach ($f in @(& git -c core.quotepath=off -C $Worktree ls-files -- $Path)) {
    if ($f -notlike '*.bsl' -or $f -like 'src/extensions/Buh42_CRM_Tests/*' -or $f -like 'src/extensions/YAXUNIT/*') { continue }
    $L = [IO.File]::ReadAllLines((Join-Path $Worktree $f))
    for ($i = 0; $i -lt $L.Count; $i++) { if ($L[$i] -match '(Лев|Сред|Прав|ТекстБезНомеров|ТекстОшибкиДляЖурнала|ТекстБезДлинныхЧисел|НачалоТекстаБезДлинныхЧисел)\s*\(') { [void]$added.Add(@($f, ($i + 1), $L[$i])) } }
}
. ([scriptblock]::Create($m.Groups[1].Value))
$all = @(@($cutBad) + @($cutWarn) | Where-Object { $_ } | Sort-Object -Unique)
"найдено: $($all.Count)"
$all

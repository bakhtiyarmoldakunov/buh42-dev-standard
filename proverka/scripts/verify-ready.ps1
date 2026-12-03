param([Parameter(Mandatory = $true)][string]$Worktree)
# Для хука pre-commit: последний отчет ветки с итогом «готово к коммиту» и его хеш совпадает с состоянием рабочей
# копии относительно базы из отчета. Иначе - код 1, коммит отклоняется.
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$Reports = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports'
$branch = (& git -C $Worktree rev-parse --abbrev-ref HEAD) -join ''
$safe = $branch -replace '[\\/:*?"<>|]', '_'
$rep = Get-ChildItem $Reports -Filter "$safe-*.md" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $rep) { Write-Host "pre-commit: нет отчета проверки для ветки $branch - запустите check-before-commit.ps1"; exit 1 }
$text = Get-Content $rep.FullName -Encoding UTF8
if (-not ($text -match 'Итог: \*\*готово к коммиту\*\*')) { Write-Host "pre-commit: последний отчет $($rep.Name) - не готово"; exit 1 }
$base = (($text | Where-Object { $_ -like '- База: *' }) -replace '^- База: ', '') | Select-Object -First 1
$want = (($text | Where-Object { $_ -like '- Хеш состояния: *' }) -replace '^- Хеш состояния: ', '') | Select-Object -First 1
$changed = @(& git -c core.quotepath=off -C $Worktree diff --name-only $base) + @(& git -c core.quotepath=off -C $Worktree ls-files --others --exclude-standard) |
    Where-Object { $_ } | Sort-Object -Unique
$sha = [Security.Cryptography.SHA256]::Create(); $sb = New-Object Text.StringBuilder
foreach ($f in $changed) {
    $full = Join-Path $Worktree $f
    $h = if (Test-Path -LiteralPath $full) { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($full))) -replace '-' } else { 'deleted' }
    [void]$sb.Append("$f`t$h`n")
}
$now = ([BitConverter]::ToString($sha.ComputeHash((New-Object Text.UTF8Encoding $false).GetBytes($sb.ToString()))) -replace '-').ToLower()
if ($now -ne $want) { Write-Host "pre-commit: рабочая копия изменилась после проверки ($($rep.Name)) - запустите проверку заново"; exit 1 }
Write-Host "pre-commit: отчет $($rep.Name) совпадает с рабочей копией"
exit 0

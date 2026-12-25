param(
  [Parameter(Mandatory = $true)][string]$Log,        # checkconfig.log из рабочей папки проверки (запуск с -KeepWork)
  [Parameter(Mandatory = $true)][string]$Baseline,   # checkconfig-baseline.txt, который читает check-before-commit.ps1 ($Tools)
  [switch]$Apply                                     # без ключа - только показать, что будет добавлено
)
# Принято пользователем 25.12 (№149): внести в базовый список CheckConfig ТОЛЬКО сообщения о синхронных вызовах
# в двух модулях тестового расширения Buh42_CRM_Tests: Тест_DirectBank_ПраваРолей_UI (файловые операции) и
# Утилита_ТестовыйКлиент_Форма (ЗапуститьПриложение). Остальные сообщения и весь вид проверки не трогаются.
# Нормализация - та же, что в check-before-commit.ps1 (убраны номера строк «(N,M)»).
$lines = @(Get-Content $Log -Encoding UTF8 | Where-Object { $_ -match 'Buh42_CRM_Tests' } |
  ForEach-Object { ($_.Trim() -replace '\(\d+,\d+\)', '') } |
  Where-Object { $_ -match '(Тест_DirectBank_ПраваРолей_UI|Утилита_ТестовыйКлиент)' -and $_ -match '(?i)синхронн' } |
  Sort-Object -Unique)
$have = if (Test-Path $Baseline) { @(Get-Content $Baseline -Encoding UTF8) } else { @() }
$add = @($lines | Where-Object { $have -notcontains $_ })
"найдено сообщений: $($lines.Count), новых для базового списка: $($add.Count)"
$add | ForEach-Object { "  + $_" }
if ($Apply -and $add.Count) { Add-Content -LiteralPath $Baseline -Value $add -Encoding UTF8; 'добавлено' }

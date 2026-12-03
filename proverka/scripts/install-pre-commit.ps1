﻿param([string]$Repo = 'C:\projects\buh42-crm')
# Ставит локальный хук pre-commit (tools\pre-commit) в общий каталог хуков репозитория buh42-crm. Хук срабатывает
# только в рабочих копиях C:\projects\buh42-crm-*; в основной копии и в других путях сразу пропускает коммит.
# Существующий pre-commit не затирается. В репозиторий хук не попадает (.git/hooks не версионируется).
# После установки - проверка запуском хука напрямую, без коммитов.
$common = (& git -C $Repo rev-parse --git-common-dir).Trim()
if (-not [IO.Path]::IsPathRooted($common)) { $common = Join-Path $Repo $common }
$target = Join-Path $common 'hooks\pre-commit'
if (Test-Path $target) { "pre-commit уже есть: $target - не заменяю"; exit 1 }
Copy-Item (Join-Path $PSScriptRoot 'pre-commit') $target
"установлен: $target"
$sh = 'C:\Program Files\Git\bin\sh.exe'
Push-Location 'C:\projects\buh42-crm-regzup'; & $sh $target; "своя копия (отчета «готово» нет): код $LASTEXITCODE (ожидается 1)"; Pop-Location
Push-Location $Repo; & $sh $target; "основная копия: код $LASTEXITCODE (ожидается 0)"; Pop-Location

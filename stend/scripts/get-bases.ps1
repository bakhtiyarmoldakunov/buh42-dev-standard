param(
    [string[]]$Only = @(),          # id баз из stend/bases.json; пусто - все загруженные
    [switch]$Replace                # заменить уже развёрнутую базу (старая переименовывается в *.old-<время>)
)
# Скачивает тестовые базы из закрытого реестра пакетов GitLab (stend/bases.json), сверяет SHA256 и кладёт 1Cv8.1CD
# в папку базы. Доступ - через glab (один раз: glab auth login --hostname gitlab.com --web). Токен скрипт не видит.
# Уже развёрнутую базу не трогает без -Replace. Загрузка исходников и изоляция - отдельные шаги (поле after).
$ErrorActionPreference = 'Stop'
$Manifest = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot '..\bases.json') | ConvertFrom-Json
$Glab = (Get-Command glab -ErrorAction SilentlyContinue).Source
if (-not $Glab) { $Glab = 'C:\Tools\glab\bin\glab.exe' }
if (-not (Test-Path $Glab)) { throw 'Нет glab: распаковать GitLab CLI в C:\Tools\glab и войти (glab auth login --web)' }
$Project = [uri]::EscapeDataString($Manifest.registryProject)
New-Item -ItemType Directory -Force $Manifest.cache | Out-Null

foreach ($b in $Manifest.bases) {
    if ($Only.Count -and $Only -notcontains $b.id) { continue }
    if (-not $b.version -or -not $b.sha256) { "$($b.id): пропущена - $($b.status)"; continue }
    $cached = Join-Path $Manifest.cache "$($b.package)-$($b.version)-$($b.file)"
    if (-not ((Test-Path $cached) -and (Get-FileHash $cached -Algorithm SHA256).Hash -eq $b.sha256)) {
        "$($b.id): скачиваю $($b.package) $($b.version)"
        $part = "$cached.part"
        # Файл больше лимита пакета (5 ГБ) лежит в реестре кусками: parts - имена кусков по порядку, sha256 - от целого файла.
        $pieces = @(if ($b.parts) { $b.parts } else { $b.file })
        $got = @()
        foreach ($piece in $pieces) {
            $dst = if ($pieces.Count -gt 1) { "$cached.$piece.piece" } else { $part }
            $api = "projects/$Project/packages/generic/$($b.package)/$($b.version)/$piece"
            foreach ($try in 1..4) {   # базы по 1,5-4 ГБ: обрыв связи посреди загрузки бывает, повторяем
                $p = Start-Process $Glab -ArgumentList @('api', $api) -NoNewWindow -Wait -PassThru -RedirectStandardOutput $dst -RedirectStandardError "$part.err"
                if ($p.ExitCode -eq 0) { break }
                "$($b.id): $piece, попытка $try не удалась (glab вернул $($p.ExitCode))"; Start-Sleep -Seconds (15 * $try)
            }
            if ($p.ExitCode -ne 0) { Get-Content "$part.err"; Remove-Item (@($got) + $dst + "$part.err") -ErrorAction SilentlyContinue; throw "$($b.id): glab вернул $($p.ExitCode)" }
            $got += $dst
        }
        Remove-Item "$part.err" -ErrorAction SilentlyContinue
        if ($pieces.Count -gt 1) {
            $out = [IO.File]::Create($part)
            try { foreach ($g in $got) { $in = [IO.File]::OpenRead($g); try { $in.CopyTo($out, 4MB) } finally { $in.Dispose() } } } finally { $out.Dispose() }
            Remove-Item $got
        }
        if ((Get-FileHash $part -Algorithm SHA256).Hash -ne $b.sha256) { Remove-Item $part; throw "$($b.id): SHA256 не совпал, файл удалён" }
        Move-Item $part $cached -Force
    }
    $db = Join-Path $b.target $(if ($b.targetFile) { $b.targetFile } else { '1Cv8.1CD' })   # targetFile - не база, а файл (расширение .cfe)
    if (Test-Path $db) {
        if (-not $Replace) { "$($b.id): уже есть $db - не трогаю (для замены -Replace)"; continue }
        $old = "$db.old-" + (Get-Date -Format 'yyyyMMdd-HHmmss'); Rename-Item $db $old; "$($b.id): прежняя база сохранена как $old"
    }
    New-Item -ItemType Directory -Force $b.target | Out-Null
    Copy-Item $cached $db
    "$($b.id): готово $db (платформа $($b.platform), пользователь $($b.user)). Дальше: $($b.after)"
}

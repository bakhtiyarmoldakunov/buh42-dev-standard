# Скачивание эталона тестовой базы buh42.crm (GitLab Package Registry, пакет buh42-crm-test-baseline) с сохраненным
# на компьютере доступом git к gitlab.com. Запускает владелец в своем терминале. Токен берется из хранилища git
# (git credential fill), используется только для одного GET-запроса пакета, не выводится, не пишется в файлы и
# переменные окружения. Ответ 401/403 - токен без права чтения реестра (read_api): нужен другой способ.
$ErrorActionPreference = 'Stop'
$Url = 'https://gitlab.com/api/v4/projects/buh42%2Fbuh42-crm/packages/generic/buh42-crm-test-baseline/2026.10.14-60f4db0e/baseline.1CD'
$Dir = Join-Path $PSScriptRoot 'baseline'
$Out = Join-Path $Dir 'baseline.1CD'
$Sha = '60F4DB0EE7340434C146641196994141E2F286009B4BFF011AA6B2499C8E19BE'
New-Item -ItemType Directory -Force $Dir | Out-Null

# Запрос в git через файл и cmd, а не конвейер PowerShell: в Windows PowerShell 5.1 и конвейер, и StandardInput
# могут добавить BOM, и git отвечает «credential missing protocol field» (42BISH-001008, 04.12.2026).
# В файле запроса секрета нет.
$req = Join-Path $env:TEMP 'gitlab-cred-request.txt'
[IO.File]::WriteAllText($req, "protocol=https`nhost=gitlab.com`n`n", (New-Object Text.ASCIIEncoding))
$cred = & cmd.exe /d /c "git credential fill < `"$req`" 2>nul"
[IO.File]::Delete($req)
$secret = ($cred | Where-Object { $_ -like 'password=*' } | Select-Object -First 1) -replace '^password=', ''
$cred = $null
if (-not $secret) { throw 'В хранилище git нет учетных данных для gitlab.com' }

Add-Type -AssemblyName System.Net.Http
$code = 0
foreach ($kind in 'PRIVATE-TOKEN', 'Bearer') {
    $client = New-Object Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromMinutes(10)
    if ($kind -eq 'Bearer') { $client.DefaultRequestHeaders.Authorization = New-Object Net.Http.Headers.AuthenticationHeaderValue('Bearer', $secret) }
    else { $client.DefaultRequestHeaders.Add('PRIVATE-TOKEN', $secret) }
    $resp = $client.GetAsync($Url, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    $code = [int]$resp.StatusCode
    if ($resp.IsSuccessStatusCode) {
        $fs = [IO.File]::Create($Out)
        try { $resp.Content.CopyToAsync($fs).GetAwaiter().GetResult() } finally { $fs.Dispose() }
        $client.Dispose()
        break
    }
    $client.Dispose()
}
$secret = $null
Remove-Variable secret -ErrorAction SilentlyContinue
[GC]::Collect()

if (-not (Test-Path $Out)) { "Не скачан: GitLab ответил $code"; exit 1 }
$h = (Get-FileHash $Out -Algorithm SHA256).Hash
if ($h -ne $Sha) { Remove-Item $Out; "Контрольная сумма не совпала - файл удален"; exit 1 }
"Готово: $Out, SHA-256 совпадает"

# Список SHA-256 имен баз из справочника Базы локальной копии CRM (копия прода) для проверки диффа.
# Сами имена не выводятся и не сохраняются. Запуск - 32-битным PowerShell (COM 1С).
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
$c = New-Object -ComObject 'V85.COMConnector'
$db = $c.Connect('File="' + $(if ($env:BUH42_CRM_IB) { $env:BUH42_CRM_IB } else { 'C:\Users\user\Documents\tardis' }) + '";Usr="' + $(if ($env:BUH42_CRM_USER) { $env:BUH42_CRM_USER } else { 'Andrey_D_Beta' }) + '";')
$q = M $db 'NewObject' @('Запрос')
[void][System.__ComObject].InvokeMember('Текст', [Reflection.BindingFlags]::SetProperty, $null, $q, @('ВЫБРАТЬ РАЗЛИЧНЫЕ Б.ИмяБазы КАК Имя ИЗ Справочник.Базы КАК Б ГДЕ Б.ИмяБазы <> ""'))
$s = M (M $q 'Выполнить') 'Выбрать'
$sha = [Security.Cryptography.SHA256]::Create(); $enc = New-Object Text.UTF8Encoding $false
$out = New-Object Collections.Generic.HashSet[string]
while ((M $s 'Следующий')) {
    $n = ([string](P $s 'Имя')).Trim().ToLower()
    # Только характерные имена (от 6 символов, с цифрой, _ или -): общие слова вроде test дают ложные срабатывания.
    if ($n.Length -ge 6 -and $n -match '[0-9_\-]') { [void]$out.Add(([BitConverter]::ToString($sha.ComputeHash($enc.GetBytes($n))) -replace '-').ToLower()) }
}
[IO.File]::WriteAllLines((Join-Path $PSScriptRoot 'prod-names.sha256'), [string[]]@($out), $enc)
"hashes=$($out.Count)"

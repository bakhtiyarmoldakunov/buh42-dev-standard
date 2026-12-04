param([string]$CrmUser = '', [string]$Ib = 'C:\Бух42\mcp-local\crm')
# Копия CRM стенда: внешние адреса -> 127.0.0.1, секреты -> пусто. Запись с ОбменДанными.Загрузка (без обработчиков). Значения не выводятся.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
function Err($e) { (($e.Exception.InnerException, $e.Exception | ? { $_ } | Select -First 1).Message -replace '\s+', ' ') }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="' + $Ib + '";Usr="' + $CrmUser + '";')
$placeholder = 'C:\Бух42\mcp-local\agent-placeholder.txt'

function Get-NewValue([string]$v, [string]$action) {
  if ($v -eq '') { return $v }
  $isLocal = $v -match '127\.0\.0\.1|localhost'
  switch ($action) {
    'clear' { return '' }
    'host' {
      if ($isLocal) { return $v }
      if ($v -match '^\\\\') { return '' }
      if ($v -match '(?i)^([a-z][a-z0-9+.-]*://)(?:[^/@]*@)?[^/:?#]+(:\d+)?(.*)$') { return $Matches[1] + '127.0.0.1' + $Matches[3] }
      if ($v -match '(?i)srvr\s*=') { return '' }
      if ($v -match '(?i)^[a-z0-9-]+(\.[a-z0-9-]+)+(:\d+)?(/.*)?$' -or $v -match '^\d{1,3}(\.\d{1,3}){3}') { return '127.0.0.1' }
      if ($v -match '(?i)^[a-z0-9-]+(:\d+)?$') { return '127.0.0.1' }   # имя хоста без домена (сервер 1С)
      return $v
    }
    'path' {  # файл: сетевой путь/URL -> заглушка, локальный путь оставляем
      if ($isLocal) { return $v }
      if ($v -match '^\\\\' -or $v -match '(?i)^[a-z]+://') { return $placeholder }
      return $v
    }
    'conn' {  # строка соединения 1С: серверная/веб -> пусто, файловая локальная - оставить
      if ($isLocal) { return $v }
      if ($v -match '(?i)srvr\s*=|ws\s*=|^\\\\|file\s*=\s*"?\\\\') { return '' }
      return $v
    }
  }
}

# --- Константы-строки
'=== Константы'
$strConst = @{ HTTP_ADL='host'; HTTP_Core='host'; HTTP_Corp='host'; HTTP_Sauri='host'; HTTP_MS='host'; HTTP_ViPNet='host'; HTTP_TardisTask='host'; ИмяВебСервераТардис='host'
  GoogleИдентификаторКлиента='clear'; GoogleКлючAPI='clear'; GoogleСекретКлиента='clear'; EFSOL_ServiceToken='clear'; OpenAI='clear'; TardisToken='clear'; TardisUserID='clear'
  TardisUserLogin='clear'; TardisUserPass='clear'; КаталогСлужебныхФайлов='path'; КаталогПубликацийБухБаз='path'; ПутьАрхивовЖурналаРегистрации='path' }
foreach ($k in $strConst.Keys) {
  try {
    $mgr = P (P $t 'Константы') $k; $v = [string](M $mgr 'Получить'); $nv = Get-NewValue $v $strConst[$k]
    if ($strConst[$k] -eq 'path' -and $nv -eq $placeholder) { $nv = '' }
    if ($nv -ne $v) { $vm = M $mgr 'СоздатьМенеджерЗначения'; S $vm 'Значение' $nv; S (P $vm 'ОбменДанными') 'Загрузка' $true; [void](M $vm 'Записать'); "  $k -> $(if ($nv) { 'адрес 127.0.0.1' } else { 'очищено' })" }
  } catch { "  ${k}: " + (Err $_) }
}
# --- Константы-хранилища с адресами/секретами -> пустое хранилище
foreach ($k in 'DaMIA', 'Pyrogram', 'n8n', 'БитриксЧатПоддержки', 'КНАП', 'СервисАренда', 'УчетныеДанныеИТС', 'Provider', 'Neuro42', 'VPS', 'Supabase', 'DialogFlow') {
  try {
    $mgr = P (P $t 'Константы') $k; $cur = M (M $mgr 'Получить') 'Получить'
    if ($null -eq $cur) { continue }
    $vm = M $mgr 'СоздатьМенеджерЗначения'; S $vm 'Значение' ($t.NewObject('ValueStorage', $null)); S (P $vm 'ОбменДанными') 'Загрузка' $true; [void](M $vm 'Записать'); "  $k -> хранилище очищено"
  } catch { "  ${k}: " + (Err $_) }
}

# --- Реквизиты справочников
'=== Справочники'
$rules = @(
  @('РазмещенияБаз', 'ВебСервер', 'host'), @('РазмещенияБаз', 'Сервер1с', 'host'), @('РазмещенияБаз', 'Логин', 'clear'), @('РазмещенияБаз', 'Пароль', 'clear'),
  @('РазмещенияБаз', 'ПутьКБазе1с', 'conn'), @('РазмещенияБаз', 'ПутьК1С', 'conn'),
  @('МетодыАПИ', 'Адрес', 'host'), @('ОператорыФискальныхДанных', 'Сервер', 'host'),
  @('ОрганизацииБаз', 'ОФДТокен', 'clear'), @('ОрганизацииБаз', 'ПарольЭДО', 'clear'), @('ОрганизацииБаз', 'ЛогинЭДО', 'clear'), @('ОрганизацииБаз', 'ОсобенностиУчетаАдрес', 'host'),
  @('Пользователи', 'ТокенЯдра', 'clear'), @('Пользователи', 'ПарольДоступаВБазы', 'clear'),
  @('ВнешниеОбработки', 'Размещение', 'path'), @('ХранилищаДокументов', 'СетевойПуть', 'clear'),
  @('ЧатБоты_ЧатБоты', 'URLЧатБота', 'host'), @('ЧатБоты_ЧатБоты', 'Сервер', 'host'), @('ЧатБоты_ЧатБоты', 'Сервер1СURL', 'host'), @('ЧатБоты_ЧатБоты', 'КлючТокен', 'clear'),
  @('ПрофилиТКС', 'АдресСервера', 'host'),
  @('УчетныеЗаписиЭлектроннойПочты', 'Сервер', 'host'), @('УчетныеЗаписиЭлектроннойПочты', 'Логин', 'clear'), @('УчетныеЗаписиЭлектроннойПочты', 'Пароль', 'clear')
)
foreach ($r in $rules) {
  $obj, $f, $act = $r; $changed = 0; $total = 0
  try {
    $q = $t.NewObject('Query'); S $q 'Текст' "ВЫБРАТЬ Т.Ссылка КАК С ИЗ Справочник.$obj КАК Т ГДЕ ПОДСТРОКА(Т.$f, 1, 1000) <> """""
    $s = M (M $q 'Выполнить') 'Выбрать'
    while (M $s 'Следующий') {
      $total++; $o = M (P $s 'С') 'ПолучитьОбъект'; $v = [string](P $o $f); $nv = Get-NewValue $v $act
      if ($nv -ne $v) { S $o $f $nv; S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать'); $changed++ }
    }
    if ($total) { "  $obj.$f ($act): заполнено $total, изменено $changed" }
  } catch { "  $obj.${f}: " + (Err $_) }
}

# --- Регистры с токенами -> очистить целиком
'=== Регистры'
foreach ($reg in 'ТокеныПользователей', 'УчетныеДанныеGoogle', 'ТокеныСбис') {
  try {
    $q = $t.NewObject('Query'); S $q 'Текст' "ВЫБРАТЬ КОЛИЧЕСТВО(*) КАК Н ИЗ РегистрСведений.$reg"; $s = M (M $q 'Выполнить') 'Выбрать'; [void](M $s 'Следующий'); $n = P $s 'Н'
    if ($n -gt 0) { $rs = M (P (P $t 'РегистрыСведений') $reg) 'СоздатьНаборЗаписей'; S (P $rs 'ОбменДанными') 'Загрузка' $true; [void](M $rs 'Записать' @($true)); "  ${reg}: очищено записей $n" }
  } catch { "  ${reg}: " + (Err $_) }
}

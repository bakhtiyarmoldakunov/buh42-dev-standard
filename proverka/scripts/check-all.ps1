param([string]$Only = '', [string]$Marks = '', [switch]$ReuseReport)
# Прогон check-before-commit.ps1 по рабочим копиям веток MCP. Основная конфигурация локальной CRM приводится к ветке
# скриптом загрузки (MainLoad); ветки расширения - без загрузки основной конфигурации.
# Marks - JSON {"<копия>": {"Review": "...", "FailingTest": "...", "RealStand": "...", "ReviewRounds": ["<круг1.md>", ...], "FeatureJournal": "<журнал фичи>"}} с отметками ревью и падающего теста.
$Tools = $PSScriptRoot
$Sp = 'C:\Users\user\AppData\Local\Temp\claude\1c2394b16b587ece\1d08e846-7109-414f-95c2-6755c5f16c20\scratchpad'
$Ext = 'origin/feature/mcp-ut-configs'
$Test = 'origin/test'
# Порядок: сначала ветки с собственной загрузкой основной конфигурации, затем общая (A1, A2, 2c, 2e) - так локальная CRM
# в конце остается в состоянии общей загрузки.
$List = @(
    @{ W = 'buh42-crm-zup-tofact'; B = $Test; L = "$Sp\load-main-tofact.ps1" },
    @{ W = 'buh42-crm-zup-sno'; B = $Test; L = "$Sp\load-main-sno.ps1" },
    @{ W = 'buh42-crm-2d'; B = $Test; L = "$Sp\load-main-a1.ps1" },
    @{ W = 'buh42-crm-2d-a2'; B = $Test; L = "$Sp\load-main-a1.ps1" },
    @{ W = 'buh42-crm-2c2'; B = $Test; L = "$Sp\load-main-a1.ps1" },
    @{ W = 'buh42-crm-2e-cost'; B = $Test; L = "$Sp\load-main-a1.ps1" },
    @{ W = 'buh42-crm-2e-tax'; B = $Test; L = "$Sp\load-main-a1.ps1" },
    @{ W = 'buh42-crm-org-inn-kpp'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-zup-empty-sno'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-tofact-shortcut'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-eshn'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-mcp-address'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-config-detect'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-placements'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-kindfill'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-acc-perbase'; B = $Ext; L = '' },
    @{ W = 'buh42-crm-regzup'; B = $Ext; L = '' }
)
$m = if ($Marks -and (Test-Path $Marks)) { Get-Content $Marks -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
foreach ($i in $List) {
    if ($Only -and ($Only -split ',') -notcontains $i.W) { continue }
    $a = @{ Worktree = "C:\projects\$($i.W)"; Base = $i.B }
    if ($i.L) { $a.MainLoadScript = $i.L }
    if ($ReuseReport) { $a.ReuseReport = $true }
    if ($m -and $m.($i.W)) { if ($m.($i.W).Review) { $a.Review = $m.($i.W).Review }; if ($m.($i.W).FailingTest) { $a.FailingTest = $m.($i.W).FailingTest }; if ($m.($i.W).RealStand) { $a.RealStand = $m.($i.W).RealStand }; if ($m.($i.W).ReviewRounds) { $a.ReviewRounds = @($m.($i.W).ReviewRounds) }; if ($m.($i.W).FeatureJournal) { $a.FeatureJournal = $m.($i.W).FeatureJournal } }
    "### $($i.W)"
    & (Join-Path $Tools 'check-before-commit.ps1') @a
}

#Requires -Version 5.1
<#
    Русский перевод интерфейса Huorong Internet Security 6.0.13.3
    Установка из безопасного режима.

    Huorong защищает папку bin драйвером: в обычной загрузке запись
    запрещена даже администратору. В безопасном режиме драйверы Huorong
    не загружаются, поэтому файлы можно заменить.

    Запуск: install.cmd (двойной клик).
#>

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-SafeMode {
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\SafeBoot\Option'
    if (Test-Path $k) {
        $v = (Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).OptionValue
        if ($null -ne $v -and $v -ne 0) { return $true }
    }
    try {
        $state = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).BootupState
        if ($state -match 'Safe') { return $true }
    } catch {}
    return $false
}

function Clear-SafeBootFlag {
    $changed = $false
    try {
        $dump = (& bcdedit.exe /enum '{current}' 2>$null | Out-String)
        if ($dump -match '(?im)^\s*safeboot\s') {
            & bcdedit /deletevalue '{current}' safeboot 2>$null | Out-Null
            $changed = $true
        }
        if ($dump -match '(?im)^\s*safebootalternateshell\s') {
            & bcdedit /deletevalue '{current}' safebootalternateshell 2>$null | Out-Null
            $changed = $true
        }
    } catch {}
    return $changed
}

function Write-Step($text) { Write-Host ""; Write-Host "== $text" -ForegroundColor Cyan }
function Write-Ok($text)   { Write-Host "   [OK] $text" -ForegroundColor Green }
function Write-Warn2($text){ Write-Host "   [!] $text" -ForegroundColor Yellow }
function Write-Err($text)  { Write-Host "   [x] $text" -ForegroundColor Red }

trap {
    Write-Host ""
    Write-Host ("Ошибка: " + $_.Exception.Message) -ForegroundColor Red
    Read-Host "Нажмите Enter для выхода"
    exit 1
}

if (-not (Test-Admin)) {
    Write-Host "Нужны права администратора — перезапускаю с повышением..." -ForegroundColor Yellow
    $psi = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"{0}"' -f $PSCommandPath)
    ) -join ' '
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $psi -Verb RunAs -Wait | Out-Null
    } catch {
        Write-Err "Не удалось получить права администратора."
        Read-Host "Нажмите Enter для выхода"
    }
    return
}

$InSafeMode = Test-SafeMode

Write-Host ""
Write-Host "  Русский перевод Huorong Internet Security 6.0.13.3" -ForegroundColor White
Write-Host "  ===================================================" -ForegroundColor DarkGray

$Root    = Split-Path -Parent $PSCommandPath
$UiDir   = Join-Path $Root 'ui'
$Targets = @('main','hrconfig','log','secanalysisui','popup','leakrepair','update',
             'sysclean','popblock','ARPProt','FileShred','SysDiag','NetDiag',
             'netflow','Autoruns','DHCP','rclick')

if (-not (Test-Path $UiDir)) {
    Write-Err "Не найдена папка ui рядом со скриптом: $UiDir"
    Read-Host "Нажмите Enter для выхода"; return
}

# ---------------------------------------------------------------- поиск Huorong

Write-Step "Поиск Huorong"

$Bin = $null
$candidates = @(
    'C:\Program Files\Huorong\Sysdiag\bin',
    'C:\Program Files (x86)\Huorong\Sysdiag\bin'
)
foreach ($key in @('HKLM:\SOFTWARE\Huorong\Sysdiag','HKLM:\SOFTWARE\WOW6432Node\Huorong\Sysdiag')) {
    if (Test-Path $key) {
        foreach ($name in @('InstallDir','InstallPath','Path','BinPath')) {
            $v = (Get-ItemProperty -Path $key -Name $name -ErrorAction SilentlyContinue).$name
            if ($v) {
                if (Test-Path (Join-Path $v 'bin')) { $candidates += (Join-Path $v 'bin') }
                elseif (Test-Path (Join-Path $v 'HipsMain.exe')) { $candidates += $v }
            }
        }
    }
}
foreach ($c in ($candidates | Select-Object -Unique)) {
    if ((Test-Path $c) -and (Test-Path (Join-Path $c 'HipsMain.exe'))) { $Bin = $c; break }
}
if (-not $Bin) {
    Write-Warn2 "Стандартный путь не найден. Укажите папку bin Huorong вручную."
    $manual = (Read-Host "Путь").Trim('"').Trim()
    if ((Test-Path $manual) -and (Test-Path (Join-Path $manual 'HipsMain.exe'))) { $Bin = $manual }
}
if (-not $Bin) {
    Write-Err "Huorong Internet Security не найден. Установка прервана."
    Read-Host "Нажмите Enter для выхода"; return
}
Write-Ok "Папка Huorong: $Bin"

$Version = 'неизвестна'
try { $Version = (Get-Item (Join-Path $Bin 'HipsMain.exe')).VersionInfo.FileVersion } catch {}
Write-Ok "Версия: $Version"
if ($Version -and ($Version -notlike '6.0.13*')) {
    Write-Warn2 "Перевод собран для 6.0.13.3. На другой версии часть строк останется английской."
}

if ($InSafeMode) {
    Write-Ok "Загрузка: безопасный режим (защита Huorong не работает)"
} else {
    Write-Warn2 "Загрузка: обычный режим. Скорее всего, запись будет заблокирована."
}

# ---------------------------------------------------------------- состав установки

$toInstall = @()
foreach ($t in $Targets) {
    $src = Join-Path $UiDir ($t + '.ui')
    $dst = Join-Path $Bin ($t + '.ui')
    if (-not (Test-Path $src)) { Write-Warn2 "Нет файла перевода: $t.ui — пропускаю"; continue }
    if (-not (Test-Path $dst)) { Write-Warn2 "В этой версии нет $t.ui — пропускаю"; continue }
    $toInstall += $t
}
if ($toInstall.Count -eq 0) {
    Write-Err "Нечего устанавливать. Установка прервана."
    Read-Host "Нажмите Enter для выхода"; return
}

# ---------------------------------------------------------------- можно ли писать

Write-Step "Проверка доступа к файлам"

$locked = $false
$probe = Join-Path $Bin ('.ru_probe_' + [Guid]::NewGuid().ToString('N') + '.tmp')
try {
    [IO.File]::WriteAllText($probe, 'probe')
    Remove-Item $probe -Force
} catch { $locked = $true }

if ($locked) {
    Write-Warn2 "Запись в папку Huorong заблокирована защитой."
    Write-Host ""
    Write-Host "  Файлы не изменены. Установка возможна только из безопасного режима." -ForegroundColor White
    Write-Host ""
    Write-Host "  Как войти:" -ForegroundColor White
    Write-Host "   1. Закройте это окно." -ForegroundColor Gray
    Write-Host "   2. Запустите reboot-safe.cmd (двойной клик)." -ForegroundColor Gray
    Write-Host "   3. Компьютер перезагрузится в безопасный режим." -ForegroundColor Gray
    Write-Host "   4. Войдите в систему и снова запустите install.cmd." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  В безопасном режиме PIN может не работать —" -ForegroundColor Yellow
    Write-Host "  понадобится пароль учётной записи Windows." -ForegroundColor Yellow
    Write-Host ""
    Read-Host "Нажмите Enter для выхода"
    return
}

# ---------------------------------------------------------------- установка

Write-Step "Закрытие окон Huorong"

$uiProcs = @('HipsTray','HipsMain','HipsSettings','HipsLog','HipsUpdate','HipsPopup',
             'HipsSecAnalysis','HipsNetFlow','HipsAutoruns','HipsFileShred','HipsSysDiag',
             'HipsNetDiag','HipsDHCP','HipsRClick','HipsVulScan','HipsSysClean',
             'HipsPopupBlocker','HipsARPProt')
foreach ($p in $uiProcs) {
    Get-Process -Name $p -ErrorAction SilentlyContinue | ForEach-Object {
        try { $_.CloseMainWindow() | Out-Null } catch {}
    }
}
Start-Sleep -Seconds 2
foreach ($p in $uiProcs) {
    Get-Process -Name $p -ErrorAction SilentlyContinue | ForEach-Object {
        try { Stop-Process -Id $_.Id -Force -ErrorAction Stop } catch {}
    }
}
Start-Sleep -Seconds 1

Write-Step "Установка"

$failed = @()
foreach ($t in $toInstall) {
    $src = Join-Path $UiDir ($t + '.ui')
    $dst = Join-Path $Bin ($t + '.ui')
    try {
        Copy-Item $src $dst -Force -ErrorAction Stop
        if ((Get-FileHash $src -Algorithm SHA256).Hash -ne (Get-FileHash $dst -Algorithm SHA256).Hash) {
            $failed += $t
        }
    } catch { $failed += $t }
}

if ($failed.Count -gt 0) {
    Write-Err "Не удалось заменить: $($failed -join ', ')"
    if ($InSafeMode) {
        Write-Host "   Запустите reboot-safe.cmd, чтобы вернуться к обычной загрузке," -ForegroundColor Yellow
        Write-Host "   и попробуйте установить перевод ещё раз." -ForegroundColor Yellow
    } else {
        Write-Host "   Запустите reboot-safe.cmd, войдите в безопасный режим и повторите." -ForegroundColor Yellow
    }
    Read-Host "Нажмите Enter для выхода"; return
}
Write-Ok "Заменено файлов: $($toInstall.Count)"

# контрольная проверка: не вернула ли самозащита официальные файлы сразу же
Start-Sleep -Seconds 2
$restored = @()
foreach ($t in $toInstall) {
    $src = Join-Path $UiDir ($t + '.ui')
    $dst = Join-Path $Bin ($t + '.ui')
    if ((Get-FileHash $src -Algorithm SHA256).Hash -ne (Get-FileHash $dst -Algorithm SHA256).Hash) {
        $restored += $t
    }
}
if ($restored.Count -gt 0) {
    Write-Err "Huorong вернул свои файлы: $($restored -join ', ')"
    Write-Host "   Сработала самозащита. Установка возможна только из безопасного режима." -ForegroundColor Yellow
    if (-not $InSafeMode) {
        Write-Host "   Запустите reboot-safe.cmd, войдите в безопасный режим и повторите." -ForegroundColor Yellow
    }
    Read-Host "Нажмите Enter для выхода"; return
}

if ($InSafeMode) {
    if (Clear-SafeBootFlag) {
        Write-Ok "Флаг безопасного режима снят — следующая загрузка обычная"
    } else {
        Write-Warn2 "Не удалось снять флаг безопасного режима. Снимите его вручную (msconfig → «Безопасный режим»)."
    }
}

if (-not $InSafeMode) {
    $tray = Join-Path $Bin 'HipsTray.exe'
    if (Test-Path $tray) {
        try { Get-Process -Name 'HipsTray' -ErrorAction Stop | Out-Null }
        catch { try { Start-Process $tray | Out-Null; Write-Ok "Трей Huorong запущен" } catch {} }
    }
}

Write-Host ""
if ($InSafeMode) {
    Write-Host "  Готово. Перевод установлен." -ForegroundColor Green
    Write-Host ""
    Write-Host "  Перезагрузите компьютер обычным способом:" -ForegroundColor White
    Write-Host "  Пуск → Завершение работы → Перезагрузка." -ForegroundColor Gray
    Write-Host "  После загрузки Huorong откроется на русском." -ForegroundColor Gray
} else {
    Write-Host "  Готово. Откройте Huorong — интерфейс на русском." -ForegroundColor Green
}
Write-Host ""
Read-Host "Нажмите Enter для выхода"

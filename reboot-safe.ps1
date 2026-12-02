#Requires -Version 5.1
<#
    Перезагрузка в безопасный режим для установки перевода Huorong.
    Запуск: reboot-safe.cmd

    В обычном режиме скрипт включает одноразовый безопасный режим и
    перезагружает компьютер. Дальше нужно запустить install.cmd.
    install.ps1 после успешной установки сам снимает флаг.

    Если скрипт запущен уже в безопасном режиме, он предлагает снять флаг
    и вернуться к обычной загрузке.
#>

$ErrorActionPreference = 'Stop'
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

function Get-BootDump {
    try { return (& bcdedit.exe /enum '{current}' 2>$null | Out-String) } catch { return '' }
}

function Clear-SafeBootFlag {
    $changed = $false
    $dump = Get-BootDump
    try {
        if ($dump -match '(?im)^\s*safeboot\s') {
            & bcdedit.exe /deletevalue '{current}' safeboot 2>$null | Out-Null
            $changed = $true
        }
        if ($dump -match '(?im)^\s*safebootalternateshell\s') {
            & bcdedit.exe /deletevalue '{current}' safebootalternateshell 2>$null | Out-Null
            $changed = $true
        }
        if (-not $changed) {
            # флага может не быть в выводе из-за локализации — пробуем удалить напрямую
            & bcdedit.exe /deletevalue '{current}' safeboot 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0) { $changed = $true }
        }
    } catch {}
    return $changed
}

function Show-ManualHelp {
    Write-Host ""
    Write-Host "  Можно войти в безопасный режим вручную:" -ForegroundColor White
    Write-Host "   1. Пуск -> значок питания." -ForegroundColor Gray
    Write-Host "   2. Зажмите Shift и нажмите «Перезагрузка»." -ForegroundColor Gray
    Write-Host "   3. «Поиск и устранение неисправностей» ->" -ForegroundColor Gray
    Write-Host "      «Дополнительные параметры» -> «Параметры загрузки»" -ForegroundColor Gray
    Write-Host "      -> «Перезагрузить»." -ForegroundColor Gray
    Write-Host "   4. В списке нажмите 4 (или 5 — с сетью)." -ForegroundColor Gray
    Write-Host ""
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

Write-Host ""
Write-Host "  Huorong RU — перезагрузка в безопасный режим" -ForegroundColor White
Write-Host "  ==============================================" -ForegroundColor DarkGray
Write-Host ""

$InSafeMode = Test-SafeMode

if ($InSafeMode) {
    Write-Ok "Компьютер уже загружен в безопасном режиме."
    Write-Host ""
    Write-Host "  Что делать дальше:" -ForegroundColor White
    Write-Host "   - установить перевод: запустите install.cmd;" -ForegroundColor Gray
    Write-Host "   - или вернуться к обычной загрузке прямо сейчас." -ForegroundColor Gray
    Write-Host ""
    $ans = Read-Host "Снять флаг безопасного режима и перезагрузиться обычно? (Y — да, Enter — нет)"
    if ($ans -notmatch '^[YyДд]') {
        Write-Host ""
        Write-Host "  Оставлено как есть. Запустите install.cmd." -ForegroundColor Yellow
        Write-Host ""
        Read-Host "Нажмите Enter для выхода"
        return
    }

    Write-Step "Возврат к обычной загрузке"
    if (Clear-SafeBootFlag) {
        Write-Ok "Флаг безопасного режима снят"
    } else {
        Write-Warn2 "Флаг уже снят или снять не удалось — следующая загрузка и так обычная."
    }
    Write-Host ""
    Write-Host "  Компьютер перезагрузится через 3 секунды..." -ForegroundColor White
    Start-Sleep -Seconds 3
    try { Restart-Computer -Force } catch {
        Write-Warn2 "Перезагрузите компьютер вручную: Пуск -> Перезагрузка."
        Read-Host "Нажмите Enter для выхода"
    }
    return
}

Write-Host "  Следующая загрузка будет в безопасном режиме." -ForegroundColor White
Write-Host "  После входа запустите install.cmd — он установит перевод" -ForegroundColor Gray
Write-Host "  и сам вернёт обычную загрузку." -ForegroundColor Gray
Write-Host ""
Write-Host "  В безопасном режиме PIN обычно не работает —" -ForegroundColor Yellow
Write-Host "  понадобится пароль учётной записи Windows." -ForegroundColor Yellow
Write-Host ""

$ans = Read-Host "Перезагрузить сейчас? (Y — да, Enter — отмена)"
if ($ans -notmatch '^[YyДд]') {
    Write-Host ""
    Write-Host "  Отменено. Параметры загрузки не изменены." -ForegroundColor Yellow
    Write-Host ""
    Read-Host "Нажмите Enter для выхода"
    return
}

Write-Step "Включение безопасного режима"

try {
    # на случай, если остался режим «только командная строка»
    & bcdedit.exe /deletevalue '{current}' safebootalternateshell 2>$null | Out-Null
    & bcdedit.exe /set '{current}' safeboot minimal 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "bcdedit вернул код $LASTEXITCODE" }

    $dump = Get-BootDump
    if ($dump -notmatch '(?im)^\s*safeboot\s+\S+') {
        throw "Не удалось проверить флаг безопасного режима."
    }
} catch {
    Write-Err "Не удалось включить безопасный режим: $($_.Exception.Message)"
    try { & bcdedit.exe /deletevalue '{current}' safeboot 2>$null | Out-Null } catch {}
    Write-Host ""
    Write-Host "  Можно открыть меню восстановления Windows и выбрать" -ForegroundColor White
    Write-Host "  безопасный режим там." -ForegroundColor White
    Write-Host ""
    $ans2 = Read-Host "Открыть меню восстановления сейчас? (Y — да, Enter — нет)"
    if ($ans2 -match '^[YyДд]') {
        try {
            & shutdown.exe /r /o /t 5 | Out-Null
            Write-Ok "Компьютер перезагрузится в меню восстановления."
            Start-Sleep -Seconds 7
            return
        } catch {
            Write-Warn2 "Не удалось открыть меню восстановления."
        }
    }
    Show-ManualHelp
    Read-Host "Нажмите Enter для выхода"
    return
}

Write-Ok "Безопасный режим включён"
Write-Host ""
Write-Host "  Компьютер перезагрузится через 5 секунд..." -ForegroundColor White
Write-Host "  После входа запустите install.cmd." -ForegroundColor Gray
Write-Host ""

Start-Sleep -Seconds 5
try {
    Restart-Computer -Force
} catch {
    Write-Warn2 "Не удалось перезагрузить автоматически. Перезагрузите компьютер вручную."
    Read-Host "Нажмите Enter для выхода"
}

# ============================================================
#  꿀비노기 (마비노기 모바일 자동화) - 컨트롤 패널 (GUI)
#  mabinogi_UI실행기.cmd 로 실행하세요.
# ============================================================
$ErrorActionPreference = 'Stop'

# ----- 관리자 권한 확인 (게임 입력에 필요) -----
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'))
  exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ----- 작업표시줄 아이콘/그룹 분리 -----
# 이 창은 powershell.exe 안에서 뜨기 때문에 기본으로는 작업표시줄에서 PowerShell 아이콘으로
# 묶입니다. 창을 만들기 전에 전용 AppUserModelID 를 부여하면 작업표시줄이 이 창을 독립 앱으로
# 취급해 창 아이콘(꿀단지, $form.Icon)을 그대로 보여줍니다.
try {
  Add-Type -Namespace Win32 -Name TaskbarAppId -MemberDefinition @'
[DllImport("shell32.dll", SetLastError = true)]
public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string AppID);
'@
  [Win32.TaskbarAppId]::SetCurrentProcessExplicitAppUserModelID('HoneyNogi.ControlPanel') | Out-Null
} catch { }

# ----- 임베디드 호스트 모드 감지 (v2.1.4 작업 관리자 브랜딩) -----
# HoneyNogi.exe --embedded-host 로 실행되면 이 스크립트는 powershell.exe 가 아니라 exe 안의
# PowerShell 호스트(HoneyNogiHost)에서 돕니다. 이때 워커/리사이즈 헬퍼도 같은 exe 의
# --run 으로 띄워야 작업 관리자 전체가 '꿀비노기'(꿀단지 아이콘)로 표시됩니다.
# 판별은 호스트 이름($Host.Name) + exe 가 주입한 경로 환경변수의 **이중 확인**입니다
# (프로세스 이름 비교는 이름 바꾼 exe/저장소 직접 실행에서 어긋나므로 금지 - 설계 합의).
# 환경변수만으로 판별하지 않는 이유: 임베디드 GUI 가 띄운 자식에게 변수가 상속되므로,
# powershell 로 뜬 프로세스가 변수만 보고 임베디드로 오판할 수 있습니다.
$script:hostedExePath = ''
if ($Host.Name -eq 'HoneyNogiHost' -and -not [string]::IsNullOrWhiteSpace($env:HONEYNOGI_HOST_EXE) -and
    (Test-Path -LiteralPath $env:HONEYNOGI_HOST_EXE)) {
  $script:hostedExePath = [string]$env:HONEYNOGI_HOST_EXE
}

# ----- 중복 실행 방지 뮤텍스는 '구버전 정리' 다음으로 이동 (2026-07-27) -----
# 구버전 GUI가 뮤텍스를 쥔 채 실행 중이면 새 버전이 '이미 실행 중'으로 종료되므로,
# 신규 버전 최초 실행 1회의 구버전 정리(구버전 프로세스 종료 포함)를 뮤텍스 검사보다
# 먼저 수행해야 합니다. 실제 뮤텍스 획득은 아래 '구버전 정리 실행 + 중복 실행 방지'
# 섹션에 있습니다 (이 지점과 그 사이에는 함수 정의뿐이라 부작용 없음).

# 화면 꺼짐 방지용 API (자동화 실행 중에만 화면 유지 신호를 켭니다)
Add-Type -Namespace Win32 -Name PowerState -MemberDefinition @'
[DllImport("kernel32.dll")]
public static extern uint SetThreadExecutionState(uint esFlags);
'@
# 입력 상태 정리용 API: 워커를 즉시 종료(Kill)하는 순간이 워커의 키/마우스 '누름'과 '뗌'
# 사이일 수 있습니다(ALT 약 160ms, 좌클릭 약 100ms 간격). 주입된 눌림 상태는 프로세스가
# 죽어도 풀리지 않아 이후 수동 조작이 ALT+클릭처럼 동작하므로, Kill 후 강제로 떼 줍니다.
Add-Type -Namespace Win32 -Name InputRelease -MemberDefinition @'
[DllImport("user32.dll")]
public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
[DllImport("user32.dll")]
public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
'@
# 전역 단축키 감지용 API: 게임 창에 포커스가 있어도 F9/F10을 인식하기 위해
# 키보드 상태를 직접 읽습니다 (레거시 컨트롤러의 F12와 같은 방식).
Add-Type -Namespace Win32 -Name HotkeyPoll -MemberDefinition @'
[DllImport("user32.dll")]
public static extern short GetAsyncKeyState(int vKey);
'@
# 게임 창 물리 크기 추정용 API (권장 창 모드 메뉴의 현재 크기 체크 표시 - 2026-08-13):
# 비 DPI 인식 GUI 의 GetWindowRect 는 가상(축소) 좌표를 주므로, 물리 데스크톱 해상도
# (GetDeviceCaps DESKTOPHORZRES=118/VERTRES=117)와 가상 화면 크기의 비율로 환산합니다.
# 마지막 줄은 컨트롤 패널 제목줄 다크 모드용 DWM 속성 대입 선언입니다 (2026-11-12 다크 모드 - 새 Add-Type 을 늘리지 않으려고
# 조건문 밖에 이미 있는 이 블록에 붙였습니다. 부르는 곳은 Invoke-DwmTitleBarAttribute 하나뿐)
Add-Type -Namespace Win32 -Name WindowProbe -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
[DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr hWnd);
[DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
[DllImport("gdi32.dll")] public static extern int GetDeviceCaps(IntPtr hdc, int nIndex);
[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int dwAttribute, ref int pvAttribute, int cbAttribute);
'@

function Get-RecommendedSizeMatch {
  # 물리 창 크기가 권장 두 크기 중 어느 쪽인지 (순수 - 진리표 대상). 권장 창 모드 메뉴의
  # 현재 크기 체크 표시용. 허용 오차 ±6px - 정상 상태는 정확히 일치(MoveWindow/워커
  # nearest 정규화가 정확값을 씀)하고, 1280x720 같은 이웃 크기(폭 차 8px)를 권장 크기로
  # 오표시하지 않는 경계입니다. 반환: '1272' | '1908' | ''(불일치/판독 실패).
  param([int]$PhysicalWidth, [int]$PhysicalHeight)
  if (([Math]::Abs($PhysicalWidth - 1272) -le 6) -and ([Math]::Abs($PhysicalHeight - 717) -le 6)) { return '1272' }
  if (([Math]::Abs($PhysicalWidth - 1908) -le 6) -and ([Math]::Abs($PhysicalHeight - 1076) -le 6)) { return '1908' }
  return ''
}

function Get-GameWindowPhysicalSize {
  # 게임 창의 '물리 픽셀' 크기 추정 (메뉴 체크 표시용 - 실패하면 $null = 체크 없음, 무해).
  # 다중 모니터에서 배율이 서로 다르면 주 모니터 비율 기준이라 부정확할 수 있는데, 그때도
  # 체크가 안 보일 뿐 크기 적용 동작(헬퍼가 DPI 인식으로 별도 계산)에는 영향이 없습니다.
  try {
    $game = Get-Process -Name 'MabinogiMobile' -ErrorAction SilentlyContinue |
      Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if (-not $game) { return $null }
    $rect = New-Object Win32.WindowProbe+RECT
    if (-not [Win32.WindowProbe]::GetWindowRect($game.MainWindowHandle, [ref]$rect)) { return $null }
    $desktopDc = [Win32.WindowProbe]::GetDC([IntPtr]::Zero)
    try {
      $physicalScreenW = [Win32.WindowProbe]::GetDeviceCaps($desktopDc, 118)
    } finally { [void][Win32.WindowProbe]::ReleaseDC([IntPtr]::Zero, $desktopDc) }
    $virtualScreenW = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width
    if ($virtualScreenW -le 0 -or $physicalScreenW -le 0) { return $null }
    $dpiScale = $physicalScreenW / [double]$virtualScreenW
    return @{
      Width  = [int][Math]::Round(($rect.Right - $rect.Left) * $dpiScale)
      Height = [int][Math]::Round(($rect.Bottom - $rect.Top) * $dpiScale)
    }
  } catch { return $null }
}

function Apply-RecommendedWindowSize {
  # 게임 창을 권장 크기로 즉시 변경합니다. Width/Height 지정 시 그 크기(메뉴에서 사용자
  # 선택 - 2026-08-13 시안 확정), 미지정 시 기존 자동 결정(화면에 들어가면 1908, 아니면 1272).
  # GUI 프로세스는 DPI 가상 좌표를 쓰고 워커는 실제 픽셀을 쓰므로, 좌표 불일치를 피하기 위해
  # DPI 인식 헬퍼 스크립트를 별도 프로세스로 실행합니다 (워커의 계산과 완전히 동일).
  # 선택 크기가 모니터 작업 영역보다 크면(FHD에서 1908 등) 적용하지 않습니다 - 창이 잘리면
  # 하단 버튼 인식이 깨져 무인 운용이 죽음(fail-closed, 사용자 확정). 헬퍼는 별도 프로세스라
  # GUI 로그를 직접 못 쓰므로 결과 파일을 남기고 아래 결과 타이머가 읽어 안내합니다.
  param([int]$Width = 0, [int]$Height = 0)
  $helper = Join-Path $scriptRoot 'resize_to_recommended.ps1'
  # 요청별 새 결과 파일 (교차 리뷰: 고정 경로면 연속 클릭·GUI 재시작 시 이전 헬퍼의 늦은
  # 결과를 새 타이머가 소비할 수 있음 - GUID 로 요청과 결과를 1:1 묶고, 타이머는 현재
  # 경로만 읽으므로 낡은 결과는 자연히 무시됩니다. 임시 폴더의 고아 파일은 무해)
  $script:resizeResultPath = Join-Path ([IO.Path]::GetTempPath()) ('honeynogi_resize_' + [guid]::NewGuid().ToString('N') + '.txt')
  # 헬퍼 스크립트의 작은따옴표 문자열에 박히므로 경로의 ' 는 '' 로 이스케이프 (교차 리뷰 -
  # 사용자 프로필 경로에 ' 가 있으면 헬퍼가 구문 오류로 통째로 죽음)
  $resultPath = ([string]$script:resizeResultPath).Replace("'", "''")
  Remove-Item -LiteralPath $script:resizeResultPath -ErrorAction SilentlyContinue
  $sizeLine = if ($Width -gt 0 -and $Height -gt 0) {
    "`$tw = $Width; `$th = $Height"
  } else {
    "if (`$ww -ge 2100 -and `$wh -ge 1150) { `$tw = 1908; `$th = 1076 } else { `$tw = 1272; `$th = 717 }"
  }
  $lines = @(
    "`$ErrorActionPreference = 'SilentlyContinue'",
    "`$md = '[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }' +",
    " '[DllImport(`"user32.dll`")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);' +",
    " '[DllImport(`"user32.dll`")] public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int W, int H, bool bRepaint);' +",
    " '[DllImport(`"user32.dll`")] public static extern int GetSystemMetrics(int nIndex);' +",
    " '[DllImport(`"user32.dll`")] public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, ref RECT pvParam, uint fWinIni);' +",
    " '[StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }' +",
    " '[DllImport(`"user32.dll`")] public static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);' +",
    " '[DllImport(`"user32.dll`")] public static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);' +",
    " '[DllImport(`"user32.dll`")] public static extern bool SetProcessDPIAware();'",
    "Add-Type -Namespace RW -Name Win -MemberDefinition `$md",
    "[RW.Win]::SetProcessDPIAware() | Out-Null",
    "`$p = Get-Process -Name 'MabinogiMobile' -ErrorAction SilentlyContinue | Where-Object { `$_.MainWindowHandle -ne 0 } | Select-Object -First 1",
    "if (-not `$p) { Set-Content -LiteralPath '$resultPath' -Value 'no-game' -Encoding UTF8; exit }",
    "# 작업 영역(작업표시줄 제외) - **게임 창이 있는 모니터** 기준 (교차 리뷰: 주 모니터",
    "# 기준이면 보조 모니터의 1908 을 잘못 거부하거나 창을 주 모니터 쪽으로 끌어올 수 있음)",
    "`$haveWork = `$false",
    "`$mon = [RW.Win]::MonitorFromWindow(`$p.MainWindowHandle, 2)",
    "`$mi = New-Object RW.Win+MONITORINFO",
    "`$mi.cbSize = [Runtime.InteropServices.Marshal]::SizeOf(`$mi)",
    "if (`$mon -ne [IntPtr]::Zero -and [RW.Win]::GetMonitorInfo(`$mon, [ref]`$mi)) { `$wx=`$mi.rcWork.Left; `$wy=`$mi.rcWork.Top; `$ww=`$mi.rcWork.Right-`$mi.rcWork.Left; `$wh=`$mi.rcWork.Bottom-`$mi.rcWork.Top; `$haveWork=`$true }",
    "if (-not `$haveWork) {",
    "  `$wa = New-Object RW.Win+RECT",
    "  if ([RW.Win]::SystemParametersInfo(0x0030, 0, [ref]`$wa, 0)) { `$wx=`$wa.Left; `$wy=`$wa.Top; `$ww=`$wa.Right-`$wa.Left; `$wh=`$wa.Bottom-`$wa.Top }",
    "  else { `$wx=0; `$wy=0; `$ww=[RW.Win]::GetSystemMetrics(0); `$wh=[RW.Win]::GetSystemMetrics(1) }",
    "}",
    $sizeLine,
    "if (`$tw -gt `$ww -or `$th -gt `$wh) { Set-Content -LiteralPath '$resultPath' -Value ('too-big ' + `$tw + ' x ' + `$th) -Encoding UTF8; exit }",
    "`$r = New-Object RW.Win+RECT",
    "[RW.Win]::GetWindowRect(`$p.MainWindowHandle, [ref]`$r) | Out-Null",
    "`$tx = [Math]::Min([Math]::Max(`$r.Left, `$wx), [Math]::Max(`$wx + `$ww - `$tw, `$wx))",
    "`$ty = [Math]::Min([Math]::Max(`$r.Top, `$wy), [Math]::Max(`$wy + `$wh - `$th, `$wy))",
    "# 적용 결과를 실측으로 검증 - MoveWindow 성공 반환만으로는 게임이 크기를 거부한 경우를",
    "# 못 잡음 (교차 리뷰: 무조건 ok 는 거짓 성공 로그가 됨)",
    "[void][RW.Win]::MoveWindow(`$p.MainWindowHandle, `$tx, `$ty, `$tw, `$th, `$true)",
    "Start-Sleep -Milliseconds 250",
    "`$r2 = New-Object RW.Win+RECT",
    "[RW.Win]::GetWindowRect(`$p.MainWindowHandle, [ref]`$r2) | Out-Null",
    "`$aw = `$r2.Right - `$r2.Left",
    "`$ah = `$r2.Bottom - `$r2.Top",
    "if (`$aw -eq `$tw -and `$ah -eq `$th) { Set-Content -LiteralPath '$resultPath' -Value ('ok ' + `$tw + ' x ' + `$th) -Encoding UTF8 }",
    "else { Set-Content -LiteralPath '$resultPath' -Value ('failed ' + `$aw + ' x ' + `$ah) -Encoding UTF8 }"
  )
  try {
    Set-Content -LiteralPath $helper -Value ($lines -join "`r`n") -Encoding UTF8
    if ($script:hostedExePath) {
      # 임베디드 호스트: 헬퍼도 같은 exe(--run)로 (작업 관리자 브랜딩 - 워커 스폰과 같은 분기)
      Start-Process -FilePath $script:hostedExePath -ArgumentList @('--run', ('"' + $helper + '"'))
    } else {
      Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $helper + '"'))
    }
    if ($Width -gt 0) { Add-GuiLog "[안내] 게임 창을 $Width x $Height(으)로 변경합니다" }
    else { Add-GuiLog '[안내] 게임 창을 권장 크기로 변경합니다 (OCR 인식 최적 - 1908x1076 또는 1272x717)' }
    # 결과 타이머 시작 (헬퍼가 남긴 결과 파일을 읽어 성공/거부/게임 없음을 로그로 안내).
    # pending 플래그는 시작 버튼·추가 리사이즈를 잠깐 막고, 타이머가 어느 경로로든 해제
    $script:resizePending = $true
    $script:resizeResultTicks = 0
    if ($script:timerResizeResult) { $script:timerResizeResult.Stop(); $script:timerResizeResult.Start() }
  } catch {
    Add-GuiLog "[경고] 권장 창 크기 적용 실패: $($_.Exception.Message)"
  }
}

function Release-StuckInput {
  # 워커 강제 종료 직후 호출: 워커가 누를 수 있는 키들과 마우스 왼쪽 버튼을 '뗌' 상태로 되돌립니다.
  # (Kill 시점이 키 '누름-뗌' 사이면 그 키가 눌린 채 남기 때문. 키업만 보내므로
  #  이미 떼어져 있는 키에는 아무 효과가 없는 안전한 호출입니다.)
  try {
    # 기본 해제 목록: ALT(Focus-Game), Space(자동출발/부활 재개), B(음식), R(부활),
    # ESC(메뉴/뒤로), C(내 정보 - 생활), H(어시스트 토글).
    # ★ 뒤 세 개가 빠져 있었습니다 (2026-08-10 10차 점검). 워커를 강제 종료한 순간이
    #   그 키의 '누름-뗌' 사이였다면 게임에 눌린 채로 남아, 다음 회차의 입력이 엉킵니다.
    #   키업만 보내므로 이미 떼어져 있으면 아무 효과가 없는 안전한 추가입니다.
    $releaseKeys = @(0x12, 32, 66, 82, 27, 67, 72)
    # config에 사용자 지정 키(afterEntry.keys / revive)가 있으면 그 키들도 포함합니다
    try {
      $cfgNow = Read-Config
      if ($cfgNow) {
        if ($cfgNow.PSObject.Properties['afterEntry'] -and $cfgNow.afterEntry.PSObject.Properties['keys']) {
          foreach ($entry in @($cfgNow.afterEntry.keys)) {
            if ($entry.PSObject.Properties['key']) { $releaseKeys += [int]$entry.key }
          }
        }
        if ($cfgNow.PSObject.Properties['revive']) {
          if ($cfgNow.revive.PSObject.Properties['key']) { $releaseKeys += [int]$cfgNow.revive.key }
          if ($cfgNow.revive.PSObject.Properties['resumeKey']) { $releaseKeys += [int]$cfgNow.revive.resumeKey }
        }
      }
    } catch { }
    foreach ($vk in ($releaseKeys | Sort-Object -Unique)) {
      if ($vk -gt 0 -and $vk -le 255) {
        [Win32.InputRelease]::keybd_event([byte]$vk, 0, 2, [UIntPtr]::Zero)   # KEYEVENTF_KEYUP
      }
    }
    [Win32.InputRelease]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)       # 좌클릭 up (MOUSEEVENTF_LEFTUP)
  } catch { }
}
# ES_CONTINUOUS(0x80000000) | ES_SYSTEM_REQUIRED(0x1) | ES_DISPLAY_REQUIRED(0x2)
$script:esKeepAwake = [uint32]2147483651   # 0x80000003
$script:esRelease   = [uint32]2147483648   # 0x80000000 (ES_CONTINUOUS only)

# 앱 버전 (단일 관리 지점): 여기만 올리면 GUI 제목·로그·exe 파일 속성(빌드 시 자동 추출)에
# 모두 반영됩니다. 파일명은 HoneyNogi.exe 로 고정 - 업데이트는 늘 '덮어쓰기 한 번'.
# ※ 좌표 버전(coordsVersion)과는 별개입니다 (그쪽은 화면 좌표 변경 시에만 올림)
$appVersion = '2.1.14'

$scriptRoot = $PSScriptRoot
$configPath = Join-Path $scriptRoot 'config.json'
$workerScript = Join-Path $scriptRoot 'mabinogi_run_once.ps1'
# 로그/신호/마커 폴더는 실행 위치와 무관하게 %LOCALAPPDATA%\HoneyNogi\Log 로 통일합니다
# (2026-08-05 사용자 결정 - 워커와 같은 규칙이어야 안전 중지 신호/마커/로그 폴링이 만납니다).
# exe 는 스크립트가 그 폴더에 풀려 실행되므로 경로가 그대로 = 기존 사용자 영향 없음.
# LOCALAPPDATA 를 못 얻는 비정상 환경만 기존처럼 스크립트 옆 Log 폴백 (런처와 같은 가드).
$honeyLogBase = [string][Environment]::GetFolderPath('LocalApplicationData')
$honeyLogDir = $(if ([string]::IsNullOrWhiteSpace($honeyLogBase)) { Join-Path $scriptRoot 'Log' }
  else { Join-Path $honeyLogBase 'HoneyNogi\Log' })
if (-not (Test-Path -LiteralPath $honeyLogDir)) {
  New-Item -ItemType Directory -Path $honeyLogDir -Force | Out-Null
}
$workerLog = Join-Path $honeyLogDir 'mabinogi_run_once.log'
$workerRecoveryLog = Join-Path $honeyLogDir 'mabinogi_run_once.recovery.log'
# 안전 중지 신호 파일: GUI가 만들면 워커가 '던전 밖(HUD) 확인' 시점에서 회차를 조기 종료합니다.
$safeStopFlag = Join-Path $honeyLogDir 'safe_stop.flag'
# 어비스 완료 기록(handoff journal - 설계 v10 6.1): 클리어를 확인한 판의 사실을 GUI·워커가 같은 파일로 주고받습니다.
# 같은 폴더에 직전본(.bak)·잠금(.lock)·임시(.tmp)·손상 증거(.corrupt.*)가 생기며, 읽기·쓰기는 Read-/Update-AbyssJournal 묶음으로만 합니다.
$abyssJournalPath = Join-Path $honeyLogDir 'abyss_handoff.json'
# 저장소가 남기는 작성자 표지(savedBy). 워커 사본은 'worker:<pid>' - 두 스크립트가 같은 변수 이름을 써야 저장소 본문이 같게 유지됩니다.
$script:abyssJournalSavedBy = 'gui'
# 커스텀 반복 완료 마커: 던전/어비스를 별도 파일로 두어 한쪽 모드로 먼저 시작해도 다른 쪽의
# 미완료 복구 근거가 지워지지 않게 합니다. 워커가 클리어 확정(결과 화면 도달) 시점에 현재
# 항목의 소유자 정보(리스트 지문/lap/index/항목 토큰)를 기록하고 코드 0에서 한 번만 전진합니다.
$customDungeonMarkerFile = Join-Path $honeyLogDir 'custom_done.marker' # 기존 던전 마커 경로 호환
$customAbyssMarkerFile = Join-Path $honeyLogDir 'abyss_custom_done.marker'
$customDeepMarkerFile = Join-Path $honeyLogDir 'deep_custom_done.marker'
# 생활(채집)은 마커를 만들지 않습니다 - 다 캔 것을 확인하면 곧바로 완료(코드 0)라 던전의 '클리어는
# 됐는데 마무리 중 종료'라는 중간 상태가 없기 때문입니다. 경로만 전용으로 두어 공용 마커
# 검사들이 다른 모드의 마커를 잘못 집어가지 않게 합니다 (파일은 생성되지 않음)
$customLifeMarkerFile = Join-Path $honeyLogDir 'life_custom_done.marker'
$customMarkerFile = $customDungeonMarkerFile
$redirectScript = Join-Path $scriptRoot 'rdp_redirect_console.ps1'

function Get-CustomMarkerFileForSection {
  # config 섹션명 → 그 섹션의 완료 마커 경로.
  # $customMarkerFile 은 '마지막으로 **시작한**' 한 섹션만 가리키는 전역이라, SectionName 을
  # 파라미터로 받는 함수(진행 초기화·랜덤 토글) 안에서 그 전역을 쓰면 컨텍스트가 갈라집니다.
  # 실제로 어비스 리스트를 초기화하면 마지막으로 시작했던 던전의 유효 마커가 지워져,
  # 클리어한 판을 한 번 더 도는 오복구가 가능했습니다 (2026-08-09 감사).
  # 값 캡처가 아니라 **함수 호출**이어야 합니다 (CLAUDE.md 함정 3 - 함수 안에서 만든
  # 클로저는 $script: 변수를 $null 로 읽음).
  param([string]$SectionName)
  switch ($SectionName) {
    'lifeCustomRepeat' { return $customLifeMarkerFile }
    'abyssCustomRepeat' { return $customAbyssMarkerFile }
    'deepCustomRepeat' { return $customDeepMarkerFile }
    default { return $customDungeonMarkerFile }   # 'customRepeat'(던전) + 빈 값 안전 기본
  }
}

function Get-CustomMarkerStaleFile {
  # '이 마커는 무효인데 지우지 못했다'는 사실을 남기는 묘비 파일 경로 (마커 옆에 나란히).
  param([string]$Path)
  return ($Path + '.stale')
}

function Clear-CustomMarkerFile {
  # 완료 마커 무효화의 **단일 계약**: 삭제 → 존재 확인 → 남아 있으면 '{}' 로 소유자 형식 무효화.
  # 삭제만 하고 SilentlyContinue 로 넘기면, 파일이 잠겼을 때 'progress 는 초기화됐는데 옛
  # 마커는 살아 있는' 상태가 조용히 만들어집니다. 옛 진행이 1바퀴 0번이었다면 초기화 후
  # 컨텍스트와 마커 소유자가 그대로 맞아 잘못된 마무리 복구가 일어납니다 (2026-08-09 리뷰).
  #
  # 둘 다 실패하면 **묘비 파일(.stale)을 디스크에 남깁니다**. 메모리 플래그는 프로그램을
  # 껐다 켜면 사라지는데, 그 사이 잠금이 풀리면 옛 마커가 유효 마커로 되살아나기 때문입니다.
  # 시작 게이트가 이 묘비를 보고 재시도하거나 그 마커를 무시합니다 (Test-CustomMarkerStale).
  # 반환: 무효화까지 확실히 끝났으면 $true (호출부가 실패를 삼키지 않도록).
  param([string]$Path)
  if ([string]::IsNullOrWhiteSpace($Path)) { return $true }
  $staleFlagPath = Get-CustomMarkerStaleFile -Path $Path
  Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
  if (-not (Test-Path -LiteralPath $Path)) {
    # 묘비 제거까지 **확인**해야 $true 입니다. 묘비만 남으면 이번 회차가 새로 기록할
    # 정상 마커를 나중에 시작 게이트가 '무효'로 보고 지워버립니다 (2026-08-09 리뷰)
    Remove-Item -LiteralPath $staleFlagPath -Force -ErrorAction SilentlyContinue
    return (-not (Test-Path -LiteralPath $staleFlagPath))
  }
  try {
    Set-Content -LiteralPath $Path -Value '{}' -Encoding UTF8 -ErrorAction Stop
    Remove-Item -LiteralPath $staleFlagPath -Force -ErrorAction SilentlyContinue
    return (-not (Test-Path -LiteralPath $staleFlagPath))
  } catch { }
  # 묘비 생성 자체가 실패해도 $false 를 돌려주므로 호출부의 판단(무시/차단)은 안전 쪽입니다
  try { Set-Content -LiteralPath $staleFlagPath -Value 'stale' -Encoding UTF8 -ErrorAction Stop } catch { }
  return $false
}

function Test-CustomMarkerStale {
  # 지우지 못한 무효 마커가 남아 있는가 (묘비 파일 존재 = 재시작해도 유지되는 사실)
  param([string]$Path)
  if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
  return [bool](Test-Path -LiteralPath (Get-CustomMarkerStaleFile -Path $Path))
}

# ----- 설정 읽기/쓰기 -----
function Read-Config {
  # 파싱 실패 원인을 기억해 두어, 사용자에게 '어디가 잘못됐는지'까지 안내할 수 있게 합니다.
  $script:configReadError = $null
  if (Test-Path -LiteralPath $configPath) {
    try { return (Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json) }
    catch { $script:configReadError = $_.Exception.Message; return $null }
  }
  $script:configReadError = '파일이 없습니다'
  return $null
}

function ConvertTo-StrictBoolean {
  param($Value, [bool]$Default)
  # PowerShell의 [bool]'false' 는 $true 이므로 JSON 불리언만 그대로 인정합니다.
  if ($Value -is [bool]) { return [bool]$Value }
  return $Default
}

function Get-KeyEntry {
  param($Config, [int]$KeyCode)
  if (-not $Config) { return $null }
  $afterEntry = $Config.PSObject.Properties['afterEntry']
  if (-not $afterEntry) { return $null }
  $keys = $afterEntry.Value.PSObject.Properties['keys']
  if (-not $keys) { return $null }
  foreach ($entry in @($keys.Value)) {
    if (-not $entry.PSObject.Properties['key']) { continue }
    try {
      if ([int]$entry.key -eq $KeyCode) { return $entry }
    } catch { continue }
  }
  return $null
}

function Write-Utf8FileAtomic {
  param([string]$Path, [string]$Text)

  # 완성본을 같은 폴더의 임시 파일에 먼저 닫아 쓴 뒤 File.Replace 로 교체합니다.
  # 기존 파일은 교체 성공 전까지 그대로 남으므로 쓰기 중 종료/동시 읽기에도 부분 JSON이 보이지 않습니다.
  $fullPath = [System.IO.Path]::GetFullPath($Path)
  $dir = [System.IO.Path]::GetDirectoryName($fullPath)
  if (-not [System.IO.Directory]::Exists($dir)) { [System.IO.Directory]::CreateDirectory($dir) | Out-Null }
  $tempName = '.{0}.{1}.{2}.tmp' -f [System.IO.Path]::GetFileName($fullPath), $PID, ([guid]::NewGuid().ToString('N'))
  $tempPath = [System.IO.Path]::Combine($dir, $tempName)
  $backupPath = $tempPath + '.bak'
  try {
    $utf8Bom = New-Object -TypeName System.Text.UTF8Encoding -ArgumentList $true
    [System.IO.File]::WriteAllText($tempPath, $Text, $utf8Bom)
    if ([System.IO.File]::Exists($fullPath)) {
      [System.IO.File]::Replace($tempPath, $fullPath, $backupPath, $true)
    } else {
      [System.IO.File]::Move($tempPath, $fullPath)
    }
  } finally {
    # 임시/백업 파일 청소 실패는 저장 실패가 아닙니다 (2026-08-01 전수 점검: 교체(Replace)가
    # 이미 성공했는데 .bak 삭제 예외로 전체가 실패 처리되면, 호출부가 UI 를 롤백해 디스크(새
    # 값)와 화면(옛 값)이 역방향으로 어긋남 - 청소 실패는 무시하고 다음 저장 때 재시도됨)
    try { if ([System.IO.File]::Exists($tempPath)) { [System.IO.File]::Delete($tempPath) } } catch { }
    try { if ([System.IO.File]::Exists($backupPath)) { [System.IO.File]::Delete($backupPath) } } catch { }
  }
}

function Save-Config {
  param($Config)
  $json = $Config | ConvertTo-Json -Depth 10
  # PS5.1 의 ConvertTo-Json 은 한글을 \uXXXX 로 바꾸므로 사람이 읽을 수 있게 복원합니다.
  $json = [regex]::Replace($json, '\\u([0-9a-fA-F]{4})', {
      param($m) [string][char][Convert]::ToInt32($m.Groups[1].Value, 16) })
  # 교체 전 직렬화 결과 자체도 다시 파싱해, 유효하지 않은 JSON은 기존 config 를 건드리지 않습니다.
  [void]($json | ConvertFrom-Json -ErrorAction Stop)
  Write-Utf8FileAtomic -Path $configPath -Text $json
}

# ===== 어비스 완료 기록(handoff journal) 저장소 - GUI·워커 두 사본 =====
# 설계 v10 6.1(저장·읽기 계약) + 반환 태그 결정 + 구현 명세 ① 2.1. 아래 함수 묶음은 GUI(mabinogi_gui.ps1)와 워커
# (mabinogi_run_once.ps1)에 **주석을 뺀 토큰이 같게** 들어 있습니다(회귀 test_abyss_journal_store - 토큰 사이 공백만
# 무시하고 줄바꿈·문자열 내용은 비교). 한쪽을 고치면 다른 쪽도 같은 글자로 고칩니다. 그래서 본문은 바깥 이름을 쓰지
# 않습니다 - 경로는 -Path, 작성자 표지는 두 스크립트에 같은 이름으로 둔 $script:abyssJournalSavedBy, 경고 문구는 반환
# Warnings 로 돌려주고 로그는 호출부(GUI Add-GuiLog / 워커 Write-RunLog)가 남깁니다.
# 파일(같은 폴더): 본 파일 abyss_handoff.json · 직전본 abyss_handoff.json.bak(File.Replace 가 갱신하는 지속 파일) ·
# 잠금 abyss_handoff.lock(DeleteOnClose) · 임시 .abyss_handoff.json.<pid>.<guid>.tmp · 손상 증거
# abyss_handoff.json.corrupt.<yyyyMMdd_HHmmss>. 파일을 바꾸는 경로(저장·복구·청소)는 전부 같은 .lock 아래에서만 돕니다.
# 예외 경계: 저장소·IO 실패만 태그(Status)로 바꾸고 throw 하지 않습니다. -Mutator·-Expect 가 던진 예외는 종류와 무관하게
# (IOException 이어도) 잡지 않고 전파합니다 - 구현 결함이라 워커에서는 최상위 catch(코드 1 + 오류 세트)로 드러나야
# 합니다. 그래서 IO 호출 지점마다 typed catch 를 두고 mutator·expect 호출은 그 catch 밖에 둡니다 - typed catch 는
# New-Object 가 MethodInvocationException 에 감싼 IOException 도 잡지만, 일반 catch 의 -is [IO.IOException] 은
# 감싼 예외라 거짓입니다(실측).
# 한 try 의 catch 절은 2개까지만 둡니다: PS 5.1 은 함수를 컴파일한 뒤(호출이 수십 번 쌓이면 백그라운드에서 - 처음 몇 번은
# 해석 실행이라 정상) catch 절이 3개 이상인 try 에서 세 번째부터의 절에 걸릴 예외를 한 칸 앞 절로 보냅니다(실측 2026-10-08,
# PS 5.1.26100.9444 - 파일 없음·폴더 없음·IO·접근 거부 4절이던 후보 읽기에서 공유 위반이 '폴더 없음' 절로 가, 본 파일을 없는
# 것으로 보고 빈 journal 에서 저장을 시작했음). IOException 의 하위 형식(파일·폴더 없음)은 IOException 절 안에서
# $_.Exception -is 로 가릅니다 - typed catch 안의 $_.Exception 은 감싼 예외를 푼 안쪽 예외입니다(실측).
# 묶음의 끝은 Update-AbyssJournal 뒤의 '묶음 끝' 표지 주석입니다(회귀가 두 표지 사이 함수만 두 사본 비교 대상으로 봅니다).

function New-AbyssJournalEmpty {
  # 빈 journal - 파일이 하나도 없을 때(읽기 (d))의 시작 상태. 디스크에는 쓰지 않습니다(mutator 가 바꿨을 때만
  # Update-AbyssJournal 이 Move 로 처음 만듭니다 - 빈 파일을 먼저 만들면 '없음' 과 '있음' 이 섞여 복구 판정이 흐려짐).
  return [pscustomobject]@{
    version = 1
    seq     = 0
    savedAt = ''
    savedBy = ''
    entries = @()
    applied = @()
    pending = @()
  }
}

function New-AbyssJournalEntry {
  # 항목 기본값(설계 v10 6.1 스키마 + 닫기 메타 screen · 정리 전용 표지 cleanupOnly). 호출부가 필요한 필드만 덮어씁니다.
  # nonce = GUID 'D' 형식(GUI 꼬리 숨김 정규식 [0-9A-Fa-f-]+ 와 맞음), 비커스텀 generation 0, 시각 필드(at.*)는
  # Get-AbyssJournalTimeText 형식으로 그 단계에 도달했을 때 호출부가 채웁니다.
  param([string]$Stage = 'entered')
  return [pscustomobject]@{
    nonce          = [guid]::NewGuid().ToString('D')
    runId          = ''
    section        = ''
    generation     = 0
    owner          = $null
    nextOwner      = $null
    stage          = $Stage
    decision       = $null
    attempts       = 0
    retryClicks    = 0
    resumeAttempts = 0
    launchState    = 'pending'
    afterEntry     = [pscustomobject]@{ index = 0; total = $null; keys = $null }
    reason         = ''
    screen         = ''
    cleanupOnly    = $false
    at             = [pscustomobject]@{ entered = $null; cleared = $null; retryAttempt = $null; retryClicked = $null; reentered = $null }
  }
}

function Get-AbyssJournalTimeText {
  # journal 시각 형식 - 왕복 'o'(문화권 무관, 예 2026-10-08T18:28:21.0934628+09:00). 읽기는 ConvertFrom-AbyssJournalTime.
  return (Get-Date).ToString('o')
}

function ConvertFrom-AbyssJournalTime {
  # journal 시각 문자열 → [DateTime](Kind Local). 빈 값·형식 오류는 $null. 쓰기 형식과 짝을 이 묶음에 고정해 두는 이유:
  # 재개 시계(New-AbyssResumeClock - 기준 시각 = at.retryClicked, 없으면 at.retryAttempt · 예산은 모드 예산 Get-AbyssReentryLimitSeconds)가 이 값을 계산에 씁니다(구현 명세 ① 5절 A2 ⑦ · 설계 v11 R5 4.3).
  param($Text)
  if ([string]::IsNullOrWhiteSpace([string]$Text)) { return $null }
  try {
    return [DateTime]::Parse([string]$Text, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind)
  } catch {
    return $null
  }
}

function Get-AbyssJournalStageRank {
  # 단계 순위: entered 0 < cleared 1 < retry-attempt 2 < retry-clicked 3 < reentered 4. 모르는 값은 -1 - '클리어 이상' 에서 빠집니다.
  param([string]$Stage)
  if ($Stage -eq 'entered') { return 0 }
  if ($Stage -eq 'cleared') { return 1 }
  if ($Stage -eq 'retry-attempt') { return 2 }
  if ($Stage -eq 'retry-clicked') { return 3 }
  if ($Stage -eq 'reentered') { return 4 }
  return -1
}

function Get-AbyssJournalField {
  # 해시테이블·PSCustomObject 공용 필드 읽기 → @{ Has; Value }. owner 를 메모리에서 해시테이블로 만든 경우와 파일에서
  # 읽은 경우(PSCustomObject)를 같게 봅니다 - PSObject.Properties 는 해시테이블의 키를 보지 못합니다.
  param($Object, [string]$Name)
  if ($null -eq $Object) { return @{ Has = $false; Value = $null } }
  if ($Object -is [System.Collections.IDictionary]) {
    if ($Object.Contains($Name)) { return @{ Has = $true; Value = $Object[$Name] } }
    return @{ Has = $false; Value = $null }
  }
  $property = $Object.PSObject.Properties[$Name]
  if ($null -eq $property) { return @{ Has = $false; Value = $null } }
  return @{ Has = $true; Value = $property.Value }
}

function Test-AbyssJournalOwnerMatch {
  # 항목(또는 pending 원소)의 owner 가 지금 owner 와 같은가 - 같은 열쇠로 마커·journal·pending 이 같은 사실을 봅니다.
  # 커스텀 = 마커 소유자와 같은 5필드(fingerprint·orderKey·lap·index·item) AND 항목의 형제 필드 generation. 캐스트는 마커
  # 대조(Test-CustomMarkerOwnerMatchesContext)와 같게 [string]/[int], orderKey 없음 = ''. 비커스텀 = runId 문자열 -
  # 지금 owner 에 runId 가 있으면 비커스텀으로 봅니다. -Field 'nextOwner' 면 그 항목의 nextOwner 를 같은 규칙(같은
  # generation)으로 봅니다. 필드가 없거나 숫자로 못 읽는 등 판단할 수 없으면 $false.
  param($Entry, $Owner, $Generation = 0, [string]$Field = 'owner')
  try {
    if ($null -eq $Owner) { return $false }
    $entryOwner = (Get-AbyssJournalField -Object $Entry -Name $Field).Value
    if ($null -eq $entryOwner) { return $false }
    $wantRunId = Get-AbyssJournalField -Object $Owner -Name 'runId'
    if ($wantRunId.Has) {
      $haveRunId = Get-AbyssJournalField -Object $entryOwner -Name 'runId'
      return [bool]($haveRunId.Has -and ([string]$haveRunId.Value -eq [string]$wantRunId.Value))
    }
    $entryGeneration = Get-AbyssJournalField -Object $Entry -Name 'generation'
    if (-not $entryGeneration.Has) { return $false }
    foreach ($name in @('fingerprint', 'lap', 'index', 'item')) {
      if (-not (Get-AbyssJournalField -Object $entryOwner -Name $name).Has) { return $false }
      if (-not (Get-AbyssJournalField -Object $Owner -Name $name).Has) { return $false }
    }
    $haveOrderKey = [string](Get-AbyssJournalField -Object $entryOwner -Name 'orderKey').Value
    $wantOrderKey = [string](Get-AbyssJournalField -Object $Owner -Name 'orderKey').Value
    return [bool](([string]$entryOwner.fingerprint -eq [string]$Owner.fingerprint) -and
      ($haveOrderKey -eq $wantOrderKey) -and
      ([int]$entryOwner.lap -eq [int]$Owner.lap) -and
      ([int]$entryOwner.index -eq [int]$Owner.index) -and
      ([string]$entryOwner.item -eq [string]$Owner.item) -and
      ([int]$entryGeneration.Value -eq [int]$Generation))
  } catch {
    return $false
  }
}

function Set-AbyssJournalProperty {
  # PSCustomObject 필드 쓰기 - 있으면 대입(필드 순서 유지), 없으면 Add-Member. ConvertFrom-Json 결과에 없는 속성을 대입하면
  # PS 5.1 이 예외를 내고(실측 SetValueInvocationException), Add-Member -Force 로 덮어쓰면 그 필드가 맨 뒤로 옮겨집니다(실측).
  param($Object, [string]$Name, $Value)
  $property = $Object.PSObject.Properties[$Name]
  if ($null -ne $property) {
    $property.Value = $Value
  } else {
    Add-Member -InputObject $Object -NotePropertyName $Name -NotePropertyValue $Value
  }
}

function Test-AbyssJournalShape {
  # 읽기 규칙의 '유효' - 파싱 결과가 객체 ∧ version = 1 ∧ seq·entries·applied·pending 존재(값 null 은 정규화가 빈 배열로).
  # seq 는 후보 선택과 (b) 조건의 비교에 쓰므로 숫자만(0 이상의 정수)이 아니면 무효입니다. 자릿수(Int64 범위)는 보지
  # 않습니다 - 저장소는 seq 를 0 부터 1씩만 올려 범위 끝에 닿지 않고, 손으로 고쳐 범위를 넘긴 파일은 [long] 변환 예외로
  # 드러납니다(관측 0 - 막는 코드를 두지 않음). 저장 직전 재파싱 확인도 같은 규칙 - 다음 읽기가 손상으로 볼 내용을 쓰지
  # 않게 합니다.
  param($Journal)
  if (-not ($Journal -is [System.Management.Automation.PSCustomObject])) { return $false }
  foreach ($name in @('version', 'seq', 'entries', 'applied', 'pending')) {
    if ($null -eq $Journal.PSObject.Properties[$name]) { return $false }
  }
  if ([string]$Journal.version -ne '1') { return $false }
  if (-not ([string]$Journal.seq -match '^\d+$')) { return $false }
  return $true
}

function ConvertTo-AbyssJournalNormalized {
  # entries·applied·pending 을 늘 배열로(null·없음 → 빈 배열). PS 5.1 은 Where-Object 결과를 @() 없이 대입하면 1건이 객체로
  # 풀리고(그대로 저장하면 {"entries":{…}}), Write-Output -NoEnumerate 로 감싼 배열은 {"value":[…],"Count":n} 으로
  # 직렬화됩니다(실측) - [object[]]@(…) 로 새 배열에 담아 둘 다 막습니다. 읽은 직후와 쓰기 직전에 부릅니다.
  # 다른 필드는 건드리지 않습니다 - 모르는 필드도 그대로 왕복합니다.
  # 값은 대입문으로 담습니다 - $(if …) 하위 식은 빈 배열을 $null 로, 1개 배열을 그 원소로 풀어 버립니다(실측).
  param($Journal)
  foreach ($name in @('entries', 'applied', 'pending')) {
    $property = $Journal.PSObject.Properties[$name]
    if ($null -eq $property -or $null -eq $property.Value) {
      $value = [object[]]@()
    } else {
      $value = [object[]]@($property.Value)
    }
    Set-AbyssJournalProperty -Object $Journal -Name $name -Value $value
  }
  return $Journal
}

function ConvertTo-AbyssJournalText {
  # 직렬화: ConvertTo-Json -Depth 10(기본 Depth 2 면 owner 가 "@{fingerprint=…}" 문자열로 무너짐 - 실측) → \uXXXX 복원
  # (Save-Config 와 같은 식 - 사람이 읽게) → 다시 파싱해 읽기 규칙상 유효한지 확인. 유효하지 않으면 예외(파일은 아직 안
  # 건드림 - 구현 결함). 인코딩(UTF-8 BOM)·쓰기는 Write-AbyssJournalTempFile.
  param($Journal)
  $json = $Journal | ConvertTo-Json -Depth 10
  $json = [regex]::Replace($json, '\\u([0-9a-fA-F]{4})', {
      param($m) [string][char][Convert]::ToInt32($m.Groups[1].Value, 16) })
  $reparsed = $json | ConvertFrom-Json -ErrorAction Stop
  if (-not (Test-AbyssJournalShape -Journal $reparsed)) {
    throw '완료 기록 직렬화 결과가 읽기 규칙상 유효하지 않습니다 (version·seq·entries·applied·pending 확인)'
  }
  return $json
}

function New-AbyssJournalTempPath {
  # 임시 파일 경로 - 같은 폴더의 .<본 파일 이름>.<pid>.<guid>.tmp(config 원자 저장과 같은 명명 규칙). 만들지는 않습니다.
  param([string]$Path)
  $fullPath = [IO.Path]::GetFullPath($Path)
  $tempName = '.{0}.{1}.{2}.tmp' -f [IO.Path]::GetFileName($fullPath), $PID, ([guid]::NewGuid().ToString('N'))
  return [IO.Path]::Combine([IO.Path]::GetDirectoryName($fullPath), $tempName)
}

function Write-AbyssJournalTempFile {
  # 임시 파일 쓰기 - CreateNew(남의 파일을 덮지 않음) → UTF-8 BOM + 본문 → Flush(true)(OS 버퍼까지 디스크로 - 교체
  # 직전에 전원이 나가도 교체될 내용이 남게) → 닫기. 저장·복원 공용이라 이 묶음의 Flush(true) 는 여기 한 곳입니다.
  # 실패하면 IO 예외를 그대로 올립니다(만들다 만 파일은 경로를 쥔 호출부가 지움).
  param([string]$TempPath, [string]$Text)
  $encoding = New-Object System.Text.UTF8Encoding($true)
  $preamble = $encoding.GetPreamble()
  $body = $encoding.GetBytes($Text)
  $stream = New-Object System.IO.FileStream($TempPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
  try {
    $stream.Write($preamble, 0, $preamble.Length)
    $stream.Write($body, 0, $body.Length)
    $stream.Flush($true)
  } finally {
    $stream.Dispose()
  }
}

function Remove-AbyssJournalFileQuietly {
  # 남은 임시 파일 청소 - 실패는 저장·읽기 실패가 아닙니다(config 원자 저장의 청소와 같은 원칙: 끝난 교체를 청소 예외로
  # 실패 처리하지 않음). 남은 .tmp 는 본 파일이 있는 동안 후보가 아니고 다음 잠금 읽기가 다시 지웁니다.
  param([string]$FilePath)
  try {
    if ([IO.File]::Exists($FilePath)) { [IO.File]::Delete($FilePath) }
  } catch [System.IO.IOException] {
  } catch [System.UnauthorizedAccessException] {
  }
}

function Step-AbyssJournalBudget {
  # 합산 재시도 예산 1회 소모 - 잠금 획득과 잠금 뒤 모든 IO 실패(재판독·복구·임시 쓰기·Replace·Move)를 합쳐 20회 × 50ms
  # (설계 v10 6.1 - 워커 완료 마커 기록과 같은 예산). 따로 세면 잠금 대기 뒤 교체 대기가 다시 1초를 써 버립니다.
  # 남았으면 50ms 쉬고 $true(다시 시도), 다 썼으면 $false(쉬지 않고 실패 태그). 화면 대기가 아니라 양보·동결 대상이 아닙니다.
  param($Budget)
  $Budget.Left = [int]$Budget.Left - 1
  if ($Budget.Left -le 0) { return $false }
  Start-Sleep -Milliseconds 50
  return $true
}

function Open-AbyssJournalLock {
  # 잠금 획득(설계 v10 6.1 ①) - .lock 을 CreateNew + FileShare.None + DeleteOnClose 로 엽니다. 쥔 프로세스가 죽으면 OS 가
  # 핸들과 함께 파일을 지워 고아 잠금이 남지 않습니다(실측). 실패하면 합산 예산 안에서 50ms 간격으로 다시 시도합니다.
  # 반환 @{ Stream; Tag } - 성공 = 해제할 잠금 스트림 / 실패 = Stream $null, Tag 'locked' 또는 'io-failed'.
  # 'locked' 는 예산이 끝날 때까지 경합(다른 쪽이 잠금을 쥠)이 이어진 경우뿐 - 마지막 실패의 HResult(감싼 예외면 안쪽
  # IOException 의 값)로 가립니다. 실측(2026-10-08, PS 5.1.26100.9444): 다른 프로세스 보유·같은 프로세스 보유·보유자 없는
  # 파일 존재 = 셋 다 0x80070050(파일 있음). 0x80070020(공유 위반)·0x80070021(잠금 위반)은 CreateNew 에서 관측되지
  # 않았지만 명세 계약대로 경합에 둡니다. 폴더 없음(0x80070003)·삭제 대기 중·경로가 폴더(접근 거부 0x80070005)는 잠금
  # 경합이 아니라 io-failed 입니다.
  param([string]$Path, $Budget)
  $lockPath = [IO.Path]::ChangeExtension([IO.Path]::GetFullPath($Path), '.lock')
  while ($true) {
    $contended = $false
    try {
      $stream = New-Object System.IO.FileStream($lockPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
      return @{ Stream = $stream; Tag = '' }
    } catch [System.IO.IOException] {
      $ioException = $_.Exception
      while ($null -ne $ioException -and -not ($ioException -is [System.IO.IOException])) { $ioException = $ioException.InnerException }
      $contended = ($null -ne $ioException) -and (@(0x80070020, 0x80070021, 0x80070050) -contains [int]$ioException.HResult)
    } catch [System.UnauthorizedAccessException] {
      $contended = $false
    }
    if (-not (Step-AbyssJournalBudget -Budget $Budget)) {
      return @{ Stream = $null; Tag = $(if ($contended) { 'locked' } else { 'io-failed' }) }
    }
  }
}

function Read-AbyssJournalCandidate {
  # 후보 파일 하나의 판정 → @{ Path; Exists; Valid; IoFailed; Seq; Journal; WriteTime }. 공유 모드 ReadWrite|Delete 로
  # 엽니다 - Delete 공유 없이 열어 두면 쓰는 쪽의 File.Replace 가 실패합니다(실측). 파싱 실패·형식 불일치 = 무효(손상),
  # 읽기 IO 실패 = IoFailed(손상이 아님 - 다른 프로그램이 잠깐 쥐었을 수 있어 잠금 쪽이 같은 예산으로 다시 읽습니다).
  # 읽는 사이 사라진 파일(교체 중)은 없는 것으로 봅니다.
  param([string]$FilePath)
  $candidate = @{ Path = $FilePath; Exists = $false; Valid = $false; IoFailed = $false; Seq = [long]-1; Journal = $null; WriteTime = [DateTime]::MinValue }
  if (-not [IO.File]::Exists($FilePath)) { return $candidate }
  $text = $null
  try {
    $stream = [IO.File]::Open($FilePath, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try {
      $reader = New-Object System.IO.StreamReader($stream, (New-Object System.Text.UTF8Encoding($false)), $true)
      $text = $reader.ReadToEnd()
    } finally {
      $stream.Dispose()
    }
    $candidate.WriteTime = [IO.File]::GetLastWriteTimeUtc($FilePath)
  } catch [System.IO.IOException] {
    # 파일·폴더 없음(IOException 하위)은 읽는 사이 사라진 것 - 절을 따로 두지 않습니다(묶음 머리 주석 - catch 절 2개까지)
    if ($_.Exception -is [System.IO.FileNotFoundException] -or $_.Exception -is [System.IO.DirectoryNotFoundException]) { return $candidate }
    $candidate.Exists = $true
    $candidate.IoFailed = $true
    return $candidate
  } catch [System.UnauthorizedAccessException] {
    $candidate.Exists = $true
    $candidate.IoFailed = $true
    return $candidate
  }
  $candidate.Exists = $true
  $parsed = $null
  try {
    $parsed = ConvertFrom-Json -InputObject $text -ErrorAction Stop
  } catch {
    return $candidate
  }
  if (-not (Test-AbyssJournalShape -Journal $parsed)) { return $candidate }
  $candidate.Valid = $true
  $candidate.Seq = [long]$parsed.seq
  $candidate.Journal = ConvertTo-AbyssJournalNormalized -Journal $parsed
  return $candidate
}

function Read-AbyssJournalUnlocked {
  # 순수 읽기(설계 v10 6.1 읽기 계약) - 후보 판정·선택·정규화만 하고 **파일은 바꾸지 않습니다**. 진단·표시 전용이고 어떤
  # 결정·복구에도 쓰지 않습니다(잠금 밖에서 본 판정은 그 사이 쓰는 쪽이 교체를 끝냈을 수 있음). 잠금 아래의 재판독은
  # Read-AbyssJournalHeld 가 이 함수로 합니다.
  # 반환 @{ Status(ok/corrupt/io-failed); Branch(a~e); Journal; Warnings; Detail } - Detail 은 Held 의 복구 재료(내부용).
  # 후보 = 본 파일, .bak, 그리고 본 파일이 없을 때만 .tmp. 분기:
  #  (a) 본 파일 유효 → 채택(다른 후보 seq 가 더 커도 본 파일 - 경고만. 이때 .bak·임시본 목록의 읽기 실패는 판정에 쓰지 않고
  #  경고만 - 본 파일이 정답이고, .bak 이 막혔으면 다음 교체가 같은 예산으로 드러냅니다) (b) 본 파일 없음 ∧ .bak 유효 ∧ 유효
  #  .tmp 의 seq = .bak seq + 1 → 그 .tmp(교체 도중 종료 - 같은 seq 둘이면 나중에 쓴 쪽) (c) 본 파일 없음·손상 ∧ .bak 유효
  #  → .bak (d) 본 파일·.bak 이 둘 다 없음 → 빈 journal - 남은 .tmp 는 유효하든 아니든 확정되지 않은 첫 쓰기라 올리지 않고
  #  (Held 가 청소) (e) 그 밖(.bak 손상 포함) → corrupt.
  #  (b) 에 '.bak 없음' 을 허용하지 않는 이유(구현 리뷰 2.1 P1): 첫 저장의 Move 가 예산 끝까지 실패해 io-failed 를 돌려준 뒤
  #  임시본 삭제까지 실패하면, 그 임시본이 다음 읽기에서 본 파일로 올라가 '실패라고 알린 저장' 이 나중에 커밋됩니다.
  param([string]$Path)
  $mainPath = [IO.Path]::GetFullPath($Path)
  $detail = @{ MainPath = $mainPath; BakPath = ($mainPath + '.bak'); MainExists = $false; TempFiles = @(); ChosenTemp = ''; MaxSeq = [long]-1 }
  $result = @{ Status = 'ok'; Branch = ''; Journal = $null; Warnings = @(); Detail = $detail }
  $main = Read-AbyssJournalCandidate -FilePath $mainPath
  if ($main.IoFailed) {
    $result.Status = 'io-failed'
    return $result
  }
  $detail.MainExists = $main.Exists
  $tempPattern = '^\.' + [regex]::Escape([IO.Path]::GetFileName($mainPath)) + '\..+\.tmp$'
  try {
    $detail.TempFiles = @([IO.Directory]::GetFiles([IO.Path]::GetDirectoryName($mainPath)) |
        Where-Object { [IO.Path]::GetFileName($_) -match $tempPattern } | Sort-Object)
  } catch [System.IO.IOException] {
    # 폴더 없음(IOException 하위)은 임시 파일 없음 - 절을 따로 두지 않습니다(묶음 머리 주석 - catch 절 2개까지)
    if ($_.Exception -is [System.IO.DirectoryNotFoundException]) {
      $detail.TempFiles = @()
    } elseif (-not $main.Exists) {
      $result.Status = 'io-failed'
      return $result
    } else {
      $result.Warnings += '[경고] 완료 기록 임시본 목록을 읽지 못했습니다 - 임시본 청소를 건너뜁니다'
    }
  } catch [System.UnauthorizedAccessException] {
    if (-not $main.Exists) {
      $result.Status = 'io-failed'
      return $result
    }
    $result.Warnings += '[경고] 완료 기록 임시본 목록을 읽지 못했습니다 - 임시본 청소를 건너뜁니다'
  }
  $bak = Read-AbyssJournalCandidate -FilePath $detail.BakPath
  if ($main.Valid) {
    $result.Branch = 'a'
    $result.Journal = $main.Journal
    if ($bak.IoFailed) {
      $result.Warnings += '[경고] 완료 기록 직전본을 읽지 못했습니다 - 순번 비교를 건너뜁니다'
    }
    if ($bak.Valid -and $bak.Seq -gt $main.Seq) {
      $result.Warnings += ('[경고] 완료 기록 직전본의 순번({0})이 본 파일({1})보다 큽니다 - 본 파일을 그대로 씁니다' -f $bak.Seq, $main.Seq)
    }
    return $result
  }
  if ($bak.IoFailed) {
    $result.Status = 'io-failed'
    return $result
  }
  $temps = @()
  if (-not $main.Exists) {
    foreach ($tempFile in $detail.TempFiles) {
      $temp = Read-AbyssJournalCandidate -FilePath $tempFile
      if ($temp.IoFailed) {
        $result.Status = 'io-failed'
        return $result
      }
      if ($temp.Exists) { $temps += $temp }
    }
  }
  $maxSeq = $bak.Seq
  foreach ($temp in $temps) {
    if ($temp.Valid -and $temp.Seq -gt $maxSeq) { $maxSeq = $temp.Seq }
  }
  $detail.MaxSeq = $maxSeq
  if (-not $main.Exists) {
    $chosen = $null
    foreach ($temp in $temps) {
      if (-not $temp.Valid) { continue }
      if (-not ($bak.Valid -and $temp.Seq -eq ($bak.Seq + 1))) { continue }
      if ($null -eq $chosen -or $temp.Seq -gt $chosen.Seq -or ($temp.Seq -eq $chosen.Seq -and $temp.WriteTime -gt $chosen.WriteTime)) {
        $chosen = $temp
      }
    }
    if ($null -ne $chosen) {
      $result.Branch = 'b'
      $result.Journal = $chosen.Journal
      $detail.ChosenTemp = $chosen.Path
      return $result
    }
  }
  if ($bak.Valid) {
    $result.Branch = 'c'
    $result.Journal = $bak.Journal
    return $result
  }
  if (-not $main.Exists -and -not $bak.Exists) {
    $result.Branch = 'd'
    $result.Journal = New-AbyssJournalEmpty
    return $result
  }
  $result.Status = 'corrupt'
  $result.Branch = 'e'
  return $result
}

function Read-AbyssJournalHeld {
  # 잠금 보유 전제의 읽기(설계 v10 6.1) - 같은 프로세스는 .lock 을 다시 열 수 없어(실측) 저장 함수는 래퍼가 아니라 이것을
  # 부릅니다. 잠금 아래에서 Unlocked 로 **다시 읽은** 결과에만 복구·청소를 합니다: (b) 고른 .tmp 를 Move 로 본 파일에
  # 올림 (c) 손상 본 파일을 .corrupt.<시각> 으로 옮겨 증거로 두고, .bak 은 그대로 둔 채 그 내용(seq = 아는 최대 + 1)을
  # 임시 파일 → Move 로 본 파일 복원 (a)(b)(c) 남은 .tmp 청소. (d) 빈 journal 은 쓰지 않고, corrupt 는 파일을 바꾸지 않습니다.
  # 읽기·복구 IO 실패는 같은 예산(-Budget - 잠금과 합산, 없으면 새 20회) 안에서 처음부터 다시 읽어 재시도하고 끝내 안 되면
  # io-failed - 손상본만 옮기고 복원 전에 멈춘 중간 상태는 다음 읽기의 (c) 가 이어받습니다.
  # 반환 @{ Status(ok/corrupt/io-failed); Branch; Journal; Warnings }.
  param([string]$Path, $Budget = $null)
  if ($null -eq $Budget) { $Budget = @{ Left = 20 } }
  $warnings = @()
  while ($true) {
    $read = Read-AbyssJournalUnlocked -Path $Path
    $warnings = @($read.Warnings)
    if ($read.Status -eq 'corrupt') {
      return @{ Status = 'corrupt'; Branch = 'e'; Journal = $null; Warnings = $warnings }
    }
    if ($read.Status -eq 'ok') {
      $detail = $read.Detail
      $restoreTemp = ''
      try {
        if ($read.Branch -eq 'b') {
          [IO.File]::Move($detail.ChosenTemp, $detail.MainPath)
          $warnings += '[경고] 완료 기록 교체 중 종료 - 임시본으로 완료'
        } elseif ($read.Branch -eq 'c') {
          if ($detail.MainExists) {
            [IO.File]::Move($detail.MainPath, ($detail.MainPath + '.corrupt.' + (Get-Date).ToString('yyyyMMdd_HHmmss')))
          }
          $restored = $read.Journal
          Set-AbyssJournalProperty -Object $restored -Name 'seq' -Value ([long]$detail.MaxSeq + 1)
          Set-AbyssJournalProperty -Object $restored -Name 'savedAt' -Value (Get-AbyssJournalTimeText)
          Set-AbyssJournalProperty -Object $restored -Name 'savedBy' -Value ([string]$script:abyssJournalSavedBy)
          $restoreText = ConvertTo-AbyssJournalText -Journal $restored
          $restoreTemp = New-AbyssJournalTempPath -Path $detail.MainPath
          Write-AbyssJournalTempFile -TempPath $restoreTemp -Text $restoreText
          [IO.File]::Move($restoreTemp, $detail.MainPath)
          $restoreTemp = ''
          $warnings += '[경고] 완료 기록 파일 손상 - 직전본으로 복구'
        }
        foreach ($tempFile in $detail.TempFiles) { Remove-AbyssJournalFileQuietly -FilePath $tempFile }
        return @{ Status = 'ok'; Branch = $read.Branch; Journal = $read.Journal; Warnings = $warnings }
      } catch [System.IO.IOException] {
      } catch [System.UnauthorizedAccessException] {
      } finally {
        if ($restoreTemp) { Remove-AbyssJournalFileQuietly -FilePath $restoreTemp }
      }
    }
    if (-not (Step-AbyssJournalBudget -Budget $Budget)) {
      return @{ Status = 'io-failed'; Branch = ''; Journal = $null; Warnings = $warnings }
    }
  }
}

function Read-AbyssJournal {
  # 잠금 래퍼(설계 v10 6.1 읽기 계약) - 저장과 같은 방식으로 .lock 을 합산 예산(20회 × 50ms) 안에 얻고 → Held → 해제.
  # Update 밖의 모든 결정(종료 코드 처리·시작 게이트·기동 후보 고르기)은 이 결과로만 내립니다.
  # 반환 @{ Status(ok/locked/corrupt/io-failed); Branch(a~e); Journal; Warnings }. 잠금을 못 얻으면 파일 변경 0.
  param([string]$Path)
  $mainPath = [IO.Path]::GetFullPath($Path)
  $budget = @{ Left = 20 }
  $lock = Open-AbyssJournalLock -Path $mainPath -Budget $budget
  if ($null -eq $lock.Stream) {
    return @{ Status = $lock.Tag; Branch = ''; Journal = $null; Warnings = @() }
  }
  try {
    return (Read-AbyssJournalHeld -Path $mainPath -Budget $budget)
  } finally {
    $lock.Stream.Dispose()
  }
}

function Update-AbyssJournal {
  # 저장 계약(설계 v10 6.1 ①~⑦ + 반환 태그 결정): 잠금 → Held 재판독·복구 → -Expect → -Mutator → seq+1·savedAt·savedBy →
  # 직렬화 → 임시 파일(CreateNew → Flush(true) → 닫기) → File.Replace(본 파일 → .bak, 본 파일이 없으면 Move) → 잠금 해제.
  # -Mutator · -Expect 는 호출부가 .GetNewClosure() 로 만듭니다 - 클로저가 아니면 이 함수의 지역 변수가 호출부의 같은 이름
  # 변수를 가립니다(동적 스코프 - 실측). 클로저는 $script: 를 $null 로 읽으므로 필요한 값은 호출부 지역 변수로 잡고,
  # 클로저가 부를 수 있는 함수는 최상위(글로벌) 함수뿐입니다.
  #  -Expect { param($journal) … } : 정확히 [bool] 1개를 돌려줍니다(출력 없음·둘 이상·bool 아님 = 계약 위반 예외).
  #   $false 면 expect-failed - mutator 를 부르지 않고 쓰지도 않습니다(잠금 안 RMW 의 논리 CAS).
  #  -Mutator { param($journal, $change) … } : 메모리 사본을 바꾸고 바꿨으면 $change.Changed = $true. 출력은 버립니다.
  #   안 바꾸면 unchanged - 이 호출의 논리 변경 쓰기 0(임시 파일·Replace 0). 단 잠금 아래 재판독이 (b)/(c) 복구를 했다면 그
  #   복구 쓰기는 별개이고 Warnings 에 복구 경고가 실립니다(expect-failed 도 같음 - 구현 리뷰 2.1 P2).
  #   항목을 고정 필드로 다시 만들지 말 것(모르는 필드 왕복 보존).
  # 반환 @{ Tag; Warnings } - Tag ∈ changed / unchanged / expect-failed / locked / corrupt / io-failed, Warnings = 복구 경고.
  # 예산: 잠금 획득과 잠금 뒤 모든 IO 실패를 합쳐 20회 × 50ms. 잠금 뒤의 실패(접근 거부 포함)는 io-failed 입니다 - 예외는
  # 본 파일이 유효할 때의 보조 읽기 실패 두 가지(.bak 읽기 · 임시본 목록 읽기)로, 판정에 쓰지 않고 경고만 남깁니다(Unlocked (a)).
  # 바깥은 try/finally(catch 없음) - mutator·expect 예외가 나가도 잠금 스트림과 임시 파일을 반드시 정리합니다(GUI 는 예외
  # 뒤에도 살아 있어 핸들이 남으면 이후 모든 기록이 'locked' 가 됩니다).
  param([string]$Path, [scriptblock]$Mutator, [scriptblock]$Expect = $null)
  if ($null -eq $Mutator) { throw '완료 기록 저장 계약 위반 - -Mutator 가 없습니다' }
  $mainPath = [IO.Path]::GetFullPath($Path)
  $budget = @{ Left = 20 }
  $lockStream = $null
  $tempPath = ''
  try {
    $lock = Open-AbyssJournalLock -Path $mainPath -Budget $budget
    if ($null -eq $lock.Stream) {
      return @{ Tag = $lock.Tag; Warnings = @() }
    }
    $lockStream = $lock.Stream
    $read = Read-AbyssJournalHeld -Path $mainPath -Budget $budget
    $warnings = @($read.Warnings)
    if ($read.Status -ne 'ok') {
      return @{ Tag = $read.Status; Warnings = $warnings }
    }
    $journal = $read.Journal
    if ($null -ne $Expect) {
      $expectOutput = @(& $Expect $journal)
      if ($expectOutput.Count -ne 1 -or -not ($expectOutput[0] -is [bool])) {
        $firstKind = 'null'
        if ($expectOutput.Count -gt 0 -and $null -ne $expectOutput[0]) { $firstKind = $expectOutput[0].GetType().Name }
        throw ('완료 기록 저장 계약 위반 - -Expect 는 [bool] 값 하나만 돌려줘야 합니다 (출력 {0}개, 첫 값 {1})' -f $expectOutput.Count, $firstKind)
      }
      if (-not $expectOutput[0]) {
        return @{ Tag = 'expect-failed'; Warnings = $warnings }
      }
    }
    $change = @{ Changed = $false }
    [void](& $Mutator $journal $change)
    if (-not $change.Changed) {
      return @{ Tag = 'unchanged'; Warnings = $warnings }
    }
    $journal = ConvertTo-AbyssJournalNormalized -Journal $journal
    Set-AbyssJournalProperty -Object $journal -Name 'seq' -Value ([long]$journal.seq + 1)
    Set-AbyssJournalProperty -Object $journal -Name 'savedAt' -Value (Get-AbyssJournalTimeText)
    Set-AbyssJournalProperty -Object $journal -Name 'savedBy' -Value ([string]$script:abyssJournalSavedBy)
    $text = ConvertTo-AbyssJournalText -Journal $journal
    $bakPath = $mainPath + '.bak'
    $tempReady = $false
    while ($true) {
      try {
        if (-not $tempReady) {
          if ($tempPath) { Remove-AbyssJournalFileQuietly -FilePath $tempPath }
          $tempPath = New-AbyssJournalTempPath -Path $mainPath
          Write-AbyssJournalTempFile -TempPath $tempPath -Text $text
          $tempReady = $true
        }
        if ([IO.File]::Exists($mainPath)) {
          [IO.File]::Replace($tempPath, $mainPath, $bakPath, $true)
        } else {
          [IO.File]::Move($tempPath, $mainPath)
        }
        $tempPath = ''
        return @{ Tag = 'changed'; Warnings = $warnings }
      } catch [System.IO.IOException] {
      } catch [System.UnauthorizedAccessException] {
      }
      if (-not (Step-AbyssJournalBudget -Budget $budget)) {
        # 실패를 알리기 전에 임시본을 지웁니다. 못 지워 남으면 경고 - 본 파일이 없고 .bak 이 있을 때(교체가 반쯤 끝난 상태)
        # 그 임시본은 다음 읽기의 (b) 가 올릴 수 있습니다(구현 리뷰 2.1 P1 - .bak 이 없으면 올리지 않습니다).
        # 남았는지는 잡힌 삭제 예외로 판정합니다 - File.Exists 는 접근 오류면 실제로 있어도 거짓을 돌려줄 수 있습니다(구현 리뷰
        # 2.1 확인 라운드). File.Delete 는 없는 파일이면 조용히 지나가고, 폴더 없음은 남은 파일이 없다는 뜻입니다.
        if ($tempPath) {
          $tempLeft = $false
          try {
            [IO.File]::Delete($tempPath)
          } catch [System.IO.IOException] {
            $tempLeft = -not ($_.Exception -is [System.IO.DirectoryNotFoundException])
          } catch [System.UnauthorizedAccessException] {
            $tempLeft = $true
          }
          if ($tempLeft) {
            $warnings += '[경고] 완료 기록 저장 실패 - 임시본을 지우지 못했습니다 (본 파일이 없으면 다음 읽기에서 이 저장이 적용될 수 있습니다)'
          }
          $tempPath = ''
        }
        return @{ Tag = 'io-failed'; Warnings = $warnings }
      }
    }
  } finally {
    if ($tempPath) { Remove-AbyssJournalFileQuietly -FilePath $tempPath }
    if ($null -ne $lockStream) { $lockStream.Dispose() }
  }
}
# ===== 어비스 완료 기록 저장소 묶음 끝 - 위 머리 주석부터 여기까지가 두 사본 같은 글자 =====

function Test-CheckpointLeaveReason {
  # 워커 [완료] 사유가 '거점 부활 상한 퇴장' 인가 (순수부 - 진리표). 워커 문구: '[완료] 거점 부활 상한으로 던전을 나왔습니다 - 선택 화면 복귀
  # 완료 (준비 실행 - …)'. 조각 '거점 부활 상한으로 던전을 나왔' 하나 - 다른 코드 10 사유('안전 중지 예약 확인 - 수동 진행분 정리',
  # '어비스 선택 화면 복귀 완료 (준비 실행 - 회차로 세지 않음)')와 겹치지 않음.
  # 09-26: 부활 불가 화면 대기 초과 퇴장(파티 회차 실사고 보완)도 같은 코드 10 재입장 - 두 사유 모두 인정
  param([string]$Reason)
  return [bool](([string]$Reason) -match '(거점 부활 상한으로|부활 불가 화면 대기 초과로) 던전을 나왔')
}

function Step-CustomProgressGeneration {
  # 진행 세대(progressGeneration) +1 (설계 v10 1.3·1.7). 진행 기록을 처음부터로 되돌리는 저장과 **같은 노드·같은 저장**에서 부릅니다
  # (저장은 호출부 몫). 세대가 오르면 그 전에 남은 완료 마커(owner version 3)·완료 기록은 처음부터 다시 시작한 진행과 우연히 다시
  # 맞지 않습니다 - 순차 목록은 초기화 뒤 1바퀴 0번이 5필드 그대로 재현되기 때문입니다.
  # 던전·어비스·심층 3섹션만 올립니다. 생활(lifeCustomRepeat)은 완료 마커를 만들지 않아 키를 두지 않는데, 생활도 진행 초기화 경로를
  # 같이 타므로 이 함수가 섹션을 가립니다(명세 리뷰 2 P2). 지금 값은 Get-CustomCurrentContext 와 같은 규칙(키 없음·해석 실패 = 0)으로 읽습니다.
  param($Node, [string]$SectionName)
  if (@('customRepeat', 'abyssCustomRepeat', 'deepCustomRepeat') -notcontains $SectionName) { return }
  $generationNow = 0
  if ($Node.PSObject.Properties['progressGeneration']) {
    try { $generationNow = [int]$Node.progressGeneration } catch { $generationNow = 0 }
    $Node.progressGeneration = $generationNow + 1
  } else {
    # ConvertFrom-Json 결과에 없는 속성은 대입하면 예외라(PS 5.1) Add-Member 로 붙입니다
    $Node | Add-Member -NotePropertyName 'progressGeneration' -NotePropertyValue ($generationNow + 1)
  }
}

function Resolve-AbyssPartyConfig {
  # 어비스 매칭 · 파티 역할 config 값 해석 (2026-12-10 ⑥b - 설계 v11 R7 D3 진리표 R1~R10). 워커(mabinogi_run_once.ps1)와
  # GUI(mabinogi_gui.ps1)에 같은 글자의 두 사본이 있습니다 - 회귀가 두 사본의 주석 뺀 본문 동일을 단언하므로 한쪽만 고치지 않습니다.
  # 입력: config dungeons 의 matching · partyRole · partyState 글자. 반환: 단일 해시테이블 @{ Matching; PartyRole; Warning }
  #  Matching  = 워커 안의 매칭 값 넷 '우연한 만남' · '파티찾기' · '파티장' · '파티원' 중 하나(늘 글자 상수라 네 값 밖을 내지 않음)
  #  PartyRole = 'leader' · 'member' (이어받기 역할 Role(next · own · resume · none)과 헷갈리지 않게 PartyRole 로 둠)
  #  Warning   = 모르는 값일 때만 글자, 아니면 '' - 워커는 [경고] 줄로 남기고 GUI(불러오기 · 스키마 13 이전)는 버립니다(사용자 결정 2026-12-10)
  # 새 값은 매칭 '파티' + partyRole(leader = 파티장 · member = 파티원)이고, 모르는 역할은 파티장 + 경고입니다. 옛 값도 읽습니다 - 과도기
  # partyState '파티(파티장)'·'파티(파티원)' 이 가장 먼저 이기고, 옛 매칭 '파티(파티장)'·'파티(파티원)' 은 partyRole 보다 이깁니다(되돌린
  # 뒤 다시 새 버전이면 구버전이 쓴 옛 매칭과 남은 partyRole 이 어긋날 수 있음). GUI 는 스키마 13 이전이 돌지 않는 갈래(이전 저장 실패 ·
  # 되돌린 뒤 다시 새 버전)를 위해, 워커는 단독 실행이 읽는 옛 config 를 위해 옛 값을 읽습니다. 그 밖의 매칭(빈 값 · 옛 별칭 '파티원' ·
  # '파티 찾기' 등)은 '우연한 만남' + 경고이고, 역할을 쓰지 않는 매칭의 PartyRole 은 'member' 면 member · 그 밖은 leader(경고 없음)입니다.
  # 비교는 대소문자를 가리지 않는 -eq 이고 앞뒤 공백은 지우지 않습니다(⑥b 전의 불러오기 switch · 워커 별칭 줄과 같은 비교).
  # 입력만 보는 순수 함수라 실패 경로가 없습니다 - [string] 매개변수가 생략 · $null · 숫자 · 배열도 글자 하나로 받아 -eq 가 배열 거르기로 바뀌지 않습니다.
  param([string]$Matching, [string]$PartyRole, [string]$PartyState)
  $normalizedRole = $(if ($PartyRole -eq 'member') { 'member' } else { 'leader' })
  # R1 · R2 과도기 partyState 가 가장 먼저 이깁니다
  if ($PartyState -eq '파티(파티장)') { return @{ Matching = '파티장'; PartyRole = 'leader'; Warning = '' } }
  if ($PartyState -eq '파티(파티원)') { return @{ Matching = '파티원'; PartyRole = 'member'; Warning = '' } }
  # R3 · R4 역할을 쓰지 않는 매칭
  if ($Matching -eq '우연한 만남') { return @{ Matching = '우연한 만남'; PartyRole = $normalizedRole; Warning = '' } }
  if ($Matching -eq '파티찾기') { return @{ Matching = '파티찾기'; PartyRole = $normalizedRole; Warning = '' } }
  # R5 ~ R7 새 값 - 매칭 '파티' + 역할
  if ($Matching -eq '파티') {
    if ($PartyRole -eq 'leader') { return @{ Matching = '파티장'; PartyRole = 'leader'; Warning = '' } }
    if ($PartyRole -eq 'member') { return @{ Matching = '파티원'; PartyRole = 'member'; Warning = '' } }
    return @{ Matching = '파티장'; PartyRole = 'leader'; Warning = "config 'dungeons.partyRole' 값 '$PartyRole' 을 알 수 없어 파티장으로 봅니다" }
  }
  # R8 · R9 옛 매칭 글자는 partyRole 보다 이깁니다
  if ($Matching -eq '파티(파티장)') { return @{ Matching = '파티장'; PartyRole = 'leader'; Warning = '' } }
  if ($Matching -eq '파티(파티원)') { return @{ Matching = '파티원'; PartyRole = 'member'; Warning = '' } }
  # R10 그 밖의 매칭
  return @{ Matching = '우연한 만남'; PartyRole = $normalizedRole; Warning = "config 'dungeons.matching' 값 '$Matching' 을 알 수 없어 '우연한 만남'으로 봅니다" }
}

function ConvertTo-AbyssCustomMatchingValue {
  # 어비스 커스텀 항목의 매칭 글자 정규화 (2026-12-10 ⑥b - 설계 v11 R7 D2 · D4): 옛 토큰 '파티(파티장)' 만 '파티장' 으로 바꾸고
  # 나머지는 글자 그대로 돌려줍니다. 손 편집 값('파티(파티원)' 등)은 바꾸지 않습니다 - 시작 게이트와 워커가 그 값을 다르게 보는 꼴은
  # 이슈 목록 카드 '커스텀 어비스 리스트의 손 편집 매칭 값' 의 영역입니다. 쓰는 곳 둘: 스키마 13 이전 2-0c(Update-ConfigToLatest) ·
  # 커스텀 리스트 불러오기(Load-SettingsToUi). 워커 항목 해석은 새 토큰만 받으므로(옛 토큰 = 형식 오류) 옛 토큰을 바꾸는 곳은 GUI 의
  # 이 둘뿐입니다 - [시작] 저장이 정규화된 리스트를 디스크에 쓰고, GUI 는 그 디스크 config 로 워커에 넘길 항목을 만듭니다.
  # -ceq 로 '정확히 그 글자' 만 바꿉니다(이 글자에는 대소문자가 없어 -eq 와 결과가 같음 - 워커의 커스텀 항목 비교와 같은 연산자).
  # 입력만 보는 순수 함수입니다([string] 매개변수가 생략 · $null 을 '' 로 받아 '' 를 돌려줌).
  param([string]$Matching)
  if ($Matching -ceq '파티(파티장)') { return '파티장' }
  return $Matching
}

# 어비스 던전 표 (시즌3 - 2026-12-23). 이름은 게임 · 설정 · 커스텀 목록 · 워커가 함께 쓰는 글자 그대로입니다. 새 던전이 나오면 여기와 워커(mabinogi_run_once.ps1)의
# 같은 표에 한 줄씩 넣습니다 - 두 표의 이름과 차례가 같은지는 tests\test_abyss_dungeon_pick.ps1 이 견줍니다.
#  Season       = 이름 앞에 보여 줄 시즌
#  Difficulties = 그 던전의 상세 화면에 실제로 있는 난이도. 낮은 것부터 적습니다 - 고른 난이도가 그 던전에 없으면 맨 뒤의 것(가장 높은 것)으로 바꿉니다
#  HellLevels   = 지옥 난이도의 단계 수. 0 이면 목록에 안 보입니다 - 12-17 업데이트로 게임에서 사라졌지만 다시 나올 수 있어 지우지 않고 숨겼습니다(사용자 결정). 다시 나오면
#                 그 던전의 숫자만 바꾸면 됩니다 (지금까지처럼 함께하기에서만 보임)
$script:abyssDungeonTable = [ordered]@{
  '해저에 버려진 신전' = @{ Season = '시즌3'; Difficulties = @('입문', '어려움'); HellLevels = 0 }
  '환영의 닻'          = @{ Season = '시즌3'; Difficulties = @('입문', '어려움'); HellLevels = 0 }
  '진홍의 요람'        = @{ Season = '시즌3'; Difficulties = @('입문', '어려움'); HellLevels = 0 }
  '허상의 정박지'      = @{ Season = '시즌2'; Difficulties = @('입문', '어려움', '매우 어려움', '매우 어려움2'); HellLevels = 0 }
  '광기의 동굴'        = @{ Season = '시즌2'; Difficulties = @('입문', '어려움', '매우 어려움', '매우 어려움2'); HellLevels = 0 }
  '흩어진 물길'        = @{ Season = '시즌2'; Difficulties = @('입문', '어려움', '매우 어려움', '매우 어려움2'); HellLevels = 0 }
}

function Get-AbyssDungeonLabel {
  # 던전 이름 → 화면에 보일 글자 '(시즌3) 이름'. 표에 없는 이름은 그대로 돌려줍니다 (순수).
  # 시즌 표기는 보이는 글자일 뿐입니다 - 설정 · 커스텀 목록 · 완료 기록 · 워커에는 이름만 씁니다
  param([string]$Dungeon)
  if ($script:abyssDungeonTable.Contains($Dungeon)) { return "($($script:abyssDungeonTable[$Dungeon].Season)) $Dungeon" }
  return $Dungeon
}

function ConvertFrom-AbyssDungeonLabel {
  # 화면에서 고른 글자 → 던전 이름. 글자를 잘라 내지 않고 표에서 찾아 되돌립니다. 표에 없으면 받은 글자 그대로입니다 (순수)
  param([string]$Label)
  foreach ($tableName in $script:abyssDungeonTable.Keys) {
    if ((Get-AbyssDungeonLabel -Dungeon $tableName) -eq $Label) { return [string]$tableName }
  }
  return $Label
}

function Get-AbyssDifficultyOptions {
  # 그 던전에서 고를 수 있는 난이도 - 단일 설정 · 커스텀 추가 줄 · 커스텀 목록의 칸이 모두 이 함수로 채웁니다 (순수 - 호출부는 @() 로 모음)
  param([string]$Dungeon, [bool]$Party)
  $options = @('게임 그대로')
  if ($script:abyssDungeonTable.Contains($Dungeon)) {
    $dungeonEntry = $script:abyssDungeonTable[$Dungeon]
    $options += @($dungeonEntry.Difficulties)
    if ($Party) {
      for ($hellLevel = 1; $hellLevel -le [int]$dungeonEntry.HellLevels; $hellLevel++) { $options += "지옥$hellLevel" }
    }
  }
  return $options
}

function Resolve-AbyssDifficulty {
  # 저장돼 있던(또는 던전 · 방식을 바꾸기 전의) 난이도 → 지금 그 던전에서 고를 수 있는 난이도 (순수). 목록에 있으면 그대로, 없으면 그 던전의 가장 높은 난이도입니다
  # (2026-12-23 결정). 게임에서 사라진 지옥도 같은 규칙이라 시즌2 셋은 '매우 어려움2', 시즌3 셋은 '어려움' 이 됩니다.
  # 빈 값 · 어느 던전에도 없는 이름 · 표에 없는 던전은 '게임 그대로' 입니다 (설정 파일은 '게임 그대로' 를 빈 값으로 적음)
  param([string]$Dungeon, [string]$Difficulty, [bool]$Party)
  $options = @(Get-AbyssDifficultyOptions -Dungeon $Dungeon -Party $Party)
  if ($options -contains $Difficulty) { return $Difficulty }
  $knownDifficulties = @($script:abyssDungeonTable.Values | ForEach-Object { $_.Difficulties })
  if (($Difficulty -like '지옥*') -or ($knownDifficulties -contains $Difficulty)) { return [string]$options[-1] }
  return '게임 그대로'
}

function Update-ConfigToLatest {
  # exe 업데이트 자동 이전: 사용자 config 의 좌표 버전(coordsVersion) 또는 설정 구조 버전
  # (configSchemaVersion)이 내장 최신 config(config.default.json)보다 낮으면 최신 config 를 기반으로
  # '사용자가 바꾸는 설정'만 옮겨 담아 config.json 을 재생성합니다.
  # 이렇게 하면 업데이트 때 좌표/구조는 항상 최신이 되고 사용자 설정은 유지됩니다.
  # 반환: 이전을 수행했으면 $true
  $script:configMigrationError = $null
  $defaultPath = Join-Path $scriptRoot 'config.default.json'
  if (-not (Test-Path -LiteralPath $defaultPath)) { return $false }
  try {
    $def = Get-Content -LiteralPath $defaultPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $usr = Read-Config
    if (-not $usr -or -not $def) { return $false }
    $defVer = 0; if ($def.PSObject.Properties['coordsVersion']) { $defVer = [int]$def.coordsVersion }
    $usrVer = 0; if ($usr.PSObject.Properties['coordsVersion']) { $usrVer = [int]$usr.coordsVersion }
    $defSchema = 0; if ($def.PSObject.Properties['configSchemaVersion']) { $defSchema = [int]$def.configSchemaVersion }
    $usrSchema = 0; if ($usr.PSObject.Properties['configSchemaVersion']) { $usrSchema = [int]$usr.configSchemaVersion }
    if ($usrVer -ge $defVer -and $usrSchema -ge $defSchema) { return $false }

    # 1) 어비스 선택/카테고리 (선택 값만 이전 - 던전별 좌표는 스키마 16 에서 없앰)
    if ($usr.PSObject.Properties['contentCategory']) { $def.contentCategory = $usr.contentCategory }
    # 대분류(전투/생활)도 최상위 키로 이전 (v2.0.0 - 구 config 에 없으면 기본값 battle 유지)
    if ($usr.PSObject.Properties['mainCategory']) { $def.mainCategory = $usr.mainCategory }
    if ($usr.PSObject.Properties['dungeons'] -and $def.PSObject.Properties['dungeons']) {
      foreach ($n in @('selected', 'mode', 'difficulty', 'matching', 'partyRole')) {
        if ($usr.dungeons.PSObject.Properties[$n]) {
          if ($def.dungeons.PSObject.Properties[$n]) { $def.dungeons.$n = $usr.dungeons.$n }
          else { $def.dungeons | Add-Member -NotePropertyName $n -NotePropertyValue $usr.dungeons.$n }
        }
      }
    }
    # 이번 이전에서 '진행 기록을 실제로 지운' 섹션 목록. 매 호출 초기화합니다 (같은 프로세스에서
    # 두 번 호출될 수 있고, 앞선 호출의 목록이 남으면 무관한 마커를 지웁니다)
    $script:customProgressResetSections = @()
    # 2) 값 섹션들: '_' 주석 키를 제외하고, 최신 구조에 존재하는 키만 사용자 값으로 덮어씀
    #    (최신 구조에서 사라진 키는 버리고, 새로 생긴 키는 최신 기본값 유지)
    foreach ($sect in @('normalDungeon', 'deepDungeon', 'huntingGround', 'timeoutsSeconds', 'focus', 'repeat', 'diagnostics', 'window', 'rdp', 'ui', 'customRepeat', 'abyssCustomRepeat', 'deepCustomRepeat', 'lifeCustomRepeat', 'assist', 'life', 'etc')) {
      if ($usr.PSObject.Properties[$sect] -and $def.PSObject.Properties[$sect]) {
        foreach ($prop in $usr.$sect.PSObject.Properties) {
          if ($prop.Name -like '_*') { continue }
          if ($def.$sect.PSObject.Properties[$prop.Name]) { $def.$sect.($prop.Name) = $prop.Value }
        }
      }
    }
    # 2-0) '채집 대기' 특례 (schema 6): 이 설정은 **의미가 바뀌었습니다** - '사이클 총 시간'
    #      → '진행이 멈춘 시간'(2026-08-08). 옛 값은 총 시간 기준으로 정한 숫자라 새 의미에서는
    #      뜻이 달라집니다(실제로 구 기본값 120 이 그대로 남아 멀쩡한 채집을 잘랐습니다).
    #      그래서 그대로 옮기지 않고 최신 기본값으로 되돌리고, 시작 로그로 안내합니다.
    if ($usrSchema -lt 6 -and $def.PSObject.Properties['life'] -and
      $def.life.PSObject.Properties['gatherWaitSeconds']) {
      $oldGatherWait = 0
      try {
        if ($usr.PSObject.Properties['life'] -and $usr.life -and $usr.life.PSObject.Properties['gatherWaitSeconds']) {
          $oldGatherWait = [int]$usr.life.gatherWaitSeconds
        }
      } catch { }
      $def.life.gatherWaitSeconds = 600
      if ($oldGatherWait -gt 0 -and $oldGatherWait -ne 600) { $script:gatherWaitReset = $oldGatherWait }
    }
    # 2-0a) 스키마 16→17: 다른 창에 가려졌을 때 게임을 올리기까지의 초(focus.onlyWhenUserIdleSeconds)의 처음 값 15 → 60 (2026-12-27).
    #      15 는 패널에 칸이 없던 때 거의 모두가 가진 처음 값이라 60 으로 올리고 시작 로그로 알립니다. 그 밖의 값은 config 를 직접 고친 사람의 것이라 지킵니다.
    #      문턱은 $defSchema 가 아니라 17 고정 - 칸이 생긴 번호라, 이미 17 인 사용자가 패널에서 고른 15 를 다음 이전이 바꾸지 않습니다
    if ($usrSchema -lt 17 -and $def.focus.onlyWhenUserIdleSeconds -eq 15) {
      $def.focus.onlyWhenUserIdleSeconds = 60
      $script:raiseIdleRaised = $true
    }
    # 2-0b) 스키마 10→11 구버전 완료 마커 수집 (완료 마커 owner version 3 도입 - 설계 v10 1.3·1.7). 던전·어비스·심층 마커 중
    #      파일은 있는데 version 3 으로 읽히지 않는 것(version 2 이하·부분 파일·'{}')의 경로를 **모으기만** 합니다. 무효화는
    #      Save-Config 성공 뒤 아래 진행 초기화 마커 정리와 같은 단계에서 합니다 - 여기서 지우면 저장 실패(기존 설정으로 계속) 때
    #      옛 진행 + 마커 없음이 되어 클리어한 유료 판을 다시 돕니다. 진행을 지운 섹션만 정리하는 기존 단계로는 진행이 없던
    #      (1바퀴 0번) 사용자의 version 2 마커가 남습니다. 생활 마커는 만들어지지 않아 제외합니다.
    #      문턱은 $defSchema 가 아니라 11 고정 - version 3 을 도입한 번호라, 이미 11 인 사용자는 다음 스키마 이전에서 다시 모으지 않습니다
    $script:legacyMarkerPathsToClear = @()
    if ($usrSchema -lt 11) {
      foreach ($legacySection in @('customRepeat', 'abyssCustomRepeat', 'deepCustomRepeat')) {
        $legacyMarkerPath = Get-CustomMarkerFileForSection -SectionName $legacySection
        if ((Test-Path -LiteralPath $legacyMarkerPath) -and ($null -eq (Read-CustomMarkerOwner -Path $legacyMarkerPath))) {
          $script:legacyMarkerPathsToClear += $legacyMarkerPath
        }
      }
    }
    # 2-0c) 스키마 12→13 어비스 파티 설정 나누기 (2026-12-10 ⑥b - 설계 v11 R7 D4). 매칭 '파티(파티장)'·'파티(파티원)'(과도기 partyState
    #      포함)을 매칭 '파티' + partyRole('leader'·'member')로 다시 쓰고, 어비스 커스텀 항목의 옛 매칭 토큰 '파티(파티장)' 을 '파티장' 으로
    #      바꿉니다(정확히 그 글자만 - 손 편집 값은 그대로). 해석은 불러오기 · 워커와 같은 Resolve-AbyssPartyConfig 입니다. matching ·
    #      partyRole 은 위 1) 허용 목록이 옮긴 $def 값(스키마 12 이하 사용자는 partyRole 이 없어 내장 기본 'leader'), partyState 는 허용 목록
    #      밖이라 $usr 에서 읽습니다. 모르는 매칭은 '우연한 만남' 으로 쓰고 안내하지 않습니다 - 지금도 불러오기가 우연한 만남 라디오로 보이고
    #      [시작] 직전 저장이 그 값을 써서 결과는 같고 시점만 앞당겨집니다(사용자 결정 2026-12-10). 두 키는 내장 config 에 늘 있어 그대로
    #      대입합니다. 문턱은 $defSchema 가 아니라 13 고정 - partyRole 을 들여온 번호라, 이미 13 인 사용자는 다음 스키마 이전에서 다시 바꾸지 않습니다
    if ($usrSchema -lt 13 -and $def.PSObject.Properties['dungeons']) {
      $migratedParty = Resolve-AbyssPartyConfig -Matching ([string]$def.dungeons.matching) -PartyRole ([string]$def.dungeons.partyRole) `
        -PartyState ([string]$usr.dungeons.partyState)
      if ($migratedParty.Matching -eq '파티장' -or $migratedParty.Matching -eq '파티원') { $def.dungeons.matching = '파티' }
      else { $def.dungeons.matching = $migratedParty.Matching }
      $def.dungeons.partyRole = $migratedParty.PartyRole
      # 커스텀 항목은 바뀌는 것(옛 토큰)만 씁니다 - 위 2) 섹션 루프가 옮긴 $usr 항목과 같은 객체이고 $usr 는 이 함수 안에서만 씁니다
      foreach ($migratedItem in @($def.abyssCustomRepeat.items)) {
        $oldItemMatching = [string]$migratedItem.matching
        $newItemMatching = ConvertTo-AbyssCustomMatchingValue -Matching $oldItemMatching
        if ($newItemMatching -cne $oldItemMatching) { $migratedItem.matching = $newItemMatching }
      }
    }
    # 2-1) 커스텀 반복 특례: 리스트/설정은 위 루프로 이전하되 '진행 기록만' 초기화합니다.
    #      업데이트로 좌표/판정이 바뀌었을 수 있어 이어가기보다 처음부터가 안전 (요청사항 확정 스펙).
    #      사용자에게는 시작 로그로 안내합니다 ($script:customProgressReset).
    #      진행을 지운 전투 섹션은 같은 저장에서 진행 세대도 1 올립니다(Step-CustomProgressGeneration - 값은 위 2) 루프가 옮긴
    #      사용자 값, 구버전 config 면 최신 기본 0). 옛 세대의 완료 기록이 처음부터 다시 시작한 진행과 다시 맞지 않게 (설계 v10 1.3)
    if ($def.PSObject.Properties['customRepeat']) {
      $hadCustomProgress = $false
      try {
        if ($usr.PSObject.Properties['customRepeat'] -and $usr.customRepeat -and
            $usr.customRepeat.PSObject.Properties['progress'] -and $usr.customRepeat.progress) {
          $hadCustomProgress = $true
        }
      } catch { }
      if ($def.customRepeat.PSObject.Properties['progress']) { $def.customRepeat.progress = $null }
      else { $def.customRepeat | Add-Member -NotePropertyName 'progress' -NotePropertyValue $null }
      $script:customProgressReset = $hadCustomProgress
      # 어느 섹션의 진행을 실제로 지웠는지 따로 모읍니다 (저장 성공 뒤 그 섹션 마커만 삭제).
      # 집계 플래그 하나로 4종 마커를 다 지우면 진행이 없던 섹션의 정상 마커까지 파괴됩니다.
      if ($hadCustomProgress) {
        $script:customProgressResetSections += 'customRepeat'
        Step-CustomProgressGeneration -Node $def.customRepeat -SectionName 'customRepeat'
      }
    }
    if ($def.PSObject.Properties['abyssCustomRepeat']) {
      $hadAbyssCustomProgress = $false
      try {
        if ($usr.PSObject.Properties['abyssCustomRepeat'] -and $usr.abyssCustomRepeat -and
            $usr.abyssCustomRepeat.PSObject.Properties['progress'] -and $usr.abyssCustomRepeat.progress) {
          $hadAbyssCustomProgress = $true
        }
      } catch { }
      if ($def.abyssCustomRepeat.PSObject.Properties['progress']) { $def.abyssCustomRepeat.progress = $null }
      else { $def.abyssCustomRepeat | Add-Member -NotePropertyName 'progress' -NotePropertyValue $null }
      $script:customProgressReset = ($script:customProgressReset -or $hadAbyssCustomProgress)
      if ($hadAbyssCustomProgress) {
        $script:customProgressResetSections += 'abyssCustomRepeat'
        Step-CustomProgressGeneration -Node $def.abyssCustomRepeat -SectionName 'abyssCustomRepeat'
      }
    }
    if ($def.PSObject.Properties['deepCustomRepeat']) {
      $hadDeepCustomProgress = $false
      try {
        if ($usr.PSObject.Properties['deepCustomRepeat'] -and $usr.deepCustomRepeat -and
            $usr.deepCustomRepeat.PSObject.Properties['progress'] -and $usr.deepCustomRepeat.progress) {
          $hadDeepCustomProgress = $true
        }
      } catch { }
      if ($def.deepCustomRepeat.PSObject.Properties['progress']) { $def.deepCustomRepeat.progress = $null }
      else { $def.deepCustomRepeat | Add-Member -NotePropertyName 'progress' -NotePropertyValue $null }
      $script:customProgressReset = ($script:customProgressReset -or $hadDeepCustomProgress)
      if ($hadDeepCustomProgress) {
        $script:customProgressResetSections += 'deepCustomRepeat'
        Step-CustomProgressGeneration -Node $def.deepCustomRepeat -SectionName 'deepCustomRepeat'
      }
    }
    if ($def.PSObject.Properties['lifeCustomRepeat']) {
      $hadLifeCustomProgress = $false
      try {
        if ($usr.PSObject.Properties['lifeCustomRepeat'] -and $usr.lifeCustomRepeat -and
            $usr.lifeCustomRepeat.PSObject.Properties['progress'] -and $usr.lifeCustomRepeat.progress) {
          $hadLifeCustomProgress = $true
        }
      } catch { }
      if ($def.lifeCustomRepeat.PSObject.Properties['progress']) { $def.lifeCustomRepeat.progress = $null }
      else { $def.lifeCustomRepeat | Add-Member -NotePropertyName 'progress' -NotePropertyValue $null }
      $script:customProgressReset = ($script:customProgressReset -or $hadLifeCustomProgress)
      if ($hadLifeCustomProgress) { $script:customProgressResetSections += 'lifeCustomRepeat' }
    }
    # 3) 자동부활 on/off (키 코드는 최신 기본값 유지). 거점 부활 상한(checkpointReviveLimit)은 사용자가 편집하는 값이라 정수(0~1000)면 이전
    #    (2026-09-25 실기 4: 상한을 0 으로 낮춘 테스트 설정이 좌표 버전 이전에서 3 으로 되돌아가 손으로 막아야 했음 - 자체 리뷰 P3)
    if ($usr.PSObject.Properties['revive'] -and $def.PSObject.Properties['revive']) {
      if ($usr.revive.PSObject.Properties['enabled']) {
        $def.revive.enabled = ConvertTo-StrictBoolean $usr.revive.enabled $def.revive.enabled
      }
      if ($usr.revive.PSObject.Properties['checkpointReviveLimit']) {
        $usrLimit = 0
        if ([int]::TryParse([string]$usr.revive.checkpointReviveLimit, [ref]$usrLimit) -and $usrLimit -ge 0 -and $usrLimit -le 1000) {
          $def.revive.checkpointReviveLimit = $usrLimit
        }
      }
    }
    # 4) 입장 후 키 입력의 켬/끔 (키 코드로 짝을 맞춰 이전)
    if ($usr.PSObject.Properties['afterEntry'] -and $def.PSObject.Properties['afterEntry']) {
      foreach ($defKey in @($def.afterEntry.keys)) {
        $matchKey = @($usr.afterEntry.keys) | Where-Object { $_.PSObject.Properties['key'] -and [int]$_.key -eq [int]$defKey.key } | Select-Object -First 1
        if ($matchKey -and $matchKey.PSObject.Properties['enabled']) {
          $defKey.enabled = ConvertTo-StrictBoolean $matchKey.enabled $defKey.enabled
        }
      }
    }
    # 5) 사용 승인 캐시/구버전 정리 마커: 최상위 키를 그대로 이전합니다.
    #    기본 config 에는 이 키들이 없어서, 여기서 놓치면 업데이트 때마다 승인 유예가
    #    초기화되고(오프라인 무인 PC 가 차단됨) 정리 안내 팝업이 다시 뜹니다 (설계 합의).
    foreach ($keepKey in @('approval', 'oldExeCleanup')) {
      if ($usr.PSObject.Properties[$keepKey]) {
        if ($def.PSObject.Properties[$keepKey]) { $def.$keepKey = $usr.$keepKey }
        else { $def | Add-Member -NotePropertyName $keepKey -NotePropertyValue $usr.$keepKey }
      }
    }

    Save-Config $def
    # 진행 기록을 지운 섹션은 그 섹션의 완료 마커도 함께 버립니다 (2026-08-09 감사).
    # 마커는 '이 항목까지 클리어했다'는 근거인데 progress 만 0으로 돌아가면 마커가 progress
    # 보다 앞서 있게 되어, 다음 시작에서 '미완료 마무리 복구'가 잘못 발동해 클리어한 판을
    # 한 번 더 돌 수 있습니다.
    # ★ 반드시 **저장 성공 뒤**에 지웁니다. 먼저 지우면 저장이 실패했을 때 GUI 는 '기존
    #   설정으로 계속'하는데 마커만 사라져, 옛 progress + 마커 없음으로 유료 판을 재입장할
    #   수 있습니다 (비트랜잭션 - 리뷰 적발).
    # ★ 집계 플래그 하나로 4종을 다 지우지 않습니다. 던전 progress 때문에 이전하면서
    #   progress 가 null 인 어비스의 **정상적인** 미완료 마무리 마커까지 파괴하면
    #   섹션 분리(Get-CustomMarkerFileForSection)의 취지와 정면으로 어긋납니다 (리뷰 적발).
    # ★ 무효화 실패를 조용히 성공으로 처리하지 않습니다 (리뷰 적발). 실패하면 시작 안내에
    #   남겨 사용자가 '진행 기록은 처음부터'와 어긋난 복구를 만나도 원인을 알 수 있게 합니다.
    # ★ 10→11 구버전 마커(2-0b 목록)도 이 단계에서 무효화합니다. 진행이 있던 섹션의 version 2 마커는 두 목록에 다 들어가므로
    #   경로 합집합으로 **경로당 한 번만** 정리합니다 - 두 번 지우면 첫 시도의 실패 플래그가 둘째 시도가 성공한 뒤에도 남고,
    #   계속 실패하면 같은 파일의 경고가 두 줄 뜹니다(명세 리뷰 2 P3). 결과 배분: 진행 초기화 목록 경로의 실패는 기존 플래그
    #   (그 섹션은 진행 초기화 안내가 이미 뜸), 구버전 목록에만 든 경로의 실패는 구버전 플래그, 구버전 목록 경로의 성공은 건수.
    $script:customMarkerClearFailed = $false
    $script:legacyMarkerClearFailed = $false
    $script:legacyMarkerClearedCount = 0
    $resetMarkerPaths = @()
    foreach ($resetSection in @($script:customProgressResetSections)) {
      if ([string]::IsNullOrWhiteSpace($resetSection)) { continue }
      $resetMarkerPaths += (Get-CustomMarkerFileForSection -SectionName $resetSection)
    }
    $legacyMarkerPaths = @(@($script:legacyMarkerPathsToClear) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    # 경로 → 정리 결과. PowerShell 해시테이블 키는 대소문자를 가리지 않으므로 같은 파일은 한 번만 정리됩니다
    $markerClearResults = @{}
    foreach ($markerPathToClear in @($resetMarkerPaths + $legacyMarkerPaths)) {
      if ($markerClearResults.ContainsKey($markerPathToClear)) { continue }
      $markerClearResults[$markerPathToClear] = [bool](Clear-CustomMarkerFile -Path $markerPathToClear)
    }
    foreach ($resetMarkerPath in $resetMarkerPaths) {
      if (-not $markerClearResults[$resetMarkerPath]) { $script:customMarkerClearFailed = $true }
    }
    foreach ($legacyMarkerPath in $legacyMarkerPaths) {
      if ($markerClearResults[$legacyMarkerPath]) { $script:legacyMarkerClearedCount++ }
      elseif ($resetMarkerPaths -notcontains $legacyMarkerPath) { $script:legacyMarkerClearFailed = $true }
    }
    return $true
  } catch {
    $script:configMigrationError = $_.Exception.Message
    return $false
  }
}

# ----- 기존 자동화 프로세스 정리 -----
function Stop-ExistingAutomation {
  # 실제로 종료된 수와 실패한 수를 구분해 돌려줍니다. 실패를 성공처럼 보고하면
  # 새 워커가 '중복 실행'(코드 2)으로 죽는 원인을 사용자가 알 수 없게 됩니다.
  $pattern = 'mabinogi_controller\.ps1|mabinogi_run_once\.ps1'
  $killed = 0
  $failed = 0
  try {
    $existing = @(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
      Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -and $_.CommandLine -match $pattern })
    # 임베디드 호스트 워커(HoneyNogi*.exe --run …run_once.ps1)도 같은 기준으로 정리합니다
    # (v2.1.4 작업 관리자 브랜딩). powershell 열거만으로는 호스트 워커가 안 잡혀 남은 채
    # 게임을 계속 조작하고, 새 워커는 뮤텍스 코드 2 로 죽습니다. '--run' 동시 확인으로
    # 임베디드 GUI 자신(--embedded-host)은 대상에서 자연 제외됩니다.
    $existing += @(Get-CimInstance Win32_Process -Filter "Name LIKE 'HoneyNogi%.exe'" |
      Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -and
        $_.CommandLine -match '--run' -and $_.CommandLine -match $pattern })
    foreach ($proc in $existing) {
      try { Stop-Process -Id $proc.ProcessId -Force -ErrorAction Stop; $killed++ } catch { $failed++ }
    }
    if ($existing.Count -gt 0) { Start-Sleep -Milliseconds 500 }
  } catch {
    # 열거 자체가 실패하면 '기존 프로세스 없음'과 구분되지 않던 문제 (2026-08-01 전수 점검):
    # 실제 탐색을 못 했음을 실패 1건으로 보고합니다 (최종 방어는 워커 뮤텍스 코드 2)
    $failed++
  }
  return @{ Killed = $killed; Failed = $failed }
}

# ----- RDP 자동 전환 예약 작업 -----
function Sync-RdpRedirectTask {
  param([bool]$Enable)
  try {
    $taskName = 'HoneyNogiRDPToConsole'
    # 옛 이름(MabinogiRDPToConsole)의 예약 작업이 남아 있으면 정리합니다 (꿀비노기 리네임 이전 버전)
    $legacyTask = Get-ScheduledTask -TaskName 'MabinogiRDPToConsole' -ErrorAction SilentlyContinue
    if ($legacyTask) {
      try { Unregister-ScheduledTask -TaskName 'MabinogiRDPToConsole' -Confirm:$false } catch { }
    }
    $existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($Enable -and -not $existing -and (Test-Path -LiteralPath $redirectScript)) {
      $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument (
        '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $redirectScript + '"')
      $channel = 'Microsoft-Windows-TerminalServices-LocalSessionManager/Operational'
      $triggerClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
      $trigger = New-CimInstance -CimClass $triggerClass -ClientOnly
      $trigger.Enabled = $true
      $trigger.Subscription = "<QueryList><Query Id=`"0`" Path=`"$channel`"><Select Path=`"$channel`">*[System[(EventID=24)]]</Select></Query></QueryList>"
      $principalTask = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -RunLevel Highest
      $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
      Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger `
        -Principal $principalTask -Settings $settings -Force | Out-Null
      return 'installed'
    } elseif (-not $Enable -and $existing) {
      Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
      return 'removed'
    }
    return 'unchanged'
  } catch { return "error: $($_.Exception.Message)" }
}

# ----- 로그 tail (다른 프로세스가 쓰는 중에도 안전하게 읽기) -----
function Read-NewLogLines {
  param([string]$Path, [ref]$Offset)
  if (-not (Test-Path -LiteralPath $Path)) {
    $Offset.Value = [long]0
    return @()
  }
  # 마지막으로 끝까지 기록된 줄의 다음 바이트부터만 읽습니다. LF(0x0A)는 UTF-8 다중 바이트
  # 안에 나타나지 않으므로 마지막 LF까지만 디코딩하고, 쓰는 중인 마지막 줄은 다음 호출에 남깁니다.
  # 파일이 회차 시작 때 삭제/재생성되어 짧아지면 오프셋을 0으로 되돌립니다.
  $fs = $null
  try {
    $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    if ($fs.Length -lt [long]$Offset.Value) { $Offset.Value = [long]0 }
    $available = $fs.Length - [long]$Offset.Value
    if ($available -le 0) { return @() }
    if ($available -gt [int]::MaxValue) { throw '로그 증분 읽기 크기가 허용 범위를 넘었습니다.' }
    [void]$fs.Seek([long]$Offset.Value, [System.IO.SeekOrigin]::Begin)
    $bytes = New-Object byte[] ([int]$available)
    $read = 0
    while ($read -lt $bytes.Length) {
      $count = $fs.Read($bytes, $read, ($bytes.Length - $read))
      if ($count -le 0) { break }
      $read += $count
    }
    $lastLf = -1
    for ($i = $read - 1; $i -ge 0; $i--) {
      if ($bytes[$i] -eq 10) { $lastLf = $i; break }
    }
    if ($lastLf -lt 0) { return @() }
    $text = [System.Text.Encoding]::UTF8.GetString($bytes, 0, ($lastLf + 1))
    $Offset.Value = [long]$Offset.Value + $lastLf + 1
    if ($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF) { $text = $text.Substring(1) }
    return @($text -split "`r?`n" | Where-Object { $_ })
  } catch { return $null }
  finally {
    if ($fs) { $fs.Dispose() }
  }
}

function Remove-WorkerDoneMarkerTails {
  # 워커 줄 끝의 판별 표지 꼬리를 화면 표시용으로 지웁니다 (순수 - 구현 명세 ② 2.7 G3 · 구현 명세 ① 5절 B8 · 2026-10-08 사용자 결정 Q9 '새 표지 꼬리는
  # GUI 로그에서 숨김'). 부르는 곳 = 로그 줄 변환(Convert-WorkerLogLineForGui)과 타이머 코드 4 상태줄 사유 가공(지역 사본) 두 곳입니다. 판별
  # (Get-WorkerDoneMarkers)은 이 변환 전 원문($script:lastWorkerDoneReason)으로 하므로 지워도 재전달·보류·거점 퇴장 판별과 닿지 않고, 워커 파일 원본도 그대로입니다.
  # 지우는 꼬리 = 아래 7종 중 하나가 줄 끝에 있을 때만입니다(앞 공백 + 괄호 + 정확한 낱말(대소문자 구분) + 닫는 괄호 - 뒤 공백은 함께 지움). 뒤에 글자가 더
  # 붙은 꼴·앞 공백 없는 괄호·비슷한 낱말·문장 중간 인용은 그대로 두고, 줄 끝의 꼬리 하나만 지웁니다.
  #  ' (selection-overlay)' · ' (menu-overlay)' : 이어받기 시작의 선택 화면(상세 화면 포함)·ESC 메뉴 1회 정지 - 재전달 표지
  #  ' (locked)'                               : 시작 때 완료 기록을 읽지 못한 정지 - 재전달 표지
  #  ' (start-unknown)'                        : 이어받기 시작 화면을 확인하지 못한 정지 - 재전달 표지
  #  ' (ownFreshEntry)'                        : 받은 항목 없이 새 입장을 확인한 진행 줄(정지 아님)
  #  ' (release)'                              : 놓아줌 - 워커가 그 항목의 판이 끝났다고 정한 정지
  #  ' (cycle-done)'                           : 사냥터 · 던전 · 심층이 한 판을 끝낸 결과 화면에서 재화가 모자라 멈춤, 또는 그 결과 화면을 본 뒤 게임이 꺼지거나 창이 사라짐 - 커스텀이 아니면 그 판을 1회로 셈 (2026-12-25)
  # (문자열 가공뿐인 순수 함수라 실패 경로가 없습니다)
  param([AllowEmptyString()][string]$Text)
  $markerTails = @(' (selection-overlay)', ' (menu-overlay)', ' (locked)', ' (start-unknown)', ' (ownFreshEntry)', ' (release)', ' (cycle-done)')
  $tailPattern = '(?:' + (@($markerTails | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')\s*$'
  return ($Text -creplace $tailPattern, '')
}

function Convert-WorkerLogLineForGui {
  param(
    [AllowEmptyString()][string]$Line,
    [bool]$CustomActive
  )

  # 진단·세부 동작은 원본 워커 로그에 그대로 보존하고, 컨트롤 패널에는 사용자가 진행 상황을
  # 판단하는 데 필요한 요약과 경고만 표시합니다.
  if ($Line -match '\[설정\]|\[준비\]\s*게임 확인:\s*PID|^\[\d{4}-\d{2}-\d{2}\]\s*자동화 로그\s*\(시작') {
    return $null
  }
  # [진단] 줄은 전부 분석용 원문 덤프(캡처 경로/OCR 원문/목록행/탐색 궤적)라 화면에는
  # 소음입니다 (2026-08-15 사용자 피드백 2회 - 소멸 판정 한정에서 전체 숨김으로 확대).
  # 원본 로그 파일에는 그대로 남아 제보 분석 가치를 보존하고, 화면에는 [오류]/[경고]/[완료]
  # 요약이 그대로 남습니다. 시각 프리픽스 뒤 태그 위치에 앵커링해 다른 메시지 안에 인용된
  # '[진단]' 문자열은 숨기지 않습니다 (Codex 합의)
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[진단\]') { return $null }
  # 클릭 공통 함수의 '이번 클릭은 건너뜁니다' 안내도 화면에서는 숨깁니다 (2026-10-02 사용자 확정). 부른 쪽이 같은 순간에
  # 무엇을 건너뛰었는지 따로 적는 경우가 대부분이라 두 줄로 겹쳐 보였습니다(실로그 48건 중 34건 - 컷신 넘기기·탭 클릭·구매 팝업
  # 등). 혼자 나온 경우도 사용자가 직접 조작할 때만 생기고 대개 곧바로 다시 눌러 진행됩니다. 원본 로그 파일에는 그대로
  # 남깁니다(클릭이 왜 안 눌렸는지 분석용). 워커 원문 기준이라 아래 '○○ 조작 감지' 접두 변환(4·6차)보다 먼저 판정합니다.
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[안내\] 사용자 입력 감지\([^()]*\) - 이번 클릭은 건너뜁니다 \(조작이 끝나면 다음 감지에서 다시 시도\)\s*$') {
    return $null
  }
  # 게임이 다른 창에 가려졌을 때의 줄 가운데 넷도 화면에서는 숨깁니다 (2026-12-27 '다른 창이 게임을 가릴 때 기다리기'). 클릭 공통 함수의 건너뜀 안내 셋(가려짐 · 최소화 · 기다린 뒤
  # 첫 클릭)은 위 줄과 같은 까닭이고, 올려도 남는 작은 창을 두고 이어 간다는 줄은 사용자가 할 일이 없습니다. 기다리기의 시작 · 10분마다 · 끝, 올림, [경고] 줄은 그대로 보입니다
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[안내\] (?:다른 창(?:\(.+\))?이 게임을 가려|게임 창이 최소화되어 있어) 이번 클릭은 건너뜁니다 \(걷히면 다음 감지에서 다시 시도\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[안내\] 기다리기 전에 읽은 화면이라 이번 클릭은 건너뜁니다 \(화면을 새로 읽고 다시 시도\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[안내\] 작은 창(?:\(.+\))?이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다\s*$') { return $null }
  # 어비스 클리어 완료 기록(journal) 저장 성공 줄도 화면에서는 숨깁니다 (구현 명세 ① 2.10 W7 · 5절 B8 - 개발자 메모는 파일에만, 설계 R2 M9 와
  # 같은 원칙). 워커는 커스텀·비커스텀 모두 이 줄을 써서 모드와 무관하고, 같은 기록의 저장 실패 [경고] 줄은 사용자가 알아야 해서 그대로 보입니다.
  # 워커 문구와 정확히 같을 때만(시각 접두는 있어도 없어도) 숨깁니다 - 원본 로그 파일은 그대로입니다.
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[어비스\] 클리어 완료 기록 저장 \(결과 화면 도달\)\s*$') { return $null }
  # 어비스 이어받기·자기 항목 기록·파티원 계측의 개발자 메모 줄 7종도 화면에서는 숨깁니다 (구현 명세 ② 2.7 G3 · 설계 R2 M9 · v11 R4 3.7 · 명세 J10·E10 - 위 줄과 같은
  # 원칙). 위 줄처럼 시각 접두(있어도 없어도) 뒤의 태그부터 줄 끝까지 워커 문구와 같을 때만 숨기고, 숫자·화면 이름·사유 같은 값 자리만 넓게 받습니다(머리·끝 앵커).
  # 같은 기록의 실패 [경고] 줄 · 필드 확정 결과 줄('이어받기 시작: 던전 밖(HUD) 확인') · 입장 대기 시작 줄 · '이미 보낸 키' 줄은 그대로 보입니다. 원본 로그 파일은 그대로입니다.
  #  ① 던전을 나온 판의 열쇠 기록 닫기 성공(워커 Close-AbyssKeyEntryOnLeave)  ② own 던전 밖 시작의 받은 항목 닫기 성공(Close-AbyssOwnEntryBeforeEntry)
  #  ③ 이어받기 입장 대기의 입장 계측  ④ 이어받기 시작 직후 계측  ⑤ 파티원 입장 계측(워커는 -f 형식 문자열)  ⑥ 자기 항목 기록 성공(입장 직후 키 전)
  #  ⑦ 파티원 퇴장 절차의 계측(Invoke-AbyssMemberLeave · -f 형식 문자열 · 테스트 H13 - 구현 리뷰 2.7 조건 · 명세 B12 (가)): 값 자리는 숫자 셋만 받습니다 -
  #     표본 수(정수) · 첫 필드 모양 표본부터 초(Math.Round 한 자리 - 벽시계 차라 시계가 뒤로 맞춰지면 음수) · 필드 모양 확정 폭 초
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[어비스\] 던전을 나온 판의 기록을 닫았습니다 - 다음 시작은 새 판으로 들어갑니다 \([^()]*\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[어비스\] 시작 화면이 던전 밖이라 이어받던 판의 기록을 닫았습니다 - 새 판으로 들어갑니다 \(abandoned-pre-entry-start · [^()]*\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[어비스\] 입장 계측 - 던전 안 2연속 앞 로딩\(알 수 없음\) .* \(필드 확정 폭 [0-9.]+초 계측 - 판정에 쓰지 않음\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[어비스\] 이어받기 시작 계측 - 던전 안 2연속 앞 알 수 없음 .* \(판정에 쓰지 않음\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[파티원\] 입장 계측 - 던전 안 2연속 앞 로딩\(알 수 없음\) .* \(필드 모양 확정 폭 [0-9.]+초 계측 - 판정에 쓰지 않음\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[어비스\] 입장 기록 저장 \(입장 직후 키 전\)\s*$') { return $null }
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[파티원\] 필드 모양 [0-9]+표본 뒤 던전 안 표본\(퇴장 절차\) - 첫 필드 모양 표본부터 -?[0-9.]+초 \(필드 모양 확정 폭 [0-9.]+초 계측\)\s*$') { return $null }
  # 정상 워커 로그는 항상 시각(HH:mm:ss)으로 시작합니다. 숫자 단독 줄은 화면에서만 버립니다.
  # ※ 과거 이 줄의 주석은 원인을 '파일 교체 경계'로 적어 두었지만 **오진이었습니다**.
  #   진짜 원인은 타이머의 Read-NewLogLines 반환을 @() 로 감싸지 않아 새 줄이 1줄뿐인 틱에서
  #   문자열로 풀리고, $lines[0] 이 시각의 첫 자리 숫자만 넘어온 것이었습니다(2026-08-09 감사).
  #   호출부를 고쳤으므로 이 필터는 이제 방어용으로만 남습니다 - 원본 로그는 변경하지 않습니다.
  if ($Line -match '^\s*\d+\s*$') { return $null }

  # 정상 적용 성공은 시작 요약과 최종 검증 로그로 충분합니다. 실패/경고는 이 패턴에 걸리지 않아
  # 그대로 표시됩니다.
  # v2.1.6 태그 동적화: 심층 회차가 공용 흐름에서 [심층] 태그로 찍히게 되어(사용자 지적 -
  # 기존엔 [던전] 하드코딩), 이 생략/요약 필터도 두 태그를 함께 받습니다. 문구는 불변.
  if ($Line -match "\[(?:던전|심층)\]\s*'우연한 만남'\s*토글\s*(켬|켜짐 확인)" -or
      $Line -match '\[(?:던전|심층)\].*난이도.*(재?클릭|추가 클릭 생략)' -or
      $Line -match '\[(?:던전|심층)\]\s*(은동전\(소탕\)|마족공물\(소탕\)|더블 루팅)\s*=' -or
      $Line -match '\[(?:던전|심층)\]\s*입장하기 클릭') {
    return $null
  }

  # 클리어 과정의 세부 단계는 파일에 남기고 GUI에서는 성공 요약 두 줄로 통합합니다.
  $timePrefix = ''
  if ($Line -match '^(\d{2}:\d{2}:\d{2}\s+)') { $timePrefix = $Matches[1] }
  if ($Line -match '(\[(?:던전|심층)\])\s*(던전 클리어 - 화면 터치|클리어 화면을 이미 지나친 상태)') { return "${timePrefix}$($Matches[1]) 클리어 완료" }
  if ($Line -match '(\[(?:던전|심층)\])\s*결과 화면 확인') { return "${timePrefix}$($Matches[1]) 결과 화면 확인" }
  if ($Line -match '\[(?:던전|심층)\]\s*던전 클리어 화면 감지 대기 시작|\[(?:던전|심층)\]\s*클리어 문구\(화면을 터치\) 감지|\[(?:던전|심층)\]\s*결과 화면 감지 \(클리어 화면이 이미 지나감\)|\[(?:던전|심층)\]\s*결과 화면 대기') {
    return $null
  }

  if ($CustomActive -and
      ($Line -match '\[커스텀\]\s*완료 마커 기록' -or
       $Line -match '\[(?:던전|심층)\]\s*다시 하기 → 옵션 화면 복귀 - 회차 완료' -or
       $Line -match '\[커스텀\]\s*다음 층 화면 전환 확인 - 회차 완료' -or
       $Line -match '\[커스텀\].*완료 항목 마무리 복구\s*-' -or
       $Line -match '\[커스텀\]\s*마무리 목표 화면이')) {
    return $null
  }

  # 어비스 '다시 하기' 재입장(InsideHandoff) 완료 줄 끝의 판별 표지 ' [terminal=InsideHandoff nonce=<guid>]' 는 화면에서만 지웁니다
  # (2026-10-08 사용자 결정 Q9 - 새 표지·nonce 꼬리는 GUI 로그에서 숨김, 구현 명세 ① 2.4 · v11 R1 3.1). 판별은 이 변환 전 원문으로
  # 하므로(타이머 tail·공통 최종 수집이 [완료] 사유를 원문에서 갱신) 숨겨도 판별과 닿지 않고, 워커 파일 원본도 그대로입니다. 줄 끝에서만,
  # nonce 가 GUID 글자(16진수·하이픈)일 때만 지웁니다. 이 줄은 코드 0·11 이라 [완료] 원문을 쓰는 코드 4 상태줄로는 가지 않습니다.
  $Line = $Line -replace ' \[terminal=InsideHandoff nonce=[0-9A-Fa-f-]+\]\s*$', ''
  # 이어받기 정지·진행 줄 끝의 판별 표지 꼬리(' (selection-overlay)' 등 7종 - Remove-WorkerDoneMarkerTails)도 화면에서만 지웁니다 (구현 명세 ② 2.7 G3).
  # 위 꼬리처럼 판별은 이 변환 전 원문으로 합니다. 정지 표지는 코드 4 상태줄 사유에도 남으므로 같은 함수를 타이머의 코드 4 사유 가공도 부릅니다
  $Line = Remove-WorkerDoneMarkerTails -Text $Line
  # 좌표·판독 근거 같은 진단 꼬리는 파일에만 남기고 화면에서는 지웁니다 (2026-08-11 사용자
  # 요청 - "(Y=575, 근거 text)"·"(링크 탐색 530,390)" 은 쓰는 사람에게 의미가 없음).
  # 진단 키워드로 시작하는 **줄 끝 괄호 덩어리만** 지우므로 오류 사유 등 사용자에게 필요한
  # 괄호 문구는 그대로 남습니다. 워커 파일 원본은 무변경 - 제보 원격 진단은 무손실.
  # 'HUD 가려짐' = 공지 게시판을 어느 블록에서 닫았는지 가리는 표지입니다 (복귀 연장 U-R-8 - 2026-10-08 결정 Q9 대로 파일에만)
  $Line = $Line -replace ' \((?:Y=|링크 탐색 |판독: |표본: |글자 탐색 |아이콘 탐색 |화면좌표 |HUD 가려짐)[^\r\n]*\)\s*$', ''
  # 클릭 지점의 '기준좌표 (x,y)' 꼬리도 같은 진단 꼬리입니다 (2026-10-02 사용자 요청 - "[어비스] 나가기 클릭
  # - 글자 탐색 기준좌표 (491,662)" 의 좌표는 쓰는 사람에게 의미가 없음). 위 규칙은 괄호로 '시작하는' 꼬리만
  # 지워 이 모양이 그대로 보이고 있었습니다. 워커가 찍는 모양은 두 가지뿐입니다 (워커 8곳 - 소스 전수는
  # tests\test_log_tail_offset.ps1 이 고정):
  #  ① 줄 끝 ' - 글자 탐색 기준좌표 (x,y)' / ' - 기준좌표 (x,y)' (어비스·파티원 나가기, 퇴장 절차의 패널 다시 펼침, 어비스 '다시 하기'·'다른 던전 가기' 클릭,
  #     파티장의 권장 인원 팝업 '도전하기'·준비 패널 '준비 취소' 클릭)
  #     → 꼬리째 지웁니다
  #  ② 줄 끝 괄호 안의 ', 기준좌표 (x,y)' ('입장 대기 중' 다시 펼침의 '(1/2, 기준좌표 (x,y))')
  #     → 좌표만 지우고 횟수 괄호는 남깁니다 → '(1/2)'
  # 좌표는 게임 창 안에서 찾은 글자의 기준 좌표라 항상 0 이상 정수입니다.
  $Line = $Line -replace ' - (?:글자 탐색 )?기준좌표 \(\d+,\d+\)\s*$', ''
  $Line = $Line -replace ', 기준좌표 \(\d+,\d+\)(?=\)\s*$)', ''
  # 같은 날 2차 정리 (사용자 확정) - 화면에 남던 좌표와 개발자용 메모를 지웁니다. 워커 원문은 그대로입니다.
  #  ① 알 수 없는 화면의 닫기(X) 후보 좌표: '닫기(X) 후보(1229,67) 클릭 시도 (15/20)' → '닫기(X) 클릭 시도 (15/20)'
  #     (복귀 중 클릭·건너뜀 2종도 같은 모양. 후보는 기준 좌표 3곳 고정이라 0 이상 정수)
  $Line = $Line -replace ' 닫기\(X\) 후보\(\d+,\d+\)', ' 닫기(X)'
  #  ② 줄 끝 '(호출부가 오류 처리, 표본: …)' / '(호출부가 오류 처리)' - 다음 단계가 처리한다는 개발자용 메모와 판독 표본
  $Line = $Line -replace ' \(호출부가 오류 처리(?:, 표본: [^\r\n]*)?\)\s*$', ''
  #  ③ 커서 대피 실패: 좌표와 끝의 '(연속 실패 중에는 이 경고를 반복하지 않습니다)' 를 지웁니다 (회복은 '[안내] 커서 대피가
  #     정상으로 돌아왔습니다' 로 따로 보임). '(목표 …' 는 냥코인 줄에도, 반복 안내 문구는 전면화 경고에도 있어 커서 대피 줄
  #     안에서만 적용합니다. 같은 종류인 클릭 보류·목록 스크롤 줄의 좌표도 지웁니다. 이 좌표들은 화면 좌표라 보조
  #     모니터에서는 음수일 수 있습니다 (같은 좌표계인 창 위치는 실로그에서 '@(-7,10)' 관측).
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[경고\] 커서 대피 실패: ') {
    $Line = $Line -replace '이동 전 자리\(-?\d+,-?\d+\)에', '이동 전 자리에'
    $Line = $Line -replace 'SetCursorPos 실패 \(목표 -?\d+,-?\d+\)', 'SetCursorPos 실패'
    $Line = $Line -replace ' \(연속 실패 중에는 이 경고를 반복하지 않습니다\)\s*$', ''
  }
  $Line = $Line -replace '연속 실패해 목표\(-?\d+,-?\d+\) 클릭을', '연속 실패해 목표 클릭을'
  $Line = $Line -replace '커서를 시작 지점\(-?\d+,-?\d+\)으로', '커서를 시작 지점으로'
  #  ④ 게임 창 정보의 화면 위치: '1272x717@(645,7), 클라이언트 …' → '1272x717, 클라이언트 …'
  $Line = $Line -replace '(\[준비\] 게임 창 정보: \d+x\d+)@\(-?\d+,-?\d+\)', '$1'
  #  ⑤ 게임 창 정렬: 크기가 바뀌었으면 '크기 조정: 1243x702 -> 1272x717', 크기가 같으면(위치만) '위치 조정: 1272x717'.
  #     위치만 지우면 '1272x717 -> 1272x717' 로 아무 일 없던 것처럼 읽혀서 크기/위치로 나눠 다시 씁니다 (실로그 8건 중 4건이 위치만).
  if ($Line -match '^(?<head>.*?)\[준비\] 게임 창 정렬\([^)]*\): (?<w1>\d+)x(?<h1>\d+)@\(-?\d+,-?\d+\) -> (?<w2>\d+)x(?<h2>\d+)@\(-?\d+,-?\d+\)\s*$') {
    if ($Matches['w1'] -eq $Matches['w2'] -and $Matches['h1'] -eq $Matches['h2']) {
      $Line = '{0}[준비] 게임 창 위치 조정: {1}x{2}' -f $Matches['head'], $Matches['w2'], $Matches['h2']
    } else {
      $Line = '{0}[준비] 게임 창 크기 조정: {1}x{2} -> {3}x{4}' -f $Matches['head'], $Matches['w1'], $Matches['h1'], $Matches['w2'], $Matches['h2']
    }
  }
  # 같은 날 3차 정리 (사용자 확정) - 좌표는 아니지만 사용자가 화면에 필요 없다고 정한 안내 꼬리입니다. 워커 원문은 그대로
  # 둡니다 (tools 의 CLI 관측 대조 도구가 '클리어 문구(화면을 터치) 감지' 원문을 매칭함).
  #  ⑥ 어비스 파티 입장 안내 '(모이면 / 끝나면 / 전원 준비되면 자동 입장)' - 알려진 앞말 세 가지만, 줄 끝에서만 지웁니다
  $Line = $Line -replace ' \((?:끝나면|모이면|전원 준비되면) 자동 입장\)\s*$', ''
  #  ⑦ 시작 스윕의 구매 팝업 안내: '닫기 클릭 (입장 대기 중)' → '닫기 클릭',
  #     '(입장 대기 중, 다음 감지에서 재시도)' → '(다음 감지에서 재시도)' (전투 중 같은 안내와 같은 모양으로)
  if ($Line -match '^\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[안내\] 구매 팝업 감지 - ') {
    $Line = $Line -replace ' \(입장 대기 중\)\s*$', ''
    $Line = $Line -replace ' \(입장 대기 중, 다음 감지에서 재시도\)\s*$', ' (다음 감지에서 재시도)'
  }
  #  ⑧ '[어비스] 클리어 문구(화면을 터치) 감지' → '[어비스] 클리어 문구 감지' ([던전]·[심층] 줄은 위에서 이미 숨김)
  $Line = $Line -replace '^(?<head>\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[[^\]]+\] )클리어 문구\(화면을 터치\) 감지\s*$', '${head}클리어 문구 감지'
  # 4차 정리 (사용자 확정) - 사용자 조작 양보 안내 '사용자 입력 감지(마우스 이동|키/버튼 입력) - …' → '○○ 조작 감지 - …'.
  # 기다리는 작업 이름('조작이 끝날 때까지 ○○를 멈추고 기다립니다' 의 ○○)은 파일에만 남기고(자기 입력 오인 양보 분석에 씀),
  # 기다림 안내 2종('○○를 멈추고 기다립니다'·'자동화를 잠시 양보합니다')은 '조작이 끝날 때까지 멈추고 기다립니다' 로 통일합니다.
  # '사용자 조작 종료 - …' 줄은 그대로. 안쪽 -match 가 $Matches 를 덮어쓰므로 head·kind·rest 를 먼저 받습니다.
  # 6차 (2026-10-06 사용자 확정) - 4차에서 지웠던 입력 종류를 접두로 되살립니다: '마우스 이동' → '마우스 조작 감지',
  # '키/버튼 입력' → '키보드·버튼 조작 감지', 그 밖(빈 값 등)은 '사용자 조작 감지'. 종류는 워커의 추정입니다 - Windows 는
  # 마지막 입력 시각만 알려 줘서 커서가 움직였으면 '마우스 이동', 아니면 '키/버튼 입력'이고, 후자에는 키보드 말고도 제자리
  # 클릭·휠·다른 장치 버튼(10-05 타 PC 마이크 HID 실측)이 들어갑니다. 그래서 '키보드'로 단정하지 않고, 종류는 기다림이 아니라
  # 감지 쪽에 붙입니다(기다리는 건 모든 조작이 끝날 때까지). 워커 문자열과 정확히 같을 때만 바꾸고 모르는 값은 '사용자'로
  # 둡니다 - 워커의 종류 문자열 전수는 tests\test_log_tail_offset.ps1 이 고정합니다.
  if ($Line -match '^(?<head>\s*(?:\d{2}:\d{2}:\d{2}\s+)?\[안내\] )사용자 입력 감지\((?<kind>[^()]*)\) - (?<rest>.*)$') {
    $yieldHead = $Matches['head']
    $yieldKind = $Matches['kind']
    $yieldRest = $Matches['rest']
    if ($yieldRest -match '^조작이 끝날 때까지 .+ 멈추고 기다립니다\s*$' -or $yieldRest -match '^조작이 끝날 때까지 자동화를 잠시 양보합니다\s*$') {
      $yieldRest = '조작이 끝날 때까지 멈추고 기다립니다'
    }
    $yieldWho = '사용자'
    if ($yieldKind -ceq '마우스 이동') { $yieldWho = '마우스' }
    elseif ($yieldKind -ceq '키/버튼 입력') { $yieldWho = '키보드·버튼' }
    $Line = '{0}{1} 조작 감지 - {2}' -f $yieldHead, $yieldWho, $yieldRest
  }

  return $Line
}

function Invoke-ExitLogFinalCollect {
  # 워커 종료 처리의 공통 최종 수집 (구현 명세 ① 2.4 · 설계 v10 6.1 '종료 처리 순서' · v11 R1 3.1). 타이머가 종료 코드를 확정한
  # 직후·코드별 갈래 앞에서 모든 종료 코드에 한 번 부릅니다. 워커는 마지막 [완료] 줄을 종료 직전에 쓰므로, 그 줄이 같은 틱의 통상
  # tail 과 HasExited 판정 사이에 쓰이면 통상 tail 은 그 줄을 못 봅니다 - 그래서 종료를 확인한 뒤 두 로그의 남은 줄을 마저 읽습니다.
  # 예전에는 같은 수집이 코드 10(거점 퇴장 판별)·코드 4(상태줄 사유) 갈래에 사본으로 따로 있었고, 코드 0·11·1·2·3 은 워커의 마지막
  # 줄이 창에 뜨지 않았습니다(시간 지정 v2 R17). 코드 1·2·3 은 사유를 읽지 않아 화면 표시만 늘고 동작은 그대로입니다.
  # 계약 (설계 v10 R7-P2-1):
  #  - 두 출처(기본 로그·복구 로그)를 따로 읽고, 읽기 실패(Read-NewLogLines 의 catch 가 돌려준 $null 원소)는 그 출처마다 [경고] 1줄로
  #    알린 뒤 그 출처만 건너뜁니다. 한 출처의 실패로 다른 출처를 건너뛰지 않습니다. 파일 없음·새 줄 없음은 빈 배열이라 실패가
  #    아닙니다(복구 로그는 워커가 기본 로그를 못 쓸 때만 생겨 평소에는 파일이 없습니다).
  #  - 통상 tail 이 이미 잡은 사유($script:lastWorkerDoneReason)는 지우지 않습니다 - 새로 읽은 [완료] 줄이 있을 때만 덮습니다.
  #  - [완료] 사유는 화면 표시 변환 전 원문으로 갱신합니다 - 판별 표지(InsideHandoff 꼬리 등)는 Convert-WorkerLogLineForGui 가 화면에서만
  #    숨깁니다.
  #  - 읽은 결과는 반드시 배열로 감쌉니다(새 줄이 1줄이면 문자열로 풀림 - 2026-08-09 감사, test_log_tail_offset 이 호출 수를 셈).
  # 함수로 둔 이유: 타이머 스크립트블록은 이름으로 추출할 수 없어 회귀 ⑯(test_abyss_handoff_gui)가 이 동작을 직접 돌리고, 호출 자리는
  # T4-e 1b(test_time_until_mode)가 지킵니다. 반환값 없음. 읽기는 출처별 호출 두 번, 줄 처리는 아래 반복문 하나가 기본 → 복구 순서로
  # 합니다 - 출처마다 경고 또는 그 출처의 줄이 그 순서로 찍힙니다.
  $workerLogRead = @(Read-NewLogLines -Path $workerLog -Offset ([ref]$script:logOffset))
  $recoveryLogRead = @(Read-NewLogLines -Path $workerRecoveryLog -Offset ([ref]$script:recoveryLogOffset))
  $sourceReads = @(
    @{ Name = '워커 로그'; Lines = $workerLogRead },
    @{ Name = '복구 로그'; Lines = $recoveryLogRead }
  )
  foreach ($sourceRead in $sourceReads) {
    if (@($sourceRead.Lines) -contains $null) {
      Add-GuiLog ('[경고] 종료 로그 최종 수집 실패({0}) - 정지 사유를 놓쳤을 수 있습니다' -f $sourceRead.Name)
      continue
    }
    foreach ($collectedLine in $sourceRead.Lines) {
      if ($collectedLine -match '\[완료\]\s*(.+)') { $script:lastWorkerDoneReason = $Matches[1].Trim() }
      $displayLine = Convert-WorkerLogLineForGui -Line $collectedLine -CustomActive $script:customActive
      if ($null -ne $displayLine) { Add-ColoredLogLine ('  ' + $displayLine) }
    }
  }
}

# ============================================================
#  사용 승인(화이트리스트) + 구버전 정리 (2026-07-27, 설계 합의)
#  - 승인: 비공개 구글 시트 명단(Apps Script /exec)이 활성 기기 코드만 텍스트로 응답.
#    검사는 GUI 시작·새 자동화 시작 시만, 실행 중 자동화는 어떤 전이에도 중단하지 않음.
#    조회 실패(전송/형식)는 캐시 유예 7일, 유효 명단에서 명시적 부재만 즉시 차단.
#  - 정리: 신규 버전 최초 실행 1회, SHA-256이 공식 '이전 릴리스' 해시와 정확히 일치하는
#    파일만 완전 삭제. 이 승인제는 평문 스크립트 구조상 보안 경계가 아니라
#    '지인 관리용 소프트 게이트'입니다 (결심한 사용자는 우회 가능 - 이슈 문서 참고).
# ============================================================
$whitelistUrl = 'https://script.google.com/macros/s/AKfycbwHLZtR0EPApTIkU-IQUc2Jc7mMPCySPWs1caqKqLPm1tN9Q6IhC_JmAeb_OygNNZZkkQ/exec'
$approvalGraceDays = 7
$script:cleanupLogLines = @()        # 폼 생성 전 정리 결과를 모아 두었다가 시작 로그로 출력

function Get-DeviceCode {
  param([string]$MachineGuid)
  # PC 식별 코드: 앱 전용 프리픽스 + 정규화된 MachineGuid 의 SHA-256 (소문자 hex 64자).
  # 원본 MachineGuid 는 화면·로그·네트워크에 노출하지 않고, 빈 값은 해시하지 않습니다
  # (빈 문자열 해시가 '유효한 코드'가 되어 차단을 우회하는 것을 방지 - 실패 폐쇄).
  $normalized = ([string]$MachineGuid).Trim().Trim('{', '}').ToLowerInvariant()
  if ($normalized -eq '') { return '' }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $hashBytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes('HoneyNogi:device:v1:' + $normalized))
    return (($hashBytes | ForEach-Object { $_.ToString('x2') }) -join '')
  } finally {
    $sha.Dispose()
  }
}

function Get-LocalDeviceCode {
  # 이 PC(윈도우 설치)의 식별 코드. 레지스트리 읽기 실패는 빈 코드 = 차단측으로 처리합니다.
  $machineGuid = ''
  try {
    $machineGuid = [string](Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name 'MachineGuid' -ErrorAction Stop).MachineGuid
  } catch { }
  return (Get-DeviceCode -MachineGuid $machineGuid)
}

function Test-WhitelistResponse {
  param([string]$Text)
  # 명단 응답 엄격 검증: 형식이 조금이라도 어긋나면 전체를 '조회 실패'로 취급합니다
  # (구글 점검/로그인 페이지가 200으로 와도 철회로 오인하지 않음 - 유예 로직과 맞물림).
  # 허용: 선두 BOM, CRLF/LF, 끝의 빈 줄. 불허: 중간 빈 줄, COUNT 불일치, 중복, 형식 오류.
  $invalid = @{ Valid = $false; Codes = @() }
  $raw = [string]$Text
  if ($raw.Length -eq 0 -or $raw.Length -gt 65536) { return $invalid }
  $raw = $raw.TrimStart([char]0xFEFF)
  $lines = New-Object System.Collections.Generic.List[string]
  foreach ($line in ($raw -split "`n")) { $lines.Add($line.TrimEnd("`r").Trim()) }
  while ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -eq '') { $lines.RemoveAt($lines.Count - 1) }
  if ($lines.Count -lt 2 -or $lines.Count -gt 1002) { return $invalid }
  if ($lines[0] -ne 'HONEYNOGI-WL-V1') { return $invalid }
  if ($lines[1] -notmatch '^COUNT=([0-9]{1,4})$') { return $invalid }   # \d 는 유니코드 숫자까지 허용해 [int] 변환 예외 가능 (리뷰 #7)
  $expectedCount = [int]$Matches[1]
  $codeLines = @($lines | Select-Object -Skip 2)
  if ($codeLines.Count -ne $expectedCount) { return $invalid }
  $seenCodes = @{}
  foreach ($code in $codeLines) {
    # -cnotmatch: PS 기본 -notmatch 는 대소문자 무시라 대문자 응답이 통과함 (진리표로 검출)
    if ($code -cnotmatch '^[0-9a-f]{64}$') { return $invalid }
    if ($seenCodes.ContainsKey($code)) { return $invalid }
    $seenCodes[$code] = $true
  }
  return @{ Valid = $true; Codes = @($codeLines) }
}

function Get-ApprovalDecision {
  param(
    [bool]$FetchOk,          # 전송 성공 + 응답 전체 검증 성공일 때만 $true
    $Codes,
    [string]$DeviceCode,
    [string]$CacheApprovedAtUtc,
    [string]$CacheDeviceCode,
    [datetime]$NowUtc,
    [int]$GraceDays = 7
  )
  # 승인 판정 (순수부 - 진리표 테스트 대상):
  #   approved-live  = 유효 명단에 내 코드 있음 (캐시 갱신 신호)
  #   denied         = 유효 명단에 내 코드 없음 = 철회/미승인 확정 (캐시 삭제 신호, 유예 없음)
  #   approved-grace = 조회 실패 + 7일 내 승인 캐시 (무인 운용 보호)
  #   no-cache       = 조회 실패 + 캐시 없음/만료/기기 불일치/미래 시각 (차단측)
  if ([string]$DeviceCode -eq '') { return 'no-cache' }   # 기기 코드 산출 불가 = 차단측
  if ($FetchOk) {
    if (@($Codes) -contains $DeviceCode) { return 'approved-live' }
    return 'denied'
  }
  if ([string]$CacheDeviceCode -ne $DeviceCode) { return 'no-cache' }
  $approvedAt = [datetime]::MinValue
  $parsedOk = [datetime]::TryParseExact([string]$CacheApprovedAtUtc, "yyyy-MM-dd'T'HH:mm:ss'Z'",
    [System.Globalization.CultureInfo]::InvariantCulture,
    ([System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal),
    [ref]$approvedAt)
  if (-not $parsedOk) { return 'no-cache' }
  $elapsed = $NowUtc - $approvedAt
  if ($elapsed.TotalSeconds -lt 0) { return 'no-cache' }          # 미래 시각 캐시 무효
  if ($elapsed.TotalDays -gt $GraceDays) { return 'no-cache' }    # 유예 만료
  return 'approved-grace'
}

function Get-CleanupPlan {
  param([string]$DoneVersion, [bool]$Pending, [string]$CurrentVersion)
  # 구버전 정리 단계 판정 (순수부): full = 신규 버전 최초 실행(팝업+프로세스+파일),
  # files-only = 같은 버전에서 남은 파일만 무팝업 재시도, skip = 아무것도 안 함.
  # doneVersion 이 현재보다 높으면(다운그레이드 실행) 과잉 정리를 막기 위해 skip 입니다.
  $doneVersionParsed = $null
  if (-not [System.Version]::TryParse([string]$DoneVersion, [ref]$doneVersionParsed)) { return 'full' }
  if ($doneVersionParsed -lt [System.Version]$CurrentVersion) { return 'full' }
  if ($doneVersionParsed -gt [System.Version]$CurrentVersion) { return 'skip' }   # 다운그레이드 실행 - 아무것도 안 함
  if ($Pending) { return 'files-only' }
  return 'skip'
}

function Test-OldGuiTitle {
  param([string]$Title, [string]$CurrentVersion)
  # 실행 중 구버전 GUI 판정 1축: 창 제목 엄격 일치 + 버전 파싱 성공 + 현재보다 낮음.
  # 정규식만으로는 '1..2' 같은 값이 통과할 수 있어 [System.Version] 파싱을 이중으로 요구합니다.
  if ([string]$Title -notmatch '^꿀비노기 컨트롤 패널 v(\d+(?:\.\d+){1,3})$') { return $false }
  $titleVersion = $null
  if (-not [System.Version]::TryParse($Matches[1], [ref]$titleVersion)) { return $false }
  return ($titleVersion -lt [System.Version]$CurrentVersion)
}

function Select-OldGuiProcesses {
  param($Snapshots, [string]$CurrentVersion, [string]$GuiScriptPath)
  # 종료 대상 구버전 GUI 선정 (순수부). 제목과 명령줄 이중 확인 - 명령줄은 '우리 사용자의
  # 추출 경로 전체'와 대조합니다 (다른 윈도우 사용자 세션의 HoneyNogi 는 프로필 경로가 달라
  # 제외됨 - 교차 리뷰 #1). 제목이 비어 있거나(식별 불가) 명령줄이 다르면 '보존'합니다
  # (과잉 종료 방향으로는 실패하지 않음).
  $selected = @()
  foreach ($snapshot in @($Snapshots)) {
    if (-not $snapshot) { continue }
    if ([int]$snapshot.Id -eq $PID) { continue }
    if (-not (Test-OldGuiTitle -Title ([string]$snapshot.Title) -CurrentVersion $CurrentVersion)) { continue }
    # 임베디드 호스트 GUI(HoneyNogi.exe --embedded-host)는 명령줄에 gui.ps1 경로가 없습니다
    # (v2.1.4). 식별은 엄격 제목(버전 파싱 + 현재보다 낮음) + '--embedded-host' 플래그의
    # 이중 확인 - 제목이 위조 수준으로 일치하지 않는 한 다른 앱을 잡을 수 없습니다.
    $snapshotCmd = [string]$snapshot.CommandLine
    if ($snapshotCmd.IndexOf('--embedded-host', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
      if ([string]$GuiScriptPath -eq '') { continue }
      if ($snapshotCmd.IndexOf([string]$GuiScriptPath, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
    }
    $selected += , $snapshot
  }
  return $selected
}

function Test-ReleaseManifest {
  param($Manifest)
  # 공식 릴리스 해시 대장 사전 검증 (순수부): 항목 없음/버전 파싱 실패/해시 형식 오류/
  # 버전·해시 중복이 하나라도 있으면 전체 무효 = 그 실행에서는 한 건도 삭제하지 않습니다.
  if (-not $Manifest) { return $false }
  if (-not $Manifest.PSObject.Properties['releases']) { return $false }
  $entries = @($Manifest.releases)
  if ($entries.Count -eq 0) { return $false }
  $seenVersions = @{}
  $seenHashes = @{}
  foreach ($entry in $entries) {
    if (-not $entry) { return $false }
    $entryVersion = $null
    if (-not $entry.PSObject.Properties['version']) { return $false }
    if (-not [System.Version]::TryParse([string]$entry.version, [ref]$entryVersion)) { return $false }
    $entryHash = ''
    if ($entry.PSObject.Properties['sha256']) { $entryHash = ([string]$entry.sha256).Trim().ToLowerInvariant() }
    if ($entryHash -notmatch '^[0-9a-f]{64}$') { return $false }
    if ($seenVersions.ContainsKey($entryVersion.ToString())) { return $false }
    if ($seenHashes.ContainsKey($entryHash)) { return $false }
    $seenVersions[$entryVersion.ToString()] = $true
    $seenHashes[$entryHash] = $true
  }
  return $true
}

function Select-OldZipTargets {
  param($ZipInfos, $Manifest, [string]$CurrentVersion)
  # 구버전 zip 삭제 대상 선정 (순수부). zip 자체 해시는 압축 시점마다 달라 쓸 수 없으므로
  # '내용물'로 판정합니다: 모든 엔트리가 HoneyNogi*.exe 이름이고 그 해시가 전부 대장의
  # '이전 릴리스'와 일치할 때만 (사용자 파일이 섞인 zip, 빈 zip, 미지 해시는 보존).
  # ZipInfo = @{ Path; Entries = @(@{ Name(잎 이름); Hash }) }
  if (-not (Test-ReleaseManifest -Manifest $Manifest)) { return @() }
  $currentVersionParsed = [System.Version]$CurrentVersion
  $hashToVersion = @{}
  foreach ($entry in @($Manifest.releases)) {
    $hashToVersion[([string]$entry.sha256).Trim().ToLowerInvariant()] = [System.Version][string]$entry.version
  }
  $targets = @()
  foreach ($zipInfo in @($ZipInfos)) {
    if (-not $zipInfo) { continue }
    $zipEntries = @($zipInfo.Entries)
    if ($zipEntries.Count -eq 0) { continue }
    $allOldOfficial = $true
    foreach ($zipEntry in $zipEntries) {
      if (([string]$zipEntry.Name) -notlike 'HoneyNogi*.exe') { $allOldOfficial = $false; break }
      $entryHash = ([string]$zipEntry.Hash).Trim().ToLowerInvariant()
      if (-not $hashToVersion.ContainsKey($entryHash)) { $allOldOfficial = $false; break }
      if ($hashToVersion[$entryHash] -ge $currentVersionParsed) { $allOldOfficial = $false; break }
    }
    if ($allOldOfficial) { $targets += , $zipInfo }
  }
  return $targets
}

function Select-OldExeTargets {
  param($Candidates, $Manifest, [string]$CurrentVersion)
  # 삭제 대상 선정 (순수부): SHA-256 이 대장의 '이전 릴리스' 해시와 정확히 일치할 때만.
  # 대장에 없는 해시(자작/새 버전 사본/미보관 구버전)와 현재 이상 버전은 무조건 보존합니다.
  if (-not (Test-ReleaseManifest -Manifest $Manifest)) { return @() }
  $currentVersionParsed = [System.Version]$CurrentVersion
  $hashToVersion = @{}
  foreach ($entry in @($Manifest.releases)) {
    $hashToVersion[([string]$entry.sha256).Trim().ToLowerInvariant()] = [System.Version][string]$entry.version
  }
  $targets = @()
  foreach ($candidate in @($Candidates)) {
    if (-not $candidate) { continue }
    $candidateHash = ([string]$candidate.Hash).Trim().ToLowerInvariant()
    if (-not $hashToVersion.ContainsKey($candidateHash)) { continue }
    if ($hashToVersion[$candidateHash] -ge $currentVersionParsed) { continue }
    $targets += , $candidate
  }
  return $targets
}

# ----- 승인 상태 캐시 (config.approval) -----
function Get-ConfigApprovalCache {
  $cache = @{ At = ''; Code = '' }
  try {
    $cacheConfig = Read-Config
    if ($cacheConfig -and $cacheConfig.PSObject.Properties['approval'] -and $cacheConfig.approval) {
      if ($cacheConfig.approval.PSObject.Properties['lastApprovedAtUtc']) { $cache.At = [string]$cacheConfig.approval.lastApprovedAtUtc }
      if ($cacheConfig.approval.PSObject.Properties['deviceCode']) { $cache.Code = [string]$cacheConfig.approval.deviceCode }
    }
  } catch { }
  return $cache
}

function Set-ApprovalCache {
  # 승인 확인 성공 시각 기록 (유예 7일의 기준). fresh read 후 해당 키만 병합해 저장합니다.
  try {
    $cacheConfig = Read-Config
    if (-not $cacheConfig) { return }
    $cacheNode = [pscustomobject]@{
      lastApprovedAtUtc = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")
      deviceCode        = $script:deviceCode
    }
    if ($cacheConfig.PSObject.Properties['approval']) { $cacheConfig.approval = $cacheNode }
    else { $cacheConfig | Add-Member -NotePropertyName 'approval' -NotePropertyValue $cacheNode }
    Save-Config $cacheConfig
  } catch { }
}

function Clear-ApprovalCache {
  # 유효 명단에서 명시적 부재(철회) 확인 시 호출 - 이후 조회 실패가 유예로 살아나는 구멍을 막습니다.
  # 저장 실패는 경고로 남깁니다 (재시작+오프라인 조합에서 과거 캐시가 유예로 통과할 수 있는
  # 잔여 위험 - config 원자 저장이라 극히 드묾, 이슈 문서에 한계 명시. 리뷰 #4)
  try {
    $cacheConfig = Read-Config
    if (-not $cacheConfig -or -not $cacheConfig.PSObject.Properties['approval']) { return }
    $cacheConfig.approval = $null
    Save-Config $cacheConfig
  } catch {
    try { Add-GuiLog ('[경고] 승인 캐시 삭제 실패: {0}' -f $_.Exception.Message) } catch { }
  }
}

function Test-ApprovalAllowsStart {
  return ([string]$script:approvalState -like 'approved*')
}

# ----- 구버전 정리: 탐색/삭제 -----
function Read-ReleaseManifest {
  # 런처가 추출한 공식 릴리스 해시 대장. 없거나 손상이면 null = 파일 삭제 0건 (안전측).
  $manifestPath = Join-Path $scriptRoot 'release_hashes.json'
  if (-not (Test-Path -LiteralPath $manifestPath)) { return $null }
  try { return (Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { return $null }
}

function Get-OwnExePath {
  # 런처가 기록한 자기 exe 경로 (관리자 승격을 거쳐도 파일이라 유실되지 않음).
  try {
    $recordPath = Join-Path $scriptRoot 'exe_path.txt'
    if (Test-Path -LiteralPath $recordPath) {
      $recorded = (Get-Content -LiteralPath $recordPath -Raw -Encoding UTF8 -ErrorAction Stop).Trim()
      if ($recorded -and (Test-Path -LiteralPath $recorded)) { return $recorded }
    }
  } catch { }
  return ''
}

function Get-DownloadsFolderPath {
  # Downloads 는 환경변수 조합이 아니라 셸 등록 경로로 구합니다 (사용자 이동/리디렉션 반영).
  try {
    $shellFolders = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop
    $downloadsRaw = [string]$shellFolders.'{374DE290-123F-4565-9164-39C4925E467B}'
    if ($downloadsRaw) { return [Environment]::ExpandEnvironmentVariables($downloadsRaw) }
  } catch { }
  return (Join-Path $env:USERPROFILE 'Downloads')
}

function Get-OldExeSearchRoots {
  # 탐색 범위 (사용자 확정): 자기 exe 폴더(직속만) + Downloads + 바탕화면 + 문서(하위 포함).
  # exe 폴더는 깊이 0 - 구버전은 새 exe '옆'에 놓이는 게 일반적이고, 하위까지 훑으면
  # 개발 PC 의 버전 보관 폴더(version\v1.0.7 등)처럼 '일부러 보관한' 하위 사본을 지우는
  # 사고가 남 (2026-07-27 실제 발견). 반환: @(@{ Path; MaxDepth })
  $rawRoots = New-Object System.Collections.Generic.List[object]
  $ownExe = Get-OwnExePath
  if ($ownExe) { $rawRoots.Add(@{ Path = (Split-Path -Parent $ownExe); MaxDepth = 0 }) }
  $rawRoots.Add(@{ Path = (Get-DownloadsFolderPath); MaxDepth = 5 })
  foreach ($specialFolder in @([System.Environment+SpecialFolder]::Desktop, [System.Environment+SpecialFolder]::MyDocuments)) {
    try { $rawRoots.Add(@{ Path = [Environment]::GetFolderPath($specialFolder); MaxDepth = 5 }) } catch { }
  }
  $depthByKey = @{}
  $pathByKey = @{}
  foreach ($rawRoot in $rawRoots) {
    if (-not $rawRoot -or -not $rawRoot.Path) { continue }
    $fullRoot = ''
    try { $fullRoot = [System.IO.Path]::GetFullPath([string]$rawRoot.Path).TrimEnd('\') } catch { continue }
    if ($fullRoot -eq '') { continue }
    if (-not [System.IO.Directory]::Exists($fullRoot)) { continue }
    $rootKey = $fullRoot.ToLowerInvariant()
    # 같은 경로가 두 규칙으로 들어오면(예: exe 가 Downloads 에 있음) 더 깊은 쪽을 채택
    if ($depthByKey.ContainsKey($rootKey) -and [int]$depthByKey[$rootKey] -ge [int]$rawRoot.MaxDepth) { continue }
    $depthByKey[$rootKey] = [int]$rawRoot.MaxDepth
    $pathByKey[$rootKey] = $fullRoot
  }
  $roots = @()
  foreach ($rootKey in $pathByKey.Keys) {
    $roots += , @{ Path = $pathByKey[$rootKey]; MaxDepth = [int]$depthByKey[$rootKey] }
  }
  return $roots
}

function Find-OldExeCandidates {
  # 2단계 평가의 1단계: 후보 파일(exe·zip) '전체 수집'만 하고 아무것도 삭제하지 않습니다.
  # 가드: 루트별 깊이(exe 폴더 0, 나머지 5), 방문 폴더 5000개, 전체 20초, reparse 폴더 제외,
  #       OFFLINE/REPARSE/RECALL_* 속성 파일 제외(OneDrive 자리표시자 강제 다운로드 방지), 10MB 초과 제외.
  $skipAttrMask = [int]0x1000 -bor [int]0x400 -bor [int]0x40000 -bor [int]0x400000
  $candidateByKey = @{}
  $zipByKey = @{}
  $skippedCount = 0
  $visitedDirs = 0
  $aborted = $false
  $abortReason = ''
  $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
  foreach ($root in @(Get-OldExeSearchRoots)) {
    if ($aborted) { break }
    $rootMaxDepth = [int]$root.MaxDepth
    $stack = New-Object System.Collections.Generic.Stack[object]
    $stack.Push(@{ Path = [string]$root.Path; Depth = 0 })
    while ($stack.Count -gt 0) {
      if ($stopwatch.Elapsed.TotalSeconds -gt 20) { $aborted = $true; $abortReason = '시간 상한(20초)'; break }
      $visitedDirs++
      if ($visitedDirs -gt 5000) { $aborted = $true; $abortReason = '폴더 수 상한(5000개)'; break }
      $entry = $stack.Pop()
      foreach ($pattern in @('HoneyNogi*.exe', 'HoneyNogi*.zip')) {
        try {
          foreach ($filePath in [System.IO.Directory]::GetFiles([string]$entry.Path, $pattern)) {
            try {
              $fileInfo = New-Object System.IO.FileInfo($filePath)
              if (([int]$fileInfo.Attributes -band $skipAttrMask) -ne 0) { $skippedCount++; continue }
              if ($fileInfo.Length -gt 10MB) { $skippedCount++; continue }
              if ($pattern -eq 'HoneyNogi*.zip') { $zipByKey[$filePath.ToLowerInvariant()] = $filePath }
              else { $candidateByKey[$filePath.ToLowerInvariant()] = $filePath }
            } catch { $skippedCount++ }
          }
        } catch { }   # 접근 거부 등은 폴더 단위로 격리
      }
      if ([int]$entry.Depth -ge $rootMaxDepth) { continue }
      try {
        foreach ($subDir in [System.IO.Directory]::GetDirectories([string]$entry.Path)) {
          try {
            if (([System.IO.File]::GetAttributes($subDir) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
          } catch { continue }
          $stack.Push(@{ Path = $subDir; Depth = ([int]$entry.Depth + 1) })
        }
      } catch { }
    }
  }
  return @{ Files = @($candidateByKey.Values); ZipFiles = @($zipByKey.Values); Skipped = $skippedCount; Aborted = $aborted; AbortReason = $abortReason }
}

function Get-ZipEntryInfos {
  param([string]$ZipPath)
  # zip 내용물 판독: 폴더 엔트리를 제외한 각 파일의 잎 이름과 SHA-256 (디스크 추출 없이
  # 스트림으로 해시). 손상 zip/엔트리 과다(>5)/대형 엔트리는 Ok=$false = 보존 (실패 폐쇄).
  $entryInfos = @()
  $archive = $null
  try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop
    $archive = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    foreach ($archiveEntry in $archive.Entries) {
      $entryFullName = [string]$archiveEntry.FullName
      if ($entryFullName.EndsWith('/') -or $entryFullName.EndsWith('\')) { continue }   # 폴더 엔트리
      if ([long]$archiveEntry.Length -gt 10MB) { return @{ Ok = $false; Entries = @() } }
      if (@($entryInfos).Count -ge 5) { return @{ Ok = $false; Entries = @() } }        # 공식 zip 은 엔트리 1개
      $sha = [System.Security.Cryptography.SHA256]::Create()
      $entryStream = $archiveEntry.Open()
      try {
        # 헤더의 Length 는 위조 가능하므로 '실제 읽은 누적량'으로 상한을 검사합니다
        # (압축폭탄 방어 - 리뷰 지적). 초과 시 즉시 중단하고 zip 전체를 보존합니다.
        $buffer = New-Object byte[] 81920
        $totalRead = [long]0
        while ($true) {
          $readCount = $entryStream.Read($buffer, 0, $buffer.Length)
          if ($readCount -le 0) { break }
          $totalRead += $readCount
          if ($totalRead -gt 10MB) { return @{ Ok = $false; Entries = @() } }
          [void]$sha.TransformBlock($buffer, 0, $readCount, $null, 0)
        }
        [void]$sha.TransformFinalBlock($buffer, 0, 0)
        $entryHash = (($sha.Hash | ForEach-Object { $_.ToString('x2') }) -join '')
      } finally {
        $entryStream.Dispose()
        $sha.Dispose()
      }
      $entryInfos += , @{ Name = [System.IO.Path]::GetFileName($entryFullName); Hash = $entryHash }
    }
    return @{ Ok = $true; Entries = $entryInfos }
  } catch {
    return @{ Ok = $false; Entries = @() }
  } finally {
    if ($archive) { try { $archive.Dispose() } catch { } }
  }
}

function Invoke-OldExeFileSweep {
  param($Manifest)
  # 2단계 평가의 2단계: 상한·매니페스트 검증 통과 후, 해시가 '이전 릴리스'와 일치하는
  # 파일만 완전 삭제합니다 (휴지통 미사용 - 사용자 확정. 원본은 개발자가 보유).
  # 반환: @{ Deleted; Unverified; Failed; Pending }
  $result = @{ Deleted = 0; Unverified = 0; Failed = 0; Pending = $false }
  # 대장이 없거나 손상이면 이번 실행은 정리 불가 - '완료'가 아니라 '재시도 대기'로 남깁니다
  # (일시적 추출 실패가 이 버전의 정리를 영구히 건너뛰게 하지 않음 - 리뷰 #6)
  if (-not (Test-ReleaseManifest -Manifest $Manifest)) {
    $script:cleanupLogLines += '[경고] 공식 릴리스 해시 목록을 읽지 못해 이번에는 구버전 파일을 정리하지 않습니다 (다음 실행 때 재시도)'
    $result.Pending = $true
    return $result
  }
  $found = Find-OldExeCandidates
  if ($found.Aborted) {
    $script:cleanupLogLines += ('[경고] 구버전 탐색을 중단했습니다({0}) - 다음 실행 때 다시 시도합니다' -f $found.AbortReason)
    $result.Pending = $true
    return $result
  }
  $candidateFiles = @($found.Files)
  $zipFiles = @($found.ZipFiles)
  if (($candidateFiles.Count + $zipFiles.Count) -eq 0) { return $result }
  if (($candidateFiles.Count + $zipFiles.Count) -gt 20) {
    # 비정상적으로 많은 후보 = 오판 가능성 → 한 건도 삭제하지 않고 중단 (설계 합의)
    $script:cleanupLogLines += ('[경고] HoneyNogi exe/zip 후보가 {0}개로 비정상적으로 많아 정리를 건너뜁니다' -f ($candidateFiles.Count + $zipFiles.Count))
    $result.Pending = $true
    return $result
  }
  # 자기 자신/현재 버전 사본 식별용: 자기 exe 의 경로와 해시 (내장 대장에는 자기 해시가 없음 -
  # 빌드 순환 방지 설계라, 방금 받은 새 버전 사본은 여기서 걸러 '확인 불가'로 세지 않습니다)
  $ownExePath = (Get-OwnExePath).ToLowerInvariant()
  $ownExeHash = ''
  if ($ownExePath) {
    try { $ownExeHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $ownExePath -ErrorAction Stop).Hash.ToLowerInvariant() } catch { }
  }
  $candidates = @()
  foreach ($candidateFile in $candidateFiles) {
    if ($ownExePath -and ($candidateFile.ToLowerInvariant() -eq $ownExePath)) { continue }   # 자기 자신 제외
    $candidateHash = ''
    try {
      $candidateHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $candidateFile -ErrorAction Stop).Hash.ToLowerInvariant()
    } catch { $result.Failed++; continue }
    if ($ownExeHash -and ($candidateHash -eq $ownExeHash)) { continue }                      # 현재 버전 사본 보존
    $candidates += , @{ Path = $candidateFile; Hash = $candidateHash }
  }
  $targets = @(Select-OldExeTargets -Candidates $candidates -Manifest $Manifest -CurrentVersion $appVersion)
  $result.Unverified = @($candidates).Count - $targets.Count
  foreach ($target in $targets) {
    try {
      [System.IO.File]::Delete([string]$target.Path)
      $result.Deleted++
      $script:cleanupLogLines += ('[안내] 구버전 삭제: {0}' -f $target.Path)
    } catch {
      $result.Failed++
      $script:cleanupLogLines += ('[경고] 구버전 삭제 실패(다음 실행 때 재시도): {0} - {1}' -f $target.Path, $_.Exception.Message)
    }
  }
  # zip 후보: 내용물이 '전부 공식 이전 릴리스 exe'일 때만 삭제 (2026-07-27 사용자 요청 -
  # HoneyNogi.zip 배포본 정리). 새 버전 zip(내용 = 자기 해시)과 판독 불가/혼합 zip 은 보존.
  $zipInfos = @()
  foreach ($zipFile in $zipFiles) {
    $zipRead = Get-ZipEntryInfos -ZipPath $zipFile
    if (-not [bool]$zipRead.Ok) { $result.Unverified++; continue }
    $zipEntries = @($zipRead.Entries)
    $isOwnCopy = $false
    if ($ownExeHash) {
      foreach ($zipEntry in $zipEntries) {
        if (([string]$zipEntry.Hash) -eq $ownExeHash) { $isOwnCopy = $true; break }
      }
    }
    if ($isOwnCopy) { continue }   # 현재 버전 zip 사본(방금 받은 배포물) 보존
    $zipInfos += , @{ Path = $zipFile; Entries = $zipEntries }
  }
  $zipTargets = @(Select-OldZipTargets -ZipInfos $zipInfos -Manifest $Manifest -CurrentVersion $appVersion)
  $result.Unverified += @($zipInfos).Count - @($zipTargets).Count
  foreach ($zipTarget in $zipTargets) {
    try {
      [System.IO.File]::Delete([string]$zipTarget.Path)
      $result.Deleted++
      $script:cleanupLogLines += ('[안내] 구버전 압축본 삭제: {0}' -f $zipTarget.Path)
    } catch {
      $result.Failed++
      $script:cleanupLogLines += ('[경고] 구버전 압축본 삭제 실패(다음 실행 때 재시도): {0} - {1}' -f $zipTarget.Path, $_.Exception.Message)
    }
  }
  if ($result.Unverified -gt 0) {
    $script:cleanupLogLines += ('[안내] 공식 릴리스 해시와 일치하지 않는 HoneyNogi 파일/압축본 {0}개는 보존했습니다' -f $result.Unverified)
  }
  $result.Pending = ($result.Failed -gt 0)
  return $result
}

function Set-CleanupMarker {
  param([string]$DoneVersion, [bool]$Pending)
  # '이 버전은 정리 완료(팝업 1회 소진)' 마커. fresh read 후 해당 키만 병합해 저장합니다.
  try {
    $markerConfig = Read-Config
    if (-not $markerConfig) { return }
    $markerNode = [pscustomobject]@{ doneVersion = $DoneVersion; pending = $Pending }
    if ($markerConfig.PSObject.Properties['oldExeCleanup']) { $markerConfig.oldExeCleanup = $markerNode }
    else { $markerConfig | Add-Member -NotePropertyName 'oldExeCleanup' -NotePropertyValue $markerNode }
    Save-Config $markerConfig
  } catch {
    $script:cleanupLogLines += ('[경고] 구버전 정리 마커 저장 실패: {0}' -f $_.Exception.Message)
  }
}

# ----- 구버전 정리: 실행 중 구버전 프로세스 종료 -----
function Invoke-OldProcessShutdown {
  # 실행 중 구버전 = 구버전이 띄운 powershell(GUI/워커). exe 파일은 잠기지 않지만(런처는
  # 즉시 종료) 구 GUI 가 전역 뮤텍스를 쥐고 있으면 새 버전이 못 뜨고, 구 워커는 계속
  # 게임을 조작하므로 반드시 정리합니다. 워커 스냅샷을 GUI 종료 '전'에 수집합니다.
  # 명령줄 대조는 '우리 사용자의 추출 경로 전체'로 - 다른 윈도우 사용자 세션 제외 (리뷰 #1).
  $shutdown = @{ GuiKilled = 0; WorkerKilled = 0 }
  $guiScriptPath = Join-Path $scriptRoot 'mabinogi_gui.ps1'
  $cimRows = @()
  try { $cimRows = @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe'" -ErrorAction Stop) } catch { }
  # 임베디드 호스트 프로세스(HoneyNogi*.exe)도 열거합니다 (v2.1.4 작업 관리자 브랜딩).
  # 호스트 GUI/워커는 powershell 이 아니라서 기존 열거에 안 잡히면 구버전 정리가 통째로
  # 비켜가고, 구 호스트 GUI 가 뮤텍스를 쥔 채 새 버전이 '이미 실행 중'으로 죽습니다.
  # 워커 스냅샷은 아래 CommandLine 대조($workerScript 포함 여부)가 이름과 무관하게 잡아 줍니다.
  try { $cimRows += @(Get-CimInstance -ClassName Win32_Process -Filter "Name LIKE 'HoneyNogi%.exe'" -ErrorAction Stop) } catch { }
  $commandLineByPid = @{}
  foreach ($cimRow in $cimRows) { $commandLineByPid[[int]$cimRow.ProcessId] = [string]$cimRow.CommandLine }
  # 워커 스냅샷: 우리 추출 경로의 run_once 만. .Handle 접근으로 핸들을 지금 바인딩해
  # PID 재사용에도 '그 프로세스'만 가리키게 합니다 (Kill 은 캐시된 핸들 사용 - 리뷰 #3)
  $workerProcs = @()
  foreach ($cimRow in $cimRows) {
    if (([string]$cimRow.CommandLine).IndexOf($workerScript, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
    if ([int]$cimRow.ProcessId -eq $PID) { continue }
    try {
      $workerProc = Get-Process -Id ([int]$cimRow.ProcessId) -ErrorAction Stop
      [void]$workerProc.Handle
      $workerProcs += , $workerProc
    } catch { }
  }
  # 구버전 GUI 선정 (제목+명령줄 이중 확인, 순수부)
  $processByPid = @{}
  $snapshots = @()
  $currentGuiElsewhere = $false
  foreach ($psProc in @(@(Get-Process -Name 'powershell' -ErrorAction SilentlyContinue) +
      @(Get-Process -Name 'HoneyNogi*' -ErrorAction SilentlyContinue))) {
    try { [void]$psProc.Handle } catch { }   # 스냅샷 시점 핸들 바인딩 - 이후 Kill 이 PID 재사용본을 잡지 않음 (리뷰 #3)
    $processByPid[[int]$psProc.Id] = $psProc
    $procTitle = [string]$psProc.MainWindowTitle
    $procCmd = [string]$commandLineByPid[[int]$psProc.Id]
    $snapshots += , @{ Id = $psProc.Id; Title = $procTitle; CommandLine = $procCmd }
    # 현재 버전 GUI 가 이미 떠 있는지 (동시 기동 레이스에서 그쪽 워커를 죽이지 않기 위함 - 리뷰 #1/#2)
    # 임베디드 호스트 GUI 는 명령줄에 gui.ps1 경로가 없고 '--embedded-host' 플래그가 있습니다 (v2.1.4)
    if ([int]$psProc.Id -ne $PID -and $procTitle -eq ('꿀비노기 컨트롤 패널 v' + $appVersion) -and
        ($procCmd.IndexOf($guiScriptPath, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
         $procCmd.IndexOf('--embedded-host', [System.StringComparison]::OrdinalIgnoreCase) -ge 0)) {
      $currentGuiElsewhere = $true
    }
  }
  $oldGuis = @(Select-OldGuiProcesses -Snapshots $snapshots -CurrentVersion $appVersion -GuiScriptPath $guiScriptPath)
  $hasWorkers = (@($workerProcs).Count -gt 0)
  foreach ($oldGui in $oldGuis) {
    $guiProc = $processByPid[[int]$oldGui.Id]
    if (-not $guiProc) { continue }
    try {
      if ($hasWorkers) {
        # 자동화 실행 중인 구 GUI 는 정상 닫기가 종료 확인창(YesNo)에 걸리므로 바로 강제 종료
        if (-not $guiProc.HasExited) { $guiProc.Kill() }
      } else {
        [void]$guiProc.CloseMainWindow()
        if (-not $guiProc.WaitForExit(3000)) {
          if (-not $guiProc.HasExited) { $guiProc.Kill() }
        }
      }
      [void]$guiProc.WaitForExit(3000)
      $shutdown.GuiKilled++
    } catch { }
  }
  # 워커 종료. 단 '현재 버전 GUI 가 다른 프로세스로 이미 떠 있으면' 워커가 그쪽의 정상
  # 워커일 수 있으므로 일절 건드리지 않습니다 (동시 기동 레이스 - 어차피 이쪽 인스턴스는
  # 곧 GUI 뮤텍스에서 중복 실행으로 종료되고, 방금 죽인 구 GUI 의 워커가 남더라도 회차
  # 하나를 끝내면 스스로 종료됨). 그 외 시점의 run_once 워커는 전부 구버전/고아입니다.
  if ($currentGuiElsewhere) {
    return $shutdown
  }
  foreach ($workerProc in $workerProcs) {
    try {
      if (-not $workerProc.HasExited) {
        $workerProc.Kill()
        [void]$workerProc.WaitForExit(3000)
        $shutdown.WorkerKilled++
      }
    } catch { }
  }
  if ($shutdown.GuiKilled -gt 0 -or $shutdown.WorkerKilled -gt 0) {
    $script:cleanupLogLines += ('[안내] 실행 중이던 구버전을 종료했습니다 (GUI {0}개, 워커 {1}개)' -f $shutdown.GuiKilled, $shutdown.WorkerKilled)
  }
  return $shutdown
}

# ----- 구버전 정리: 안내 팝업 (자동 닫힘 - 클릭 대기 없음, 무인 재시작 보호) -----
function Show-CleanupPopup {
  param([string]$Text)
  $popupForm = New-Object System.Windows.Forms.Form
  $popupForm.FormBorderStyle = 'None'
  $popupForm.TopMost = $true
  $popupForm.ShowInTaskbar = $false
  $popupForm.StartPosition = 'CenterScreen'
  $popupForm.Size = New-Object System.Drawing.Size(440, 100)
  $popupForm.BackColor = [System.Drawing.Color]::FromArgb(255, 250, 235)
  $popupLabel = New-Object System.Windows.Forms.Label
  $popupLabel.Dock = 'Fill'
  $popupLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
  $popupLabel.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
  $popupLabel.ForeColor = [System.Drawing.Color]::FromArgb(120, 84, 20)
  $popupLabel.Text = $Text
  $popupForm.Controls.Add($popupLabel)
  $popupForm.Show()
  $popupForm.Refresh()
  [System.Windows.Forms.Application]::DoEvents()
  return @{ Form = $popupForm; Label = $popupLabel }
}

function Invoke-OldExeCleanup {
  # 구버전 정리 전체 오케스트레이션. 동시 최초 실행 레이스는 전용 뮤텍스로 직렬화하고,
  # 획득 후 config 를 다시 읽어 판정합니다 (설계 합의). 프로세스 종료는 최초 1회(full)만,
  # pending 재시도는 파일만 건드립니다.
  if ($script:cleanupInProgress) { return }
  $script:cleanupInProgress = $true
  $script:cleanupProcessPhaseDone = $false
  $cleanupMutex = $null
  $cleanupMutexHeld = $false
  $popup = $null
  try {
    $cleanupMutex = New-Object System.Threading.Mutex($false, 'Global\HoneyNogiCleanup')
    try {
      # 대기 40초 = 정리 최대 소요(탐색 20초 + 프로세스 정리 + 해싱)보다 길게 - 동시 기동 시
      # 두 번째 인스턴스가 첫 인스턴스의 정리 완료를 실제로 기다리게 합니다 (리뷰 #2)
      $cleanupMutexHeld = $cleanupMutex.WaitOne(40000)
    } catch [System.Threading.AbandonedMutexException] {
      $cleanupMutexHeld = $true
    }
    if (-not $cleanupMutexHeld) {
      # 다른 인스턴스가 40초 넘게 정리 중 = 그쪽이 GUI 가 됩니다. 이 인스턴스가 정리 없이
      # 계속 진행하면 그쪽 정리와 레이스가 생기므로 조용히 종료합니다 (리뷰 #2)
      $script:cleanupMutexTimedOut = $true
      return
    }
    $markerConfig = Read-Config
    $doneVersion = ''
    $pending = $false
    if ($markerConfig -and $markerConfig.PSObject.Properties['oldExeCleanup'] -and $markerConfig.oldExeCleanup) {
      if ($markerConfig.oldExeCleanup.PSObject.Properties['doneVersion']) { $doneVersion = [string]$markerConfig.oldExeCleanup.doneVersion }
      if ($markerConfig.oldExeCleanup.PSObject.Properties['pending']) { $pending = ConvertTo-StrictBoolean $markerConfig.oldExeCleanup.pending $false }
    }
    $plan = Get-CleanupPlan -DoneVersion $doneVersion -Pending $pending -CurrentVersion $appVersion
    if ($plan -eq 'skip') { return }
    $manifest = Read-ReleaseManifest
    if ($plan -eq 'files-only') {
      # 안내 창은 버전당 1회 약속 - 재시도는 조용히 (로그만)
      $sweep = Invoke-OldExeFileSweep -Manifest $manifest
      Set-CleanupMarker -DoneVersion $appVersion -Pending ([bool]$sweep.Pending)
      return
    }
    # full: 신규 버전 최초 실행 1회
    $popup = Show-CleanupPopup -Text ('구버전 확인 및 삭제를 진행합니다.' + [Environment]::NewLine + '잠시만 기다려주세요…')
    $shutdown = Invoke-OldProcessShutdown
    $script:cleanupProcessPhaseDone = $true   # 여기 도달 = 프로세스 정리 완료 (리뷰 #5)
    if ($shutdown.WorkerKilled -gt 0) { Release-StuckInput }   # 워커 강제 종료 시 키/마우스 눌림 해제
    $sweep = Invoke-OldExeFileSweep -Manifest $manifest
    Set-CleanupMarker -DoneVersion $appVersion -Pending ([bool]$sweep.Pending)
    $resultText = if ([int]$sweep.Deleted -gt 0) { ('구버전 {0}개 삭제 완료' -f $sweep.Deleted) }
      elseif ([bool]$sweep.Pending) { '일부를 확인하지 못했습니다 (다음 실행 때 재시도)' }
      else { '구버전이 없습니다' }
    $popup.Label.Text = $resultText
    $popup.Form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
    $closeAt = [DateTime]::UtcNow.AddMilliseconds(2500)
    while ([DateTime]::UtcNow -lt $closeAt) {
      Start-Sleep -Milliseconds 100
      [System.Windows.Forms.Application]::DoEvents()
    }
  } catch {
    # 어떤 오류도 프로그램 시작을 막지 않습니다 (예외 경로 MessageBox 금지 - 무인 운용 보호).
    # 마커는 '프로세스 정리까지 끝난 경우'에만 남깁니다 - 그 전에 실패했으면 다음 실행이
    # full 정리(구버전 종료 포함)를 다시 시도해야 하기 때문입니다 (리뷰 #5)
    $script:cleanupLogLines += ('[경고] 구버전 정리 중 오류: {0}' -f $_.Exception.Message)
    if ($script:cleanupProcessPhaseDone) {
      try { Set-CleanupMarker -DoneVersion $appVersion -Pending $true } catch { }
    }
  } finally {
    if ($popup -and $popup.Form) {
      try { $popup.Form.Close() } catch { }
      try { $popup.Form.Dispose() } catch { }
    }
    if ($cleanupMutexHeld) { try { $cleanupMutex.ReleaseMutex() } catch { } }
    if ($cleanupMutex) { try { $cleanupMutex.Dispose() } catch { } }
    $script:cleanupInProgress = $false
  }
}

# ============================================================
#  구버전 정리 실행 + 중복 실행 방지 (순서 중요 - 위 이동 안내 주석 참고)
# ============================================================
$script:cleanupInProgress = $false
$script:cleanupMutexTimedOut = $false
try { Invoke-OldExeCleanup } catch { $script:cleanupLogLines += ('[경고] 구버전 정리 실행 실패: {0}' -f $_.Exception.Message) }
if ($script:cleanupMutexTimedOut) { exit }   # 다른 인스턴스가 정리 중 - 그쪽에 양보하고 종료

# 컨트롤 패널이 여러 개 뜨면 [시작] 시 서로의 워커를 '기존 프로세스'로 종료시키고
# 설정 저장도 서로 덮어쓰므로, 두 번째 인스턴스는 안내 후 스스로 종료합니다.
$script:guiMutex = New-Object System.Threading.Mutex($false, 'Global\HoneyNogiGui')
$guiMutexAcquired = $false
try {
  $guiMutexAcquired = $script:guiMutex.WaitOne(0)
} catch [System.Threading.AbandonedMutexException] {
  # 이전 GUI가 강제 종료되어 뮤텍스가 버려진 경우: 이 인스턴스가 소유권을 이어받음
  $guiMutexAcquired = $true
}
if (-not $guiMutexAcquired) {
  [System.Windows.Forms.MessageBox]::Show(
    '컨트롤 패널이 이미 실행 중입니다. 기존 창을 사용해 주세요.' + [Environment]::NewLine +
    '(기존 창이 안 보이면 작업 관리자에서 powershell.exe 또는 꿀비노기를 확인하세요)',
    '꿀비노기', [System.Windows.Forms.MessageBoxButtons]::OK,
    [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
  try { $script:guiMutex.Dispose() } catch { }
  exit
}

# ----- 상태 변수 -----
$script:worker = $null
$script:running = $false
# 실행 중 콘텐츠 상세 자식들의 원래 Enabled 스냅샷 (커스텀 리스트 스크롤 허용 잠금 방식.
# null = 미실행 상태. 스냅샷 존재 여부가 전이 토큰 - Set-UiRunning 중복 호출에도 멱등)
$script:contentDetailEnabledSnapshot = $null
$script:stopRequested = $false
$script:completedCycles = 0
$script:targetCycles = 0      # 0 = 무한
$script:targetTime = $null    # 시간 지정 모드의 목표 시각 (null = 사용 안 함)
$script:logOffset = [long]0
$script:recoveryLogOffset = [long]0
$script:uiReady = $false      # 초기 로딩 중 설정 저장이 일어나지 않게 하는 플래그
$script:preparedStreak = 0    # 연속 '준비 실행'(코드 10) 횟수 - 화면 오판으로 인한 무한 준비 루프 방지 (컨트롤러와 동일)
$script:firstLaunchPending = $false   # [시작]을 누른 뒤 아직 첫 워커를 띄우지 않았나 (HONEYNOGI_FIRST_RUN - 2026-12-27 '다른 창이 게임을 가릴 때 기다리기')
$script:lastWorkerDoneReason = ''  # 이번 회차 로그의 마지막 '[완료]' 사유 - 코드 4 상태줄에 실제 이유 표시용 (2026-08-02)
# --- 어비스 완료 기록(handoff journal) 기동 상태 (설계 v10 6.1 · v11 R1 3.7·3.8 · 구현 명세 ① 2.5) ---
# 기동마다 Start-NextCycle(Set-HandoffLaunchEnv)이 정하고 종료 처리가 읽습니다. 실행 시작에 처음으로 돌리고 Stop-AllRun 이 비웁니다
# (RUN_ID 는 정지에서 비우지 않습니다 - 다음 시작이 늘 새 값으로 덮습니다, 명세 5절 C12)
$script:lastLaunchKind = 'none'      # 이번 기동의 종류: none / next / own / resume / finish-only (종료 처리는 env 가 아니라 이 값을 읽음 - 정지가 env 를 지움)
$script:lastLaunchNonce = ''         # 이번 기동에 넘긴 완료 기록 nonce (HONEYNOGI_HANDOFF_NONCE - 없으면 빈 값)
$script:runId = ''                   # 시작 버튼마다 새로 만드는 실행 id (HONEYNOGI_RUN_ID - 비커스텀 완료 기록의 owner)
$script:finishOnlyHold = $null       # 마무리 실행(finish-only) 기동의 보류 @{ Kind; Reason; IsError; Owner; Position; Snapshot } - 완주 뒤 정지 사유
$script:abyssErrorStreak = 0         # 비커스텀 어비스 재입장(reentered) 뒤 코드 1 연속 수 - 세션 상한 판단(설계 v10 6.1 코드 1 라우팅)
$script:customResumePending = $false # 다음 시작의 첫 기동을 재입장 재개(resume) 수동 1회로 띄울지 (시작 게이트 S3 가 예약 - 설계 v10 6.3)
$script:customResumeNonce = ''       # 그 재개 대상 항목의 nonce
$script:abyssPartyRetryEnabled = $true # 재입장 재개(resume) 관문 - 코드 1 라우팅과 시작 게이트 S3 두 곳만 읽습니다. 거짓이면 재개 기동이 없습니다(오류 정지 · S3 시작 거부 - 구현 단계 ⑤c 앞 동작). 워커에는 사본이 없습니다(같은 exe 로만 배포 · 재개 기동 여부는 GUI 가 정함). 참의 전제 = 워커 Invoke-AbyssHandoffStart 의 Role resume 시작 루프(S19 제거는 회귀 SW1 · 시작 루프는 ⑲). 파티장 '다시 하기' 관문은 이 변수가 아닙니다(구현 단위 ⑥d 가 따로 둠)
$script:abyssPendingLastTag = ''     # 완료 기록 대기열 함수(Add-AbyssPendingEntry·Invoke-AbyssPendingAdvance)가 이번 호출에서 실패한 저장소 태그(locked/corrupt/io-failed/expect-failed - 성공·그 밖 실패는 빈 값). 정지 문구의 잠금 파일 안내는 이 값으로 정합니다(Get-AbyssPendingStopReason - 단계 2.6 구현 리뷰)
# --- 커스텀 반복(던전/어비스 리스트 모드) 실행 컨텍스트 ---
$script:customActive = $false        # 이번 실행이 커스텀 반복 모드인지 (시작 시 확정 - 실행 중 라디오 변경 영향 차단)
$script:customConfigSection = 'customRepeat' # 실행 중 진행 기록을 읽고 쓸 config 섹션
$script:customErrorStreak = 0        # 같은 항목 연속 오류(코드 1) 횟수 - 2회까지 자동 재시작, 초과 시 정지
$script:customPrevItem = ''          # 직전 '완료' 항목 토큰 (HONEYNOGI_CUSTOM_PREV 용 - 빈 값이면 선택 화면 절차)
$script:customViewShuffled = $false  # 랜덤 진행: 커스텀 리스트가 '이번 바퀴 순서' 표시 상태인지 (저장은 Tag 정렬로 등록 순서 보존)
$script:customRestart = $false       # 다음 회차가 '오류 후 자동 재시작'인지 (복구 화면 판을 완료로 계상하는 플래그)
$script:customRecoveryPending = $false # 완료 마커가 있는 코드 1 뒤, 같은 항목의 결과 화면 마무리만 복구 중인지
$script:customMarkerIgnore = $false  # 실행 직전 이전 마커 삭제 실패 시 이번 회차는 마커 무시 (오계상 방지)
$script:crLoading = $false           # 커스텀 리스트뷰를 프로그램적으로 조작 중일 때 저장 이벤트 억제 가드
# 혼합 리스트로 반복이 '횟수 1바퀴'로 잠겼는지 (던전/심층 섹션별).
# PrevInfinite/PrevLaps = 잠금 직전의 반복 설정 (해제 시 복원 - 2026-08-01 3차 점검)
$script:crMixLockState = @{
  cr  = @{ Locked = $false; PrevInfinite = $false; PrevLaps = 1 }
  dcr = @{ Locked = $false; PrevInfinite = $false; PrevLaps = 1 }
}
$script:crSwitching = $false         # 카테고리 전환에 의한 커스텀 라디오 폴백/복원 중 가드 (enabled 보존)
$script:customEnabledWish = $false   # 커스텀 반복 '선택 의도' - 던전 외 카테고리에서 라디오가 풀려도 보존 (config enabled 와 동기)
$script:customProgressReset = $false # 업데이트 이전(Update-ConfigToLatest)에서 진행 기록을 초기화했는지 (시작 로그 안내용)
$script:customProgressResetSections = @() # 그중 실제로 초기화된 섹션들 (그 섹션 마커만 저장 성공 뒤 삭제)
$script:customMarkerClearFailed = $false  # 그 마커 무효화가 실패했는지 (시작 안내에 경고로 노출)
$script:legacyMarkerPathsToClear = @()    # 스키마 10→11 이전이 모은 구버전 완료 마커(version 2 이하·부분 파일·'{}') 경로 - 저장 성공 뒤 무효화
$script:legacyMarkerClearFailed = $false  # 그 무효화가 실패했는지 (진행 초기화 안내와 별개로 시작 안내에 경고)
$script:legacyMarkerClearedCount = 0      # 그 무효화에 성공한 건수 (시작 안내 'N건')
$script:gatherWaitReset = 0          # '진행 없음' 설정을 기본값으로 되돌렸으면 '되돌리기 전 값' (의미 변경 안내용)
$script:raiseIdleRaised = $false     # 다른 창에 가려졌을 때 게임을 올리는 때를 옛 처음 값 15초에서 60초로 바꿨는지 (시작 로그 안내용)
$script:configMigrationError = $null # 설정 자동 이전 실패 원인 (실패와 '이전 불필요'를 구분해 시작 로그에 표시)
$script:acrLockUpdating = $false     # 어비스 커스텀 방식·매칭 잠금 적용 중 재진입 가드 (라디오 Checked 변경 → 패널 갱신 → 재호출 방지)
$script:acrLockOn = $false           # 어비스 방식·매칭이 리스트 값으로 잠겨 있는지 (비활성 라디오 툴팁 판정용)
$script:acrTipShownFor = $null       # 현재 툴팁을 띄워 둔 잠긴 라디오 (같은 컨트롤에서 반복 호출 → 깜박임 방지)
# --- 사용 승인(화이트리스트) 상태 ---
$script:deviceCode = Get-LocalDeviceCode   # 이 PC 의 식별 코드 (빈 값 = 산출 불가 → 차단측)
$script:approvalState = 'no-cache'   # 'approved-live'|'approved-grace'|'denied'|'no-cache' (시작 시 캐시로 잠정 판정)
$script:approvalPendingStart = $false # 시작 버튼이 눌려 '조회 완료 후 시작'이 예약된 상태 (새 자동화 시작 시 검사 스펙)
$script:approvalDeniedSeen = $false  # 이 세션에서 '유효 명단에 부재(철회)'를 확인한 적 있음 - 캐시 삭제가
                                     # 실패해도 세션 내에서는 이후 조회 실패가 유예로 되살아나지 않게 함 (리뷰 #4)
$script:approvalPs = $null           # 진행 중 명단 조회 러닝스페이스 (null = 조회 없음, single-flight 가드)
$script:approvalAsync = $null
# 조회 시작 시각. GUI 쪽 상한의 기준입니다 - 러닝스페이스가 끝내 반환하지 않으면 폴링
# 타이머가 영원히 돌고, [시작] 버튼을 되살리는 유일한 경로(Complete-ApprovalCheck)에
# 도달하지 못해 **시작 버튼과 F9 가 영구 잠깁니다** (2026-08-10 8차 점검).
$script:approvalStartedAt = $null
$approvalFetchTimeoutSeconds = 25    # 내부 -TimeoutSec 10 + 리다이렉트/DNS 여유
$startButtonText = '시작(F9)'         # [시작] 버튼의 평소 글자 - 승인 조회 동안 Set-StartButtonPending 이 잠깐 바꿉니다

function Start-ApprovalCheck {
  # 명단 비동기 조회 시작. 진행 중이면 새로 만들지 않고 합류합니다 (single-flight -
  # 조회는 한 번에 하나뿐이라 늦게 온 과거 응답이 최신 판정을 덮는 역전이 생기지 않음).
  param([switch]$ForStart)
  if ($ForStart) { $script:approvalPendingStart = $true }
  if ($script:approvalPs) { return }
  try {
    $script:approvalPs = [System.Management.Automation.PowerShell]::Create()
    [void]$script:approvalPs.AddScript({
        param($fetchUrl)
        try {
          # PS 5.1 기본 설정에는 TLS 1.2가 빠져 있을 수 있어 추가합니다 (3072 = Tls12).
          # -UseBasicParsing: IE 초기 설정 의존 제거 (무인 환경). /exec 는 302 리다이렉트를
          # 거치므로 기본 리다이렉트 추종을 그대로 둡니다. ?t= 는 캐시 무효화용입니다.
          [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
          $response = Invoke-WebRequest -Uri ($fetchUrl + '?t=' + [DateTime]::UtcNow.Ticks) -UseBasicParsing -TimeoutSec 10
          if ([int]$response.StatusCode -ne 200) { return '' }
          return [string]$response.Content
        } catch { return '' }
      }).AddArgument($whitelistUrl)
    $script:approvalAsync = $script:approvalPs.BeginInvoke()
    $script:approvalStartedAt = Get-Date
    if ($script:approvalTimer) { $script:approvalTimer.Start() }
  } catch {
    # 조회 기동 자체가 실패하면(러닝스페이스 생성 불가 등) '조회 실패'로 즉시 판정합니다 -
    # 방치하면 single-flight 가드와 예약된 시작이 영구 고착됨 (리뷰 #9)
    try { if ($script:approvalPs) { $script:approvalPs.Dispose() } } catch { }
    $script:approvalPs = $null
    $script:approvalAsync = $null
    Complete-ApprovalCheck -ResponseText ''
  }
}

function Complete-ApprovalCheck {
  param([string]$ResponseText)
  # 조회 결과 반영: 검증 → 판정 → 캐시 갱신/삭제 → UI/로그 → 예약된 시작 처리.
  # 실행 중인 자동화는 어떤 판정에도 건드리지 않습니다 (다음 새 시작부터 적용).
  $parsed = Test-WhitelistResponse -Text $ResponseText
  $cache = Get-ConfigApprovalCache
  $decision = Get-ApprovalDecision -FetchOk ([bool]$parsed.Valid) -Codes $parsed.Codes -DeviceCode $script:deviceCode `
    -CacheApprovedAtUtc $cache.At -CacheDeviceCode $cache.Code -NowUtc ([DateTime]::UtcNow) -GraceDays $approvalGraceDays
  # 세션 내 철회 tombstone: 이 세션에서 denied 를 확인했다면, 캐시 삭제 성패와 무관하게
  # 이후 조회 실패가 grace 로 되살아나지 못하게 합니다 (리뷰 #4)
  if ($decision -eq 'approved-grace' -and $script:approvalDeniedSeen) { $decision = 'no-cache' }
  $script:approvalState = $decision
  switch ($decision) {
    'approved-live' { $script:approvalDeniedSeen = $false; Set-ApprovalCache }
    'denied' { $script:approvalDeniedSeen = $true; Clear-ApprovalCache }   # 명시적 부재 = 철회 확정, 유예 근거 제거
  }
  # 확인 결과는 '매번' 로그로 남깁니다 - 상태가 이전과 같다고 침묵하면 [승인 다시 확인]이
  # 동작하지 않는 것처럼 보임 (2026-07-27 타 PC 실기 제보). denied 문구는 사용자용으로
  # 간결하게 하되 기기 코드 끝자리는 유지합니다 - 제보 스크린샷 한 장으로 관리자가 명단과
  # 대조(미등록/오타/체크 꺼짐 구분)할 수 있는 진단 정보 (2026-07-28 사용자 확정 문구).
  $codeTail = $(if ($script:deviceCode.Length -ge 6) { $script:deviceCode.Substring($script:deviceCode.Length - 6) } else { '' })
  switch ($decision) {
    'approved-live' { Add-GuiLog '[안내] 사용 승인 확인 완료' }
    'approved-grace' { Add-GuiLog '[안내] 승인 서버에 연결하지 못했지만 최근 승인 기록(7일 이내)으로 계속 사용합니다' }
    'denied' { Add-GuiLog ('[경고] 사용 승인이 확인되지 않았습니다 - 개발자에게 문의해 주세요 (기기 코드 끝자리 {0})' -f $codeTail) }
    default { Add-GuiLog '[경고] 사용 승인을 확인하지 못했습니다 (인터넷 연결 확인) - 승인 기록이 없어 시작할 수 없습니다' }
  }
  Update-ApprovalUi
  if ($script:approvalPendingStart) {
    $script:approvalPendingStart = $false
    $lblStatus.Text = '대기 중'
    Set-StartButtonPending -Pending $false
    if (Test-ApprovalAllowsStart) {
      Invoke-StartAutomation
    } else {
      Add-GuiLog '[안내] 사용 승인이 확인되지 않아 시작하지 않았습니다'
    }
  }
}

function Set-StartButtonPending {
  # [시작]을 누른 뒤 승인 조회가 끝날 때까지 글자와 색으로 눌렸음을 보여 줍니다 (2026-11-04 사용자 요청 - 조회가 최대 25초 걸리는데
  # 버튼이 꺼지기만 해서 눌렸는지 알 수 없었음). 되돌리는 자리는 Complete-ApprovalCheck 하나입니다 - 조회가 끝나면 시작하든 못 하든 그 자리를
  # 지나고, Invoke-StartAutomation 의 시작 불가 갈래는 전부 그 뒤라 따로 되돌리지 않아도 됩니다. 색은 팔레트 값이라 호출 때 읽습니다.
  # 조회 중 바탕은 전용 팔레트 색(themePendingBack - 라이트는 예전 Border 값 그대로, 다크는 회색)입니다: 잠긴 평면 버튼의 글자는 바탕을
  # 어둡게 만든 색이라 다크 Border 바탕에서는 안 보였습니다(2026-11-13 D7 시안 실측 대비 1.73:1 → 사용자 결정 회색 4.50:1)
  param([bool]$Pending)
  $btnStart.Text = $(if ($Pending) { '시작 중…' } else { $startButtonText })
  $btnStart.BackColor = $(if ($Pending) { $script:themePendingBack } else { $script:themeHoney })
}

function Update-ApprovalUi {
  # 미승인이면 '사용 승인' 그룹을 보여주고 시작 버튼을 잠급니다. 팝업 없음(메인 폼 내 표시).
  # Stop/즉시 중지 등 실행 중 제어는 승인 상태와 무관하게 그대로 둡니다.
  $approved = Test-ApprovalAllowsStart
  $grpApproval.Visible = -not $approved
  if (-not $approved) {
    $grpApproval.BringToFront()
    $txtApprovalCode.Text = $(if ($script:deviceCode) { $script:deviceCode } else { '기기 코드를 계산할 수 없습니다 - 개발자에게 문의해 주세요' })
    $lblApprovalMsg.Text = $(if ($script:approvalState -eq 'denied') {
        '이 PC는 사용 승인 목록에 없습니다. 아래 기기 코드를 복사해 개발자에게 보내 승인을 요청해 주세요.'
      } else {
        '승인 확인에 실패했습니다 (인터넷 연결 확인). 아직 승인 전이라면 아래 기기 코드를 개발자에게 보내 주세요.'
      })
  }
  if (-not $script:running) {
    $btnStart.Enabled = $approved
    # 대분류 전환도 승인 전에는 잠금 (승인 오버레이가 버튼 줄을 다 덮지만 이중 방어 - 리뷰 조건 A)
    $btnCatBattle.Enabled = $approved
    $btnCatLife.Enabled = $approved
    $btnCatEtc.Enabled = $approved
  }
}

# ============================================================
#  UI 구성
# ============================================================
$form = New-Object System.Windows.Forms.Form
# 허니 테마 팔레트 두 벌 - 라이트(기본 · 지금 화면 그대로)와 다크(2026-11-12 다크 모드 - 설계 v3 2.1 · 사용자 결정 ①⑦).
# 컨트롤 생성 코드가 참조하므로 폼 생성보다 먼저 정합니다 - 테마 일괄 적용 함수(Apply-HoneyTheme)는 기존대로 모든 컨트롤 생성 뒤에 실행됩니다.
# 시작은 늘 라이트로 만들고, 저장값이 다크면 창을 띄우기 전에 아이콘 클릭과 같은 전환(Invoke-ThemeSwitch)을 1회 탑니다 - 처음부터 다크로
# 만들면 시작 · 전환 경로가 갈라져, 생성 때 한 번만 칠하는 색(토글 테두리 · 선택 카드 등)을 경로마다 따로 챙겨야 합니다
function Get-HoneyPaletteTable {
  # 팔레트 표 = hashtable 1개 @{ light = @{ 19키 }; dark = @{ 19키 } }. hashtable 은 배열과 달리 파이프라인에서 풀리지 않아
  # 호출부가 감싸지 않아도 한 덩이로 받습니다(규칙 3). 라이트 열은 지금 화면의 리터럴 그대로입니다 - 라이트는 픽셀까지 같아야 합니다(계약 L)
  return @{
    light = @{
      themeBack            = [System.Drawing.Color]::FromArgb(253, 248, 238)   # 창 배경 (크림)
      themeControl         = [System.Drawing.Color]::FromArgb(255, 253, 247)   # 일반 버튼 (밝은 크림)
      themeInput           = [System.Drawing.Color]::FromArgb(255, 255, 255)   # 입력 배경 (흰색)
      themeLogBack         = [System.Drawing.Color]::FromArgb(40, 34, 24)      # 로그 배경 (진한 갈색 콘솔풍)
      themeText            = [System.Drawing.Color]::FromArgb(66, 50, 22)      # 기본 글자 (진한 갈색)
      themeMuted           = [System.Drawing.Color]::FromArgb(158, 138, 104)   # 흐린 글자
      themeBorder          = [System.Drawing.Color]::FromArgb(226, 205, 160)   # 버튼 테두리 (연한 꿀색)
      themeTitle           = [System.Drawing.Color]::FromArgb(191, 128, 7)     # 섹션 제목 (꿀 갈색)
      themeHoney           = [System.Drawing.Color]::FromArgb(247, 181, 0)     # 꿀색 (강조)
      themeHoneyInk        = [System.Drawing.Color]::FromArgb(66, 45, 0)       # 꿀색 위 글자
      themeDanger          = [System.Drawing.Color]::FromArgb(222, 105, 92)    # 위험(중지)
      themeSafeStop        = [System.Drawing.Color]::FromArgb(250, 240, 218)   # 안전 중지 버튼 바탕
      themeTabOn           = [System.Drawing.Color]::FromArgb(244, 213, 141)   # 눌린 토글 바탕 (캐러멜 - 2026-08-04 C안)
      themeTabOnText       = [System.Drawing.Color]::FromArgb(91, 62, 6)       # 눌린 토글 글자
      themeHover           = [System.Drawing.Color]::FromArgb(250, 240, 218)   # 해/달 아이콘 마우스 올림 · 누름 바탕 (아이콘 전용)
      lifeCardSelectedBack = [System.Drawing.Color]::FromArgb(250, 240, 218)   # 고른 카드 바탕 (생활 · 냥코인 - 확정 시안 #FAF0DA)
      themeListRow         = [System.Drawing.Color]::White                     # 커스텀 리스트 평소 행
      themeListCurrent     = [System.Drawing.Color]::FromArgb(245, 231, 201)   # 커스텀 리스트 '지금 판' 행 (크림)
      themePendingBack     = [System.Drawing.Color]::FromArgb(226, 205, 160)   # 승인 조회 중 [시작] 바탕 (지금 화면 그대로 - 라이트 Border 와 같은 값)
    }
    # 다크 열 = 시안 Gray 팔레트(사용자 결정 ① '나' - 검정 · 회색 + 꿀색 강조. 꿀색은 두 테마 같음) + 리스트 행 · 고른 카드 제안 값(⑦ - 시안_10)
    dark = @{
      themeBack            = [System.Drawing.Color]::FromArgb(30, 30, 33)
      themeControl         = [System.Drawing.Color]::FromArgb(44, 44, 48)
      themeInput           = [System.Drawing.Color]::FromArgb(23, 23, 26)
      themeLogBack         = [System.Drawing.Color]::FromArgb(19, 19, 21)
      themeText            = [System.Drawing.Color]::FromArgb(232, 230, 227)
      themeMuted           = [System.Drawing.Color]::FromArgb(154, 154, 160)
      themeBorder          = [System.Drawing.Color]::FromArgb(62, 62, 68)
      themeTitle           = [System.Drawing.Color]::FromArgb(242, 179, 61)
      themeHoney           = [System.Drawing.Color]::FromArgb(247, 181, 0)
      themeHoneyInk        = [System.Drawing.Color]::FromArgb(42, 28, 0)
      themeDanger          = [System.Drawing.Color]::FromArgb(224, 112, 95)
      themeSafeStop        = [System.Drawing.Color]::FromArgb(58, 56, 50)
      themeTabOn           = [System.Drawing.Color]::FromArgb(104, 82, 34)
      themeTabOnText       = [System.Drawing.Color]::FromArgb(255, 240, 205)
      themeHover           = [System.Drawing.Color]::FromArgb(58, 58, 63)
      lifeCardSelectedBack = [System.Drawing.Color]::FromArgb(58, 56, 50)
      themeListRow         = [System.Drawing.Color]::FromArgb(23, 23, 26)
      themeListCurrent     = [System.Drawing.Color]::FromArgb(104, 82, 34)
      # 승인 조회 중 [시작] 바탕 = Muted 와 같은 회색 (D7 - 2026-11-13 사용자 결정). 조회 중 버튼은 잠겨 있어 WinForms 가 글자를 바탕을 어둡게
      # 만든 색으로 그리므로(ForeColor 를 쓰지 않음) 바탕이 어두우면 글자가 더 어두워집니다 - Border 62,62,68 은 대비 1.73:1 로 안 보였습니다(시안_11 실측)
      themePendingBack     = [System.Drawing.Color]::FromArgb(154, 154, 160)
    }
  }
}

function Set-HoneyPalette {
  # 지금 팔레트를 정합니다 - 19 변수를 이름으로 하나씩 대입합니다(동적 Set-Variable 금지: '팔레트가 폼 생성보다 먼저' 가드가
  # themeBack 변수 글자의 첫 등장 위치로 순서를 봄 - test_gui_tab_toggle). 다시 칠하기는 호출부 몫입니다
  # (시작 = 컨트롤 생성 · 시작 갱신, 전환 = Invoke-ThemeSwitch). uiTheme 는 아이콘 · 상태줄 층 · 대분류 아이콘이 읽는 지금 모드입니다
  param([ValidateSet('light', 'dark')][string]$Theme)
  $palette = (Get-HoneyPaletteTable)[$Theme]
  $script:themeBack = $palette['themeBack']
  $script:themeControl = $palette['themeControl']
  $script:themeInput = $palette['themeInput']
  $script:themeLogBack = $palette['themeLogBack']
  $script:themeText = $palette['themeText']
  $script:themeMuted = $palette['themeMuted']
  $script:themeBorder = $palette['themeBorder']
  $script:themeTitle = $palette['themeTitle']
  $script:themeHoney = $palette['themeHoney']
  $script:themeHoneyInk = $palette['themeHoneyInk']
  $script:themeDanger = $palette['themeDanger']
  $script:themeSafeStop = $palette['themeSafeStop']
  $script:themeTabOn = $palette['themeTabOn']
  $script:themeTabOnText = $palette['themeTabOnText']
  $script:themeHover = $palette['themeHover']
  $script:lifeCardSelectedBack = $palette['lifeCardSelectedBack']
  $script:themeListRow = $palette['themeListRow']
  $script:themeListCurrent = $palette['themeListCurrent']
  $script:themePendingBack = $palette['themePendingBack']
  $script:uiTheme = $Theme
}

function ConvertTo-UiTheme {
  # 저장값(config ui.theme) → 테마 이름 (순수 - 진리표 대상). 문자열 'dark' 만 다크이고(-eq 라 대소문자 구분 없음 - 'Dark' · 'DARK' 도 다크),
  # 그 밖(없음 · 빈 값 · 앞뒤 공백 · 숫자 · 참거짓 · 배열 · 객체)은 모두 라이트입니다. 잘못된 값은 고쳐 쓰지 않습니다 - 다음 아이콘 클릭이 덮어씁니다
  param($Value)
  if (($Value -is [string]) -and ($Value -eq 'dark')) { return 'dark' }
  return 'light'
}

function Get-NextUiTheme {
  # 아이콘을 누르면 갈 모드 (순수 - 진리표 대상): 다크면 라이트, 그 밖은 다크
  param([string]$Theme)
  if ($Theme -eq 'dark') { return 'light' }
  return 'dark'
}

Set-HoneyPalette -Theme 'light'
# 시작 모드 기본값 - 저장값 읽기(Load-SettingsToUi 의 마지막 문장)가 덮습니다. config 를 못 읽어 일찍 끝나면 라이트 그대로
$script:uiThemeAtStart = 'light'

$form.Text = "꿀비노기 컨트롤 패널 v$appVersion"
# 높이 881 = 설계 시점 클라이언트 842(비클라이언트 39 기준) - 하단 줄 버튼(높이 28 · Top 806) 아래에 여백 8 이 남는 크기입니다.
# 872 였을 때는 클라이언트 833 에 버튼 자리가 27 이라 버튼 아래 테두리 1px 이 창 밖으로 잘렸습니다(2026-11-14 실기 그림 관측 - 버튼 셋
# (Log 폴더 열기 · 로그 지우기 · 해/달 아이콘)에 아래 테두리 줄이 없음 · 2026-08-04 배치부터). 사용자 결정 '아래 여백 8'(로그 창과 하단 줄 사이 간격 8 과 같게).
# 작업 영역 한도에 닿지 않는 상태에서는 창이 9px 길어지고, 한도에 닿으면 창 대신 로그 창이 줄어듭니다(1080p · 작업 표시줄 48 = 작업 영역 1032:
# 생활 + 설정 · 로그 펼침은 창 1026 → 1032(+6) · 로그 창 150 → 147, 이미 한도에 닿아 있던 상태는 창 높이 그대로 · 로그 창이 9px 줄고 하단 줄이 9px 위로).
# 하단 줄 컨트롤 좌표와 배치 계산식(Get-TabToggleLayout)은 그대로입니다 - 하단 줄은 Bottom 앵커로 따라가고, 계산은 아래의 실측 footerGap(36)을 받습니다
$form.Size = New-Object System.Drawing.Size(560, 881)   # 폭 616→560 (2026-08-04 시안 확정 - 문구·배치 불변, 폭 상수만 축소)
# 세로 크기 조절 가능: 로그 영역이 창 크기에 맞춰 늘어나고 줄어듭니다 (Anchor 설정 참고)
$form.FormBorderStyle = 'Sizable'
$form.MinimumSize = New-Object System.Drawing.Size(560, 700)
$form.MaximizeBox = $true
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
# 창/작업표시줄 아이콘: exe 실행은 추출된 app.ico, 저장소에서 직접 실행하면 icons\app.ico (2026-10 아이콘 폴더로 이동)
$appIconPath = Join-Path $scriptRoot 'app.ico'
if (-not (Test-Path -LiteralPath $appIconPath)) { $appIconPath = Join-Path $scriptRoot 'icons\app.ico' }
if (Test-Path -LiteralPath $appIconPath) {
  try { $form.Icon = New-Object System.Drawing.Icon($appIconPath) } catch { }
}

# --- 상태 표시 ---
$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(15, 12)
$lblStatus.Size = New-Object System.Drawing.Size(514, 26)
$lblStatus.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
$lblStatus.Text = '대기 중'
$lblStatus.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($lblStatus)

# --- 대분류: [전투 | 생활] (v2.0.0 - 2026-08-05 시안 확정. 상태줄 아래·반복 그룹 위) ---
# 활성 쪽 = 시작 버튼과 같은 꿀색 강조 (스타일은 Update-MainCategoryVisual 이 담당 -
# Apply-HoneyTheme 가 모든 버튼을 일반 스타일로 덮으므로 테마 적용 '후' 반드시 재호출.
# 기본값 'battle' - 기존 사용자 화면 변화 없음. 전환 로직은 Set-MainCategory 단일 진입점.
$script:mainCategory = 'battle'
# 2026-08-15 '기타' 신설: 2버튼(254폭) → 3버튼(168폭), 총폭 514 불변 (시안 사용자 확정)
$btnCatBattle = New-Object System.Windows.Forms.Button
$btnCatBattle.Name = 'btnCatBattle'
$btnCatBattle.Text = '전투'
$btnCatBattle.Location = New-Object System.Drawing.Point(15, 44)
$btnCatBattle.Size = New-Object System.Drawing.Size(168, 32)
$form.Controls.Add($btnCatBattle)
$btnCatLife = New-Object System.Windows.Forms.Button
$btnCatLife.Name = 'btnCatLife'
$btnCatLife.Text = '생활'
$btnCatLife.Location = New-Object System.Drawing.Point(188, 44)
$btnCatLife.Size = New-Object System.Drawing.Size(168, 32)
$form.Controls.Add($btnCatLife)
$btnCatEtc = New-Object System.Windows.Forms.Button
$btnCatEtc.Name = 'btnCatEtc'
$btnCatEtc.Text = '기타'
$btnCatEtc.Location = New-Object System.Drawing.Point(361, 44)
$btnCatEtc.Size = New-Object System.Drawing.Size(168, 32)
$form.Controls.Add($btnCatEtc)
$btnCatBattle.Add_Click({ Set-MainCategory -Category 'battle' })
$btnCatLife.Add_Click({ Set-MainCategory -Category 'life' })
$btnCatEtc.Add_Click({ Set-MainCategory -Category 'etc' })
# 아이콘은 Button.Image 대신 Paint 로 '중앙 글자 바로 왼쪽'에 직접 그림 (2026-08-05 사용자
# 제보 반복 수렴: 묶음 중앙 = 글자 밀림 / 독립 정렬 = 아이콘이 구석에 붙어 글자와 멀어짐.
# 기본 정렬로는 '글자 정중앙 + 아이콘 인접' 조합이 불가 - 그리기 좌표를 글자 폭에서 계산)
$btnCatBattle.Add_Paint({ Invoke-MainCatButtonPaint -Sender $this -PaintArgs $_ })
$btnCatLife.Add_Paint({ Invoke-MainCatButtonPaint -Sender $this -PaintArgs $_ })
$btnCatEtc.Add_Paint({ Invoke-MainCatButtonPaint -Sender $this -PaintArgs $_ })

# --- 사용 승인 안내 (미승인일 때만 표시 - 설정 영역 위에 겹쳐 나타남, 팝업 아님) ---
# 높이 158: 대분류 버튼 줄 신설로 y144 의 시작 버튼 줄까지 덮어야 함 (리뷰 조건 A -
# 42+158 = 200 으로 콘텐츠 선택(190) 상단 10px 를 덮던 기존 범위도 유지)
$grpApproval = New-Object System.Windows.Forms.GroupBox
$grpApproval.Text = '사용 승인 필요'
$grpApproval.Location = New-Object System.Drawing.Point(15, 42)
$grpApproval.Size = New-Object System.Drawing.Size(514, 158)
$grpApproval.Visible = $false
$form.Controls.Add($grpApproval)

$lblApprovalMsg = New-Object System.Windows.Forms.Label
$lblApprovalMsg.Location = New-Object System.Drawing.Point(12, 20)
$lblApprovalMsg.Size = New-Object System.Drawing.Size(490, 34)
$lblApprovalMsg.Text = ''
$grpApproval.Controls.Add($lblApprovalMsg)

$txtApprovalCode = New-Object System.Windows.Forms.TextBox
$txtApprovalCode.Location = New-Object System.Drawing.Point(12, 58)
$txtApprovalCode.Size = New-Object System.Drawing.Size(490, 24)
$txtApprovalCode.ReadOnly = $true
$txtApprovalCode.Font = New-Object System.Drawing.Font('Consolas', 8)
$grpApproval.Controls.Add($txtApprovalCode)

$btnApprovalCopy = New-Object System.Windows.Forms.Button
$btnApprovalCopy.Text = '기기 코드 복사'
$btnApprovalCopy.Location = New-Object System.Drawing.Point(12, 86)
$btnApprovalCopy.Size = New-Object System.Drawing.Size(120, 26)
$grpApproval.Controls.Add($btnApprovalCopy)

$btnApprovalRecheck = New-Object System.Windows.Forms.Button
$btnApprovalRecheck.Text = '승인 다시 확인'
$btnApprovalRecheck.Location = New-Object System.Drawing.Point(140, 86)
$btnApprovalRecheck.Size = New-Object System.Drawing.Size(120, 26)
$grpApproval.Controls.Add($btnApprovalRecheck)

$btnApprovalCopy.Add_Click({
    # 클립보드 실패(원격 세션 등)에도 코드가 전달되도록 로그에도 함께 남깁니다
    try { [System.Windows.Forms.Clipboard]::SetText([string]$txtApprovalCode.Text) } catch { }
    Add-GuiLog ('[안내] 기기 코드: {0}' -f [string]$txtApprovalCode.Text)
    Add-GuiLog '[안내] 기기 코드를 복사했습니다 - 개발자에게 보내 주세요'
  })
$btnApprovalRecheck.Add_Click({
    Add-GuiLog '[안내] 사용 승인을 다시 확인합니다…'
    Start-ApprovalCheck
  })

# --- 반복 설정 (가로 한 줄로 압축) ---
$grpRepeat = New-Object System.Windows.Forms.GroupBox
$grpRepeat.Text = '반복'
$grpRepeat.Location = New-Object System.Drawing.Point(15, 84)   # 대분류 줄 신설로 +40 (v2.0.0)
$grpRepeat.Size = New-Object System.Drawing.Size(514, 52)
$form.Controls.Add($grpRepeat)

# 4번째 라디오('커스텀 반복')를 한 줄에 넣기 위해 기존 컨트롤들의 가로 배치를 압축했습니다
# (화면 좌표가 아닌 GUI 배치라 coordsVersion 과 무관)
$rbInfinite = New-Object System.Windows.Forms.RadioButton
$rbInfinite.Text = '무한 반복'
$rbInfinite.Location = New-Object System.Drawing.Point(15, 20)
$rbInfinite.Size = New-Object System.Drawing.Size(80, 22)
$rbInfinite.Checked = $true
$grpRepeat.Controls.Add($rbInfinite)

$rbCount = New-Object System.Windows.Forms.RadioButton
$rbCount.Text = '횟수 지정:'
$rbCount.Location = New-Object System.Drawing.Point(100, 20)
$rbCount.Size = New-Object System.Drawing.Size(80, 22)
$grpRepeat.Controls.Add($rbCount)

$numCount = New-Object System.Windows.Forms.NumericUpDown
$numCount.Location = New-Object System.Drawing.Point(180, 18)
$numCount.Size = New-Object System.Drawing.Size(55, 24)
$numCount.Minimum = 1
$numCount.Maximum = 9999
$numCount.Value = 2
$grpRepeat.Controls.Add($numCount)

$rbTime = New-Object System.Windows.Forms.RadioButton
$rbTime.Text = '시간 지정:'
$rbTime.Location = New-Object System.Drawing.Point(240, 20)
$rbTime.Size = New-Object System.Drawing.Size(80, 22)
$grpRepeat.Controls.Add($rbTime)

$dtpUntil = New-Object System.Windows.Forms.DateTimePicker
$dtpUntil.Format = 'Custom'
$dtpUntil.CustomFormat = 'HH:mm'
$dtpUntil.ShowUpDown = $true
$dtpUntil.Location = New-Object System.Drawing.Point(320, 18)
$dtpUntil.Size = New-Object System.Drawing.Size(66, 24)
$grpRepeat.Controls.Add($dtpUntil)

$rbTime.Add_CheckedChanged({
    # '시간 지정'을 고르면 시각 칸을 지금 시각으로 채웁니다 (2026-12-23 사용자 요청 - 전에는 지난번에 쓰던 시각이 그대로 보였음).
    # 켜질 때만 채웁니다 - 다른 방식으로 나갈 때와, 이미 켜져 있는데 다시 누를 때(이 이벤트가 나지 않음)는 맞춰 둔 시각이 그대로입니다.
    # Click 으로 바꾸지 마세요 - 라디오는 초점이 옮겨 오는 것만으로도 Click 이 나서, 누르지 않았는데 맞춰 둔 시각이 지워집니다 (2026-12-23 시험 창 확인).
    # 창 준비(uiReady) 전에는 채우지 않습니다 - 창을 열 때의 복원(Load-SettingsToUi)도 이 라디오를 켜는데, 그때는 저장된 시각이 남아야 합니다
    if ($rbTime.Checked -and $script:uiReady) { $dtpUntil.Value = Get-Date }
  })

# 커스텀 반복 (던전/어비스 실행 지원, 사냥터 미지원).
# 선택하면 상단 횟수/시간 입력은 비활성 - 반복 방식은 콘텐츠별 리스트의 '리스트 반복'이 담당합니다.
# 선택 여부는 config(customRepeat.enabled)에 영속화됩니다 (재시작 후 옛 단일 설정 오작동 방지).
$rbCustomRepeat = New-Object System.Windows.Forms.RadioButton
$rbCustomRepeat.Text = '커스텀 반복'
$rbCustomRepeat.Location = New-Object System.Drawing.Point(390, 20)
$rbCustomRepeat.Size = New-Object System.Drawing.Size(110, 22)
$rbCustomRepeat.Enabled = $false   # 던전/어비스 카테고리에서 활성 (updateCategoryPanels 가 제어)
$grpRepeat.Controls.Add($rbCustomRepeat)

$rbCustomRepeat.Add_CheckedChanged({
    # 커스텀 선택 시 상단 횟수/시간 입력 비활성 (택일 관계 - 반복은 하단 '리스트 반복'이 담당)
    $numCount.Enabled = -not $rbCustomRepeat.Checked
    $dtpUntil.Enabled = -not $rbCustomRepeat.Checked
    if (-not $script:crSwitching) {
      # 카테고리 전환에 의한 표시상 폴백/복원(crSwitching)이 아닌 '실제 선택 변경'만 의도로 기억/저장
      $script:customEnabledWish = [bool]$rbCustomRepeat.Checked
      if ($script:uiReady -and -not $script:crLoading) { Save-CustomRepeatToConfig }
    }
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# --- 제어 버튼 (한 줄) ---
$btnStart = New-Object System.Windows.Forms.Button
$btnStart.Text = $startButtonText
$btnStart.Location = New-Object System.Drawing.Point(15, 144)   # 대분류 줄 신설로 +40 (v2.0.0)
$btnStart.Size = New-Object System.Drawing.Size(150, 38)
$btnStart.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$btnStart.BackColor = [System.Drawing.Color]::FromArgb(70, 160, 90)
$btnStart.ForeColor = [System.Drawing.Color]::White
$btnStart.FlatStyle = 'Flat'
$form.Controls.Add($btnStart)

# 중지 버튼 2개는 평소 숨겨져 있다가 실행 중에만 시작 버튼 자리부터 나타납니다
# (대기 중 중지 오클릭 / 실행 중 시작 오클릭 방지 - Set-UiRunning 이 전환)
$btnSafeStop = New-Object System.Windows.Forms.Button
$btnSafeStop.Text = ("안전 중지(F9)" + [Environment]::NewLine + "(회차 완료 후)")
$btnSafeStop.Location = New-Object System.Drawing.Point(15, 144)   # 대분류 줄 신설로 +40 (v2.0.0)
$btnSafeStop.Size = New-Object System.Drawing.Size(210, 38)
$btnSafeStop.Enabled = $false
$btnSafeStop.Visible = $false
$form.Controls.Add($btnSafeStop)

$btnKill = New-Object System.Windows.Forms.Button
$btnKill.Text = '즉시 중지(F10)'
$btnKill.Location = New-Object System.Drawing.Point(231, 144)   # 대분류 줄 신설로 +40 (v2.0.0)
$btnKill.Size = New-Object System.Drawing.Size(150, 38)
$btnKill.Enabled = $false
$btnKill.Visible = $false
$form.Controls.Add($btnKill)

# 선택한 콘텐츠에 맞는 사용 설명서 팝업 (어비스 설명서 / 던전 설명서 - 카테고리에 따라 자동 전환)
$btnManual = New-Object System.Windows.Forms.Button
$btnManual.Text = '어비스 설명서'
$btnManual.Location = New-Object System.Drawing.Point(413, 144)   # 대분류 줄 신설로 +40 (v2.0.0)
$btnManual.Size = New-Object System.Drawing.Size(116, 38)
$form.Controls.Add($btnManual)

$btnManual.Add_Click({
    # 생활 대분류: 숨겨진 전투 라디오 상태보다 mainCategory 를 먼저 검사 (리뷰 조건 G)
    if ($script:mainCategory -eq 'life') {
      # v2.0.0 에서 채집 8종이 실제로 배포됐는데 이 안내만 '준비 중'으로 남아 있었습니다
      # (2026-08-10 10차 점검). 사용자가 기능을 안 쓰거나 사용법을 못 찾게 만드는 문구입니다.
      # 지금 41줄로 한도를 다 썼습니다 - 줄을 더하려면 먼저 줄여 주세요 (1920x1080 · 배율 150% 화면에 다 들어가는 줄 수 - 회귀 test_time_until_mode 의 T4-e 10)
      $lifeManualText = "채집 자동화 사용법`n`n" +
      "[지원 범위]`n" +
      " - 채집 8종: 일상 채집 / 나무 베기 / 광석 캐기 / 약초 채집 / 양털 깎기 /`n" +
      "   추수 / 호미질 / 곤충 채집`n" +
      " - 낚시와 가공은 아직 지원하지 않습니다 (고르면 시작 전에 안내로 막습니다)`n`n" +
      "[사용법]`n" +
      " 1. 대분류에서 [생활]을 고르고, 채집 스킬과 대상을 고릅니다.`n" +
      " 2. 캐릭터는 아무 데나 서 있어도 됩니다 (이동은 자동).`n" +
      " 3. [시작]을 누릅니다.`n`n" +
      "[한 사이클 흐름]`n" +
      " 퀘스트 확인 → C(내 정보) → 생활 스킬 → 대상 선택 → 가까운 위치 찾기`n" +
      " → 자동 이동 → 채집 → 다 캐면 1회 완료`n" +
      " 도중에 끊기면 세지 않고 다시 캡니다. 네 번 모두 끊기면 멈춥니다.`n`n" +
      "[설정]`n" +
      " - 진행 없음 한도: 수량이 늘지 않는 채로 견디는 시간입니다.`n" +
      "   총 시간 제한이 아니므로, 먼 대상에서 멈추면 이 값을 늘리면 됩니다.`n`n" +
      "[반복 - 시간 지정]`n" +
      " - 지정한 시각이 지나면 새 사이클을 시작하지 않습니다.`n" +
      "   그 전에 시작한 사이클은 다 캘 때까지(1회 완료)`n" +
      "   하고 멈추므로 지정 시각보다 늦게 끝납니다`n" +
      "   (대상·수량·이동 거리에 따라 수 분~수십 분).`n" +
      " - '시간 지정'을 고르면 지금 시각이 들어갑니다.`n" +
      "   끝낼 시각으로 바꿔 주세요.`n" +
      " - 오늘 그 시각이 이미 지났으면 내일 그 시각으로 잡습니다.`n`n" +
      "[커스텀 반복]`n" +
      " 채집 스킬을 섞어 리스트를 짜고 항목마다 반복 횟수를 정할 수 있습니다.`n" +
      " 진행 위치는 저장되어 다시 켜도 이어집니다.`n`n" +
      "[알아 둘 점]`n" +
      " - 스킬 레벨이 모자란 대상은 못 캡니다 (안내에 적힘).`n" +
      " - 빈 병 같은 준비물은 미리 사 두세요. 떨어지면 알리고 멈춥니다.`n" +
      " - 가방이 가득 찬 것은 알아보지 못해 끊긴 것으로 보고 다시 해 봅니다.`n" +
      " - 다른 대상의 채집이 진행 중이면 방해하지 않고 최대 3분 기다립니다.`n" +
      " - 다른 창이 게임을 가리면 기다렸다가, 손을 뗀 지`n" +
      "   1분(설정에서 바꿈) 뒤 게임을 올려 이어 갑니다."
      [System.Windows.Forms.MessageBox]::Show($lifeManualText, '생활 설명서',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
      return
    }
    # 기타(고양이 상인) 설명서 (2026-08-15)
    if ($script:mainCategory -eq 'etc') {
      $etcManualText = "냥코인 뽑기 사용법`n`n" +
      "[동작]`n" +
      " - 고양이 상인의 물음표 카드를 골드로 구매해 정체를 공개합니다.`n" +
      " - 카드에서 '도둑 고양이'가 나오면 현상금(냥코인)을 받습니다.`n" +
      " - 가격표가 다 사라지면 자동으로 [다시 뽑기]를 눌러 새 판을 엽니다.`n" +
      " - 우상단 냥코인 잔량이 '목표 냥코인' 이상이 되면 스스로 멈춥니다.`n`n" +
      "[사용법]`n" +
      " 1. 게임에서 고양이 상인의 '뽑기' 화면을 엽니다.`n" +
      " 2. 목표 냥코인을 정합니다.`n" +
      " 3. (선택) '최대 사용 골드'를 켜면 그만큼 쓴 뒤 멈춥니다.`n" +
      " 4. [시작]을 누릅니다.`n`n" +
      "[주의]`n" +
      " - 카드 구매에 골드가 실제로 소모됩니다.`n" +
      " - 냥코인은 확률로 나오므로 목표가 크면 골드가 많이 들 수 있습니다.`n" +
      "   '최대 사용 골드' 옵션을 켜 두는 것을 권장합니다.`n" +
      " - 다른 창이 게임을 가리면 기다렸다가, 손을 뗀 지`n" +
      "   1분(설정에서 바꿈) 뒤 게임을 올려 이어 갑니다."
      [System.Windows.Forms.MessageBox]::Show($etcManualText, '기타 설명서',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
      return
    }
    # 모든 설명서 공통 머리말 (콘텐츠와 무관하게 동일 - 사냥터·던전·심층·어비스 설명서가 함께 씀)
    # 끝의 '[반복 - 시간 지정]' 문단은 전투의 시간 지정 규칙 설명입니다 (시간 지정 '그 판까지' 설계 2.6). 생활 설명서는 같은 머리글의
    # 생활 문단('사이클' 말투)을 자기 글에 따로 두고(생활 확장 설계 v3 2.5), 기타 설명서에는 없습니다(반복 설정 숨김 - 해당 없음).
    # '넘침은 최대 한 판' 같은 표현은 쓰지 않습니다 - 파티원은 파티장이 계속 시작하면 그 판들까지 따라가는 예외가 있음
    # (사용자 결정 10-02 Q1: 그 예외는 수용, '두 PC 지정 시각 차이' 안내는 넣지 않음 - 파티원 PC 의 반복 조건 한 문장만 2026-12-12
    #  결정으로 어비스 설명서의 파티원 문단 끝에 둡니다)
    $manualCommon = "이 매크로는 게임 화면을 캡처해 글자를 읽는(OCR) 방식으로 동작합니다.`n" +
    "화면 비율/크기가 기준과 다르면 OCR 인식이 어긋나 오류가 발생할 수 있으니,`n" +
    "게임을 16:9 비율의 창 모드로 실행해 주세요.`n`n" +
    "[매크로 필수]`n" +
    " - OCR 언어 필요: 한국어(ko), 영어(en-US)`n" +
    " - OCR이 없으면 최초 [시작] 시 자동 설치합니다`n" +
    "   (영어는 백그라운드 설치, 10~15분 소요될 수 있음)`n" +
    " - 단축키: F9 = 시작 / 안전 중지, F10 = 즉시 중지`n" +
    "   (게임 화면에서도 동작합니다)`n" +
    " - 다른 창이 게임을 가리면 기다렸다가, 손을 뗀 지`n" +
    "   1분(설정에서 바꿈) 뒤 게임을 올려 이어 갑니다.`n`n" +
    "[반복 - 시간 지정]`n" +
    " - 지정한 시각이 지나면 새 판을 시작하지 않습니다. 그 전에 시작한 판은`n" +
    "   끝까지 하고 멈추므로 지정 시각보다 늦게 끝납니다.`n" +
    " - 멈추는 모습은 횟수 지정의 마지막 판과 같습니다: 던전·심층·파티원은`n" +
    "   '나가기'로 필드에 나와 멈추고, 어비스 혼자하기·파티장은 선택 화면,`n" +
    "   사냥터는 첫 화면에서 멈춥니다.`n" +
    " - 파티원은 파티장이 다음 판을 이미 시작했으면 그 판까지 따라간 뒤 나옵니다.`n" +
    " - '시간 지정'을 고르면 지금 시각이 들어갑니다.`n" +
    "   끝낼 시각으로 바꿔 주세요.`n" +
    " - 오늘 그 시각이 이미 지났으면 내일 그 시각으로 잡습니다.`n`n"
    if ($rbCatHunting.Checked) {
      $manualText = $manualCommon +
      "[사냥터 자동화 사용법]`n" +
      " 1) 게임을 창 모드로 변경합니다.`n" +
      " 2) 원하는 사냥터의 석상을 클릭하여 사냥터 구역 선택 화면을 열어둡니다.`n" +
      "    임무 목록을 내려 두었다면 맨 위로 올려 주세요.`n" +
      " 3) [시작] 버튼을 클릭 후 마우스를 잠시 움직이지 마세요.`n`n" +
      " - '은동전 사용'을 켜야 시작할 수 있습니다.`n" +
      "   한 판에 은동전 10개, 더블 루팅까지 쓰면 20개가 듭니다.`n" +
      " - 은동전이 모자라면 사냥터에서 나가 스스로 마칩니다.`n" +
      "   10 ~ 19개일 때 더블 루팅만 빼고 이어 가려면`n" +
      "   '더블 루팅 불가 시 소탕만 계속'을 켜 두세요.`n" +
      " - '매우 어려움'은 일부 사냥터에만 있습니다.`n" +
      "   고른 난이도가 없으면 들어가지 않고 멈춥니다."
      [System.Windows.Forms.MessageBox]::Show($manualText, '사냥터 설명서',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
      return
    }
    if ($rbCatDungeon.Checked) {
      $manualText = $manualCommon +
      "[던전 자동화 사용법]`n" +
      " 1) 게임을 창 모드로 변경합니다.`n" +
      " 2) 원하는 던전의 석상을 클릭하여 던전 구역 선택 화면을 열어둡니다.`n" +
      " 3) [시작] 버튼을 클릭 후 마우스를 잠시 움직이지 마세요.`n" +
      "※ 게임의 '자동 재도전'이 켜져 있으면 끄고 들어갑니다.`n" +
      "   (소탕을 끈 화면에만 나오는 스위치입니다)`n`n" +
      "[커스텀 반복]`n" +
      " - 반복에서 '커스텀 반복'을 선택하면 리스트에 추가한 항목(난이도+구역+은동전)을`n" +
      "   위에서부터 순서대로 1판씩 실행합니다 (같은 항목을 여러 번 추가하면 그만큼 반복).`n" +
      " - 시작 시 열어 둔 던전 하나에서만 동작합니다 (리스트에 던전 구분 없음).`n" +
      " - 1차 버전은 매칭 설정과 무관하게 '우연한 만남'으로 진행합니다.`n" +
      " - 은동전 항목은 실제로 은동전이 소모되니 잔량을 확인해 주세요."
      [System.Windows.Forms.MessageBox]::Show($manualText, '던전 설명서',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    } elseif ($rbCatDeep.Checked) {
      $manualText = $manualCommon +
      "[심층던전 자동화 사용법]`n" +
      " 1) 게임을 창 모드로 변경합니다.`n" +
      " 2) 원하는 심층던전의 석상을 클릭하여 구역 선택 화면을 열어둡니다.`n" +
      " 3) [시작] 버튼을 클릭 후 마우스를 잠시 움직이지 마세요.`n" +
      "※ 게임의 '자동 재도전'이 켜져 있으면 끄고 들어갑니다.`n" +
      "   (소탕을 끈 화면에만 나오는 스위치입니다)`n`n" +
      "[던전과 다른 점]`n" +
      " - 입장 재화가 마족공물입니다 (소탕: 어려움 1개 / 매우 어려움 2개, 더블 루팅 없음).`n" +
      " - 난이도는 어려움만 있고, 주마다 심층던전 1곳에만 '매우 어려움'이 열립니다.`n" +
      " - '매우 어려움'을 고르면 이번 주 매우 어려움 던전의 화면을 열어 두세요.`n" +
      "   그 구역을 자동 채택해 반복합니다 (구역 설정 무시).`n`n" +
      "[커스텀 반복]`n" +
      " - 리스트에 추가한 항목(구역+마족공물)을 위에서부터 순서대로 1판씩 실행합니다.`n" +
      " - 시작 시 열어 둔 심층던전 하나에서만 동작하며 난이도는 어려움 고정입니다.`n" +
      " - 마족공물 항목은 실제로 공물이 소모되니 잔량을 확인해 주세요."
      [System.Windows.Forms.MessageBox]::Show($manualText, '심층던전 설명서',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    } else {
      # 어비스 설명서. 파티원 문단은 파티원 상태 기계 D(⑥e)에 맞춘 문구입니다 (사용자 결정 09-30 D4 - D1 과 맞춤:
      # 입장 요청마다(클리어 뒤 포함) '준비 완료'를 누르고 이어 가며, 정지 사유에서만 '나가기'로 필드에 나온 뒤 멈춤).
      # 옛 문구는 클리어마다 보상 화면에서 나가던 옛 흐름의 설명이라 바꿨습니다. 파티장 문단은 파티장 '다시 하기'(구현 단위 ⑥d)에 맞춘 문구이고,
      # 파티원 문단 끝의 반복 조건 문장은 2026-12-12 사용자 결정입니다.
      # 글을 늘릴 때는 원문 줄 수를 봅니다 - 한도는 41줄이고 test_time_until_mode 가 지킵니다 (2026-12-27 에 39줄 · 심층 41줄). 상자의 글 폭은 321px 로 정해져 있어 긴 줄은 접힙니다.
      # 앞줄에 이어 붙여도 넘친 글이 다시 접혀, 보이는 줄은 거의 줄지 않습니다. 접은 높이가 작업 영역을 넘을 때만 상자가 넓어져 원문 한 줄이 한 줄로 보입니다.
      # 높이는 13px x 보이는 줄 수 + 127px 입니다 (2026-12-23 실측). 배율 150% 의 1920x1080 은 패널이 1280x720(작업 영역 672px)으로 보므로 원문 41줄(660px)까지 들어가고 37줄은 608px 입니다 (150% 는 계산 - 실물로 본 것은 아님).
      $manualText = $manualCommon +
      "[어비스 사용법]`n" +
      " 1) 게임을 창 모드로 변경합니다.  2) [시작] 버튼을 클릭해주세요.  3) 마우스를 잠시 움직이지 마세요.`n" +
      "    - 어비스 던전 선택 화면에서 [시작] 시 가장 안정적`n" +
      "※ 매칭 '파티' · 역할 '파티장': 파티를 먼저 짠 상태에서 시작하세요.`n" +
      "   입장하기 뒤 파티원 전원이 준비되면 입장하고, 클리어 뒤에는 '다시 하기'로 이어 갑니다.`n" +
      "   (인원이 부족해도 채우지 않고 '도전하기'로 그대로 들어갑니다)`n" +
      "   마지막 회차·안전 중지·지정 시간이면 '나가기'로 던전 밖에 나온 뒤 멈춥니다 ('다시 하기'를 누른 뒤의`n" +
      "   안전 중지는 그 판까지 마치고 멈춥니다). 파티원이 300초(기본값) 안에 준비하지 않으면 멈춥니다.`n" +
      "※ 매칭 '파티' · 역할 '파티원': 파티를 짠 상태에서 시작하세요 (필드·보상 화면 어디서든).`n" +
      "   파티장이 입장을 요청하면 '준비 완료'를 누르고 따라 들어가며, 클리어 뒤에는`n" +
      "   보상 화면에서 다음 요청을 기다렸다가 '준비 완료'를 누르고 이어 갑니다 (준비 패널을 접어 두면 다시 펼침).`n" +
      "   마지막 회차·안전 중지·지정 시간, 그리고 파티장 요청이 '클리어 대기(초)' 동안 없으면`n" +
      "   '나가기'로 필드에 나온 뒤 멈춥니다 - 마지막 회차는 파티장 PC 를 먼저 멈추세요.`n" +
      "   파티원 PC 의 반복 조건(횟수·지정 시각)은 파티장과 같거나 더 길게 두세요 -`n" +
      "   파티원이 먼저 멈추면 파티장은 다음 판 준비를 300초 기다린 뒤 멈춥니다."
      [System.Windows.Forms.MessageBox]::Show($manualText, '어비스 설명서',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    }
  })

# --- 콘텐츠 선택 (종류: 어비스/던전/심층던전) ---
$grpContent = New-Object System.Windows.Forms.GroupBox
$grpContent.Text = '콘텐츠 선택'
$grpContent.Location = New-Object System.Drawing.Point(15, 190)   # 대분류 줄 신설로 +40 (v2.0.0)
$grpContent.Size = New-Object System.Drawing.Size(514, 52)
$form.Controls.Add($grpContent)

# --- 콘텐츠 상세 설정 (입장 방식 / 난이도 / 세부 던전) ---
$grpContentDetail = New-Object System.Windows.Forms.GroupBox
$grpContentDetail.Text = '콘텐츠 상세 설정'
$grpContentDetail.Location = New-Object System.Drawing.Point(15, 250)   # 대분류 줄 신설로 +40 (v2.0.0. 탭 이하 배치는 Bottom 기준 자동)
$grpContentDetail.Size = New-Object System.Drawing.Size(514, 122)
$form.Controls.Add($grpContentDetail)

# 1줄: 콘텐츠 종류 (라디오 그룹 분리를 위해 Panel 로 감쌈)
$pnlCategory = New-Object System.Windows.Forms.Panel
$pnlCategory.Location = New-Object System.Drawing.Point(15, 20)
$pnlCategory.Size = New-Object System.Drawing.Size(524, 26)
$grpContent.Controls.Add($pnlCategory)

$rbCatAbyss = New-Object System.Windows.Forms.RadioButton
$rbCatAbyss.Text = '어비스'
$rbCatAbyss.Location = New-Object System.Drawing.Point(0, 2)
$rbCatAbyss.Size = New-Object System.Drawing.Size(80, 22)
$rbCatAbyss.Checked = $true
$pnlCategory.Controls.Add($rbCatAbyss)

$rbCatDungeon = New-Object System.Windows.Forms.RadioButton
$rbCatDungeon.Text = '던전'
$rbCatDungeon.Location = New-Object System.Drawing.Point(100, 2)
$rbCatDungeon.Size = New-Object System.Drawing.Size(70, 22)
$pnlCategory.Controls.Add($rbCatDungeon)

$rbCatDeep = New-Object System.Windows.Forms.RadioButton
$rbCatDeep.Text = '심층던전'
$rbCatDeep.Location = New-Object System.Drawing.Point(180, 2)
$rbCatDeep.Size = New-Object System.Drawing.Size(100, 22)
$pnlCategory.Controls.Add($rbCatDeep)

$rbCatHunting = New-Object System.Windows.Forms.RadioButton
$rbCatHunting.Text = '사냥터'
$rbCatHunting.Location = New-Object System.Drawing.Point(290, 2)
$rbCatHunting.Size = New-Object System.Drawing.Size(130, 22)
$pnlCategory.Controls.Add($rbCatHunting)

# 상세 설정 1줄: 입장 방식 (혼자하기 / 함께하기)
$pnlMode = New-Object System.Windows.Forms.Panel
$pnlMode.Location = New-Object System.Drawing.Point(15, 20)
$pnlMode.Size = New-Object System.Drawing.Size(524, 26)
$grpContentDetail.Controls.Add($pnlMode)

$rbModeSolo = New-Object System.Windows.Forms.RadioButton
$rbModeSolo.Text = '혼자하기'
$rbModeSolo.Location = New-Object System.Drawing.Point(0, 2)
$rbModeSolo.Size = New-Object System.Drawing.Size(90, 22)
$rbModeSolo.Checked = $true
$pnlMode.Controls.Add($rbModeSolo)

$rbModeParty = New-Object System.Windows.Forms.RadioButton
$rbModeParty.Text = '함께하기'
$rbModeParty.Location = New-Object System.Drawing.Point(140, 2)
$rbModeParty.Size = New-Object System.Drawing.Size(200, 22)
$pnlMode.Controls.Add($rbModeParty)

# 상세 설정 2줄 왼쪽: 던전 선택 (펼침 목록). 시즌3부터 던전이 여섯 곳이라 라디오로는 한 줄에 안 들어갑니다 (2026-12-23 사용자가 시안에서 고른 모양 - 던전과 난이도를
#      한 줄에 나란히, 이름 맨 앞에 시즌). 목록은 던전 표($script:abyssDungeonTable)가 원본입니다. 난이도보다 먼저 만듭니다 - 난이도 목록이 고른 던전을 봅니다.
$pnlDungeon = New-Object System.Windows.Forms.Panel
$pnlDungeon.Location = New-Object System.Drawing.Point(15, 52)
$pnlDungeon.Size = New-Object System.Drawing.Size(235, 26)
$grpContentDetail.Controls.Add($pnlDungeon)

$lblDungeon = New-Object System.Windows.Forms.Label
$lblDungeon.Text = '던전:'
$lblDungeon.Location = New-Object System.Drawing.Point(0, 5)
$lblDungeon.Size = New-Object System.Drawing.Size(42, 20)
$pnlDungeon.Controls.Add($lblDungeon)

$cboDungeon = New-Object System.Windows.Forms.ComboBox
$cboDungeon.Location = New-Object System.Drawing.Point(45, 1)
$cboDungeon.Size = New-Object System.Drawing.Size(188, 24)
$cboDungeon.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($dungeonTableName in $script:abyssDungeonTable.Keys) { [void]$cboDungeon.Items.Add((Get-AbyssDungeonLabel -Dungeon $dungeonTableName)) }
$cboDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '허상의 정박지')
$pnlDungeon.Controls.Add($cboDungeon)

# 상세 설정 2줄 오른쪽: 난이도 선택 (펼침 목록). 워커가 상세 화면에서 그 난이도 단추를 찾아 누릅니다.
#      '게임 그대로'는 난이도를 건드리지 않고 현재 선택된 상태로 입장.
#      난이도가 늘거나 줄면 던전 표만 고칩니다 (자리로 가려 찾는 난이도라면 워커의 Resolve-AbyssDifficultyPills 도).
$pnlDifficulty = New-Object System.Windows.Forms.Panel
$pnlDifficulty.Location = New-Object System.Drawing.Point(258, 52)
$pnlDifficulty.Size = New-Object System.Drawing.Size(250, 26)
$grpContentDetail.Controls.Add($pnlDifficulty)

$lblDifficulty = New-Object System.Windows.Forms.Label
$lblDifficulty.Text = '난이도:'
$lblDifficulty.Location = New-Object System.Drawing.Point(0, 5)
$lblDifficulty.Size = New-Object System.Drawing.Size(52, 20)
$pnlDifficulty.Controls.Add($lblDifficulty)

$cboDifficulty = New-Object System.Windows.Forms.ComboBox
$cboDifficulty.Location = New-Object System.Drawing.Point(58, 1)
$cboDifficulty.Size = New-Object System.Drawing.Size(150, 24)
$cboDifficulty.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
# 난이도 목록은 고른 던전과 입장 방식에 따라 달라집니다(Get-AbyssDifficultyOptions). 던전이나 방식을 바꾸면 목록을 갈아끼우고,
# 선택 중이던 난이도가 새 목록에 없으면 그 던전의 가장 높은 난이도로 바꿉니다(Resolve-AbyssDifficulty - 바뀐 값이 바로 옆에 보여 로그는 남기지 않음).
$updateDifficultyItems = {
  $currentDifficulty = [string]$cboDifficulty.SelectedItem
  $pickedDungeon = ConvertFrom-AbyssDungeonLabel -Label ([string]$cboDungeon.SelectedItem)
  $cboDifficulty.Items.Clear()
  foreach ($difficultyName in @(Get-AbyssDifficultyOptions -Dungeon $pickedDungeon -Party ([bool]$rbModeParty.Checked))) {
    [void]$cboDifficulty.Items.Add($difficultyName)
  }
  $cboDifficulty.SelectedItem = (Resolve-AbyssDifficulty -Dungeon $pickedDungeon -Difficulty $currentDifficulty -Party ([bool]$rbModeParty.Checked))
}
& $updateDifficultyItems
$pnlDifficulty.Controls.Add($cboDifficulty)

$cboDungeon.Add_SelectedIndexChanged({ & $updateDifficultyItems })
$rbModeSolo.Add_CheckedChanged({
    & $updateDifficultyItems
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })
$rbModeParty.Add_CheckedChanged({
    & $updateDifficultyItems
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# 함께하기 전용 매칭 방식 줄 (우연한 만남 / 파티 찾기 / 파티). 함께하기를 선택하면 던전·난이도 줄
# 아래에 나타납니다 - 매칭 '파티'면 바로 아래 역할 줄이 붙어 두 줄
# (역할 '파티원'은 던전·난이도 줄을 숨기고 매칭·역할 줄을 그 자리부터 올림. 배치는 updateCategoryPanels - 2026-12-10 ⑥b).
$pnlAbyssMatching = New-Object System.Windows.Forms.Panel
$pnlAbyssMatching.Location = New-Object System.Drawing.Point(15, 84)
$pnlAbyssMatching.Size = New-Object System.Drawing.Size(524, 26)
$pnlAbyssMatching.Visible = $false
$grpContentDetail.Controls.Add($pnlAbyssMatching)

$lblAbyssMatching = New-Object System.Windows.Forms.Label
$lblAbyssMatching.Text = '매칭:'
$lblAbyssMatching.Location = New-Object System.Drawing.Point(0, 5)
$lblAbyssMatching.Size = New-Object System.Drawing.Size(52, 20)
$pnlAbyssMatching.Controls.Add($lblAbyssMatching)

$rbAbyssChance = New-Object System.Windows.Forms.RadioButton
$rbAbyssChance.Text = '우연한 만남'
$rbAbyssChance.Location = New-Object System.Drawing.Point(58, 2)
$rbAbyssChance.Size = New-Object System.Drawing.Size(110, 22)
$rbAbyssChance.Checked = $true
$pnlAbyssMatching.Controls.Add($rbAbyssChance)

$rbAbyssFindParty = New-Object System.Windows.Forms.RadioButton
$rbAbyssFindParty.Text = '파티 찾기'
$rbAbyssFindParty.Location = New-Object System.Drawing.Point(190, 2)
$rbAbyssFindParty.Size = New-Object System.Drawing.Size(85, 22)
$pnlAbyssMatching.Controls.Add($rbAbyssFindParty)

# 직접 짠 파티로 도는 매칭 - 파티장 / 파티원은 바로 아래 역할 줄에서 고릅니다
# (⑥b 전에는 파티장 · 파티원이 매칭 라디오 둘이었음 - config 는 매칭 '파티' + dungeons.partyRole, 2026-12-10 ⑥b)
$rbAbyssParty = New-Object System.Windows.Forms.RadioButton
$rbAbyssParty.Text = '파티'
$rbAbyssParty.Location = New-Object System.Drawing.Point(280, 2)
$rbAbyssParty.Size = New-Object System.Drawing.Size(60, 22)
$pnlAbyssMatching.Controls.Add($rbAbyssParty)

# 매칭 '파티' 전용 역할 줄 (파티장 = 입장하기 클릭 주도 / 파티원 = 준비·따라가기 전담 - 2026-12-10 ⑥b).
# 매칭이 '파티'일 때만 매칭 줄 바로 아래에 보입니다(배치는 updateCategoryPanels). 라디오는 부모 패널마다 따로 묶이므로
# 매칭 라디오와 서로 끄지 않고, 줄을 숨겨도 Checked 가 남아 다음 '파티' 선택 때 고른 역할이 그대로 보입니다.
# 콘텐츠 상세 그룹의 직속 자식으로 둡니다 - 실행 중 잠금(Set-UiRunning 이 직속 자식을 하나씩 잠그고 되살림)과 테마(Apply-HoneyTheme 의
# 자식 재귀)를 손대지 않고 받게. 그룹 밖(폼 등)에 두면 실행 중 잠금을 못 받고, 매칭 패널 안에 넣으면 높이 26 패널에 잘려 안 보입니다
$pnlAbyssPartyRole = New-Object System.Windows.Forms.Panel
$pnlAbyssPartyRole.Location = New-Object System.Drawing.Point(15, 110)
$pnlAbyssPartyRole.Size = New-Object System.Drawing.Size(524, 26)
$pnlAbyssPartyRole.Visible = $false
$grpContentDetail.Controls.Add($pnlAbyssPartyRole)

$lblAbyssPartyRole = New-Object System.Windows.Forms.Label
$lblAbyssPartyRole.Text = '역할:'
$lblAbyssPartyRole.Location = New-Object System.Drawing.Point(0, 5)
$lblAbyssPartyRole.Size = New-Object System.Drawing.Size(52, 20)
$pnlAbyssPartyRole.Controls.Add($lblAbyssPartyRole)

$rbAbyssRoleLeader = New-Object System.Windows.Forms.RadioButton
$rbAbyssRoleLeader.Text = '파티장'
$rbAbyssRoleLeader.Location = New-Object System.Drawing.Point(58, 2)
$rbAbyssRoleLeader.Size = New-Object System.Drawing.Size(110, 22)
$rbAbyssRoleLeader.Checked = $true
$pnlAbyssPartyRole.Controls.Add($rbAbyssRoleLeader)

$rbAbyssRoleMember = New-Object System.Windows.Forms.RadioButton
$rbAbyssRoleMember.Text = '파티원'
$rbAbyssRoleMember.Location = New-Object System.Drawing.Point(190, 2)
$rbAbyssRoleMember.Size = New-Object System.Drawing.Size(85, 22)
$pnlAbyssPartyRole.Controls.Add($rbAbyssRoleMember)

# ============================================================
#  '던전' 카테고리 전용 상세 설정 (콘텐츠 선택에서 '던전'을 고르면 아래 패널들이 표시되고
#  어비스용 패널은 숨겨집니다. 전체 자동화 구현: 선택 → 옵션 → 입장 → 클리어 → 다시 하기 반복)
# ============================================================
# 1줄: 난이도 (일반 / 어려움)
$pnlNdDifficulty = New-Object System.Windows.Forms.Panel
$pnlNdDifficulty.Location = New-Object System.Drawing.Point(15, 20)
$pnlNdDifficulty.Size = New-Object System.Drawing.Size(524, 26)
$pnlNdDifficulty.Visible = $false
$grpContentDetail.Controls.Add($pnlNdDifficulty)

$lblNdDifficulty = New-Object System.Windows.Forms.Label
$lblNdDifficulty.Text = '난이도:'
$lblNdDifficulty.Location = New-Object System.Drawing.Point(0, 5)
$lblNdDifficulty.Size = New-Object System.Drawing.Size(52, 20)
$pnlNdDifficulty.Controls.Add($lblNdDifficulty)

$rbNdNormal = New-Object System.Windows.Forms.RadioButton
$rbNdNormal.Text = '일반'
$rbNdNormal.Location = New-Object System.Drawing.Point(58, 2)
$rbNdNormal.Size = New-Object System.Drawing.Size(60, 22)
$rbNdNormal.Checked = $true
$pnlNdDifficulty.Controls.Add($rbNdNormal)

$rbNdHard = New-Object System.Windows.Forms.RadioButton
$rbNdHard.Text = '어려움'
$rbNdHard.Location = New-Object System.Drawing.Point(128, 2)
$rbNdHard.Size = New-Object System.Drawing.Size(75, 22)
$pnlNdDifficulty.Controls.Add($rbNdHard)

# 매우 어려움은 서리 계곡에만 없습니다 (2026-12-23 실측 - 룬다·피오드에는 시즌3 업데이트로 생김).
# 없는 던전에서 선택하면 글자 탐색 실패 → 선택 확정 검증이 막아 잘못 입장하지 않습니다.
$rbNdVeryHard = New-Object System.Windows.Forms.RadioButton
$rbNdVeryHard.Text = '매우 어려움'
$rbNdVeryHard.Location = New-Object System.Drawing.Point(213, 2)
$rbNdVeryHard.Size = New-Object System.Drawing.Size(105, 22)
$pnlNdDifficulty.Controls.Add($rbNdVeryHard)

# 2줄: 스테이지 (1-1 ~ 2-3 드롭다운. 새 스테이지가 나오면 목록에 추가)
$pnlNdStage = New-Object System.Windows.Forms.Panel
$pnlNdStage.Location = New-Object System.Drawing.Point(15, 52)
$pnlNdStage.Size = New-Object System.Drawing.Size(524, 26)
$pnlNdStage.Visible = $false
$grpContentDetail.Controls.Add($pnlNdStage)

$lblNdStage = New-Object System.Windows.Forms.Label
$lblNdStage.Text = '구역:'
$lblNdStage.Location = New-Object System.Drawing.Point(0, 5)
$lblNdStage.Size = New-Object System.Drawing.Size(62, 20)
$pnlNdStage.Controls.Add($lblNdStage)

$cboNdStage = New-Object System.Windows.Forms.ComboBox
$cboNdStage.Location = New-Object System.Drawing.Point(68, 1)
$cboNdStage.Size = New-Object System.Drawing.Size(100, 24)
$cboNdStage.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($ndChapter in 1..2) {
  foreach ($ndStep in 1..3) { [void]$cboNdStage.Items.Add("$ndChapter-$ndStep") }
}
$cboNdStage.SelectedIndex = 0
$pnlNdStage.Controls.Add($cboNdStage)

# 3줄: 은동전 사용 (체크하면 바로 옆에 더블 루팅 선택이 나타남)
$pnlNdCoin = New-Object System.Windows.Forms.Panel
$pnlNdCoin.Location = New-Object System.Drawing.Point(15, 84)
$pnlNdCoin.Size = New-Object System.Drawing.Size(524, 26)
$pnlNdCoin.Visible = $false
$grpContentDetail.Controls.Add($pnlNdCoin)

$chkNdCoin = New-Object System.Windows.Forms.CheckBox
$chkNdCoin.Text = '은동전 사용'
$chkNdCoin.Location = New-Object System.Drawing.Point(0, 2)
$chkNdCoin.Size = New-Object System.Drawing.Size(105, 22)
$pnlNdCoin.Controls.Add($chkNdCoin)

$chkNdDoubleLoot = New-Object System.Windows.Forms.CheckBox
$chkNdDoubleLoot.Text = '더블 루팅'
$chkNdDoubleLoot.Location = New-Object System.Drawing.Point(125, 2)
$chkNdDoubleLoot.Size = New-Object System.Drawing.Size(95, 22)
$chkNdDoubleLoot.Visible = $false
$pnlNdCoin.Controls.Add($chkNdDoubleLoot)

# 비커스텀 던전도 커스텀 항목과 같은 2단계 소진 대응 라디오를 사용합니다.
# 저장 키(continueWithoutCoin/continueSweepOnly)는 구버전 config 호환을 위해 그대로 유지합니다.
$pnlNdExhaust = New-Object System.Windows.Forms.Panel
$pnlNdExhaust.Location = New-Object System.Drawing.Point(15, 116)
$pnlNdExhaust.Size = New-Object System.Drawing.Size(524, 26)
$pnlNdExhaust.Visible = $false
$grpContentDetail.Controls.Add($pnlNdExhaust)

$lblNdExhaust = New-Object System.Windows.Forms.Label
$lblNdExhaust.Text = '동전 소진 시(잔량 10 미만):'
$lblNdExhaust.Location = New-Object System.Drawing.Point(0, 5)
$lblNdExhaust.Size = New-Object System.Drawing.Size(175, 20)
$pnlNdExhaust.Controls.Add($lblNdExhaust)

$rbNdExhaustStop = New-Object System.Windows.Forms.RadioButton
$rbNdExhaustStop.Text = '멈춤'
$rbNdExhaustStop.Location = New-Object System.Drawing.Point(180, 2)
$rbNdExhaustStop.Size = New-Object System.Drawing.Size(60, 22)
$rbNdExhaustStop.Checked = $true
$pnlNdExhaust.Controls.Add($rbNdExhaustStop)

$rbNdExhaustGo = New-Object System.Windows.Forms.RadioButton
$rbNdExhaustGo.Text = '미사용으로 진행'
$rbNdExhaustGo.Location = New-Object System.Drawing.Point(245, 2)
$rbNdExhaustGo.Size = New-Object System.Drawing.Size(135, 22)
$pnlNdExhaust.Controls.Add($rbNdExhaustGo)

$pnlNdNoDouble = New-Object System.Windows.Forms.Panel
$pnlNdNoDouble.Location = New-Object System.Drawing.Point(15, 142)
$pnlNdNoDouble.Size = New-Object System.Drawing.Size(524, 26)
$pnlNdNoDouble.Visible = $false
$grpContentDetail.Controls.Add($pnlNdNoDouble)

$lblNdNoDouble = New-Object System.Windows.Forms.Label
$lblNdNoDouble.Text = '더블 루팅 불가 시(잔량 10~19):'
$lblNdNoDouble.Location = New-Object System.Drawing.Point(0, 5)
$lblNdNoDouble.Size = New-Object System.Drawing.Size(195, 20)
$pnlNdNoDouble.Controls.Add($lblNdNoDouble)

$rbNdNoDoubleStop = New-Object System.Windows.Forms.RadioButton
$rbNdNoDoubleStop.Text = '멈춤'
$rbNdNoDoubleStop.Location = New-Object System.Drawing.Point(200, 2)
$rbNdNoDoubleStop.Size = New-Object System.Drawing.Size(60, 22)
$rbNdNoDoubleStop.Checked = $true
$pnlNdNoDouble.Controls.Add($rbNdNoDoubleStop)

$rbNdNoDoubleSweep = New-Object System.Windows.Forms.RadioButton
$rbNdNoDoubleSweep.Text = '소탕만 진행'
$rbNdNoDoubleSweep.Location = New-Object System.Drawing.Point(265, 2)
$rbNdNoDoubleSweep.Size = New-Object System.Drawing.Size(110, 22)
$pnlNdNoDouble.Controls.Add($rbNdNoDoubleSweep)

# 더블 루팅을 해제하면 해당하지 않는 두 번째 단계는 기본값(멈춤)으로 되돌립니다.
$chkNdDoubleLoot.Add_CheckedChanged({
    if (-not $chkNdDoubleLoot.Checked) { $rbNdNoDoubleStop.Checked = $true }
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# 은동전 사용을 해제하면 숨겨지는 소진 대응도 기본값(멈춤)으로 되돌립니다.
$chkNdCoin.Add_CheckedChanged({
    $chkNdDoubleLoot.Visible = $chkNdCoin.Checked
    if (-not $chkNdCoin.Checked) {
      $chkNdDoubleLoot.Checked = $false
      $rbNdExhaustStop.Checked = $true
      $rbNdNoDoubleStop.Checked = $true
    }
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# ============================================================
#  '심층던전' 카테고리 전용 상세 설정 (던전과 동일 구조 - 재화만 마족공물 1/2개,
#  난이도는 어려움 고정 + 주간 매우 어려움(이번 주 단일 구역) 선택형. 2026-07-27 실측 스펙)
# ============================================================
# 1줄: 난이도 (어려움 / 주간 매우 어려움)
$pnlDdDifficulty = New-Object System.Windows.Forms.Panel
$pnlDdDifficulty.Location = New-Object System.Drawing.Point(15, 20)
$pnlDdDifficulty.Size = New-Object System.Drawing.Size(524, 26)
$pnlDdDifficulty.Visible = $false
$grpContentDetail.Controls.Add($pnlDdDifficulty)

$lblDdDifficulty = New-Object System.Windows.Forms.Label
$lblDdDifficulty.Text = '난이도:'
$lblDdDifficulty.Location = New-Object System.Drawing.Point(0, 5)
$lblDdDifficulty.Size = New-Object System.Drawing.Size(52, 20)
$pnlDdDifficulty.Controls.Add($lblDdDifficulty)

$rbDdHard = New-Object System.Windows.Forms.RadioButton
$rbDdHard.Text = '어려움'
$rbDdHard.Location = New-Object System.Drawing.Point(58, 2)
$rbDdHard.Size = New-Object System.Drawing.Size(75, 22)
$rbDdHard.Checked = $true
$pnlDdDifficulty.Controls.Add($rbDdHard)

# 주간 매우 어려움: 주마다 심층던전 1곳에만 열리는 단일 구역 - 이번 주 던전의 '매우 어려움'
# 화면을 열어 두면 그 구역을 자동 채택해 반복합니다 (구역 설정 무시)
$rbDdWeeklyVeryHard = New-Object System.Windows.Forms.RadioButton
$rbDdWeeklyVeryHard.Text = '매우 어려움'
$rbDdWeeklyVeryHard.Location = New-Object System.Drawing.Point(143, 2)
$rbDdWeeklyVeryHard.Size = New-Object System.Drawing.Size(110, 22)
$pnlDdDifficulty.Controls.Add($rbDdWeeklyVeryHard)

# 2줄: 구역 (표시는 D1-1 형식, 저장은 내부 표현 1-1)
$pnlDdStage = New-Object System.Windows.Forms.Panel
$pnlDdStage.Location = New-Object System.Drawing.Point(15, 52)
$pnlDdStage.Size = New-Object System.Drawing.Size(524, 26)
$pnlDdStage.Visible = $false
$grpContentDetail.Controls.Add($pnlDdStage)

$lblDdStage = New-Object System.Windows.Forms.Label
$lblDdStage.Text = '구역:'
$lblDdStage.Location = New-Object System.Drawing.Point(0, 5)
$lblDdStage.Size = New-Object System.Drawing.Size(52, 20)
$pnlDdStage.Controls.Add($lblDdStage)

$cboDdStage = New-Object System.Windows.Forms.ComboBox
$cboDdStage.Location = New-Object System.Drawing.Point(68, 1)
$cboDdStage.Size = New-Object System.Drawing.Size(100, 24)
$cboDdStage.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($ddChapter in 1..2) {
  foreach ($ddStep in 1..3) { [void]$cboDdStage.Items.Add("D$ddChapter-$ddStep") }
}
$cboDdStage.SelectedIndex = 0
$pnlDdStage.Controls.Add($cboDdStage)

# 3줄: 마족공물 사용 (소탕 카드 - 어려움 1개/매우 어려움 2개 소모. 해제 시 무료 입장)
$pnlDdTribute = New-Object System.Windows.Forms.Panel
$pnlDdTribute.Location = New-Object System.Drawing.Point(15, 84)
$pnlDdTribute.Size = New-Object System.Drawing.Size(524, 26)
$pnlDdTribute.Visible = $false
$grpContentDetail.Controls.Add($pnlDdTribute)

$chkDdTribute = New-Object System.Windows.Forms.CheckBox
$chkDdTribute.Text = '마족공물 사용 (소탕)'
$chkDdTribute.Location = New-Object System.Drawing.Point(0, 2)
$chkDdTribute.Size = New-Object System.Drawing.Size(160, 22)
$pnlDdTribute.Controls.Add($chkDdTribute)

# 4줄: 공물 소진 대응 (던전의 은동전 소진 대응과 동일 의미)
$pnlDdExhaust = New-Object System.Windows.Forms.Panel
$pnlDdExhaust.Location = New-Object System.Drawing.Point(15, 116)
$pnlDdExhaust.Size = New-Object System.Drawing.Size(524, 26)
$pnlDdExhaust.Visible = $false
$grpContentDetail.Controls.Add($pnlDdExhaust)

$lblDdExhaust = New-Object System.Windows.Forms.Label
$lblDdExhaust.Text = '공물 소진 시:'
$lblDdExhaust.Location = New-Object System.Drawing.Point(0, 5)
$lblDdExhaust.Size = New-Object System.Drawing.Size(100, 20)
$pnlDdExhaust.Controls.Add($lblDdExhaust)

$rbDdExhaustStop = New-Object System.Windows.Forms.RadioButton
$rbDdExhaustStop.Text = '멈춤'
$rbDdExhaustStop.Location = New-Object System.Drawing.Point(105, 2)
$rbDdExhaustStop.Size = New-Object System.Drawing.Size(60, 22)
$rbDdExhaustStop.Checked = $true
$pnlDdExhaust.Controls.Add($rbDdExhaustStop)

$rbDdExhaustGo = New-Object System.Windows.Forms.RadioButton
$rbDdExhaustGo.Text = '미사용으로 진행'
$rbDdExhaustGo.Location = New-Object System.Drawing.Point(170, 2)
$rbDdExhaustGo.Size = New-Object System.Drawing.Size(135, 22)
$pnlDdExhaust.Controls.Add($rbDdExhaustGo)

# 5줄: 매칭 (우연한 만남 / 파티 찾기 - 던전과 동일)
$pnlDdMatching = New-Object System.Windows.Forms.Panel
$pnlDdMatching.Location = New-Object System.Drawing.Point(15, 148)
$pnlDdMatching.Size = New-Object System.Drawing.Size(524, 26)
$pnlDdMatching.Visible = $false
$grpContentDetail.Controls.Add($pnlDdMatching)

$lblDdMatching = New-Object System.Windows.Forms.Label
$lblDdMatching.Text = '매칭:'
$lblDdMatching.Location = New-Object System.Drawing.Point(0, 5)
$lblDdMatching.Size = New-Object System.Drawing.Size(52, 20)
$pnlDdMatching.Controls.Add($lblDdMatching)

$rbDdChance = New-Object System.Windows.Forms.RadioButton
$rbDdChance.Text = '우연한 만남'
$rbDdChance.Location = New-Object System.Drawing.Point(58, 2)
$rbDdChance.Size = New-Object System.Drawing.Size(105, 22)
$rbDdChance.Checked = $true
$pnlDdMatching.Controls.Add($rbDdChance)

$rbDdFindParty = New-Object System.Windows.Forms.RadioButton
$rbDdFindParty.Text = '파티 찾기'
$rbDdFindParty.Location = New-Object System.Drawing.Point(173, 2)
$rbDdFindParty.Size = New-Object System.Drawing.Size(95, 22)
$pnlDdMatching.Controls.Add($rbDdFindParty)

# 주간 매우 어려움 선택 시 구역 콤보는 의미가 없어 비활성화합니다 (화면 기준 자동 채택)
$rbDdWeeklyVeryHard.Add_CheckedChanged({
    $cboDdStage.Enabled = -not $rbDdWeeklyVeryHard.Checked
  })

# ============================================================
#  '사냥터' 카테고리 전용 상세 설정 (특정 사냥터에 매이지 않는 범용 방식 -
#  사용자가 원하는 사냥터의 첫 화면을 열어 두면 그 사냥터로 동작합니다)
# ============================================================
# 1줄: 난이도 (일반 / 어려움 / 매우 어려움)
$pnlHtDifficulty = New-Object System.Windows.Forms.Panel
$pnlHtDifficulty.Location = New-Object System.Drawing.Point(15, 20)
$pnlHtDifficulty.Size = New-Object System.Drawing.Size(524, 26)
$pnlHtDifficulty.Visible = $false
$grpContentDetail.Controls.Add($pnlHtDifficulty)

$lblHtDifficulty = New-Object System.Windows.Forms.Label
$lblHtDifficulty.Text = '난이도:'
$lblHtDifficulty.Location = New-Object System.Drawing.Point(0, 5)
$lblHtDifficulty.Size = New-Object System.Drawing.Size(52, 20)
$pnlHtDifficulty.Controls.Add($lblHtDifficulty)

$rbHtNormal = New-Object System.Windows.Forms.RadioButton
$rbHtNormal.Text = '일반'
$rbHtNormal.Location = New-Object System.Drawing.Point(58, 2)
$rbHtNormal.Size = New-Object System.Drawing.Size(60, 22)
$rbHtNormal.Checked = $true
$pnlHtDifficulty.Controls.Add($rbHtNormal)

$rbHtHard = New-Object System.Windows.Forms.RadioButton
$rbHtHard.Text = '어려움'
$rbHtHard.Location = New-Object System.Drawing.Point(128, 2)
$rbHtHard.Size = New-Object System.Drawing.Size(75, 22)
$pnlHtDifficulty.Controls.Add($rbHtHard)

# 매우 어려움은 일부 사냥터에만 있습니다. 없는 사냥터에서 고르면 워커가 글자를 찾지 못해
# 누르지 않고 멈춥니다 (코드 4 - 2026-08-13 사고 뒤로 '지금 난이도로 진행' 을 없앰).
$rbHtVeryHard = New-Object System.Windows.Forms.RadioButton
$rbHtVeryHard.Text = '매우 어려움'
$rbHtVeryHard.Location = New-Object System.Drawing.Point(213, 2)
$rbHtVeryHard.Size = New-Object System.Drawing.Size(105, 22)
$pnlHtDifficulty.Controls.Add($rbHtVeryHard)

# 2줄: 공물(은동전 10개) 사용 + 소진 대응
$pnlHtCoin = New-Object System.Windows.Forms.Panel
$pnlHtCoin.Location = New-Object System.Drawing.Point(15, 52)
$pnlHtCoin.Size = New-Object System.Drawing.Size(524, 26)
$pnlHtCoin.Visible = $false
$grpContentDetail.Controls.Add($pnlHtCoin)

$chkHtCoin = New-Object System.Windows.Forms.CheckBox
$chkHtCoin.Text = '은동전 사용'
$chkHtCoin.Location = New-Object System.Drawing.Point(0, 2)
$chkHtCoin.Size = New-Object System.Drawing.Size(105, 22)
$pnlHtCoin.Controls.Add($chkHtCoin)

$chkHtDoubleLoot = New-Object System.Windows.Forms.CheckBox
$chkHtDoubleLoot.Text = '더블 루팅'
$chkHtDoubleLoot.Location = New-Object System.Drawing.Point(125, 2)
$chkHtDoubleLoot.Size = New-Object System.Drawing.Size(95, 22)
$chkHtDoubleLoot.Visible = $false
$pnlHtCoin.Controls.Add($chkHtDoubleLoot)

# 사냥터 소진 대응 (사용자 결정 2026-07-18): '소진 시 미사용으로 계속'은 없습니다 -
# 은동전이 10개 미만이면 사냥터에서 나가서 자동화를 마칩니다. 단 '더블 루팅 불가 시
# 소탕만 계속'은 유지: 잔량 10~19개면 더블 루팅만 끄고 소탕(10개)으로 계속합니다.
$chkHtLootFallback = New-Object System.Windows.Forms.CheckBox
$chkHtLootFallback.Text = '더블 루팅 불가 시 소탕만 계속'
$chkHtLootFallback.Location = New-Object System.Drawing.Point(240, 2)
$chkHtLootFallback.Size = New-Object System.Drawing.Size(240, 22)
$chkHtLootFallback.Visible = $false
$chkHtLootFallback.Enabled = $false   # 더블 루팅을 켰을 때만 의미 있는 옵션이라 그때만 활성화
$pnlHtCoin.Controls.Add($chkHtLootFallback)

$chkHtDoubleLoot.Add_CheckedChanged({
    $chkHtLootFallback.Enabled = $chkHtDoubleLoot.Checked
    if (-not $chkHtDoubleLoot.Checked) { $chkHtLootFallback.Checked = $false }
  })

# 은동전 사용을 체크하면 더블 루팅/소탕만 계속이 나타나고, 해제하면 숨기면서 선택도 해제합니다
$chkHtCoin.Add_CheckedChanged({
    $chkHtDoubleLoot.Visible = $chkHtCoin.Checked
    $chkHtLootFallback.Visible = $chkHtCoin.Checked
    if (-not $chkHtCoin.Checked) {
      $chkHtDoubleLoot.Checked = $false
      $chkHtLootFallback.Checked = $false
    }
  })

# 3줄: 매칭 방식 (파티찾기 / 바로 입장)
$pnlHtParty = New-Object System.Windows.Forms.Panel
$pnlHtParty.Location = New-Object System.Drawing.Point(15, 84)
$pnlHtParty.Size = New-Object System.Drawing.Size(524, 26)
$pnlHtParty.Visible = $false
$grpContentDetail.Controls.Add($pnlHtParty)

$rbHtParty = New-Object System.Windows.Forms.RadioButton
$rbHtParty.Text = '파티찾기'
$rbHtParty.Location = New-Object System.Drawing.Point(0, 2)
$rbHtParty.Size = New-Object System.Drawing.Size(90, 22)
$rbHtParty.Checked = $true
$pnlHtParty.Controls.Add($rbHtParty)

$rbHtDirect = New-Object System.Windows.Forms.RadioButton
$rbHtDirect.Text = '바로 입장'
$rbHtDirect.Location = New-Object System.Drawing.Point(105, 2)
$rbHtDirect.Size = New-Object System.Drawing.Size(95, 22)
$pnlHtParty.Controls.Add($rbHtDirect)

# 4줄: 매칭 방식 (파티찾기 / 우연한 만남)
$pnlNdParty = New-Object System.Windows.Forms.Panel
$pnlNdParty.Location = New-Object System.Drawing.Point(15, 116)
$pnlNdParty.Size = New-Object System.Drawing.Size(524, 26)
$pnlNdParty.Visible = $false
$grpContentDetail.Controls.Add($pnlNdParty)

$rbNdChance = New-Object System.Windows.Forms.RadioButton
$rbNdChance.Text = '우연한 만남'
$rbNdChance.Location = New-Object System.Drawing.Point(0, 2)
$rbNdChance.Size = New-Object System.Drawing.Size(110, 22)
$rbNdChance.Checked = $true
$pnlNdParty.Controls.Add($rbNdChance)

$rbNdFindParty = New-Object System.Windows.Forms.RadioButton
$rbNdFindParty.Text = '파티찾기'
$rbNdFindParty.Location = New-Object System.Drawing.Point(125, 2)
$rbNdFindParty.Size = New-Object System.Drawing.Size(90, 22)
$pnlNdParty.Controls.Add($rbNdFindParty)

# ============================================================
#  '던전 + 커스텀 반복' 전용 리스트 빌더 (반복 그룹에서 '커스텀 반복'을 고르면 단일 모드
#  줄들 대신 아래 패널들이 표시됩니다. 리스트 편집은 즉시 config(customRepeat)에 저장)
# ============================================================
# 입력 줄: 난이도 + 스테이지 + 은동전 + 더블 루팅(은동전 체크 시만 표시).
# [추가] 버튼은 리스트 옆 버튼 열 최상단에 있습니다
$pnlCrInput = New-Object System.Windows.Forms.Panel
$pnlCrInput.Location = New-Object System.Drawing.Point(15, 20)
$pnlCrInput.Size = New-Object System.Drawing.Size(524, 26)
$pnlCrInput.Visible = $false
$grpContentDetail.Controls.Add($pnlCrInput)

$cboCrDifficulty = New-Object System.Windows.Forms.ComboBox
$cboCrDifficulty.Location = New-Object System.Drawing.Point(0, 1)
$cboCrDifficulty.Size = New-Object System.Drawing.Size(92, 24)   # '매우 어려움' 표시 폭 (2026-07-24)
$cboCrDifficulty.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($crDifficultyName in @('일반', '어려움', '매우 어려움')) { [void]$cboCrDifficulty.Items.Add($crDifficultyName) }
$cboCrDifficulty.SelectedIndex = 0
$pnlCrInput.Controls.Add($cboCrDifficulty)

$cboCrStage = New-Object System.Windows.Forms.ComboBox
$cboCrStage.Location = New-Object System.Drawing.Point(102, 1)
$cboCrStage.Size = New-Object System.Drawing.Size(70, 24)
$cboCrStage.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($crChapter in 1..2) {
  foreach ($crStep in 1..3) { [void]$cboCrStage.Items.Add("$crChapter-$crStep") }
}
$cboCrStage.SelectedIndex = 0
$pnlCrInput.Controls.Add($cboCrStage)

$chkCrCoin = New-Object System.Windows.Forms.CheckBox
$chkCrCoin.Text = '은동전'
$chkCrCoin.Location = New-Object System.Drawing.Point(182, 2)
$chkCrCoin.Size = New-Object System.Drawing.Size(70, 22)
$pnlCrInput.Controls.Add($chkCrCoin)

$chkCrDouble = New-Object System.Windows.Forms.CheckBox
$chkCrDouble.Text = '더블 루팅'
$chkCrDouble.Location = New-Object System.Drawing.Point(257, 2)
$chkCrDouble.Size = New-Object System.Drawing.Size(90, 22)
$chkCrDouble.Visible = $false   # 은동전 체크 시에만 표시 (단일 모드 chkNdCoin 과 동일한 동작)
$pnlCrInput.Controls.Add($chkCrDouble)

# 입력 줄 아래 라디오 줄 2개: '다음에 [추가]할 항목'의 소진/더블 불가 대응 속성입니다.
# 즉시 저장 대상이 아니라 [추가]로 리스트에 들어갈 때 항목별 속성으로 기록됩니다.
# 기본값 = 멈춤. 소진 줄은 은동전 체크 시, 더블 불가 줄은 더블 루팅 체크 시에만 표시
# (표시/배치는 updateCategoryPanels 가 제어 - 소진 줄이 위, 더블 불가 줄이 아래)
$pnlCrExhaust = New-Object System.Windows.Forms.Panel
$pnlCrExhaust.Location = New-Object System.Drawing.Point(15, 50)
$pnlCrExhaust.Size = New-Object System.Drawing.Size(524, 26)
$pnlCrExhaust.Visible = $false
$grpContentDetail.Controls.Add($pnlCrExhaust)

$lblCrExhaust = New-Object System.Windows.Forms.Label
$lblCrExhaust.Text = '동전 소진 시(잔량 10 미만):'
$lblCrExhaust.Location = New-Object System.Drawing.Point(0, 5)
# 폭 195 = 아래 '더블 루팅 불가 시' 라벨과 동일 - 두 줄의 라디오 시작 위치를 세로로 맞춥니다
$lblCrExhaust.Size = New-Object System.Drawing.Size(195, 20)
$pnlCrExhaust.Controls.Add($lblCrExhaust)

$rbCrExhaustStop = New-Object System.Windows.Forms.RadioButton
$rbCrExhaustStop.Text = '멈춤'
$rbCrExhaustStop.Location = New-Object System.Drawing.Point(200, 2)
$rbCrExhaustStop.Size = New-Object System.Drawing.Size(60, 22)
$rbCrExhaustStop.Checked = $true
$pnlCrExhaust.Controls.Add($rbCrExhaustStop)

$rbCrExhaustGo = New-Object System.Windows.Forms.RadioButton
$rbCrExhaustGo.Text = '미사용으로 진행'
$rbCrExhaustGo.Location = New-Object System.Drawing.Point(265, 2)
$rbCrExhaustGo.Size = New-Object System.Drawing.Size(135, 22)
$pnlCrExhaust.Controls.Add($rbCrExhaustGo)

$pnlCrNoDouble = New-Object System.Windows.Forms.Panel
$pnlCrNoDouble.Location = New-Object System.Drawing.Point(15, 76)
$pnlCrNoDouble.Size = New-Object System.Drawing.Size(524, 26)
$pnlCrNoDouble.Visible = $false
$grpContentDetail.Controls.Add($pnlCrNoDouble)

$lblCrNoDouble = New-Object System.Windows.Forms.Label
$lblCrNoDouble.Text = '더블 루팅 불가 시(잔량 10~19):'
$lblCrNoDouble.Location = New-Object System.Drawing.Point(0, 5)
$lblCrNoDouble.Size = New-Object System.Drawing.Size(195, 20)
$pnlCrNoDouble.Controls.Add($lblCrNoDouble)

$rbCrNoDoubleStop = New-Object System.Windows.Forms.RadioButton
$rbCrNoDoubleStop.Text = '멈춤'
$rbCrNoDoubleStop.Location = New-Object System.Drawing.Point(200, 2)
$rbCrNoDoubleStop.Size = New-Object System.Drawing.Size(60, 22)
$rbCrNoDoubleStop.Checked = $true
$pnlCrNoDouble.Controls.Add($rbCrNoDoubleStop)

$rbCrNoDoubleSweep = New-Object System.Windows.Forms.RadioButton
$rbCrNoDoubleSweep.Text = '소탕만 진행'
$rbCrNoDoubleSweep.Location = New-Object System.Drawing.Point(265, 2)
$rbCrNoDoubleSweep.Size = New-Object System.Drawing.Size(110, 22)
$pnlCrNoDouble.Controls.Add($rbCrNoDoubleSweep)

# 입력 줄의 은동전 체크: 더블 루팅 표시/해제 + 라디오 줄 표시 변경 (입력 줄 자체는 저장
# 대상이 아니라 저장 없음 - 항목은 [추가]를 눌러 리스트에 들어갈 때만 config 에 반영됩니다).
# 줄 표시가 바뀌면 리스트/하단 줄 위치와 그룹 높이를 updateCategoryPanels 로 재배치합니다
$chkCrCoin.Add_CheckedChanged({
    $chkCrDouble.Visible = $chkCrCoin.Checked
    if (-not $chkCrCoin.Checked) { $chkCrDouble.Checked = $false }
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })
$chkCrDouble.Add_CheckedChanged({
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# 리스트 (표 형태): 체크 / # / 난이도 / 구역 / 은동전(판당 소모량 - 더블 루팅 20개/소탕만 10개/미사용 0개)
#                 / 소진 시(진행·멈춤·—) / 더블 불가 시(소탕만·멈춤·—) - 뒤 2열은 항목별 소진 대응 속성
$lvCrList = New-Object System.Windows.Forms.ListView
$lvCrList.Location = New-Object System.Drawing.Point(15, 52)
$lvCrList.Size = New-Object System.Drawing.Size(392, 174)   # 아래끝을 [랜덤] 버튼 아래끝(listTop+174)과 일치 (2026-08-04 요청)
$lvCrList.View = [System.Windows.Forms.View]::Details
$lvCrList.GridLines = $true
$lvCrList.CheckBoxes = $true
$lvCrList.FullRowSelect = $true
$lvCrList.MultiSelect = $false
$lvCrList.HideSelection = $false
$lvCrList.Visible = $false
[void]$lvCrList.Columns.Add('', 28)
[void]$lvCrList.Columns.Add('#', 32)
[void]$lvCrList.Columns.Add('난이도', 74)   # '매우 어려움'까지 표시 (2026-07-24)
[void]$lvCrList.Columns.Add('구역', 44)
[void]$lvCrList.Columns.Add('은동전', 50)
[void]$lvCrList.Columns.Add('소진 시', 58)
[void]$lvCrList.Columns.Add('더블 불가 시', 82)
$grpContentDetail.Controls.Add($lvCrList)

# 0번(체크) 열 머리글 클릭 = 전체 선택/해제. WinForms ListView 에는 실제 머리글 체크박스가
# 없어 열 클릭으로 구현합니다 (요청사항의 '머리글 체크박스 칸 클릭' 스펙 충족).
$lvCrList.Add_ColumnClick({
    param($clickSender, $clickArgs)
    if ($script:running) { return }   # 실행 중엔 리스트가 스크롤용으로만 살아 있음 - 전체 토글 금지
    if ($clickArgs.Column -ne 0) { return }
    if ($lvCrList.Items.Count -eq 0) { return }
    $allChecked = $true
    foreach ($crRow in $lvCrList.Items) { if (-not $crRow.Checked) { $allChecked = $false; break } }
    $newState = -not $allChecked
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { foreach ($crRow in $lvCrList.Items) { $crRow.Checked = $newState } }
    finally { $script:crLoading = $prevLoading }
  })
# 실행 중 체크 토글 금지 (마우스·Space 키 전 경로 차단): 리스트가 스크롤용으로 살아 있어
# 클릭이 닿습니다. running 만 조건으로 - crLoading 을 넣으면 실행 중 가드가 우회될 여지
# (리뷰 계약. 세 커스텀 리스트 공통)
$lvCrList.Add_ItemCheck({
    param($checkSender, $checkArgs)
    if ($script:running) { $checkArgs.NewValue = $checkArgs.CurrentValue }
  })

# 리스트 옆 버튼 열: [추가] [삭제] [↑] [↓] 순서 (추가 = 입력 줄+라디오 줄의 현재 상태를
# 항목으로 리스트에 넣음 / 삭제 = 체크 항목 일괄 / ↑↓ = 선택한 1줄 이동).
# Top 값은 라디오 줄 표시에 따라 updateCategoryPanels 가 리스트와 함께 재배치합니다
$btnCrAdd = New-Object System.Windows.Forms.Button
$btnCrAdd.Text = '추가'
$btnCrAdd.Location = New-Object System.Drawing.Point(413, 52)
$btnCrAdd.Size = New-Object System.Drawing.Size(94, 30)
$btnCrAdd.Visible = $false
$grpContentDetail.Controls.Add($btnCrAdd)

$btnCrDelete = New-Object System.Windows.Forms.Button
$btnCrDelete.Text = '삭제(체크)'
$btnCrDelete.Location = New-Object System.Drawing.Point(413, 88)
$btnCrDelete.Size = New-Object System.Drawing.Size(94, 30)
$btnCrDelete.Visible = $false
$grpContentDetail.Controls.Add($btnCrDelete)

$btnCrUp = New-Object System.Windows.Forms.Button
$btnCrUp.Text = '↑ 위로'
$btnCrUp.Location = New-Object System.Drawing.Point(413, 124)
$btnCrUp.Size = New-Object System.Drawing.Size(94, 30)
$btnCrUp.Visible = $false
$grpContentDetail.Controls.Add($btnCrUp)

$btnCrDown = New-Object System.Windows.Forms.Button
$btnCrDown.Text = '↓ 아래로'
$btnCrDown.Location = New-Object System.Drawing.Point(413, 160)
$btnCrDown.Size = New-Object System.Drawing.Size(94, 30)
$btnCrDown.Visible = $false
$grpContentDetail.Controls.Add($btnCrDown)

# 랜덤 진행 토글 (2026-08-04 확정 시안: 버튼 열 5번째. 층 혼합 리스트면 비활성 - Update-CustomRandomMixGate)
$chkCrRandom = New-Object System.Windows.Forms.CheckBox
$chkCrRandom.Appearance = 'Button'
$chkCrRandom.Text = '랜덤'
$chkCrRandom.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$chkCrRandom.Location = New-Object System.Drawing.Point(413, 196)
$chkCrRandom.Size = New-Object System.Drawing.Size(94, 30)
$chkCrRandom.FlatStyle = 'Flat'
$chkCrRandom.FlatAppearance.BorderColor = $script:themeBorder
$chkCrRandom.FlatAppearance.BorderSize = 1
$chkCrRandom.UseVisualStyleBackColor = $false
$chkCrRandom.BackColor = $script:themeControl
$chkCrRandom.Visible = $false
$grpContentDetail.Controls.Add($chkCrRandom)
$chkCrRandom.Add_CheckedChanged({
    Update-CustomRandomToggleStyle -Toggle $chkCrRandom
    if ($script:uiReady -and -not $script:crLoading) {
      Save-CustomRandomOrder -SectionName 'customRepeat' -Enabled ([bool]$chkCrRandom.Checked)
    }
  })

$btnCrAdd.Add_Click({
    $crDifficultyValue = [string]$cboCrDifficulty.SelectedItem
    $crStageValue = [string]$cboCrStage.SelectedItem
    if (-not $crDifficultyValue -or -not $crStageValue) { return }
    # 소진/더블 대응 정규화: coin=false 면 둘 다 false, double=false 면 noDoubleSweep=false.
    # double=true + 멈춤(noDoubleSweep=false)이면 소진 분기에 도달할 수 없어 exhaustContinue 도
    # false 로 저장합니다 (리스트 '—' 표기 ↔ Get-CustomItemsFromList 역해석 false 와 일치 -
    # 여기서 true 를 남기면 리스트 재저장 때 값이 바뀌어 지문 불일치로 진행 기록이 날아감)
    $crCoinValue = [bool]$chkCrCoin.Checked
    $crDoubleValue = [bool]($crCoinValue -and $chkCrDouble.Checked)
    $crNoDoubleValue = [bool]($crDoubleValue -and $rbCrNoDoubleSweep.Checked)
    $crExhaustValue = [bool]($crCoinValue -and $rbCrExhaustGo.Checked -and
      ((-not $crDoubleValue) -or $crNoDoubleValue))
    # 추가 차단 (2026-07-20 사용자 확정): 마지막 항목 → 새 항목 전환이 게임에서 불가능한
    # 조합(2층→1층 / 1-3 아닌 1층→2층)이면 추가하지 않고 팝업으로 안내합니다.
    # 이 팝업은 사용자가 [추가]를 누른 직후에만 뜰 수 있어 무인 운용을 막지 않음 -
    # 'GUI 팝업 금지' 규칙의 명시적 예외 (CLAUDE.md 참고. 실행 중엔 상세 설정이 비활성이라
    # 자동화 도중에는 발생 불가). ↑↓ 이동/삭제는 재배치 중간 상태가 일시적으로 위반일 수
    # 있어 차단하지 않고 경고 로그 + 시작 게이트로만 잡습니다.
    $crExistingItems = @(Get-CustomItemsFromList)
    if ($crExistingItems.Count -gt 0) {
      $crLastItem = $crExistingItems[$crExistingItems.Count - 1]
      $crNewItem = [pscustomobject]@{
        difficulty = $crDifficultyValue; stage = $crStageValue
        coin = $crCoinValue; doubleLoot = $crDoubleValue
        exhaustContinue = $crExhaustValue; noDoubleSweep = $crNoDoubleValue
      }
      # 마지막→새 항목 한 쌍만 검사 (count/1바퀴로 호출해 순환 검사는 제외 - 기존 위반과 무관하게
      # 이번 추가가 만드는 전환만 판정)
      $crPairIssues = @(Get-CustomTransitionIssues -Items @($crLastItem, $crNewItem) `
          -ListRepeat 'count' -ListRepeatCount 1)
      if ($crPairIssues.Count -gt 0) {
        $crBlockText = ("이 순서로는 추가할 수 없습니다.`n`n" +
          "마지막 항목 '{0}' 다음에 '{1}' 항목은 올 수 없습니다.`n{2}" -f `
            (Get-CustomItemLabel -Item $crLastItem), (Get-CustomItemLabel -Item $crNewItem), `
            [string]$crPairIssues[0].Reason)
        Add-GuiLog ('[안내] 추가 차단: {0} → {1} - {2}' -f `
            (Get-CustomItemLabel -Item $crLastItem), (Get-CustomItemLabel -Item $crNewItem), `
            [string]$crPairIssues[0].Reason)
        [System.Windows.Forms.MessageBox]::Show($crBlockText, '커스텀 반복 - 추가 불가',
          [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        return
      }
    }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      Add-CustomListRow -Difficulty $crDifficultyValue -Stage $crStageValue `
        -Coin $crCoinValue -DoubleLoot $crDoubleValue `
        -ExhaustContinue $crExhaustValue -NoDoubleSweep $crNoDoubleValue
      Update-CustomListNumbers
    } finally { $script:crLoading = $prevLoading }
    if ($script:uiReady) { Save-CustomRepeatToConfig }
    # 전환 규칙 사전 경고: 지금 리스트에 불가능한 층 전환이 있으면 알려만 줍니다 (추가 자체는
    # 허용 - 이후 항목 추가로 위반이 해소될 수 있음. 최종 차단은 시작 버튼 게이트가 같은
    # 함수(Get-CustomTransitionIssues)로 수행)
    $crAddRepeat = $(if ($rbCrCount.Checked) { 'count' } else { 'infinite' })
    $crAddIssues = @(Get-CustomTransitionIssues -Items @(Get-CustomItemsFromList) `
        -ListRepeat $crAddRepeat -ListRepeatCount ([int]$numCrLaps.Value))
    foreach ($crAddIssue in $crAddIssues) {
      $crAddWrapTag = $(if ([bool]$crAddIssue.Wrap) { ' [바퀴 순환: 마지막 → 첫 항목]' } else { '' })
      Add-GuiLog ('[경고] {0} → {1}{2}: {3} - 이대로는 시작할 수 없습니다 (순서 조정 또는 뒤에 항목을 더 추가해 해소해 주세요).' -f `
          $crAddIssue.From, $crAddIssue.To, $crAddWrapTag, $crAddIssue.Reason)
    }
  })

$btnCrDelete.Add_Click({
    $checkedRows = @()
    foreach ($crRow in $lvCrList.Items) { if ($crRow.Checked) { $checkedRows += $crRow } }
    if ($checkedRows.Count -eq 0) {
      Add-GuiLog '[안내] 삭제할 항목의 앞 체크박스를 켠 뒤 [삭제(체크)]를 눌러 주세요. (첫 열 머리글 클릭 = 전체 선택/해제)'
      return
    }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      foreach ($crRow in $checkedRows) { $lvCrList.Items.Remove($crRow) }
      Update-CustomListNumbers
    } finally { $script:crLoading = $prevLoading }
    if ($script:uiReady) { Save-CustomRepeatToConfig }
  })

$btnCrUp.Add_Click({ Move-CustomListRow -Delta (-1) })
$btnCrDown.Add_Click({ Move-CustomListRow -Delta 1 })

# 하단 줄: 리스트 반복 (무한 / 횟수 N바퀴 - '바퀴' 표기로 상단 '횟수 지정'과 구분) + 진행 초기화
# (소진 대응은 항목별 속성으로 옮겨 전역 소진 대응 줄(pnlCrFallback)은 폐지됐습니다)
$pnlCrRepeat = New-Object System.Windows.Forms.Panel
$pnlCrRepeat.Location = New-Object System.Drawing.Point(15, 238)
$pnlCrRepeat.Size = New-Object System.Drawing.Size(494, 28)
$pnlCrRepeat.Visible = $false
$grpContentDetail.Controls.Add($pnlCrRepeat)

$lblCrRepeat = New-Object System.Windows.Forms.Label
$lblCrRepeat.Text = '리스트 반복:'
$lblCrRepeat.Location = New-Object System.Drawing.Point(0, 5)
$lblCrRepeat.Size = New-Object System.Drawing.Size(80, 20)
$pnlCrRepeat.Controls.Add($lblCrRepeat)

$rbCrInfinite = New-Object System.Windows.Forms.RadioButton
$rbCrInfinite.Text = '무한'
$rbCrInfinite.Location = New-Object System.Drawing.Point(85, 2)
$rbCrInfinite.Size = New-Object System.Drawing.Size(55, 22)
$rbCrInfinite.Checked = $true
$pnlCrRepeat.Controls.Add($rbCrInfinite)

$rbCrCount = New-Object System.Windows.Forms.RadioButton
$rbCrCount.Text = '횟수:'
$rbCrCount.Location = New-Object System.Drawing.Point(145, 2)
$rbCrCount.Size = New-Object System.Drawing.Size(60, 22)
$pnlCrRepeat.Controls.Add($rbCrCount)

$numCrLaps = New-Object System.Windows.Forms.NumericUpDown
$numCrLaps.Location = New-Object System.Drawing.Point(205, 0)
$numCrLaps.Size = New-Object System.Drawing.Size(50, 24)
$numCrLaps.Minimum = 1
$numCrLaps.Maximum = 999
$numCrLaps.Value = 1
$numCrLaps.Enabled = $false   # '횟수' 라디오를 골랐을 때만 활성
$pnlCrRepeat.Controls.Add($numCrLaps)

$lblCrLaps = New-Object System.Windows.Forms.Label
$lblCrLaps.Text = '바퀴'
$lblCrLaps.Location = New-Object System.Drawing.Point(258, 5)
$lblCrLaps.Size = New-Object System.Drawing.Size(35, 20)
$pnlCrRepeat.Controls.Add($lblCrLaps)

# 리스트에 필요한 은동전 합계 표시 (합산 Get-CustomCoinTotalPerLap / 갱신 Update-CustomCoinTotalLabel)
$lblCrCoinTotal = New-Object System.Windows.Forms.Label
$lblCrCoinTotal.Text = '바퀴당 은동전 0개'
$lblCrCoinTotal.Location = New-Object System.Drawing.Point(293, 5)
$lblCrCoinTotal.Size = New-Object System.Drawing.Size(119, 20)
$lblCrCoinTotal.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
$lblCrCoinTotal.AutoEllipsis = $true   # 항목이 많아 합계가 길어져도 두 줄로 깨지지 않게 (2026-08-08)
$lblCrCoinTotal.ForeColor = [System.Drawing.Color]::SteelBlue
$pnlCrRepeat.Controls.Add($lblCrCoinTotal)

$btnCrReset = New-Object System.Windows.Forms.Button
$btnCrReset.Text = '진행 초기화'
$btnCrReset.Location = New-Object System.Drawing.Point(414, 0)
$btnCrReset.Size = New-Object System.Drawing.Size(80, 26)
$pnlCrRepeat.Controls.Add($btnCrReset)

# 커스텀 설정 변경 = 즉시 저장 (ui.logFontSize 즉시 저장 패턴. 로딩 중에는 가드로 억제)
# 라디오 전환은 상대 버튼 CheckedChanged 도 발화하므로 '횟수' 버튼 하나로 켬/끔 전환을 모두 잡습니다
$rbCrCount.Add_CheckedChanged({
    $numCrLaps.Enabled = $rbCrCount.Checked
    if ($script:uiReady -and -not $script:crLoading) { Save-CustomRepeatToConfig }
  })
$numCrLaps.Add_ValueChanged({ if ($script:uiReady -and -not $script:crLoading) { Save-CustomRepeatToConfig } })
$btnCrReset.Add_Click({
    Reset-CustomProgress -SectionName 'customRepeat' `
      -LogMessage '[안내] 커스텀 반복 진행 기록을 초기화했습니다 - 다음 시작은 리스트 처음(1바퀴째 1번)부터입니다.'
  })

# ============================================================
#  '어비스 + 커스텀 반복' 목록/설정 화면
#  던전 커스텀과 별도 목록을 사용하되 진행 기록·완료 마커·오류 재시도 계약은 공용입니다.
# ============================================================
$pnlAcrInput = New-Object System.Windows.Forms.Panel
$pnlAcrInput.Location = New-Object System.Drawing.Point(15, 20)
$pnlAcrInput.Size = New-Object System.Drawing.Size(524, 26)
$pnlAcrInput.Visible = $false
$grpContentDetail.Controls.Add($pnlAcrInput)

$rbAcrSolo = New-Object System.Windows.Forms.RadioButton
$rbAcrSolo.Text = '혼자하기'
$rbAcrSolo.Location = New-Object System.Drawing.Point(0, 2)
$rbAcrSolo.Size = New-Object System.Drawing.Size(82, 22)
$rbAcrSolo.Checked = $true
$pnlAcrInput.Controls.Add($rbAcrSolo)

$rbAcrParty = New-Object System.Windows.Forms.RadioButton
$rbAcrParty.Text = '함께하기'
$rbAcrParty.Location = New-Object System.Drawing.Point(85, 2)
$rbAcrParty.Size = New-Object System.Drawing.Size(80, 22)
$pnlAcrInput.Controls.Add($rbAcrParty)

$lblAcrDifficulty = New-Object System.Windows.Forms.Label
$lblAcrDifficulty.Text = '난이도:'
$lblAcrDifficulty.Location = New-Object System.Drawing.Point(166, 5)
$lblAcrDifficulty.Size = New-Object System.Drawing.Size(44, 20)
$pnlAcrInput.Controls.Add($lblAcrDifficulty)

$cboAcrDifficulty = New-Object System.Windows.Forms.ComboBox
$cboAcrDifficulty.Location = New-Object System.Drawing.Point(210, 1)
$cboAcrDifficulty.Size = New-Object System.Drawing.Size(94, 24)
$cboAcrDifficulty.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$pnlAcrInput.Controls.Add($cboAcrDifficulty)

# 던전 목록은 단일 설정과 같은 표에서 채웁니다 (시즌 표기까지 보이게 폭을 넓히느라 앞의 '어비스:' 글자는 뺌 - 2026-12-23 시안 확정)
$cboAcrDungeon = New-Object System.Windows.Forms.ComboBox
$cboAcrDungeon.Location = New-Object System.Drawing.Point(310, 1)
$cboAcrDungeon.Size = New-Object System.Drawing.Size(186, 24)
$cboAcrDungeon.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($acrDungeonName in $script:abyssDungeonTable.Keys) {
  [void]$cboAcrDungeon.Items.Add((Get-AbyssDungeonLabel -Dungeon $acrDungeonName))
}
$cboAcrDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '허상의 정박지')
$pnlAcrInput.Controls.Add($cboAcrDungeon)

# 던전 · 방식을 바꾸면 난이도 목록을 갈아끼웁니다 (고른 난이도가 새 목록에 없으면 단일 설정과 같은 규칙)
$updateAcrDifficultyItems = {
  $currentAcrDifficulty = [string]$cboAcrDifficulty.SelectedItem
  $pickedAcrDungeon = ConvertFrom-AbyssDungeonLabel -Label ([string]$cboAcrDungeon.SelectedItem)
  $cboAcrDifficulty.Items.Clear()
  foreach ($acrDifficultyName in @(Get-AbyssDifficultyOptions -Dungeon $pickedAcrDungeon -Party ([bool]$rbAcrParty.Checked))) {
    [void]$cboAcrDifficulty.Items.Add($acrDifficultyName)
  }
  $cboAcrDifficulty.SelectedItem = (Resolve-AbyssDifficulty -Dungeon $pickedAcrDungeon -Difficulty $currentAcrDifficulty -Party ([bool]$rbAcrParty.Checked))
}
& $updateAcrDifficultyItems
$cboAcrDungeon.Add_SelectedIndexChanged({ & $updateAcrDifficultyItems })

# 함께하기에서만 표시되는 어비스 커스텀 매칭 줄 (파티원 모드는 목록 대상에서 제외).
$pnlAcrMatching = New-Object System.Windows.Forms.Panel
$pnlAcrMatching.Location = New-Object System.Drawing.Point(15, 50)
$pnlAcrMatching.Size = New-Object System.Drawing.Size(524, 26)
$pnlAcrMatching.Visible = $false
$grpContentDetail.Controls.Add($pnlAcrMatching)

$lblAcrMatching = New-Object System.Windows.Forms.Label
$lblAcrMatching.Text = '매칭:'
$lblAcrMatching.Location = New-Object System.Drawing.Point(0, 5)
$lblAcrMatching.Size = New-Object System.Drawing.Size(52, 20)
$pnlAcrMatching.Controls.Add($lblAcrMatching)

$rbAcrChance = New-Object System.Windows.Forms.RadioButton
$rbAcrChance.Text = '우연한 만남'
$rbAcrChance.Location = New-Object System.Drawing.Point(58, 2)
$rbAcrChance.Size = New-Object System.Drawing.Size(110, 22)
$rbAcrChance.Checked = $true
$pnlAcrMatching.Controls.Add($rbAcrChance)

$rbAcrFindParty = New-Object System.Windows.Forms.RadioButton
$rbAcrFindParty.Text = '파티 찾기'
$rbAcrFindParty.Location = New-Object System.Drawing.Point(185, 2)
$rbAcrFindParty.Size = New-Object System.Drawing.Size(95, 22)
$pnlAcrMatching.Controls.Add($rbAcrFindParty)

$rbAcrPartyLead = New-Object System.Windows.Forms.RadioButton
$rbAcrPartyLead.Text = '파티장'
$rbAcrPartyLead.Location = New-Object System.Drawing.Point(292, 2)
$rbAcrPartyLead.Size = New-Object System.Drawing.Size(120, 22)
$pnlAcrMatching.Controls.Add($rbAcrPartyLead)

# 잠긴(비활성) 라디오 위에서도 자동부활 체크박스처럼 설명이 뜨게 합니다.
# WinForms 는 비활성 컨트롤에 마우스 이벤트를 주지 않아 SetToolTip 이 통하지 않으므로,
# 부모 패널의 MouseMove 로 커서가 어느 라디오 영역에 있는지 직접 판정해 띄웁니다.
# 같은 컨트롤 위에서는 Show 를 다시 부르지 않아 깜박이지 않습니다(2026-07-22 실기 반영).
# 문구 둘 (2026-10-26 섞기 허용): 전체 고정 리스트(파티 찾기·파티장)는 같아야 한다는 안내, 섞을 수 있는 리스트(혼자하기·우연한 만남)는
# 파티 찾기·파티장만 막힌 이유. 지금 쓸 문구는 Update-AbyssInputLock 이 $script:acrLockTipText 에 고릅니다.
# 방식/매칭 칸 편집은 그 행만 바꿉니다(2026-10-27 - 칸 하나로 리스트 전체를 한 번에 바꾸던 일괄 변경은 없앰). 2026-10-28 사용자 결정으로 칸 편집은
# 막지 않으므로(Invoke-AcrCellEdit - 어긋나면 로그 경고 한 줄, 최종 차단은 시작 게이트) 리스트를 다른 방식·매칭으로 바꾸는 길은 칸에서 항목마다
# 바꾸기와 비우고 다시 추가하기 둘이고, 두 문구가 둘 다 안내합니다.
# 두 문구는 세 줄로 나눠 띄웁니다(2026-10-31 실기 사용자 소감 - 한 줄로 너무 길게 뜸. 같은 파일의 다른 툴팁처럼 `r`n 으로 직접 나눔 · 낱말은 10-30 결정 그대로).
$script:acrLockTipTextFixed = "리스트의 방식·매칭과 같아야 합니다.`r`n다른 방식·매칭으로 바꾸려면 리스트의 방식·매칭 칸을 항목마다 바꾸거나,`r`n리스트를 비우고 다시 추가해 주세요."
$script:acrLockTipTextMixable = "'파티 찾기'·'파티장'은 리스트의 모든 항목이 같은 매칭일 때만 쓸 수 있습니다.`r`n쓰려면 리스트의 방식·매칭 칸을 항목마다 그 매칭으로 바꾸거나,`r`n리스트를 비운 뒤 다시 추가해 주세요."
$script:acrLockTipText = $script:acrLockTipTextFixed
$acrLockTipMove = {
  param($tipSender, $tipArgs)
  if (-not $script:acrLockOn) { return }
  $tipHit = $null
  foreach ($tipCtl in $tipSender.Controls) {
    if ($tipCtl -is [System.Windows.Forms.RadioButton] -and (-not $tipCtl.Enabled) -and
      $tipCtl.Bounds.Contains($tipArgs.Location)) { $tipHit = $tipCtl; break }
  }
  if ($tipHit) {
    if ($script:acrTipShownFor -ne $tipHit) {
      $script:acrTipShownFor = $tipHit
      $toolTip.Show($script:acrLockTipText, $tipSender, $tipHit.Left, ($tipHit.Bottom + 2), 8000)
    }
  } elseif ($script:acrTipShownFor) {
    $script:acrTipShownFor = $null
    $toolTip.Hide($tipSender)
  }
}
$acrLockTipLeave = {
  param($tipSender, $tipArgs)
  if ($script:acrTipShownFor) {
    $script:acrTipShownFor = $null
    $toolTip.Hide($tipSender)
  }
}
foreach ($acrTipPanel in @($pnlAcrInput, $pnlAcrMatching)) {
  $acrTipPanel.Add_MouseMove($acrLockTipMove)
  $acrTipPanel.Add_MouseLeave($acrLockTipLeave)
}

# ============================================================
#  커스텀 리스트 셀 편집 오버레이 (2026-07-25): 셀 클릭 → 그 자리 드롭다운으로 수정.
#  에디터는 드롭다운이 열려 있는 동안만 존재합니다 (닫히면 즉시 숨김 - 스크롤/리사이즈
#  동기화 문제 원천 제거). 적용은 SelectionChangeCommitted 에서 '예약'(BeginInvoke)만 하고
#  DropDownClosed 는 숨기기만 합니다 (ESC/외부 클릭은 커밋 없이 닫힘 - 설계 합의).
# ============================================================
$script:cellEditCombo = New-Object System.Windows.Forms.ComboBox
$script:cellEditCombo.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$script:cellEditCombo.Visible = $false
$script:cellEditContext = $null
$script:cellEditSession = 0

$script:cellEditCombo.Add_SelectionChangeCommitted({
    $commitContext = $script:cellEditContext
    if (-not $commitContext -or $commitContext.Applied) { return }
    $commitContext.Applied = $true
    $commitContext.Value = [string]$script:cellEditCombo.SelectedItem
    # 이벤트 연쇄가 끝난 뒤 적용. 예약 시점의 세션을 클로저로 캡처해 오래된 callback 이
    # 새 편집 세션의 컨텍스트를 건드리지 못하게 합니다 (리뷰 지적).
    $commitSession = [int]$commitContext.Session
    $null = $script:cellEditCombo.BeginInvoke([Action] ({ Invoke-CellEditApply -ExpectedSession $commitSession }.GetNewClosure()))
  })
$script:cellEditCombo.Add_DropDownClosed({
    # 숨기기만 - 컨텍스트는 지우지 않습니다 (커밋된 편집의 지연 적용이 사용)
    Hide-CellEditCombo
  })

$cellEditMouseUp = {
  param($clickSender, $clickArgs)
  if ($clickArgs.Button -ne [System.Windows.Forms.MouseButtons]::Left) { return }
  # customViewShuffled 도 막습니다: 랜덤 표시 중에는 화면 행 순서와 Get-*ItemsFromList 의
  # 반환 순서(Tag = 등록 순서)가 서로 다른 좌표계라, HitTest 로 얻은 화면 인덱스로 읽고
  # 쓰면 A 행을 읽어 B 행에 씁니다. 지금은 셔플이 실행 중에만 켜져 running 가드에 가려
  # 도달하지 않지만, 로직이 옳아서가 아니라 가려져 있을 뿐이라 명시적으로 닫습니다
  # (한 줄로 4리스트 전부 봉인 - 리스트별 비대칭 금지)
  if ($script:crLoading -or $script:running -or $script:customViewShuffled) { return }
  if (-not $clickSender.Enabled -or -not $clickSender.Visible) { return }
  $cellHit = $clickSender.HitTest($clickArgs.X, $clickArgs.Y)
  if (-not $cellHit.Item -or -not $cellHit.SubItem) { return }
  $cellColumn = $cellHit.Item.SubItems.IndexOf($cellHit.SubItem)
  if ($cellColumn -lt 2) { return }   # 체크박스/# 열은 편집 대상 아님
  $cellRow = $cellHit.Item.Index
  # 리스트마다 **명시 분기**입니다. 예전에는 마지막이 조건 없는 어비스 폴백(`} else {`)이라
  # 새 리스트를 연결하는 순간 그 클릭이 어비스 계획을 타 엉뚱한 옵션이 떴습니다
  # (2026-08-08 생활 리스트 추가하며 발견). 마지막 else 는 return 으로 닫아 5번째 리스트가
  # 생겨도 같은 사고가 반복되지 않게 합니다.
  if ($clickSender -eq $lvCrList) {
    $cellItems = @(Get-CustomItemsFromList)
    if ($cellRow -ge $cellItems.Count) { return }
    $cellPlan = Get-CrCellEditPlan -ColumnIndex $cellColumn -Item $cellItems[$cellRow]
  } elseif ($clickSender -eq $lvDcrList) {
    $cellItems = @(Get-DeepCustomItemsFromList)
    if ($cellRow -ge $cellItems.Count) { return }
    $cellPlan = Get-DcrCellEditPlan -ColumnIndex $cellColumn -Item $cellItems[$cellRow]
  } elseif ($clickSender -eq $lvLcrList) {
    $cellItems = @(Get-LifeCustomItemsFromList)
    if ($cellRow -ge $cellItems.Count) { return }
    $cellPlan = Get-LcrCellEditPlan -ColumnIndex $cellColumn -Item $cellItems[$cellRow]
  } elseif ($clickSender -eq $lvAcrList) {
    $cellItems = @(Get-AbyssCustomItemsFromList)
    if ($cellRow -ge $cellItems.Count) { return }
    $cellPlan = Get-AcrCellEditPlan -ColumnIndex $cellColumn -Item $cellItems[$cellRow]
  } else {
    return   # 알 수 없는 리스트는 조용히 무시 (어비스 폴백 금지)
  }
  if (-not $cellPlan) { return }
  Show-CellEditCombo -ListView $clickSender -RowIndex $cellRow -ColumnIndex $cellColumn `
    -Options ([string[]]$cellPlan.Options) -Current ([string]$cellPlan.Current)
}
# 주의: 이벤트 연결은 각 ListView 가 '생성된 뒤'에 합니다 - $lvAcrList 는 이 아래에서
# 생성되므로 여기서는 던전 리스트만 연결하고, 어비스는 생성 직후에 연결합니다 (리뷰 지적).
$lvCrList.Add_MouseUp($cellEditMouseUp)

$lvAcrList = New-Object System.Windows.Forms.ListView
$lvAcrList.Location = New-Object System.Drawing.Point(15, 52)
$lvAcrList.Size = New-Object System.Drawing.Size(410, 174)   # 아래끝을 [랜덤] 버튼 아래끝(listTop+174)과 일치 (2026-08-04 요청)
$lvAcrList.View = [System.Windows.Forms.View]::Details
$lvAcrList.GridLines = $true
$lvAcrList.CheckBoxes = $true
$lvAcrList.FullRowSelect = $true
$lvAcrList.MultiSelect = $false
$lvAcrList.HideSelection = $false
$lvAcrList.Visible = $false
# 칸 폭의 합 389 = 목록 폭 410 - 테두리 4 - 세로 스크롤 17. 합이 이보다 크면 줄이 많을 때 가로 스크롤이 생깁니다 (가장 긴 글자: '해저에 버려진 신전' · '매우 어려움2' · '우연한 만남')
[void]$lvAcrList.Columns.Add('', 24)
[void]$lvAcrList.Columns.Add('#', 28)
[void]$lvAcrList.Columns.Add('방식', 62)
[void]$lvAcrList.Columns.Add('난이도', 82)
[void]$lvAcrList.Columns.Add('어비스 던전', 117)
[void]$lvAcrList.Columns.Add('매칭', 76)
$grpContentDetail.Controls.Add($lvAcrList)
$lvAcrList.Add_MouseUp($cellEditMouseUp)   # 셀 편집 - 생성 직후 연결 (위 던전 리스트와 공용 핸들러)

$lvAcrList.Add_ColumnClick({
    param($acrClickSender, $acrClickArgs)
    if ($script:running) { return }   # 실행 중 전체 토글 금지 (던전 리스트와 동일 가드)
    if ($acrClickArgs.Column -ne 0 -or $lvAcrList.Items.Count -eq 0) { return }
    $acrAllChecked = $true
    foreach ($acrRow in $lvAcrList.Items) { if (-not $acrRow.Checked) { $acrAllChecked = $false; break } }
    foreach ($acrRow in $lvAcrList.Items) { $acrRow.Checked = -not $acrAllChecked }
  })
$lvAcrList.Add_ItemCheck({
    param($acrCheckSender, $acrCheckArgs)
    if ($script:running) { $acrCheckArgs.NewValue = $acrCheckArgs.CurrentValue }   # 실행 중 체크 토글 금지
  })

$btnAcrAdd = New-Object System.Windows.Forms.Button
$btnAcrAdd.Text = '추가'
$btnAcrAdd.Location = New-Object System.Drawing.Point(431, 52)
$btnAcrAdd.Size = New-Object System.Drawing.Size(76, 30)
$btnAcrAdd.Visible = $false
$grpContentDetail.Controls.Add($btnAcrAdd)

$btnAcrDelete = New-Object System.Windows.Forms.Button
$btnAcrDelete.Text = '삭제(체크)'
$btnAcrDelete.Location = New-Object System.Drawing.Point(431, 88)
$btnAcrDelete.Size = New-Object System.Drawing.Size(76, 30)
$btnAcrDelete.Visible = $false
$grpContentDetail.Controls.Add($btnAcrDelete)

$btnAcrUp = New-Object System.Windows.Forms.Button
$btnAcrUp.Text = '↑ 위로'
$btnAcrUp.Location = New-Object System.Drawing.Point(431, 124)
$btnAcrUp.Size = New-Object System.Drawing.Size(76, 30)
$btnAcrUp.Visible = $false
$grpContentDetail.Controls.Add($btnAcrUp)

$btnAcrDown = New-Object System.Windows.Forms.Button
$btnAcrDown.Text = '↓ 아래로'
$btnAcrDown.Location = New-Object System.Drawing.Point(431, 160)
$btnAcrDown.Size = New-Object System.Drawing.Size(76, 30)
$btnAcrDown.Visible = $false
$grpContentDetail.Controls.Add($btnAcrDown)

# 랜덤 진행 토글 (어비스 - 층 제약이 없어 항상 사용 가능)
$chkAcrRandom = New-Object System.Windows.Forms.CheckBox
$chkAcrRandom.Appearance = 'Button'
$chkAcrRandom.Text = '랜덤'
$chkAcrRandom.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$chkAcrRandom.Location = New-Object System.Drawing.Point(431, 196)
$chkAcrRandom.Size = New-Object System.Drawing.Size(76, 30)
$chkAcrRandom.FlatStyle = 'Flat'
$chkAcrRandom.FlatAppearance.BorderColor = $script:themeBorder
$chkAcrRandom.FlatAppearance.BorderSize = 1
$chkAcrRandom.UseVisualStyleBackColor = $false
$chkAcrRandom.BackColor = $script:themeControl
$chkAcrRandom.Visible = $false
$grpContentDetail.Controls.Add($chkAcrRandom)
$chkAcrRandom.Add_CheckedChanged({
    Update-CustomRandomToggleStyle -Toggle $chkAcrRandom
    if ($script:uiReady -and -not $script:crLoading) {
      Save-CustomRandomOrder -SectionName 'abyssCustomRepeat' -Enabled ([bool]$chkAcrRandom.Checked)
    }
  })

$btnAcrAdd.Add_Click({
    $acrMode = $(if ($rbAcrParty.Checked) { 'party' } else { 'solo' })
    $acrMatchingText = '없음'
    if ($rbAcrParty.Checked) {
      if ($rbAcrFindParty.Checked) { $acrMatchingText = '파티 찾기' }
      elseif ($rbAcrPartyLead.Checked) { $acrMatchingText = '파티장' }
      else { $acrMatchingText = '우연한 만남' }
    }
    Add-AbyssCustomListRow -Mode $acrMode -Difficulty ([string]$cboAcrDifficulty.SelectedItem) `
      -Dungeon (ConvertFrom-AbyssDungeonLabel -Label ([string]$cboAcrDungeon.SelectedItem)) -Matching $acrMatchingText
    Update-AbyssCustomListNumbers
    # 입력 잠금을 다시 맞춥니다 (파티 찾기·파티장 리스트는 다섯 다, 혼자하기·우연한 만남 리스트는 파티 찾기·파티장만 - 2026-10-26)
    Update-AbyssInputLock
    if ($script:uiReady) { Save-CustomRepeatToConfig }
  })

$btnAcrDelete.Add_Click({
    $acrCheckedRows = @($lvAcrList.Items | Where-Object { $_.Checked })
    if ($acrCheckedRows.Count -eq 0) {
      Add-GuiLog '[안내] 삭제할 어비스 항목의 앞 체크박스를 선택해 주세요.'
      return
    }
    foreach ($acrRow in $acrCheckedRows) { $lvAcrList.Items.Remove($acrRow) }
    Update-AbyssCustomListNumbers
    # 리스트가 비면 방식·매칭 입력을 다시 열어 줍니다
    Update-AbyssInputLock
    if ($script:uiReady) { Save-CustomRepeatToConfig }
  })

$btnAcrUp.Add_Click({ Move-AbyssCustomListRow -Delta (-1) })
$btnAcrDown.Add_Click({ Move-AbyssCustomListRow -Delta 1 })

$pnlAcrRepeat = New-Object System.Windows.Forms.Panel
$pnlAcrRepeat.Location = New-Object System.Drawing.Point(15, 238)
$pnlAcrRepeat.Size = New-Object System.Drawing.Size(494, 28)
$pnlAcrRepeat.Visible = $false
$grpContentDetail.Controls.Add($pnlAcrRepeat)

$lblAcrRepeat = New-Object System.Windows.Forms.Label
$lblAcrRepeat.Text = '리스트 반복:'
$lblAcrRepeat.Location = New-Object System.Drawing.Point(0, 5)
$lblAcrRepeat.Size = New-Object System.Drawing.Size(80, 20)
$pnlAcrRepeat.Controls.Add($lblAcrRepeat)

$rbAcrInfinite = New-Object System.Windows.Forms.RadioButton
$rbAcrInfinite.Text = '무한'
$rbAcrInfinite.Location = New-Object System.Drawing.Point(85, 2)
$rbAcrInfinite.Size = New-Object System.Drawing.Size(55, 22)
$rbAcrInfinite.Checked = $true
$pnlAcrRepeat.Controls.Add($rbAcrInfinite)

$rbAcrCount = New-Object System.Windows.Forms.RadioButton
$rbAcrCount.Text = '횟수:'
$rbAcrCount.Location = New-Object System.Drawing.Point(145, 2)
$rbAcrCount.Size = New-Object System.Drawing.Size(60, 22)
$pnlAcrRepeat.Controls.Add($rbAcrCount)

$numAcrLaps = New-Object System.Windows.Forms.NumericUpDown
$numAcrLaps.Location = New-Object System.Drawing.Point(205, 0)
$numAcrLaps.Size = New-Object System.Drawing.Size(50, 24)
$numAcrLaps.Minimum = 1
$numAcrLaps.Maximum = 999
$numAcrLaps.Value = 1
$numAcrLaps.Enabled = $false
$pnlAcrRepeat.Controls.Add($numAcrLaps)

$lblAcrLaps = New-Object System.Windows.Forms.Label
$lblAcrLaps.Text = '바퀴'
$lblAcrLaps.Location = New-Object System.Drawing.Point(258, 5)
$lblAcrLaps.Size = New-Object System.Drawing.Size(35, 20)
$pnlAcrRepeat.Controls.Add($lblAcrLaps)

$btnAcrReset = New-Object System.Windows.Forms.Button
$btnAcrReset.Text = '진행 초기화'
$btnAcrReset.Location = New-Object System.Drawing.Point(414, 0)
$btnAcrReset.Size = New-Object System.Drawing.Size(80, 26)
$btnAcrReset.Enabled = $true
$pnlAcrRepeat.Controls.Add($btnAcrReset)

$rbAcrInfinite.Add_CheckedChanged({
    if ($rbAcrInfinite.Checked -and $script:uiReady -and -not $script:crLoading) { Save-CustomRepeatToConfig }
  })
$rbAcrCount.Add_CheckedChanged({
    $numAcrLaps.Enabled = $rbAcrCount.Checked
    if ($rbAcrCount.Checked -and $script:uiReady -and -not $script:crLoading) { Save-CustomRepeatToConfig }
  })
$numAcrLaps.Add_ValueChanged({
    if ($script:uiReady -and -not $script:crLoading) { Save-CustomRepeatToConfig }
  })
$btnAcrReset.Add_Click({
    Reset-CustomProgress -SectionName 'abyssCustomRepeat' `
      -LogMessage '[안내] 어비스 커스텀 반복 진행 기록을 초기화했습니다 - 다음 시작은 리스트 처음(1바퀴째 1번)부터입니다.'
  })
$rbAcrSolo.Add_CheckedChanged({
    & $updateAcrDifficultyItems
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })
$rbAcrParty.Add_CheckedChanged({
    & $updateAcrDifficultyItems
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# ============================================================
#  '심층던전 + 커스텀 반복' 목록/설정 화면 (2026-07-28)
#  던전 커스텀과 같은 항목 계약(6조각 토큰)을 쓰되 컨트롤·저장 섹션(deepCustomRepeat)·
#  완료 마커를 완전히 분리합니다 (경량안 합의 - 기존 던전 커스텀 코드 무접촉).
#  난이도는 어려움 고정/더블 루팅 없음이라 입력은 구역 + 마족공물 + 소진 대응만 받습니다.
# ============================================================
$pnlDcrInput = New-Object System.Windows.Forms.Panel
$pnlDcrInput.Location = New-Object System.Drawing.Point(15, 20)
$pnlDcrInput.Size = New-Object System.Drawing.Size(524, 26)
$pnlDcrInput.Visible = $false
$grpContentDetail.Controls.Add($pnlDcrInput)

# 난이도 고정 안내 라벨: 심층 커스텀은 어려움 고정이라 난이도 입력이 없는데, 던전 커스텀
# 입력 줄(난이도 콤보 시작)과 비교하면 빠진 것처럼 보임 (2026-07-28 사용자 피드백 →
# 설계 합의: 입력 줄에서 고정 제약을 설명하고 리스트에는 변동값만 표시)
$lblDcrDifficulty = New-Object System.Windows.Forms.Label
$lblDcrDifficulty.Text = '난이도: 어려움 (고정)'
$lblDcrDifficulty.Location = New-Object System.Drawing.Point(0, 5)
$lblDcrDifficulty.Size = New-Object System.Drawing.Size(140, 20)
$pnlDcrInput.Controls.Add($lblDcrDifficulty)

$cboDcrStage = New-Object System.Windows.Forms.ComboBox
$cboDcrStage.Location = New-Object System.Drawing.Point(145, 1)
$cboDcrStage.Size = New-Object System.Drawing.Size(84, 24)
$cboDcrStage.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
foreach ($dcrChapter in 1..2) {
  foreach ($dcrStep in 1..3) { [void]$cboDcrStage.Items.Add("D$dcrChapter-$dcrStep") }
}
$cboDcrStage.SelectedIndex = 0
$pnlDcrInput.Controls.Add($cboDcrStage)

$chkDcrTribute = New-Object System.Windows.Forms.CheckBox
$chkDcrTribute.Text = '마족공물'
$chkDcrTribute.Location = New-Object System.Drawing.Point(239, 2)
$chkDcrTribute.Size = New-Object System.Drawing.Size(85, 22)
$pnlDcrInput.Controls.Add($chkDcrTribute)

# 입력 줄 아래 라디오 줄: '다음에 [추가]할 항목'의 공물 소진 대응 속성 (기본 멈춤,
# 마족공물 체크 시에만 표시. 표시/배치는 updateCategoryPanels 가 제어)
$pnlDcrExhaust = New-Object System.Windows.Forms.Panel
$pnlDcrExhaust.Location = New-Object System.Drawing.Point(15, 50)
$pnlDcrExhaust.Size = New-Object System.Drawing.Size(524, 26)
$pnlDcrExhaust.Visible = $false
$grpContentDetail.Controls.Add($pnlDcrExhaust)

$lblDcrExhaust = New-Object System.Windows.Forms.Label
$lblDcrExhaust.Text = '공물 소진 시(잔량 부족):'
$lblDcrExhaust.Location = New-Object System.Drawing.Point(0, 5)
$lblDcrExhaust.Size = New-Object System.Drawing.Size(195, 20)
$pnlDcrExhaust.Controls.Add($lblDcrExhaust)

$rbDcrExhaustStop = New-Object System.Windows.Forms.RadioButton
$rbDcrExhaustStop.Text = '멈춤'
$rbDcrExhaustStop.Location = New-Object System.Drawing.Point(200, 2)
$rbDcrExhaustStop.Size = New-Object System.Drawing.Size(60, 22)
$rbDcrExhaustStop.Checked = $true
$pnlDcrExhaust.Controls.Add($rbDcrExhaustStop)

$rbDcrExhaustGo = New-Object System.Windows.Forms.RadioButton
$rbDcrExhaustGo.Text = '미사용으로 진행'
$rbDcrExhaustGo.Location = New-Object System.Drawing.Point(265, 2)
$rbDcrExhaustGo.Size = New-Object System.Drawing.Size(135, 22)
$pnlDcrExhaust.Controls.Add($rbDcrExhaustGo)

$chkDcrTribute.Add_CheckedChanged({
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
  })

# 리스트 (표 형태): 체크 / # / 구역(D표기) / 마족공물(판당 소모량) / 소진 시
$lvDcrList = New-Object System.Windows.Forms.ListView
$lvDcrList.Location = New-Object System.Drawing.Point(15, 52)
$lvDcrList.Size = New-Object System.Drawing.Size(392, 174)   # 아래끝을 [랜덤] 버튼 아래끝(listTop+174)과 일치 (2026-08-04 요청)
$lvDcrList.View = [System.Windows.Forms.View]::Details
$lvDcrList.GridLines = $true
$lvDcrList.CheckBoxes = $true
$lvDcrList.FullRowSelect = $true
$lvDcrList.MultiSelect = $false
$lvDcrList.HideSelection = $false
$lvDcrList.Visible = $false
[void]$lvDcrList.Columns.Add('', 28)
[void]$lvDcrList.Columns.Add('#', 32)
[void]$lvDcrList.Columns.Add('구역', 68)
[void]$lvDcrList.Columns.Add('마족공물', 74)
[void]$lvDcrList.Columns.Add('소진 시', 78)
$grpContentDetail.Controls.Add($lvDcrList)
$lvDcrList.Add_MouseUp($cellEditMouseUp)   # 셀 편집 - 생성 직후 연결 (던전/어비스 리스트와 공용 핸들러)

# 0번(체크) 열 머리글 클릭 = 전체 선택/해제 (던전 리스트와 동일 규칙)
$lvDcrList.Add_ColumnClick({
    param($dcrClickSender, $dcrClickArgs)
    if ($script:running) { return }   # 실행 중 전체 토글 금지 (던전 리스트와 동일 가드)
    if ($dcrClickArgs.Column -ne 0 -or $lvDcrList.Items.Count -eq 0) { return }
    $dcrAllChecked = $true
    foreach ($dcrRow in $lvDcrList.Items) { if (-not $dcrRow.Checked) { $dcrAllChecked = $false; break } }
    $dcrNewState = -not $dcrAllChecked
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { foreach ($dcrRow in $lvDcrList.Items) { $dcrRow.Checked = $dcrNewState } }
    finally { $script:crLoading = $prevLoading }
  })
$lvDcrList.Add_ItemCheck({
    param($dcrCheckSender, $dcrCheckArgs)
    if ($script:running) { $dcrCheckArgs.NewValue = $dcrCheckArgs.CurrentValue }   # 실행 중 체크 토글 금지
  })

$btnDcrAdd = New-Object System.Windows.Forms.Button
$btnDcrAdd.Text = '추가'
$btnDcrAdd.Location = New-Object System.Drawing.Point(413, 52)
$btnDcrAdd.Size = New-Object System.Drawing.Size(94, 30)
$btnDcrAdd.Visible = $false
$grpContentDetail.Controls.Add($btnDcrAdd)

$btnDcrDelete = New-Object System.Windows.Forms.Button
$btnDcrDelete.Text = '삭제(체크)'
$btnDcrDelete.Location = New-Object System.Drawing.Point(413, 88)
$btnDcrDelete.Size = New-Object System.Drawing.Size(94, 30)
$btnDcrDelete.Visible = $false
$grpContentDetail.Controls.Add($btnDcrDelete)

$btnDcrUp = New-Object System.Windows.Forms.Button
$btnDcrUp.Text = '↑ 위로'
$btnDcrUp.Location = New-Object System.Drawing.Point(413, 124)
$btnDcrUp.Size = New-Object System.Drawing.Size(94, 30)
$btnDcrUp.Visible = $false
$grpContentDetail.Controls.Add($btnDcrUp)

$btnDcrDown = New-Object System.Windows.Forms.Button
$btnDcrDown.Text = '↓ 아래로'
$btnDcrDown.Location = New-Object System.Drawing.Point(413, 160)
$btnDcrDown.Size = New-Object System.Drawing.Size(94, 30)
$btnDcrDown.Visible = $false
$grpContentDetail.Controls.Add($btnDcrDown)

# 랜덤 진행 토글 (심층 - 층 혼합 리스트면 비활성)
$chkDcrRandom = New-Object System.Windows.Forms.CheckBox
$chkDcrRandom.Appearance = 'Button'
$chkDcrRandom.Text = '랜덤'
$chkDcrRandom.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$chkDcrRandom.Location = New-Object System.Drawing.Point(413, 196)
$chkDcrRandom.Size = New-Object System.Drawing.Size(94, 30)
$chkDcrRandom.FlatStyle = 'Flat'
$chkDcrRandom.FlatAppearance.BorderColor = $script:themeBorder
$chkDcrRandom.FlatAppearance.BorderSize = 1
$chkDcrRandom.UseVisualStyleBackColor = $false
$chkDcrRandom.BackColor = $script:themeControl
$chkDcrRandom.Visible = $false
$grpContentDetail.Controls.Add($chkDcrRandom)
$chkDcrRandom.Add_CheckedChanged({
    Update-CustomRandomToggleStyle -Toggle $chkDcrRandom
    if ($script:uiReady -and -not $script:crLoading) {
      Save-CustomRandomOrder -SectionName 'deepCustomRepeat' -Enabled ([bool]$chkDcrRandom.Checked)
    }
  })

$btnDcrAdd.Add_Click({
    $dcrStageValue = Get-DeepStageInternal -Display ([string]$cboDcrStage.SelectedItem)
    if (-not $dcrStageValue) { return }
    # 정규화: 공물 미사용이면 소진 대응도 false (던전 [추가] 정규화와 같은 원칙 -
    # 리스트 '—' 표기 ↔ 역해석 false 일치. 어긋나면 재저장 때 지문이 바뀌어 진행 기록이 날아감)
    $dcrCoinValue = [bool]$chkDcrTribute.Checked
    $dcrExhaustValue = [bool]($dcrCoinValue -and $rbDcrExhaustGo.Checked)
    # 추가 차단: 마지막 항목 → 새 항목 전환이 게임에서 불가능한 조합이면 팝업 안내
    # (던전 커스텀과 동일 규칙 - 심층도 같은 1층/2층 구역 지도 구조. 사용자 버튼 즉답
    # 팝업이라 무인 운용과 무관 - GUI 팝업 금지 규칙의 명시적 예외)
    $dcrExistingItems = @(Get-DeepCustomItemsFromList)
    if ($dcrExistingItems.Count -gt 0) {
      $dcrLastItem = $dcrExistingItems[$dcrExistingItems.Count - 1]
      $dcrNewItem = [pscustomobject]@{
        difficulty = '어려움'; stage = $dcrStageValue
        coin = $dcrCoinValue; doubleLoot = $false
        exhaustContinue = $dcrExhaustValue; noDoubleSweep = $false
      }
      $dcrPairIssues = @(Get-CustomTransitionIssues -Items @($dcrLastItem, $dcrNewItem) `
          -ListRepeat 'count' -ListRepeatCount 1)
      if ($dcrPairIssues.Count -gt 0) {
        $dcrBlockText = ("이 순서로는 추가할 수 없습니다.`n`n" +
          "마지막 항목 '{0}' 다음에 '{1}' 항목은 올 수 없습니다.`n{2}" -f `
            (Get-DeepCustomItemLabel -Item $dcrLastItem), (Get-DeepCustomItemLabel -Item $dcrNewItem), `
            [string]$dcrPairIssues[0].Reason)
        Add-GuiLog ('[안내] 심층 추가 차단: {0} → {1} - {2}' -f `
            (Get-DeepCustomItemLabel -Item $dcrLastItem), (Get-DeepCustomItemLabel -Item $dcrNewItem), `
            [string]$dcrPairIssues[0].Reason)
        [System.Windows.Forms.MessageBox]::Show($dcrBlockText, '심층 커스텀 반복 - 추가 불가',
          [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        return
      }
    }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      Add-DeepCustomListRow -Stage $dcrStageValue -Coin $dcrCoinValue -ExhaustContinue $dcrExhaustValue
      Update-DeepCustomListNumbers
    } finally { $script:crLoading = $prevLoading }
    if ($script:uiReady) { Save-DeepCustomRepeatToConfig }
    # 전환 규칙 사전 경고 (최종 차단은 시작 게이트 - 던전 커스텀과 동일)
    $dcrAddRepeat = $(if ($rbDcrCount.Checked) { 'count' } else { 'infinite' })
    $dcrAddIssues = @(Get-CustomTransitionIssues -Items @(Get-DeepCustomItemsFromList) `
        -ListRepeat $dcrAddRepeat -ListRepeatCount ([int]$numDcrLaps.Value))
    foreach ($dcrAddIssue in $dcrAddIssues) {
      $dcrAddWrapTag = $(if ([bool]$dcrAddIssue.Wrap) { ' [바퀴 순환: 마지막 → 첫 항목]' } else { '' })
      Add-GuiLog ('[경고] {0} → {1}{2}: {3} - 이대로는 시작할 수 없습니다 (순서 조정 또는 뒤에 항목을 더 추가해 해소해 주세요).' -f `
          $dcrAddIssue.From, $dcrAddIssue.To, $dcrAddWrapTag, $dcrAddIssue.Reason)
    }
  })

$btnDcrDelete.Add_Click({
    $dcrCheckedRows = @()
    foreach ($dcrRow in $lvDcrList.Items) { if ($dcrRow.Checked) { $dcrCheckedRows += $dcrRow } }
    if ($dcrCheckedRows.Count -eq 0) {
      Add-GuiLog '[안내] 삭제할 항목의 앞 체크박스를 켠 뒤 [삭제(체크)]를 눌러 주세요. (첫 열 머리글 클릭 = 전체 선택/해제)'
      return
    }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      foreach ($dcrRow in $dcrCheckedRows) { $lvDcrList.Items.Remove($dcrRow) }
      Update-DeepCustomListNumbers
    } finally { $script:crLoading = $prevLoading }
    if ($script:uiReady) { Save-DeepCustomRepeatToConfig }
  })

$btnDcrUp.Add_Click({ Move-DeepCustomListRow -Delta (-1) })
$btnDcrDown.Add_Click({ Move-DeepCustomListRow -Delta 1 })

# 하단 줄: 리스트 반복 (무한 / 횟수 N바퀴) + 공물 합계 + 진행 초기화
$pnlDcrRepeat = New-Object System.Windows.Forms.Panel
$pnlDcrRepeat.Location = New-Object System.Drawing.Point(15, 238)
$pnlDcrRepeat.Size = New-Object System.Drawing.Size(494, 28)
$pnlDcrRepeat.Visible = $false
$grpContentDetail.Controls.Add($pnlDcrRepeat)

$lblDcrRepeat = New-Object System.Windows.Forms.Label
$lblDcrRepeat.Text = '리스트 반복:'
$lblDcrRepeat.Location = New-Object System.Drawing.Point(0, 5)
$lblDcrRepeat.Size = New-Object System.Drawing.Size(80, 20)
$pnlDcrRepeat.Controls.Add($lblDcrRepeat)

$rbDcrInfinite = New-Object System.Windows.Forms.RadioButton
$rbDcrInfinite.Text = '무한'
$rbDcrInfinite.Location = New-Object System.Drawing.Point(85, 2)
$rbDcrInfinite.Size = New-Object System.Drawing.Size(55, 22)
$rbDcrInfinite.Checked = $true
$pnlDcrRepeat.Controls.Add($rbDcrInfinite)

$rbDcrCount = New-Object System.Windows.Forms.RadioButton
$rbDcrCount.Text = '횟수:'
$rbDcrCount.Location = New-Object System.Drawing.Point(145, 2)
$rbDcrCount.Size = New-Object System.Drawing.Size(60, 22)
$pnlDcrRepeat.Controls.Add($rbDcrCount)

$numDcrLaps = New-Object System.Windows.Forms.NumericUpDown
$numDcrLaps.Location = New-Object System.Drawing.Point(205, 0)
$numDcrLaps.Size = New-Object System.Drawing.Size(50, 24)
$numDcrLaps.Minimum = 1
$numDcrLaps.Maximum = 999
$numDcrLaps.Value = 1
$numDcrLaps.Enabled = $false   # '횟수' 라디오를 골랐을 때만 활성
$pnlDcrRepeat.Controls.Add($numDcrLaps)

$lblDcrLaps = New-Object System.Windows.Forms.Label
$lblDcrLaps.Text = '바퀴'
$lblDcrLaps.Location = New-Object System.Drawing.Point(258, 5)
$lblDcrLaps.Size = New-Object System.Drawing.Size(35, 20)
$pnlDcrRepeat.Controls.Add($lblDcrLaps)

# 리스트에 필요한 마족공물 합계 표시 (심층 소탕 = 어려움 1개 - 커스텀은 어려움 고정)
$lblDcrTributeTotal = New-Object System.Windows.Forms.Label
$lblDcrTributeTotal.Text = '바퀴당 마족공물 0개'
$lblDcrTributeTotal.Location = New-Object System.Drawing.Point(293, 5)
$lblDcrTributeTotal.Size = New-Object System.Drawing.Size(119, 20)
$lblDcrTributeTotal.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
$lblDcrTributeTotal.AutoEllipsis = $true   # 위와 같은 이유 (2026-08-08)
$lblDcrTributeTotal.ForeColor = [System.Drawing.Color]::SteelBlue
$pnlDcrRepeat.Controls.Add($lblDcrTributeTotal)

$btnDcrReset = New-Object System.Windows.Forms.Button
$btnDcrReset.Text = '진행 초기화'
$btnDcrReset.Location = New-Object System.Drawing.Point(414, 0)
$btnDcrReset.Size = New-Object System.Drawing.Size(80, 26)
$pnlDcrRepeat.Controls.Add($btnDcrReset)

# 커스텀 설정 변경 = 즉시 저장 (던전 커스텀과 동일 패턴 - 로딩 중 가드)
$rbDcrCount.Add_CheckedChanged({
    $numDcrLaps.Enabled = $rbDcrCount.Checked
    if ($script:uiReady -and -not $script:crLoading) { Save-DeepCustomRepeatToConfig }
  })
$numDcrLaps.Add_ValueChanged({ if ($script:uiReady -and -not $script:crLoading) { Save-DeepCustomRepeatToConfig } })
$btnDcrReset.Add_Click({
    Reset-CustomProgress -SectionName 'deepCustomRepeat' `
      -LogMessage '[안내] 심층 커스텀 반복 진행 기록을 초기화했습니다 - 다음 시작은 리스트 처음(1바퀴째 1번)부터입니다.'
  })

# ============================================================
#  '생활(채집) + 커스텀 반복' 목록/설정 화면 (v2.0.0 - 2026-08-08 시안 확정)
#  입력은 위쪽 생활 슬라이더(채집 스킬/대상)를 그대로 씁니다 - 커스텀에서는 슬라이더가
#  '담을 항목 고르기'용이 되고, 실제 실행 순서는 아래 리스트가 결정합니다.
#  던전 커스텀과 다른 점: **항목마다 반복 횟수**가 있고, 층 전환 규칙·완료 마커가 없습니다
#  (생활 사이클은 종료 코드 0 하나로 완료가 확정돼 마무리 복구 개념이 없습니다).
# ============================================================
# 반복 횟수 줄: 슬라이더 아래 독립 줄 (담기 전에 정하고 [추가] - 전투 커스텀과 같은 흐름)
$pnlLcrInput = New-Object System.Windows.Forms.Panel
$pnlLcrInput.Location = New-Object System.Drawing.Point(15, 150)
$pnlLcrInput.Size = New-Object System.Drawing.Size(494, 26)
$pnlLcrInput.Visible = $false
$grpContentDetail.Controls.Add($pnlLcrInput)

$lblLcrCount = New-Object System.Windows.Forms.Label
$lblLcrCount.Text = '반복 횟수'
$lblLcrCount.Location = New-Object System.Drawing.Point(0, 5)
$lblLcrCount.Size = New-Object System.Drawing.Size(62, 20)
$pnlLcrInput.Controls.Add($lblLcrCount)

$numLcrCount = New-Object System.Windows.Forms.NumericUpDown
$numLcrCount.Location = New-Object System.Drawing.Point(66, 1)
$numLcrCount.Size = New-Object System.Drawing.Size(50, 24)
$numLcrCount.Minimum = 1
$numLcrCount.Maximum = 99
$numLcrCount.Value = 1
$pnlLcrInput.Controls.Add($numLcrCount)

$lblLcrCountUnit = New-Object System.Windows.Forms.Label
$lblLcrCountUnit.Text = '회  — 위에서 고른 스킬·대상을 이 횟수로 담습니다'
$lblLcrCountUnit.Location = New-Object System.Drawing.Point(120, 5)
$lblLcrCountUnit.Size = New-Object System.Drawing.Size(374, 20)
$lblLcrCountUnit.ForeColor = $script:themeMuted
$pnlLcrInput.Controls.Add($lblLcrCountUnit)

# 리스트 (표 형태): 체크 / # / 스킬 / 대상 / 횟수 - 치수는 전투 커스텀과 동일 (392x174)
$lvLcrList = New-Object System.Windows.Forms.ListView
$lvLcrList.Location = New-Object System.Drawing.Point(15, 180)
$lvLcrList.Size = New-Object System.Drawing.Size(392, 174)
$lvLcrList.View = [System.Windows.Forms.View]::Details
$lvLcrList.GridLines = $true
$lvLcrList.CheckBoxes = $true
$lvLcrList.FullRowSelect = $true
$lvLcrList.MultiSelect = $false
$lvLcrList.HideSelection = $false
$lvLcrList.Visible = $false
[void]$lvLcrList.Columns.Add('', 28)
[void]$lvLcrList.Columns.Add('#', 32)
[void]$lvLcrList.Columns.Add('스킬', 96)
[void]$lvLcrList.Columns.Add('대상', 148)
[void]$lvLcrList.Columns.Add('횟수', 46)
$grpContentDetail.Controls.Add($lvLcrList)
$lvLcrList.Add_MouseUp($cellEditMouseUp)   # 셀 편집 - 생성 직후 연결 (전투 3리스트와 공용 핸들러)

# 0번(체크) 열 머리글 클릭 = 전체 선택/해제 (기존 세 커스텀 리스트와 같은 계약)
$lvLcrList.Add_ColumnClick({
    param($lcrClickSender, $lcrClickArgs)
    if ($script:running) { return }   # 실행 중 전체 토글 금지
    if ($lcrClickArgs.Column -ne 0 -or $lvLcrList.Items.Count -eq 0) { return }
    $lcrAllChecked = $true
    foreach ($lcrRow in $lvLcrList.Items) { if (-not $lcrRow.Checked) { $lcrAllChecked = $false; break } }
    $lcrNewState = -not $lcrAllChecked
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { foreach ($lcrRow in $lvLcrList.Items) { $lcrRow.Checked = $lcrNewState } }
    finally { $script:crLoading = $prevLoading }
  })
$lvLcrList.Add_ItemCheck({
    param($lcrCheckSender, $lcrCheckArgs)
    if ($script:running) { $lcrCheckArgs.NewValue = $lcrCheckArgs.CurrentValue }   # 실행 중 체크 토글 금지
  })

$btnLcrAdd = New-Object System.Windows.Forms.Button
$btnLcrAdd.Text = '추가'
$btnLcrAdd.Location = New-Object System.Drawing.Point(413, 180)
$btnLcrAdd.Size = New-Object System.Drawing.Size(94, 30)
$btnLcrAdd.Visible = $false
$grpContentDetail.Controls.Add($btnLcrAdd)

$btnLcrDelete = New-Object System.Windows.Forms.Button
$btnLcrDelete.Text = '삭제(체크)'
$btnLcrDelete.Location = New-Object System.Drawing.Point(413, 216)
$btnLcrDelete.Size = New-Object System.Drawing.Size(94, 30)
$btnLcrDelete.Visible = $false
$grpContentDetail.Controls.Add($btnLcrDelete)

$btnLcrUp = New-Object System.Windows.Forms.Button
$btnLcrUp.Text = '↑ 위로'
$btnLcrUp.Location = New-Object System.Drawing.Point(413, 252)
$btnLcrUp.Size = New-Object System.Drawing.Size(94, 30)
$btnLcrUp.Visible = $false
$grpContentDetail.Controls.Add($btnLcrUp)

$btnLcrDown = New-Object System.Windows.Forms.Button
$btnLcrDown.Text = '↓ 아래로'
$btnLcrDown.Location = New-Object System.Drawing.Point(413, 288)
$btnLcrDown.Size = New-Object System.Drawing.Size(94, 30)
$btnLcrDown.Visible = $false
$grpContentDetail.Controls.Add($btnLcrDown)

# 랜덤 진행 토글 (생활은 층 혼합 개념이 없어 항상 사용 가능 - 잠금 게이트 없음)
$chkLcrRandom = New-Object System.Windows.Forms.CheckBox
$chkLcrRandom.Appearance = 'Button'
$chkLcrRandom.Text = '랜덤'
$chkLcrRandom.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$chkLcrRandom.Location = New-Object System.Drawing.Point(413, 324)
$chkLcrRandom.Size = New-Object System.Drawing.Size(94, 30)
$chkLcrRandom.FlatStyle = 'Flat'
$chkLcrRandom.FlatAppearance.BorderColor = $script:themeBorder
$chkLcrRandom.FlatAppearance.BorderSize = 1
$chkLcrRandom.UseVisualStyleBackColor = $false
$chkLcrRandom.BackColor = $script:themeControl
$chkLcrRandom.Visible = $false
$grpContentDetail.Controls.Add($chkLcrRandom)
$chkLcrRandom.Add_CheckedChanged({
    Update-CustomRandomToggleStyle -Toggle $chkLcrRandom
    if ($script:uiReady -and -not $script:crLoading) {
      Save-CustomRandomOrder -SectionName 'lifeCustomRepeat' -Enabled ([bool]$chkLcrRandom.Checked)
    }
  })

$btnLcrAdd.Add_Click({
    # 담을 항목은 위쪽 슬라이더의 현재 선택입니다 (가공 화면에서는 이 버튼이 보이지 않음)
    $lcrSkill = $script:lifeSkills[$script:lifeSkillIndex]
    $lcrTargets = @($lcrSkill.Targets)
    if ($script:lifeTargetIndex -ge $lcrTargets.Count) { return }
    $lcrTargetName = [string]$lcrTargets[$script:lifeTargetIndex]
    if ([string]::IsNullOrWhiteSpace($lcrTargetName)) { return }
    # 미지원 스킬(낚시)은 담기 자체를 막습니다 - 리스트에 들어가면 그 항목 차례에 반드시
    # 멈추므로 담는 시점에 알려 주는 편이 낫습니다. 사용자가 [추가]를 누른 직후에만 뜰 수
    # 있는 즉답 팝업이라 무인 운용을 막지 않습니다 (GUI 팝업 금지 규칙의 명시적 예외)
    if ($script:lifeSupportedSkillIds -notcontains [string]$lcrSkill.Id) {
      $lcrBlockText = ("'{0}'은(는) 아직 지원하지 않습니다.`n`n" -f [string]$lcrSkill.Name) +
        '지원하는 채집 스킬로만 리스트를 구성해 주세요.'
      Add-GuiLog ("[안내] 생활 커스텀 추가 차단: '{0}'은(는) 아직 지원하지 않습니다." -f [string]$lcrSkill.Name)
      [System.Windows.Forms.MessageBox]::Show($lcrBlockText, '생활 커스텀 반복 - 추가 불가',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
      return
    }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      Add-LifeCustomListRow -Skill ([string]$lcrSkill.Id) -Target $lcrTargetName -Count ([int]$numLcrCount.Value)
      Update-LifeCustomListNumbers
    } finally { $script:crLoading = $prevLoading }
    if ($script:uiReady) { Save-LifeCustomRepeatToConfig }
  })

$btnLcrDelete.Add_Click({
    $lcrCheckedRows = @()
    foreach ($lcrRow in $lvLcrList.Items) { if ($lcrRow.Checked) { $lcrCheckedRows += $lcrRow } }
    if ($lcrCheckedRows.Count -eq 0) {
      Add-GuiLog '[안내] 삭제할 항목의 앞 체크박스를 켠 뒤 [삭제(체크)]를 눌러 주세요. (첫 열 머리글 클릭 = 전체 선택/해제)'
      return
    }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      foreach ($lcrRow in $lcrCheckedRows) { $lvLcrList.Items.Remove($lcrRow) }
      Update-LifeCustomListNumbers
    } finally { $script:crLoading = $prevLoading }
    if ($script:uiReady) { Save-LifeCustomRepeatToConfig }
  })

$btnLcrUp.Add_Click({ Move-LifeCustomListRow -Delta (-1) })
$btnLcrDown.Add_Click({ Move-LifeCustomListRow -Delta 1 })

# 하단 줄: 리스트 반복 (무한 / 횟수 N바퀴) + 채집 횟수 합계 + 진행 초기화
$pnlLcrRepeat = New-Object System.Windows.Forms.Panel
$pnlLcrRepeat.Location = New-Object System.Drawing.Point(15, 360)
$pnlLcrRepeat.Size = New-Object System.Drawing.Size(494, 28)
$pnlLcrRepeat.Visible = $false
$grpContentDetail.Controls.Add($pnlLcrRepeat)

$lblLcrRepeat = New-Object System.Windows.Forms.Label
$lblLcrRepeat.Text = '리스트 반복:'
$lblLcrRepeat.Location = New-Object System.Drawing.Point(0, 5)
$lblLcrRepeat.Size = New-Object System.Drawing.Size(80, 20)
$pnlLcrRepeat.Controls.Add($lblLcrRepeat)

$rbLcrInfinite = New-Object System.Windows.Forms.RadioButton
$rbLcrInfinite.Text = '무한'
$rbLcrInfinite.Location = New-Object System.Drawing.Point(85, 2)
$rbLcrInfinite.Size = New-Object System.Drawing.Size(55, 22)
$rbLcrInfinite.Checked = $true
$pnlLcrRepeat.Controls.Add($rbLcrInfinite)

$rbLcrCount = New-Object System.Windows.Forms.RadioButton
$rbLcrCount.Text = '횟수:'
$rbLcrCount.Location = New-Object System.Drawing.Point(145, 2)
$rbLcrCount.Size = New-Object System.Drawing.Size(60, 22)
$pnlLcrRepeat.Controls.Add($rbLcrCount)

$numLcrLaps = New-Object System.Windows.Forms.NumericUpDown
$numLcrLaps.Location = New-Object System.Drawing.Point(205, 0)
$numLcrLaps.Size = New-Object System.Drawing.Size(50, 24)
$numLcrLaps.Minimum = 1
$numLcrLaps.Maximum = 999
$numLcrLaps.Value = 1
$numLcrLaps.Enabled = $false   # '횟수' 라디오를 골랐을 때만 활성
$pnlLcrRepeat.Controls.Add($numLcrLaps)

$lblLcrLaps = New-Object System.Windows.Forms.Label
$lblLcrLaps.Text = '바퀴'
$lblLcrLaps.Location = New-Object System.Drawing.Point(258, 5)
$lblLcrLaps.Size = New-Object System.Drawing.Size(35, 20)
$pnlLcrRepeat.Controls.Add($lblLcrLaps)

# 리스트 1바퀴에 실제로 도는 채집 횟수 (항목 횟수의 합 - 은동전 합계 자리를 그대로 씁니다)
$lblLcrCycleTotal = New-Object System.Windows.Forms.Label
$lblLcrCycleTotal.Text = '바퀴당 0회'
$lblLcrCycleTotal.Location = New-Object System.Drawing.Point(293, 5)
$lblLcrCycleTotal.Size = New-Object System.Drawing.Size(119, 20)
$lblLcrCycleTotal.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
# WinForms Label 은 폭을 넘기면 **줄바꿈**이 기본이라, 높이 20 짜리 한 줄 라벨에서는 둘째
# 줄이 잘려 글자가 겹쳐 보입니다 (2026-08-08 실기 제보). AutoEllipsis 를 켜면 넘쳐도
# 한 줄 + '…' 로 끝나 이 깨짐이 원천 차단됩니다 (렌더링 실측 확인).
$lblLcrCycleTotal.AutoEllipsis = $true
$lblLcrCycleTotal.ForeColor = [System.Drawing.Color]::SteelBlue
$pnlLcrRepeat.Controls.Add($lblLcrCycleTotal)

$btnLcrReset = New-Object System.Windows.Forms.Button
$btnLcrReset.Text = '진행 초기화'
$btnLcrReset.Location = New-Object System.Drawing.Point(414, 0)
$btnLcrReset.Size = New-Object System.Drawing.Size(80, 26)
$pnlLcrRepeat.Controls.Add($btnLcrReset)

# 커스텀 설정 변경 = 즉시 저장 (기존 세 커스텀과 동일 패턴 - 로딩 중 가드)
$rbLcrCount.Add_CheckedChanged({
    $numLcrLaps.Enabled = $rbLcrCount.Checked
    if ($script:uiReady -and -not $script:crLoading) { Save-LifeCustomRepeatToConfig }
  })
$numLcrLaps.Add_ValueChanged({ if ($script:uiReady -and -not $script:crLoading) { Save-LifeCustomRepeatToConfig } })
$btnLcrReset.Add_Click({
    Reset-CustomProgress -SectionName 'lifeCustomRepeat' `
      -LogMessage '[안내] 생활 커스텀 반복 진행 기록을 초기화했습니다 - 다음 시작은 리스트 처음(1바퀴째 1번)부터입니다.'
  })

# ============================================================
#  생활 카테고리 UI (v2.0.0 - 2026-08-05 시안 확정. 워커는 낚시 외 채집 8종 지원 - 2026-08-07)
# ============================================================
# 채집 스킬 9종 + 스킬별 채집 대상 (나무위키 '마비노기 모바일/생활 스킬' 실측 데이터.
# Id 는 config 저장용 안정 식별자, Name 은 표시명. 대상은 게임 용어 그대로 저장 - 설계 합의)
$script:lifeSkills = @(
  @{ Id = 'daily';   Name = '일상 채집'; Targets = @('둥지', '거미줄', '물', '우물', '젖소', '사과 나무', '차나무', '거미줄 뭉치', '헤이즐넛', '얽힌 거미줄') }
  @{ Id = 'wood';    Name = '나무 베기'; Targets = @('나무', '뾰족 나무', '굵은 나무', '쓸 만한 나무', '갑옷 나무', '어스름 나무', '벼락 나무', '흰 껍질 나무', '비늘 나무') }
  @{ Id = 'mining';  Name = '광석 캐기'; Targets = @('광맥', '철 광맥', '얼음', '석탄 광맥', '동 광맥', '백동 광맥', '은 광맥', '운철 광맥', '백금 광맥', '흑철 광맥') }
  @{ Id = 'herb';    Name = '약초 채집'; Targets = @('허브', '블러디 허브', '화살꽃', '마나 허브', '새록 버섯', '튼튼 버섯', '끈기 풀', '쑥쑥 버섯', '숨숨꽃', '깔끔 버섯', '생채기꽃', '증폭 버섯', '진정초', '끈적 풀', '솔솔 버섯', '선라이트 허브', '산뜻 버섯', '겹겹 버섯') }
  @{ Id = 'wool';    Name = '양털 깎기'; Targets = @('양', '곱슬 양', '먹구름 양', '구름털 양', '복슬 양', '노을 양') }
  @{ Id = 'harvest'; Name = '추수';      Targets = @('밀', '옥수수', '콩', '쌀', '귀리', '보리') }
  @{ Id = 'hoe';     Name = '호미질';    Targets = @('감자', '양파', '조개', '파스닙', '양배추', '호박', '개암 버섯', '마늘', '순무') }
  @{ Id = 'insect';  Name = '곤충 채집'; Targets = @('빛 무리', '설원 빛 무리', '곤충 무리', '설원 곤충 무리', '고요한 빛 무리', '따스한 빛 무리', '차가운 빛 무리', '삭막한 곤충 무리', '황폐한 곤충 무리', '일렁이는 빛 무리', '메마른 곤충 무리') }
  @{ Id = 'fishing'; Name = '낚시';      Targets = @('작은 낚시터', '남쪽 성벽 낚시터', '동쪽 성벽 낚시터', '동쪽 호수 낚시터', '해변 낚시터', '옛 낚시터', '하구 낚시터', '서쪽 호수 낚시터', '산속 낚시터', '미지의 낚시터') }
)
# 채집 스킬 아이콘 (게임 화면 캡처 원본 104px → 24px 축소, PNG base64 내장.
# 원본: icons\<키>.png(해독 바이트 그대로), 104px 캡처 원본은 던전이미지\생활\ - exe 는 이미지 파일을 추출하지 않으므로 스크립트에 내장.
# 채집 대상 아이콘은 캡처 수급 후 같은 방식으로 추가 예정 - 지금은 글자 카드)
$script:lifeSkillIconB64 = @{
  daily = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAQvSURBVEhLjVVNbFRVFL7tzHSm8/fOuT/vZ/oTWkit2I0x1KYRN2KkqW5QsVo1IUZTUYQYQuKCPxOILkBBN001xrSEykIoQReNoXEnNlLcmf6xQigbCrigJviZ+2Y6dN5U7JeczLx77/m+c8875zwh/gfZbKCZ/a2Kg32aC18oVRhSqnBcy+ADw01PCdFYH/VZE/L5/HpmfZIpWFBcgJENcFUjXPPAjCpAycI0kflISpmPcvwnpDTvM+vbSnpg9iEpgJJ+xDxo5cHoBrimAK39P5j9nihXFDVK6W+NLhKEArRSoLi2mmlZgFY+FJu9UdIyFLtfK+WD2a0wyW4VYYWxB8n2vw+tAih2B6LcgvL0ro2A2aZlbQJ2vT6VQyxWh2RdOny2HJrd+zIvO8vknCo0EZm/lKomX02AySARr0ddIo3u7s0YHBzE4UOHkbIijoErAxjyLgshYqGA4/gnpLR5riZfKUCOQaw2iXR9Fs/3voCzZ8ewtPQ3lvHO2wOI1SRh2IOnAjDr7cKWF7O5KcOKiZKX1koRZzOEl196FRcvTpRJV+L69QW0trQhn5VhqpjVuJDSfbaa3D7bHPtIJrOIx5LY+lwvJiZ+jnJW4Y3Xd4TB2BKWrO8KZrNPykjlkA8mD0LE0d7egZGRU1GeKkz+Oon3du5CU2MLyNGlHvEhmN0vKwXsS/QQj6fQ3/8mbty4GeWqwp07d9HSsgFCiBK5Dy09GBVAEJmhlQKSAwhRh23bXiwTXJn6HXt2f4ienl68sr0Po6PfVQgMDg4hHqurqDTNHowM7A3M8ZUC9SmC7zVhfn4+dB4ePoVDBz9GW1t7GKE1x2HMzxX3p6dn0NDQhGzWqeoTo/zwBruWBYhMGP1XQ9+EzmNj5zF6+kxYjgMDO5FIJEGORC7r4NKlyfDM/v0HQ1GtVmlGKyBz3pPMJhRIJFLo63stdJyZnsWxY5/h2rU/ce7ceRw4cAhC1CCfIwR+A+bnruL+/X/Q1dWNVDK9qoAtfyHEEwkiNWMFbMsPD49g8dYijh75BIu3bmN8/CdMTV3Bjh1vobY2jkw6h/ZHNoZBzM7O2WYCOao46CLRE5nTpU7mvVIaOI7CunXrw5wePfIp7t1bwonPT2J6ehatrRvC1NgUKWlw+bcp/HDhx7Dm7bALh1zFDQyIaHMo4HlehkheldJFLicRj9ejo+NxdHZ2Y+OjHdi0qQuZTD4cJdbsC21ubkF7+2PhecUBtB01/OA7way+Lw+74i2cLUS6WKrSQyZDSKVy5d+V3b68n0475XU7r5b3mM2ClLKhQqAoIvcUD0RHx9qsJHaPSD8d5S6DSO9mO8+r5tPDrVTqNvItUc4qMJtuIvcXJYNlx1WslJrSiCdpzjAHzVGuh6GW8m4/kzdO5N6xNyqaX0qFByK9QI467TjuM1HnZfwLbuEEPn8bWPEAAAAASUVORK5CYII='
  wood = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAQbSURBVEhLlZVNbFRVFMfvfHU+OvPePefe9zGlQ0HUhS6kkkoKbaMWVIgJcYMxdaUxsRFRoK0QSEjjnkRFN0Sr0ko0WPdEWaIrQaPG2pAay6asoB/YpDZ/c+9jhr7XqR//5GQy7+P3v/ecc88T4l9ULj+oicJnlApGFPnvKQ7OKQrOMAeHiao9QrQXk+/8JzmOs41c/S7JcE5xGzxVjYVWVSj2QOT9JmVwgpmdJGNDScmHpFS3FfsGACYfigP7S2tCKQ9aBfB0FczBr0ThviQrqRSR+kSpIAba0ICDRmgV2lDkDSWhDZHyPlQqjEHqoEqZkBI5lIplKGWueTGDKIxJFYr8V5NsIaUaZG1yGoczBygWK9h23wMYHX0bvT19yOXy0KqZQd0kWGXmxxrwNqKaZLVISq8zyOfL2Lp1G6ampmA0PT0N36+iVCo3gdfTVTW1+14IkbEGitQ7WgcgFRWUKapBS0srhBA4efKUhdc1fn4CmUwO0tV3n29eE8fRB4VpL8X6pukGkgrpVAuEyNrfhx96xMKa6eWXXkFKZCzMpHH9Lkwt9SXB7O81cNdR2NJxP04cP4Xh4bcs+Nat20luQ/PzC9jxaBdyueK61VsD23V6QSjyRkzOivkydnX3JjlrtBr7t7CwgO7u3RAiBSm9Jrvw7RkRTP5ZrdrgVAi19g7Mzt6IgZK6ePFLjH30MZ4/+ALeP/sBjh4ZQjqVa2IQpUkwh+e02mQdU6kMxsbGksyGxscnbNFNnP903F5b/nMZPbv7kM0UYM5Q3KAKoah6RrMxCFEstGL79k67/aTuLN1BZ+cOZLMF27r9T+7F4uKivffzT78gCGsoliVYh9aofrIFc/B6NLiMY2C3Ozj4WpKPH679iErZgeOwLarJ/bGjxxr3Jz77HKlMHg5pa2LHBocQFeadsZNLPrLpAkaGj2NlZaUBuHLlW+TzrZAyOoyuq5DL5jE5+VXjmUOHj0CIjF2oVoanbppzlpOSp4k0SJrcVUFugHQ6hyce78c3X1+2L8/M/A6SHhxH3V1MgEKhhM21Lbh+fcY+s7S0hJ6ePhTyJWjtQ0q+YE+y66oh0wVRP0fBrK2JGQn79z+LgYEX7epNS96bU+aZLJ5+ah9WVv6yJlevXoPSPhxJkFL2WoMgCFqJvJmo1eqT0n5M4LqETKbFmtldxmaVGRUaQqRx+vSoNZj94wZqtQ4USq2TjWFnxC7viXaxFhL/LjQL0xxmJpXLEgcOPIeurp2oVNw55vZNMQNrwvpNtiv/fwYmSGpksy3me7EchmFfkt2QlPwGkVo1+V2fkvVRN/B0aGoyx8x7ksx1IqJdUurvTB9Hadt4J1HdTM/7XxBVNydZ/6S0dPwBkt4lkv68AUVxz1RKPSdd74Lrqv7ky3X9DT3tIQ2iTIRVAAAAAElFTkSuQmCC'
  mining = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAASRSURBVEhLjVVtiFRVGL7unTs733PPOe85556ZVWnNKCl0WSrzo9hSc/1ASfFPP1OzsFVw0QL7YagEG4aZIshakrnqj0CEAkmUhIisfiRGtILu/tNsoy9ZbPWJc+/cO7OzWj3wMnPv3Pd53vd5z33Hcf4DhcJDxGSwWAi9lUSwT4rgkBRmD5HpkczMa2tryzbn/C9IKacJCt5j3FznVAGpCjRVoVU9JGkIEfzEuX6Dc15q5rgvpNQbpdS/SRmAKLAkkGTuERpKGmhtoFTwIxF1N3M1YxIJdUTJSpgoKQCJKCaSN0YApWyOLUb2NpMmECLot+QxIQmDfK4Mv0yQDUKcqfB+2svAddNwWzykUml4qVZwRrabDc3cjhDylcjXemXMl+jqWoAZjzwGL5VFNlMISWx3c+fMx7q167Fz524c2H8Q/f2H0df3Djo6HodfFnc4508k5JVKZTKR+tNWH5NnWgtYvXoNrl27hp6eTfjg8IfYvv1N7Nq1C5cufY+xsTE0YnhoGKdOncbcuc+gXBS24+8cx3FDASnV3kBXw8oi/ysoFTlmzuxAX18fBgcHx5HFuHLlCnbseAuzZ88B8wU8L4tyiZJTxhitcTh/sERkbiiKqo8FspkilnQvxejoaDMvhoaGsW3b66hWJyOV8pDPl8B8BVnjsKfPDpyEPOMoZRY2WmO/W/WUm8Hy5SswNvb3OPLbt29j4fOL4TgOGBdQKsqJ8usC9mQJof5wpDBbG4cb29P+wHRcvvzDOPIYXQsXwXE9SF3PaSyy3oWBQ2TebxQQXCPtZXF84ERC+PnZc7h6dQhDw8N4ae06bN7Si+kPz0AuX4IQOjzOSfUNoWQVjt0tjQJpL4eVK1Yl5Ec+OopMrogZj85C99LlOHvuXHj/2MBxpNx0OFwSumbLPQXMnljAVm/tuXDhy5Dk0OF+eJkc8kUfrteKqe3t+PnmzUR8/csb4DgtIFKQUt9HgJvXYgF7cp7tWhQmn/7sU2SKRRR8AWFXgFJIpdNY+cIq3Ll7N3xmZORXdMzqRCaTs2/vBAEbjubVJ+MLz81g/4GD+GVkBFPbp4XWCFkBpwCcdPg5yW3Fu3v3JV2cP/8FSkUfJZ9DhM8FoNr7RMLccDo7Oz0hgkGyHWRLODZwAq9u7MEk14OQBtzuHpsoAgiqouRL+Ezi64vfJCK7d78Np8WrFRIJhK6IYCDeQ72kAjDSMG1T4HMCJwUhbdVR5TasVaQMUuksnpo3D7du/RUK2HdjSfey0OJwIdojquyqp/mhgNY6z0he5cqgWGbwuYx8l3VrIgFTu6/htLjY0tubdPHx0QG4La2hgF3dRPKTZNlZlDlfwBq8rvteuxYmitpvZUbIFUrhzC5e/BZLl61EJleKZiaC65zz6jiBSERtDqsOvY9FmkXr3ZSZRDZfhs8UcgU//FvlFIz6RE83cyfgpDZxCu5EA47JVS3Gi9hgQodCteevc64WNHNOAGNyjhDmK5JttcSJHcRdWEvsTIRUJ5lhU5q5/g0tvm9eZKTPMAp+T8iUJTTg1krrtQgGhBDPNSfH+AevNAVav6YlcwAAAABJRU5ErkJggg=='
  herb = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAATxSURBVEhLjVVbbBRVGB4Q2m13Ozsz5zZntosKKwKtRRLjrYBWqRY0mpCG0hJeFQOID1xiMPAATYgPJNJCuGgISRXRRIJNSVwfQNKWKpY09UbbB4OJlAUMUSuFBvjMf4YdYKmXLznZOTs53/f/3/+ffyzrP6C15r4orxNCr5c8aBEi2CdEsJ1z/aZ29dxyq7yk8Mz/grDT0yRP7/Blec5X5RhvCaHhMn/Qc9TbnufZhRz/CKXUKimD37U/xRApmYIUwT2LCw0ug1vv9Rnu+gsLuQoxQUp9IE9658qTCq4Ri8VRUhI3z8yViBUnkIi7EDwAY2JtIWkEIfQH2k/fRUxiTpIbkrKEa/aNjU1YvHgxEgkbzBN4+aVXMLd6PhyHQQofjMkVhdyWEP4b40XuOgKzZlWhqWk5MpkZePGFRcijvr4ee/fsM8/nh3OYPn0GnCSjzG4opR6PyIMgSEupRwrJOfONDT093xiS4eFhbNz4Di5evGj2hw8fMcSEa9fGUFFRBbvMgxIpCOaftizrPiMgpf+e1vdGT9akgvuROx+SEHpP9+Lo0aPmub//e/z4w0/o6+vDpk2bMXHiJBOQFCkolYLr8iVWJuPZQgQXwkLeFiG/mSdhWROwbt2GSGB0dBRtbW24fv262Q+cGUB3dzc6OjqwdGkTkrZHHQUpTcGzlpS61lfUIaRMvyH56lVr0NPzNT5s+whTp2bQ0NCIoaEhQ5rNZnH58mWMjY0hl7ud3c0bNzHn0cfMeeLyPPUndc56309BSt8s8p0zhYGBwehgf/93sG0Htp3Ehg3ro/9HRkbQ3t6O1tZWnDp1Cpcu/YaZMypNHcgqzjQsyXUrdU+Ylm+US0tsfHzwUEREWLlyFYqKipH9Iovjx7/C2bO/RO+o6M1bm1FR8QicJFlE9yUAZwEsmi2+St+ySBv/kzY3kVBUefR+24uurm6cONEJy7LQsKQxekc49+t5eC6nwkYX0mQghN4eZhDeVBKgPaUZBGlzoY4c+Twi2rlzF556stp0TF3dIpMNddn+/QfgeRycq5DcC+22hFCrfRWOAiXLwTyFeGnS2EQdVPPscxgcHDT+XvnrSiSUzX6JTGY6iotK8FDmYbgOoxsMKfWt6H0wz4elvNQT1FKm6o5EZUUVli1bjvr6BrTsaA3TPzeM2bPnYMuW5kiA0N7egeLiEthljmlpIg6XAmcSrssu0D2bzLkeyo+FysoqbNv2Ljo7uzA6ehXHjh3H7t17je/UBCdP9kQCXZ3dSMQdQ5gvbBi9NMtx2MH8HFpLN5m8Z0wYMor40KFPUVqaQEvLTsycWYFYrBQPPjANW7c2Y++e91FTUwu7jAacNt8GKmpojTDLcZx5RkApFRfC/5kEPDcsUmvrLvT19SNWXILa2jrMq65BMsmQTHoomhzD5EmlKEt4UDINSWPbI1tCAcqIufyzaNiF8yhYQEUui3tYWPcqmpu34fXXVmBu9TOm6FJSp6Xu8Dm/qN/DjglFaFz7Oc/zUncJEDjXb5GI4CnEikuRiNugrxrzQqLxBcKo7xC5yh1/fiF3BM7lGiH8G0qFs4luIxFLSYUcn5giF4xsosjlgkLOeyCEeFqKoMeXU0KPSYCKyMPvgyEn3/O/RkR+4rp6SiHXv2DzRMb0MsGDrOD6j9ttGLaiJzQc5uccTx5MJuXzhafz+Buq9FDwlVLWVAAAAABJRU5ErkJggg=='
  wool = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAASBSURBVEhLjZRriFVVFMe33jv3zLmPc/bae5/nvT7ogQjVCKWBWEqNppkiiiaZlohQpGkpUxEFWcE0laAOQZof+uQjnTQw8tEXibQcB5JemBFlhqP4mEfiBDP/2PvOvTpnpsk/LM77/9trn7UWY/+jfD5SROFM6QUNpMItQsbbSMYbhYieJy+aUmIlO/nNLclxnNuJ1GbOi+1CFiG9GNIrDQxVhJDxaeFFrwghnKTHf0qIaBWXQQfJCCRikNDHwSFkbCDKL4JU8DNROCvpldQIJYOPPa8EKq8OtTbHyHQOLg+HBJQjglQxhApB0lufNK2KZLhdb0XFwLIcLH1qBVatfgHpmhxyeWkMk6BqyAhC6aP/TNKbcS6fVTeZ62Asgw1vNUJr64fb4bgKVq07PESYjHodISZVzamWRnHudQsZmJdcWQ6WtjF/wWID0Dpy+EuUSrchYznDQnRREAVtjC1MlQFuuEnon9kPqEAytoO6CRNx7dr1KuSbb1sRFcfAsgrDQqQsgZxgEdPlRTy4YF6mCLblIpPOI20VkM5kYVl5nDzZVgVoHfziCFxHIpsTg4xvZBGBuHdIl+R0s2IKoVQRD017BLMfnYeZs+Zg8pSpGDN6LBob3xkA0Nq18xOwERZcHvRnMjAboYP8LkYyahCqCMf1IVWE48dOVE16+/rQ0dGBxsYm/PH72er9lpYWnD37J157/Q0wVgOSYbl6BgBCKBmCEYXN1e2xOe64czxaE1uit6i5+QNz3tfXh/nzF2DPnhZzPWPGbKRSFpTSppW+6O8NGYNxHm4TFIN4CE4hUjU2/LCIT/ftHwBpanofJ1tvgC9evITOzi6cPn0GYRDDKQgI3WxVgI4iGPFoYwVAej9FADvrIGvnsXbNi7hy5aoxPHfuL6xf14Cenn9w6tT3qK+fgen1M82zrVs/AmMMeQ1JAgSPVt8MIPINhLsSjKVQV3cfdu/aa4xOnGjFkieWYt26BixauNiYNr37nnm2bNly2FnXjJb+IWg6mxUKwf3G2AASQQGsTB416SwWP/4kfvzhJ5w/346e6z2YM3eeAVh2Dl8fO24gbW3fYULdROSyLpQuU/IvMMbureGu/4ugIQA8hOjPbASzwLnCmxveRmdnJy5dvoznVq9BbTaHUWPGYsWKleju6sJn+w8gna6FFPpbb4fpZNeV63VZJc0rAEkRJIXI58ls29133YOWvfvMqjdtbjaZ6Dhw4HOcOfMrCnmum0wv6AEDCIIgR+T9NlQWNwOkCEzUWnljePDgYVy92oFx48ZjzmNz0dvbiy1bmpFKZbR5S3XYaQlX1OufmwQMCtKFECCdtjFt6nR0d//dX7jA0aNfoRiPQjZbaBdCFAcADET4a8tbpefIEOaJ0ANv0qTJePmlV7H86ZXwVIys7VxXSj2Y9K6Kc38NUdgr6BYg5MO2C2Zc1KRyegC2+yKuT3oOEpE3mXP/uO6Pco8MBdP3dGOWzwUPdxPR6KTXcBrJeWkJ8fAQ52GnzqgCNNlRBO767dz1d7iu/3Dy44r+BYXUEafdhEUlAAAAAElFTkSuQmCC'
  harvest = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAASCSURBVEhLjZVNaB1VFMcnycvL+5g3c7/vfL0WtEqTaCwotYbYUJuksbiRil24Km4U/KiaBoMbsYi7gp+gNUIRLGhbWhdaU2sVlFpsGl2oMS4srpKuWhPJF/Uv9755j5epUQ8c5r2Zuf/fPeeec8Zx/sNcNxRUJsNchqNcRK9zGR/mMjokRPyUDKt9TpIUs2v+l3le9WbON77GRDInVAKhjVchdbVxVaoKJZMZKeMxxpiX1VjXGNNPUBFeE6oKIRNwGUHIGFLUXIgYXNauSibQwQZIlUwLEdyf1cpai+DqiJQhqApBpQbjIZiIIEQCyROoFGIAdZcqgTIRabuZkaxowzhV40JGYCJIPQShAYolilzeRaHggREFKSJIEa6B1EE6qIKr4LGstkMIf5w3hGue73BRrjBs3daHB/fsxeDgbgQ6QanoQadpywLM2UidXGdMb22IUxpVCQsWSJN4a66A/h07cebzs1hcWkLdJiensGtoN9pzRXs2NwBMuoIqpAovOY7TVgP4yatMxPB5AC5CtOWK2PPQXiws/NkQbrb5+XkMDQ4j115Mo6iB6gCpYgRBFULohx1TXoSGVyiPQFmEQpHg9p67cPXqNSv2V1Y9tdnZWXR23mbTpaQ5k6gJYFKVgItgwvGYGmRWPLTelivhyPsfWJFm8eXlFXx2egLj4+9hZmbG3vv0k9NwywSCBzVIM0AZQDzvUC5HTRka8ULJR8+WOzGfSc25L77CPb39yOfLcBwHWkU4M3HWPht7/gV7jzNlS7UZYP47lAVvMB5bgNPSgQOjY2vET5w4hYrL0NZehomU89CWa2dXD06e+hj7n3kO+/Y9ijCqgjBt8193CyAsOGwApt5z+TI+Ona8IX7x4hSEDG0frKkWXUWx5OHWzd2Y+v4H++6LLx2E05KDUCGkMumKoIIEDqXhIQPwfAWPCHw3eckuWFxcQl/fDuRyZZNL280NiIhR8QRu2rQZly//bt9fWl7GfQO7kMuXoLSJILKd7RAWPlkHmPr/afoXu+CtN99Gi9MBziObmmaA/S0SG/HQ8ANYWVm1a378eRpRshE+ESkghlOp6LtN/n2iQZiygJXVVXR33YFikYCl1WUhGecyhNOax8GXX2mk9Z13x1EsVyCU6fToiumzdkL1r6YP2jtcfP3NeRw7fhItrQUrUi/frHgd4FOJis9x9tyXFnD+wgW4HrHPuAyO2k72fTliFpRdju39A+jq3gLXE00AkyIzVZtmVQowOy1XKDbd0olnRw5gW28fPJ/bvhBC3GsBWusyYeo3c3gdBR9uhYMLs8va7v8RIIJ0l6FJBdyKsPOr5FLoIDFj4kRj2NkomBowiyjXaz1NkU2TAdkD16nXImlOmf36qXiOMRavAaSQ/RbSDFoXUKs6+0GyHhlhM/iWiEi2Z7UbRph4mnF9vRHNuoA0gtTTqTrHmBrIat5glMpeQtW3ZoSb3FNzFmaXDUD9PBS41Gl/hB9SGm7Iav2btRKSPEK5niBM/2FFeWy91tlmfkVzhMujnKud2cV1+xvpKvPOaFkZwgAAAABJRU5ErkJggg=='
  hoe = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAQ/SURBVEhLjZVdaBxVFMenyWa/d2fnzr3nfuxsipQ0DVWKRG1paxFNtX0VrW2KINVqkrbqQ1EaqrSKlCIUbdIXkyBFNOKDVPsgxjyIvvjkg4oWReprUmqwTSR+xL/cmd3ZzSQ1Hjjs7Myd/++eM+ec6zhrWFFrLlSwRwj9AiczIoQZE8Kc41w/K4Te6QRBLvnO/zIhaht8bs4rbmakrEKqYKVTFZLMj0zUTjDGykmNWxoT8igX1d+kWg9JAYgMxCpu71s4qU5wUb3Cudqb1EraOi7lRVIBBNUgyP6uFF7NyYJkAF+Y40nR2ASpCamDcLHPNbK5ElIdWRTLLjK5PNo7Mkhnc/B8AVI6AYk2ZVNHpAaS2k5FiEFRF/c8gULJxYGDj2P45MvovXsrDj11GCMXLmDo6DEIqVCueOHaJEDImr2/xJi8Jxb3PFNjguZ9ZcB8ibLLMDYxjobdXPg9vrb26WfTMLVOuBW+IlUWRMqmV33tOE57CPAFvSmUgS81MtkiTp1+NRZbWibdtLfGJ8IUctGaKhuRjcRWXQ3ck/scW14+6Vmuqih5HBu6ujEzOxuKWPF/EsKz165hYWEB1+fm0NXdA7fiJ9JUd1mDz82Uw0jv5iqALw2yRRe77rs/Idm06elpBLUAp145Hf6/s/culMpsdQAF8Hn1puPbDtURIFeqYNuOnfjzr79bZKMYvvnuW0ij4TgO9vf3h/d2P7Q3TFNUoo30NJ1kDQ5TerQBKDOBam09fr76S126maDH+vvhpNIoMY7bujbixvw8Pv/iSzhOG3KFEqSO+qABi6474TBpxhoA66lMFm+cH10GsLv3ScH1JXwZIJ0v4enBIbx4YhhPHHoSDz/yKLL5QtQDSYAvzblWQMmtYPMdW3D917l49yOjo2hLpcGljtaRQjqbx2tnzobP7Yfv7tmMYsmLRseyCIQ+1gqwTZRKZzB88qUYMDB0BO0d6fCZkBqcJPLFEi6+82685tJHl5HOFsF81RJF1aaourUh3vCKTyi4DJ9MTYcv79t/INxxs1o0XI/BBJ34/ocrMeTwM4NhpHaMkNUSetbpdXo7GFc/2T6IIaqKfNnDptu34NLHl7Ft+46wu5vNZIebQUc6h74H92Bx8Y8QYHsjLF23AqkNmKDJeier46QtoJ5jadBoPDvomKgPN5sianYuJ4V17SmcOft6HMXA4BF0ZLIhgHN+bwiQUhY4qauiNYoGSMh67uveArDu+RykDMYn3sZ7k+9j46Ye+ILApfwwHnbWyJg+qaJDpFVgLbcfkjFCLl9GtlAE4wJC6RnGguoyQAgher5Ry0mhtTwcelGUi1ypXUnt2Djp50iaJVIWkjxUbuHSQNr1dudEfUnNFSaE2C6U/koae95aUKs3hW2kdWFbBB94Wncmtf7L2ipEB4VUU4LMjagz60difeYwMjM+qUnXpweSLzfsX7YbGg4IQ29fAAAAAElFTkSuQmCC'
  insect = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAT1SURBVEhLjVRbbBRVGF5BA8v2sruzO3PuZ3Zm2wKaKLa0hSgvVqNQ0wfEmIiaaBQIIEQuCQFiwdsDAsFrAvqAGjE+SAIoyIuUChQEDBAvUYkPGmTxibLSRoKfOWd2h2WJly/5s2dm9nzf+b/znZNI/Acobc0JEd5PRXEl48HrjAfbmAg2cR48K2XrXUKIZP2c/wUpZci4fI2JQknIIoRqhZCtEKolLqlaoGTxB8lbVmWzxaZ6jn8EFWoRE/oilyEYD0F5AZT7YCKIi/MAUoTQsgitWs34e871A/Vc9biJUb1dGGIZghhiFhVhCoRpuEQhm2NIpz00NWbR1JBFPs+gdAt8XYQS/vJ60hiUqHeFCEFZAMoDODmG5mYXjkPAuQ9KJHy/BVM7pqO3tw8L5i/E4kVL0NHeDSfrQasQWoeQUs+v504wphcIa0eAvCuRTudx55Qu9M7qQ1fnNDw0+xHs2f0Zzp8v4dKlMmph3vX1zYaTJVAyMHW1UCh0xuSZDJOU6zIVAVyi4eY53nrzbYyOjMQkB74YwJrV/Th8eKiG+q94NDh42HbBmV/pwj85Z86csVbAJWKLUCGoKGBCKov16162k347dw7vv/cBThz/2j6XSr9j/rxFGBg4GBNXcejQkYqAhhQF+H4AxuTDCRMvj6kLJinGGq1a8Osv5zA8PIzurukYM2YcMmkXK1esikTOl/DY3CdQKl24TmDu3MfR3JSD4AUI7kOpAFyo/QlK5b12U1kBWYdhyh2ddsLQkaNINztgVIF4EjePTWLN6ufttx0ffoStW9+JyTdu3IzGhjQ4M+SBFTBdCO5fSnjUX8l4EZT5cPIUkyffjsuXR3H2p7OglMNzmfWVeMpu4qlTZ1Aul7F2bSS2b99+OI5nv5uQCBbGAkqGSBDiv2E6INSHRxWyWQ8DBwbt5Jkze5Ga0FRpO0ByfCNeevEV+23zpi04fvwkJk28DTmbnmJEbgUKECKAr1qR8Dy9zR4k6ttqSGXw1JNPV2waguO4yKTzdlXJ8SksW7bCflvXvx4dHV32sEW2FCu/ZjFGIIQvjQBVm2oFCJHIpHPYtWu3Jdqz51O0tU3C+HENaG7KYu/ez1Eu/4HOqd1obGi2qbHes1qByCKtikjkPbW4VoBxPzqVOrTkBiZRO3fuwtGhr+zzt998B0YFXJdUBPzI/wr5tT0IjEV+l0c0qkWZBhM+sg5BzvGwdOlzOHHiJC5eLNuVV9Hf/wKSyRQ4k1akSnxNwKbpQqK9vf0W15U/EuLHApRHIsQTSKWa4bkcYTARE9tuxenTZ6zAyMgoenruszYJXhEQCkJEY3MvSe7vsCeZ5NVyRgsgnra5NxW1HpV5NiITko2YNetBXLnypxU5duwYuLllPVFZuY4EhA8lfVAq77YCnuelCBE/c+KDEUOowatV277QNkkbNrwaW7V2zTqbvMj/SMCeYi4/iS87A8ZUDyUaxDPWaFCi7PVc240RMZ1QKjB48Etr07xnFqKxIVPznwI41yUhBL9OwMB1+VJGzb0fxZUQcYNdJh1uniEM2jCte4Ydm8XE5EyPCiJm1HPHoJQvoVRcZcwI8LiLalUjaDoxca4uwLzjTJUYYz31nDcgn2fTCaFDjInrNroqUJv16FIzq1cfU0pVPde/YYzr0kcJEfsZVcPVPbhGalNT4lTtcF12T/3kKv4Gzb9C+9eSXpkAAAAASUVORK5CYII='
  fishing = 'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAATnSURBVEhLjZVZbFVVFIZPe+fpnD2cPZ3biwEHDAkSAymGFC8iJmqhULGlVUzkDQlUVIL6YhH1BQkR8EGDhvgixgQKBMJgEBAfHAnlycjUBF/a+IDWGmmCv9n70Gs4DLqSlbPvvXuvb6+1/nWu5/2Hlcv3hZTqx2mg1lMqtxMidlAqthAS9tFyrc3zWgrJM//LfF/cTSnfRokcZkyDsQiMGcTr2EkQgRD+MyHsdcaYn4xxWyOErSaE/8a5AGUclIagVIBSeQsXYCwEIeynSoU+kYyVtCbfDz6xh7LZItLpHDKZHCi1EOt3gsTPIODrkkEbVvbJx77PQAKB9icXo3NJFzo6liCTyaOpKYVS0QejEpwp5zeD4t8olSuTsb1yofyClAaHD32BDz/4CEePHMPIyK/47tvv0de3Fq+ufw33T52GdCqHQr58W4DNhDF5jTHW2ghOKa35Zf8PrSJcOD+E/fsPYO/evbh08SKOHfsSx4+fhLXR0VHs3LkT06fPQJOXQRDYkt0MYkyBEHna87pSDsADvlVyCRowTKpNxpQp92L+/PlYsWIF6vV5eKrzaRw4cBD423Fw5coV9K15CalUDpUKbfThRoiB76tuz8or5GJEhAqCKwQ+RSadQ2vrbFy+/Avq9UfgeZ777qHZc7Bv3/6YAuDdTZudEAKfgDHh+jPhnGlQIo56UsrHpNAIuQUYhKFEPlfAokWLXZDe3uVIpTKghCObyTvQKy+va0A29G9EqjkNzkSj+dZDbgFy1BNCrNciQhgacGEghEYhX8LChR0uQFfXMmTTeRcg5BIkYC6jlStXNSCdnUuRas66oEmIJ0P9vpJViNDe3kCENwK6u3uQyxbAaAg7eEIo97SQTZs2uz3nzp2HUhH8CksADDzB9Y4JgHOhkM8X0d6+yB3u6XkG2WwOShk3bLaEQir4FYIgoBgcPOv2vbXxHXhe6hYAYbZo1QIpIudJQHd3rxuy3bsHsPHNt10PpNRun10vW9aLXZ9+hueWPw8bhwRhozz2whaw5o6Arh40Nadx5sxZXL06jhkPPIhy2XcQm41dr1q1Gj/+cBoHDx5CsVgBI/I6QMNTqjpbyRbYMlmXwqCQr2Bh+5IGwPOaceLEV+7z4cNHXHlcqYRCLleIZwTA+Pg4Zs1qRbFQdqpkLBzxZs6cmZEyOmezmIAUCwEWdyx1h2wmtqGnTn2NsbExDAzsQ612l9O9zTiXLTkhTFh//wYnaztXjPFdbpKF0OuM+RdQKVHMqy9wB7Zt3Y65bXWMjf2JPbsH4HlN7vZKGAegRCKKahgaGnL7BwcHY8UxAULCuQ6glCpJbS5pHUNscygR2Pre9sbNLl64hLa2Okqliqu/FgZK2N61uLdt/xsb3L6TJ09dD873NF521qIoWmBMFVobJ0l7y0qFuFeFHaQpk+9BqeRDhREUN87tgCpRBecaUkWunFOnTrNyHmaMVW8AWJPSrI0hkYPYm1pIoVBxGTmlhQYqNNDWHSByWdt3T7FYtv9sf2nd8nAydsOkNC9qHV3TuuogdkJjldUghXWrtFjSFhC7gVFVSGmGpZQLkjFvMiHEHK3NN1FUhdFV6OuAGBILwZbGiCoi2QIjDbTUn1NqJiVj3cmapZTPKhUdVbL6u1Y1GD3JTatdW4gJo2HDzS7J5aPJwxP2Dymw9f+Tl5meAAAAAElFTkSuQmCC'
  catLife = 'iVBORw0KGgoAAAANSUhEUgAAABQAAAAUCAYAAACNiR0NAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAGnSURBVDhPxdJPiE9RGMbx8S+SIgumTP78JNkiJpGoWSiU1WRBiSILQ7OwUEZsLAhZShZW7JSFUpKyZEVZz4qwUKQsPq+Oee+v68zFpORbt8593/d57nPuOQMD/4OIWI3zdf2vwV58iYiFdW/GRMS8iFhc1jgdU/TyfWk9/0ciYhGe4QweFDecw21cr+dnBA5lsj74hmX17C/BKoyWQ8DDDsNPuIVx7ImIJbXHT2AMk7VRF3iJbbXHNCJiLtbgRIfJh4jYHhGDta5P+SfY3FEvW3uPj2k2ia840J4rNwLDJUgjPJwBehGxEhsjYhYuYQg30nA3duF46nbmbsZSP5UaG1JwB0dzPd4kwLGsDWWiBRFxP2tb8Q6vI2JOE7mkeZMDO3Az13fTcEsR5GwPr7K/v9yGXF9pAjQprmXjBS7mFgoX0mgT5peTzbm3OFv+ab6P1IZr8bll9IM8hBU5c7DuF/Ckv93KdCSvRS0Yzf69jt5zLK+9+mAdHleik9l7VNWvlgOqPaYREbPLl1vCU1l/2qpN1LrfgiO5nfLsK7WIuNyqra81/4TvZ+zNNSBx/2oAAAAASUVORK5CYII='
  catBattle = 'iVBORw0KGgoAAAANSUhEUgAAABQAAAAUCAYAAACNiR0NAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAEpSURBVDhP3ZTNKkVRGIbPgAy5ACMjBshMOZSiGChjl6EwZehEyBUY+rkJ12CiXAEiwimp59U6fVur1zrbyUR5ag/2t7736du7tVaj8S+RNAqsA1vxrEnq876ekNQEHmQAY977I8CspCeXJYAp769F0gLwEuFbYEbS9q+EIXuL4B0wkerAeTbkiOeKAIvAazbZeKpLOsum2/VckYKsM5nJjj3XARhIi2kbxPu8ySZT3WSH7vlC0hDQjsYT4N5lwGkm23PHN9K2AJ6z0E2Xf1b+zBLAdDbdUdTyyQ48U4ukfuA6wu/AVSZreX8tkgaBy0qQA+x4fy0uS6cC2Ace433DM7UAm5msDSxFPR2x6vyueq4rwArwkW4SYNnW5oCLavv0TNxzw17/Uz4BYO8JTHUO+5AAAAAASUVORK5CYII='
  catEtc = 'iVBORw0KGgoAAAANSUhEUgAAABQAAAAUCAYAAACNiR0NAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAADQSURBVDhP7dTBKoVRFIbhMxBFJqdMFG4Ao1Pch7sxdAluQGZuABOUsc7UfaCMeJa2tr/zL5s6/kzkrW/wrd16W6M9Gv02WMqzH4N13OOo9IhYxhY2ciJis+TbA7AXEYGb2k/whIdGHvFcdrKnA5MqPK/9uvSvwGlELGRPR0N4mSUfYIqV7Ogxp/Ag739iTuFtRCxmR4+G8CqLZsFxdvRoCM/wipdGyrxkkj0dM8KL2sfYxXYjOzWr2dORhYP5Fw4H+1X4/jkMBmu4w2F++zu8ASXM53NtJAuMAAAAAElFTkSuQmCC'
}
# 맵에는 대분류 버튼 아이콘 3종(catBattle=공격력/catLife=생활력/catEtc=일 아이콘, 20px)도 함께
# 들어 있어 같은 디코드/실패 로그/종료 해제 계약을 공유합니다 (2026-08-05 사용자 제공,
# catEtc 는 2026-08-15 사용자 제공 work1.png 64px → 20px 축소 내장)
$script:lifeSkillIcons = @{}
$script:lifeSkillIconLoadFailures = @()
foreach ($lifeIconId in @($script:lifeSkillIconB64.Keys)) {
  # 아이콘은 선택적 장식 - 실패해도 글자 카드로 계속 (단 조용히 삼키지 않고 실패 ID 를
  # 모아 시작 로그로 경고. 임시 리소스는 finally 로 항상 정리 - 리뷰 조건)
  $lifeIconStream = $null
  $lifeIconTmp = $null
  try {
    $lifeIconStream = New-Object System.IO.MemoryStream(, [Convert]::FromBase64String([string]$script:lifeSkillIconB64[$lifeIconId]))
    $lifeIconTmp = [System.Drawing.Image]::FromStream($lifeIconStream)
    # FromStream 은 스트림 수명에 묶이므로 Bitmap 사본으로 분리해 보관
    $script:lifeSkillIcons[$lifeIconId] = New-Object System.Drawing.Bitmap($lifeIconTmp)
  } catch {
    $script:lifeSkillIconLoadFailures += [string]$lifeIconId
  } finally {
    if ($lifeIconTmp) { try { $lifeIconTmp.Dispose() } catch { } }
    if ($lifeIconStream) { try { $lifeIconStream.Dispose() } catch { } }
  }
}

# 대분류 버튼 아이콘 (Paint 로 정중앙 글자 바로 왼쪽에 직접 그림 - Invoke-MainCatButtonPaint.
# 아이콘이 없으면 글자만).
# 원본이 흰색(투명 배경) 아이콘이라 라이트에서는 꿀색 활성 버튼에서만 보임 → 라이트 비활성(크림)용으로
# 진갈색 틴트 사본(라이트 themeText 66,50,22 고정)을 만들어 상태별로 교체 (키 고르기는 Get-MainCatPaintIconKey,
# 상태 변경 시 다시 그리기는 Update-MainCategoryVisual 담당. 사본도 lifeSkillIcons 에 넣어 종료 해제 계약 공유).
# 다크 비활성(어두운 회색 바탕)에서는 이 틴트가 바탕과 거의 같아 흰 원본을 그대로 씁니다 (2026-11-12 다크 모드)
foreach ($catIconId in @('catBattle', 'catLife', 'catEtc')) {
  if (-not $script:lifeSkillIcons.ContainsKey($catIconId)) { continue }
  $catSrcIcon = $script:lifeSkillIcons[$catIconId]
  $catDarkIcon = New-Object System.Drawing.Bitmap($catSrcIcon.Width, $catSrcIcon.Height)
  foreach ($catPy in 0..($catSrcIcon.Height - 1)) {
    foreach ($catPx in 0..($catSrcIcon.Width - 1)) {
      $catSrcPx = $catSrcIcon.GetPixel($catPx, $catPy)
      $catDarkIcon.SetPixel($catPx, $catPy, [System.Drawing.Color]::FromArgb($catSrcPx.A, 66, 50, 22))
    }
  }
  $script:lifeSkillIcons[$catIconId + 'Dark'] = $catDarkIcon
}
function Get-MainCatPaintIconKey {
  # 대분류 버튼에 그릴 아이콘 키 (순수 - 진리표 대상). 라이트 비활성만 진갈색 틴트 사본('Dark' 키)을 쓰고, 활성(꿀색 바탕)과
  # 다크 비활성(어두운 회색 바탕)은 흰 원본을 씁니다 - 틴트는 다크 일반 버튼 바탕 위에서 ≈ 1.1:1(계산)이라 안 보입니다(2026-11-12 다크 모드).
  # 틴트 사본이 없으면(디코드 실패 등) 원본 키 그대로 - 원본도 없으면 그리지 않는 판단은 호출부(Invoke-MainCatButtonPaint)가 합니다
  param([string]$IconKey, [bool]$Active, [string]$Theme, [hashtable]$Icons)
  $paintIconKey = $IconKey
  if ((-not $Active) -and ($Theme -ne 'dark')) {
    if ($Icons.ContainsKey($paintIconKey + 'Dark')) { $paintIconKey = $paintIconKey + 'Dark' }
  }
  return $paintIconKey
}

function Invoke-MainCatButtonPaint {
  # 대분류 버튼 아이콘 그리기: 글자는 버튼 기본 정렬(정중앙) 그대로 두고, 아이콘을 글자
  # 시작점 왼쪽 6px 에 직접 그립니다 (활성 = 흰 원본 / 비활성 = 라이트는 진갈색 틴트 · 다크는 흰 원본 - Get-MainCatPaintIconKey).
  # Button.Image 방식은 '글자 정중앙 + 아이콘 인접'을 만들 수 없음 (2026-08-05 정렬 수렴)
  param($Sender, $PaintArgs)
  try {
    # 2026-08-15: 기타 버튼 아이콘(catEtc) 추가로 2분기(battle/life)에서 3분기로 일반화
    $paintCategory = $(switch ($Sender.Name) {
        'btnCatBattle' { 'battle' } 'btnCatLife' { 'life' } default { 'etc' } })
    $paintIconKey = $(switch ($paintCategory) {
        'battle' { 'catBattle' } 'life' { 'catLife' } default { 'catEtc' } })
    $paintActive = ($script:mainCategory -eq $paintCategory)
    $paintIconKey = Get-MainCatPaintIconKey -IconKey $paintIconKey -Active $paintActive -Theme $script:uiTheme -Icons $script:lifeSkillIcons
    if (-not $script:lifeSkillIcons.ContainsKey($paintIconKey)) { return }
    $paintIcon = $script:lifeSkillIcons[$paintIconKey]
    $paintTextSize = [System.Windows.Forms.TextRenderer]::MeasureText($Sender.Text, $Sender.Font)
    $paintIconX = [int](($Sender.Width - $paintTextSize.Width) / 2) - $paintIcon.Width - 6
    $paintIconY = [int](($Sender.Height - $paintIcon.Height) / 2)
    $PaintArgs.Graphics.DrawImage($paintIcon, $paintIconX, $paintIconY, $paintIcon.Width, $paintIcon.Height)
  } catch { }
}

# 슬라이더 상태: 선택 인덱스(전체 목록 기준) + 표시 페이지 (3개 단위 - 설계 합의 규칙:
# 화살표 = 페이지 이동(끝에서 비활성), 점 = 페이지 수, 카드 클릭 = 선택,
# 스킬 변경 시 대상은 첫 항목으로 폴백)
$script:lifeSkillIndex = 0
$script:lifeSkillPage = 0
$script:lifeTargetIndex = 0
$script:lifeTargetPage = 0
# 자동화가 지원하는 채집 스킬 (워커 $lifeSkillMenuTable 과 1:1). 시작 게이트와 '적용된 설정'
# 안내가 같은 목록을 봐야 하므로 script 스코프에 한 번만 둡니다 (2026-08-08 - 함수 지역
# 변수였을 때 팝업 쪽에서 못 읽어 낚시도 지원되는 것처럼 보였습니다)
$script:lifeSupportedSkillIds = @('daily', 'wood', 'mining', 'herb', 'wool', 'harvest', 'hoe', 'insect')
$script:lifeCardFontNormal = New-Object System.Drawing.Font('Segoe UI', 9)
$script:lifeCardFontBold = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
# 선택 카드 배경(lifeCardSelectedBack)은 폼 생성 앞의 팔레트(Set-HoneyPalette)가 같은 이름으로 정합니다
# (라이트 = 확정 시안 #FAF0DA - 안전 중지 버튼과 동일 계열 · 다크 = 58,56,50 - 2026-11-12 다크 모드)

# 콘텐츠 선택 - 생활용 라디오 줄 (전투 pnlCategory 와 교대 표시. 라디오 상태는 서로 보존)
$pnlLifeCategory = New-Object System.Windows.Forms.Panel
$pnlLifeCategory.Location = New-Object System.Drawing.Point(15, 20)
$pnlLifeCategory.Size = New-Object System.Drawing.Size(484, 26)
$pnlLifeCategory.Visible = $false
$grpContent.Controls.Add($pnlLifeCategory)

$rbLifeGather = New-Object System.Windows.Forms.RadioButton
$rbLifeGather.Text = '채집'
$rbLifeGather.Location = New-Object System.Drawing.Point(0, 2)
$rbLifeGather.Size = New-Object System.Drawing.Size(80, 22)
$rbLifeGather.Checked = $true
$pnlLifeCategory.Controls.Add($rbLifeGather)

$rbLifeProcess = New-Object System.Windows.Forms.RadioButton
$rbLifeProcess.Text = '가공'
$rbLifeProcess.Location = New-Object System.Drawing.Point(100, 2)
$rbLifeProcess.Size = New-Object System.Drawing.Size(70, 22)
$pnlLifeCategory.Controls.Add($rbLifeProcess)

# 콘텐츠 선택 - 기타용 라디오 줄 (2026-08-15 신설 - 전투/생활 패널과 교대 표시)
$pnlEtcCategory = New-Object System.Windows.Forms.Panel
$pnlEtcCategory.Location = New-Object System.Drawing.Point(15, 20)
$pnlEtcCategory.Size = New-Object System.Drawing.Size(484, 26)
$pnlEtcCategory.Visible = $false
$grpContent.Controls.Add($pnlEtcCategory)

$rbEtcMerchant = New-Object System.Windows.Forms.RadioButton
$rbEtcMerchant.Text = '고양이 상인'
$rbEtcMerchant.Location = New-Object System.Drawing.Point(0, 2)
$rbEtcMerchant.Size = New-Object System.Drawing.Size(110, 22)
$rbEtcMerchant.Checked = $true
$pnlEtcCategory.Controls.Add($rbEtcMerchant)

# 상세 설정 - 기타: 냥코인 뽑기 (시안 확정 배치 - 카드 + 목표 냥코인 + 골드 상한 옵션 + 안내)
$lblEtcFeature = New-Object System.Windows.Forms.Label
$lblEtcFeature.Text = '기능'
$lblEtcFeature.Location = New-Object System.Drawing.Point(15, 20)
$lblEtcFeature.Size = New-Object System.Drawing.Size(200, 16)
$lblEtcFeature.Visible = $false
$grpContentDetail.Controls.Add($lblEtcFeature)

$btnEtcNyanCard = New-Object System.Windows.Forms.Button
$btnEtcNyanCard.Text = '냥코인 뽑기'
$btnEtcNyanCard.Location = New-Object System.Drawing.Point(15, 40)
$btnEtcNyanCard.Size = New-Object System.Drawing.Size(158, 34)
$btnEtcNyanCard.Visible = $false
$btnEtcNyanCard.TabStop = $false   # 기능이 하나뿐이라 표시용 카드 (선택 스타일은 테마 적용 후 지정)
$grpContentDetail.Controls.Add($btnEtcNyanCard)

$lblEtcTarget = New-Object System.Windows.Forms.Label
$lblEtcTarget.Text = '목표 냥코인'
$lblEtcTarget.Location = New-Object System.Drawing.Point(15, 92)
$lblEtcTarget.Size = New-Object System.Drawing.Size(70, 18)
$lblEtcTarget.Visible = $false
$grpContentDetail.Controls.Add($lblEtcTarget)

$numEtcTarget = New-Object System.Windows.Forms.NumericUpDown
$numEtcTarget.Location = New-Object System.Drawing.Point(90, 88)
$numEtcTarget.Size = New-Object System.Drawing.Size(96, 24)
$numEtcTarget.Minimum = 1
$numEtcTarget.Maximum = 99999999
$numEtcTarget.ThousandsSeparator = $true
$numEtcTarget.Value = 10
$numEtcTarget.Visible = $false
$grpContentDetail.Controls.Add($numEtcTarget)

$lblEtcTargetSuffix = New-Object System.Windows.Forms.Label
$lblEtcTargetSuffix.Text = '개'
$lblEtcTargetSuffix.Location = New-Object System.Drawing.Point(190, 92)
$lblEtcTargetSuffix.Size = New-Object System.Drawing.Size(24, 18)
$lblEtcTargetSuffix.Visible = $false
$grpContentDetail.Controls.Add($lblEtcTargetSuffix)

# 골드 상한 - 체크 옵션 (기본 꺼짐. 사용자 지시: "체크박스로 옵션처럼". 켜면 워커가
# '시작 골드 - 현재 골드'로 사용액을 재서 상한 도달 시 정지 - Codex 필수 권고의 절충)
$chkEtcGoldLimit = New-Object System.Windows.Forms.CheckBox
$chkEtcGoldLimit.Text = '최대 사용 골드'
$chkEtcGoldLimit.Location = New-Object System.Drawing.Point(238, 90)
$chkEtcGoldLimit.Size = New-Object System.Drawing.Size(104, 22)
$chkEtcGoldLimit.Visible = $false
$grpContentDetail.Controls.Add($chkEtcGoldLimit)

$numEtcGoldLimit = New-Object System.Windows.Forms.NumericUpDown
$numEtcGoldLimit.Location = New-Object System.Drawing.Point(344, 88)
$numEtcGoldLimit.Size = New-Object System.Drawing.Size(110, 24)
$numEtcGoldLimit.Minimum = 1000
$numEtcGoldLimit.Maximum = 999999999
$numEtcGoldLimit.ThousandsSeparator = $true
$numEtcGoldLimit.Value = 1000000
$numEtcGoldLimit.Enabled = $false
$numEtcGoldLimit.Visible = $false
$grpContentDetail.Controls.Add($numEtcGoldLimit)
$chkEtcGoldLimit.Add_CheckedChanged({ $numEtcGoldLimit.Enabled = [bool]$chkEtcGoldLimit.Checked })

$lblEtcGoldSuffix = New-Object System.Windows.Forms.Label
$lblEtcGoldSuffix.Text = '골드'
$lblEtcGoldSuffix.Location = New-Object System.Drawing.Point(458, 92)
$lblEtcGoldSuffix.Size = New-Object System.Drawing.Size(40, 18)
$lblEtcGoldSuffix.Visible = $false
$grpContentDetail.Controls.Add($lblEtcGoldSuffix)

$lblEtcHint = New-Object System.Windows.Forms.Label
$lblEtcHint.Text = "고양이 상인 '뽑기' 화면을 열어 둔 상태에서 시작하면 목표 냥코인 개수에 도달할 때까지" + [Environment]::NewLine +
  "카드 구매(골드 소모) → 다시 뽑기를 반복합니다."
$lblEtcHint.Location = New-Object System.Drawing.Point(15, 124)
$lblEtcHint.Size = New-Object System.Drawing.Size(484, 50)
$lblEtcHint.Visible = $false
$grpContentDetail.Controls.Add($lblEtcHint)

# 상세 설정 - 채집: '채집 스킬' 슬라이더 줄
$lblLifeSkillCaption = New-Object System.Windows.Forms.Label
$lblLifeSkillCaption.Text = '채집 스킬'
$lblLifeSkillCaption.Location = New-Object System.Drawing.Point(15, 20)
$lblLifeSkillCaption.Size = New-Object System.Drawing.Size(200, 16)
$lblLifeSkillCaption.Visible = $false
$grpContentDetail.Controls.Add($lblLifeSkillCaption)

$btnLifeSkillPrev = New-Object System.Windows.Forms.Button
$btnLifeSkillPrev.Text = '◀'
$btnLifeSkillPrev.Location = New-Object System.Drawing.Point(15, 38)
$btnLifeSkillPrev.Size = New-Object System.Drawing.Size(24, 56)
$btnLifeSkillPrev.Visible = $false
$grpContentDetail.Controls.Add($btnLifeSkillPrev)

$btnLifeSkillNext = New-Object System.Windows.Forms.Button
$btnLifeSkillNext.Text = '▶'
$btnLifeSkillNext.Location = New-Object System.Drawing.Point(475, 38)
$btnLifeSkillNext.Size = New-Object System.Drawing.Size(24, 56)
$btnLifeSkillNext.Visible = $false
$grpContentDetail.Controls.Add($btnLifeSkillNext)

$script:lifeSkillCards = @()
foreach ($lifeCardSlot in 0..2) {
  $lifeCard = New-Object System.Windows.Forms.Button
  $lifeCard.Text = ''
  $lifeCard.Location = New-Object System.Drawing.Point((47 + $lifeCardSlot * 142), 38)
  $lifeCard.Size = New-Object System.Drawing.Size(134, 56)
  $lifeCard.Visible = $false
  $lifeCard.Tag = -1
  # 게임 아이콘을 글자 위에 표시 (시안의 아이콘+이름 카드).
  # 정렬은 둘 다 MiddleCenter = '아이콘+글자'를 한 덩어리로 중앙 배치 - TopCenter/BottomCenter
  # 분리 배치는 카드 높이 56 에서 글자가 아이콘을 침범함 (2026-08-05 사용자 실기 제보,
  # 4개 변형 렌더링 비교로 24px+중앙 쌓기 채택)
  $lifeCard.TextImageRelation = [System.Windows.Forms.TextImageRelation]::ImageAboveText
  $lifeCard.ImageAlign = [System.Drawing.ContentAlignment]::MiddleCenter
  $lifeCard.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
  $lifeCard.Add_Click({
      # 슬라이드 애니메이션 중에는 반대 행 카드 클릭도 무시 (스트립이 낡은 대상을 보여주다
      # 점프하는 혼선 방지 - 리뷰 조건)
      if ($script:lifeSlideActive -or $script:running) { return }
      $cardIndex = [int]$this.Tag
      if ($cardIndex -lt 0) { return }
      if ($script:lifeSkillIndex -ne $cardIndex) {
        $script:lifeSkillIndex = $cardIndex
        # 스킬이 바뀌면 대상 목록이 교체되므로 첫 항목으로 폴백 (설계 합의)
        $script:lifeTargetIndex = 0
        $script:lifeTargetPage = 0
      }
      Update-LifeSliders
    })
  $grpContentDetail.Controls.Add($lifeCard)
  $script:lifeSkillCards += , $lifeCard
}

$lblLifeSkillDots = New-Object System.Windows.Forms.Label
$lblLifeSkillDots.Text = ''
$lblLifeSkillDots.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$lblLifeSkillDots.Location = New-Object System.Drawing.Point(15, 96)
$lblLifeSkillDots.Size = New-Object System.Drawing.Size(484, 14)
$lblLifeSkillDots.Visible = $false
$grpContentDetail.Controls.Add($lblLifeSkillDots)

# 상세 설정 - 채집: '채집 대상' 슬라이더 줄 (목록은 선택한 스킬을 따라 교체)
$lblLifeTargetCaption = New-Object System.Windows.Forms.Label
$lblLifeTargetCaption.Text = '채집 대상'
$lblLifeTargetCaption.Location = New-Object System.Drawing.Point(15, 116)
$lblLifeTargetCaption.Size = New-Object System.Drawing.Size(200, 16)
$lblLifeTargetCaption.Visible = $false
$grpContentDetail.Controls.Add($lblLifeTargetCaption)

$btnLifeTargetPrev = New-Object System.Windows.Forms.Button
$btnLifeTargetPrev.Text = '◀'
$btnLifeTargetPrev.Location = New-Object System.Drawing.Point(15, 134)
$btnLifeTargetPrev.Size = New-Object System.Drawing.Size(24, 56)
$btnLifeTargetPrev.Visible = $false
$grpContentDetail.Controls.Add($btnLifeTargetPrev)

$btnLifeTargetNext = New-Object System.Windows.Forms.Button
$btnLifeTargetNext.Text = '▶'
$btnLifeTargetNext.Location = New-Object System.Drawing.Point(475, 134)
$btnLifeTargetNext.Size = New-Object System.Drawing.Size(24, 56)
$btnLifeTargetNext.Visible = $false
$grpContentDetail.Controls.Add($btnLifeTargetNext)

$script:lifeTargetCards = @()
foreach ($lifeCardSlot in 0..2) {
  $lifeCard = New-Object System.Windows.Forms.Button
  $lifeCard.Text = ''
  $lifeCard.Location = New-Object System.Drawing.Point((47 + $lifeCardSlot * 142), 134)
  $lifeCard.Size = New-Object System.Drawing.Size(134, 56)
  $lifeCard.Visible = $false
  $lifeCard.Tag = -1
  $lifeCard.Add_Click({
      # 슬라이드 애니메이션 중에는 반대 행 카드 클릭도 무시 (리뷰 조건)
      if ($script:lifeSlideActive -or $script:running) { return }
      $cardIndex = [int]$this.Tag
      if ($cardIndex -lt 0) { return }
      $script:lifeTargetIndex = $cardIndex
      Update-LifeSliders
    })
  $grpContentDetail.Controls.Add($lifeCard)
  $script:lifeTargetCards += , $lifeCard
}

$lblLifeTargetDots = New-Object System.Windows.Forms.Label
$lblLifeTargetDots.Text = ''
$lblLifeTargetDots.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$lblLifeTargetDots.Location = New-Object System.Drawing.Point(15, 192)
$lblLifeTargetDots.Size = New-Object System.Drawing.Size(484, 14)
$lblLifeTargetDots.Visible = $false
$grpContentDetail.Controls.Add($lblLifeTargetDots)

# '가방 가득 시' / '도구 내구도 소진 시' 옵션은 제거했습니다 (2026-08-08 사용자 판단).
# 두 상황 모두 **게임이 스스로 채집을 멈춥니다**. 멈춘 채로 있으면 게임이 퀘스트를 지우므로 자동화는
# 끊긴 것으로 보고 세 번까지 다시 해 본 뒤 멈춥니다 (2026-12-25. 이 두 상황을 직접 본 것은 아님).
# '계속 진행'이라는 선택지는 성립하지 않습니다 - 고를 수 있게 두면 동작하는 것처럼
# 오해만 됩니다 (워커는 이 값을 읽은 적이 없음). 준비물 부족 '감지'는 옵션이 아니라
# 안내이므로 그대로 둡니다 (필요한 아이템 이름을 로그에 남기고 즉시 정지).

# 상세 설정 - 가공: 1차는 안내만 (높이는 채집과 같은 268 유지 - 전환 시 폼 흔들림 방지, 리뷰 조건)
$lblLifeProcessInfo = New-Object System.Windows.Forms.Label
$lblLifeProcessInfo.Text = '가공 자동화는 추후 지원 예정입니다.'
$lblLifeProcessInfo.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$lblLifeProcessInfo.Location = New-Object System.Drawing.Point(15, 110)
$lblLifeProcessInfo.Size = New-Object System.Drawing.Size(484, 40)
$lblLifeProcessInfo.Visible = $false
$grpContentDetail.Controls.Add($lblLifeProcessInfo)

function Update-LifeSliders {
  # 두 슬라이더(스킬/대상)의 카드 3개·화살표·점·선택 강조를 현재 상태로 다시 그립니다.
  # Apply-HoneyTheme 가 버튼 스타일을 일괄 덮으므로 테마 적용 후에도 반드시 재호출 (리뷰 조건 E)
  $lifeSkillCount = @($script:lifeSkills).Count
  $lifeSkillPages = [Math]::Ceiling($lifeSkillCount / 3.0)
  if ($script:lifeSkillIndex -ge $lifeSkillCount) { $script:lifeSkillIndex = 0 }
  if ($script:lifeSkillPage -ge $lifeSkillPages) { $script:lifeSkillPage = $lifeSkillPages - 1 }
  if ($script:lifeSkillPage -lt 0) { $script:lifeSkillPage = 0 }
  $currentSkill = $script:lifeSkills[$script:lifeSkillIndex]
  $lifeTargets = @($currentSkill.Targets)
  $lifeTargetPages = [Math]::Max(1, [Math]::Ceiling(@($lifeTargets).Count / 3.0))
  if ($script:lifeTargetIndex -ge @($lifeTargets).Count) { $script:lifeTargetIndex = 0 }
  if ($script:lifeTargetPage -ge $lifeTargetPages) { $script:lifeTargetPage = $lifeTargetPages - 1 }
  if ($script:lifeTargetPage -lt 0) { $script:lifeTargetPage = 0 }
  # 커스텀 반복 화면에서는 카드 높이가 26 이라 아이콘이 들어갈 자리가 없습니다 - 글자만
  # 남깁니다 (아이콘 9종은 일반 생활 모드 그대로. 시안 확정 - 2026-08-08)
  $lifeIconsOff = ($script:mainCategory -eq 'life') -and $rbLifeGather.Checked -and $rbCustomRepeat.Checked
  # 렌더 공통 (카드 배열 / 항목 이름 배열 / 페이지 / 선택 인덱스)
  $lifeSliderSets = @(
    @{ Cards = $script:lifeSkillCards; Names = @($script:lifeSkills | ForEach-Object { [string]$_.Name })
       Icons = $(if ($lifeIconsOff) { $null } else { @($script:lifeSkills | ForEach-Object { $script:lifeSkillIcons[[string]$_.Id] }) })
       Page = $script:lifeSkillPage; Pages = $lifeSkillPages; Selected = $script:lifeSkillIndex
       Dots = $lblLifeSkillDots; Prev = $btnLifeSkillPrev; Next = $btnLifeSkillNext }
    @{ Cards = $script:lifeTargetCards; Names = @($lifeTargets | ForEach-Object { [string]$_ })
       Icons = $null   # 대상 아이콘은 캡처 수급 후 추가 (글자 카드)
       Page = $script:lifeTargetPage; Pages = $lifeTargetPages; Selected = $script:lifeTargetIndex
       Dots = $lblLifeTargetDots; Prev = $btnLifeTargetPrev; Next = $btnLifeTargetNext }
  )
  foreach ($sliderSet in $lifeSliderSets) {
    $sliderNames = @($sliderSet.Names)
    foreach ($slotIndex in 0..2) {
      $slotCard = $sliderSet.Cards[$slotIndex]
      $itemIndex = ([int]$sliderSet.Page) * 3 + $slotIndex
      if ($itemIndex -lt $sliderNames.Count) {
        $slotCard.Text = $sliderNames[$itemIndex]
        $slotCard.Tag = $itemIndex
        # ★ 실행 중에는 잠금을 유지합니다. Set-UiRunning 이 시작할 때 상세 패널을 통째로
        #   잠그는데, 설정/로그 탭 토글은 (실행 중에도 써야 해서) 잠그지 않고 그 핸들러가
        #   이 함수를 다시 부릅니다. 그때 무조건 $true 로 되돌려 **카드만 다시 눌리는 것처럼
        #   보이는** 상태 불일치가 생겼습니다. 실제 값 변경은 클릭 핸들러의 running 가드가
        #   막고 있지만, 잠금 계약과 화면이 갈라져 있으면 다음 사람이 그 가드를 믿지 못합니다
        #   (화살표는 아래 canNavigate 게이트로 이미 제대로 잠겨 있어 대비가 더 뚜렷했습니다.
        #   2026-08-10 8차 점검).
        $slotCard.Enabled = (-not $script:running)
        $slotCard.Image = $(if ($null -ne $sliderSet.Icons) { $sliderSet.Icons[$itemIndex] } else { $null })
        $slotCard.FlatStyle = 'Flat'
        if ($itemIndex -eq [int]$sliderSet.Selected) {
          $slotCard.BackColor = $script:lifeCardSelectedBack
          $slotCard.ForeColor = $script:themeText
          $slotCard.FlatAppearance.BorderColor = $script:themeHoney
          $slotCard.FlatAppearance.BorderSize = 2
          $slotCard.Font = $script:lifeCardFontBold
        } else {
          $slotCard.BackColor = $script:themeControl
          $slotCard.ForeColor = $script:themeText
          $slotCard.FlatAppearance.BorderColor = $script:themeBorder
          $slotCard.FlatAppearance.BorderSize = 1
          $slotCard.Font = $script:lifeCardFontNormal
        }
      } else {
        # 마지막 페이지의 빈 칸: 클릭 대상이 아님을 명확히 (빈 카드 비활성)
        $slotCard.Text = ''
        $slotCard.Tag = -1
        $slotCard.Enabled = $false
        $slotCard.Image = $null
        $slotCard.BackColor = $script:themeControl
        $slotCard.FlatAppearance.BorderColor = $script:themeBorder
        $slotCard.FlatAppearance.BorderSize = 1
        $slotCard.Font = $script:lifeCardFontNormal
      }
    }
    # 페이지 점: 현재 페이지 = ●, 나머지 = ○ (페이지 수 = ceil(항목/3) - 설계 합의)
    $dotParts = @()
    foreach ($dotIndex in 0..([int]$sliderSet.Pages - 1)) {
      $dotParts += $(if ($dotIndex -eq [int]$sliderSet.Page) { '●' } else { '○' })
    }
    $sliderSet.Dots.Text = ($dotParts -join '  ')
    # 위치점은 흐린 색 (확정 시안 themeMuted. Apply-HoneyTheme 가 Label 을 themeText 로
    # 덮으므로 여기서 매번 복원 - 리뷰 지적)
    $sliderSet.Dots.ForeColor = $script:themeMuted
    # 화살표: 끝 페이지에서 비활성 (순환 없음 - 설계 합의) + 애니메이션/실행 중 잠금
    # (Start-LifeSlide 도중의 Update-LifeSliders 호출이 잠금을 되돌리지 않게 - 리뷰 조건)
    $canNavigate = (-not $script:lifeSlideActive) -and (-not $script:running)
    $sliderSet.Prev.Enabled = $canNavigate -and ([int]$sliderSet.Page -gt 0)
    $sliderSet.Next.Enabled = $canNavigate -and ([int]$sliderSet.Page -lt ([int]$sliderSet.Pages - 1))
  }
}

# ── 슬라이더 페이지 전환 애니메이션 (v2.0.0 - 320ms ease-out, 데모 3속도 비교로 사용자 확정) ──
# 방식: 현재/다음 페이지 카드를 비트맵으로 합성해 임시 클리핑 Panel 위의 PictureBox 스트립을
# 밀고, 끝나면 실제 버튼 노출. 상태는 전부 $script: (GetNewClosure 금지 - 데모 1차에서
# 클로저 안 $script: 쓰기가 본체에 반영되지 않아 화살표 영구 잠김 실사고).
$script:lifeSlideActive = $false
$script:lifeSlideOverlayPanel = $null
$script:lifeSlidePicture = $null
$script:lifeSlideStrip = $null
$script:lifeSlideSw = $null
$script:lifeSlideDirection = 1
$script:lifeSlideWidth = 0
$script:lifeSlideDurationMs = 320.0   # 사용자 확정 속도
$script:lifeSlideTimer = New-Object System.Windows.Forms.Timer
$script:lifeSlideTimer.Interval = 15
# 다른 타이머 핸들러와 같은 계약: 예외를 밖으로 흘리면 PS 5.1 WinForms 가 모달 오류 창을
# 띄워 메시지 루프가 멈춥니다 (무인 운용에서 아무도 못 닫음 - 2026-08-10 10차 점검)
$script:lifeSlideTimer.Add_Tick({
    try {
      Invoke-LifeSlideTick
    } catch {
      try { Add-GuiLog "[오류] 내부 타이머(생활 슬라이드) 처리 중 예외 - 자동화는 계속 시도합니다: $($_.Exception.Message)" } catch { }
    }
  })

function Stop-LifeSlideNow {
  # 애니메이션 즉시 종료 + 전체 정리 (이미 반영된 새 페이지로 스냅). 어떤 중단 경로에서도
  # 잠금이 남지 않게 스스로 UI 를 복원합니다 (리뷰 조건 - SkipUiRefresh 는 폼 종료/패널
  # 갱신용: 이어지는 흐름이 UI 를 직접 갱신하는 곳에서만 사용)
  param([switch]$SkipUiRefresh)
  try { $script:lifeSlideTimer.Stop() } catch { }
  if ($script:lifeSlidePicture) {
    try { $script:lifeSlidePicture.Image = $null } catch { }
    try { $script:lifeSlidePicture.Dispose() } catch { }
    $script:lifeSlidePicture = $null
  }
  if ($script:lifeSlideOverlayPanel) {
    try { $grpContentDetail.Controls.Remove($script:lifeSlideOverlayPanel) } catch { }
    try { $script:lifeSlideOverlayPanel.Dispose() } catch { }
    $script:lifeSlideOverlayPanel = $null
  }
  if ($script:lifeSlideStrip) {
    try { $script:lifeSlideStrip.Dispose() } catch { }
    $script:lifeSlideStrip = $null
  }
  if ($script:lifeSlideSw) {
    try { $script:lifeSlideSw.Stop() } catch { }
    $script:lifeSlideSw = $null
  }
  $script:lifeSlideActive = $false
  if (-not $SkipUiRefresh) { Update-LifeSliders }
}

function Invoke-LifeSlideTick {
  # 타이머 틱 (명명 함수 - 클로저 미사용 계약). 예외는 Stop 으로 수렴해 영구 잠금 차단
  try {
    $slideT = [Math]::Min(1.0, $script:lifeSlideSw.Elapsed.TotalMilliseconds / $script:lifeSlideDurationMs)
    $slideInv = 1.0 - $slideT
    $slideEase = 1.0 - ($slideInv * $slideInv)   # ease-out (PS 에서 ^ 는 제곱이 아님 - 곱으로)
    $slideOffset = [int]($script:lifeSlideWidth * $slideEase)
    if ($script:lifeSlidePicture) {
      $script:lifeSlidePicture.Left = $(if ($script:lifeSlideDirection -gt 0) { -$slideOffset } else { -$script:lifeSlideWidth + $slideOffset })
    }
    if ($slideT -ge 1.0) { Stop-LifeSlideNow }
  } catch {
    Stop-LifeSlideNow
  }
}

function New-LifeSlideSnapshot {
  # 카드 3장을 현재 모습 그대로 합성 (간격은 themeBack - DrawToBitmap 은 버튼만 그림)
  param($Cards, [int]$ZoneX, [int]$ZoneW, [int]$ZoneH)
  $snapshot = New-Object System.Drawing.Bitmap($ZoneW, $ZoneH)
  $snapshotG = $null
  try {
    $snapshotG = [System.Drawing.Graphics]::FromImage($snapshot)
    $snapshotG.Clear($script:themeBack)
    foreach ($snapCard in @($Cards)) {
      $snapCard.DrawToBitmap($snapshot, (New-Object System.Drawing.Rectangle(($snapCard.Left - $ZoneX), 0, $snapCard.Width, $snapCard.Height)))
    }
  } catch {
    # 합성 실패 시 반환되지 못하는 Bitmap 을 여기서 직접 정리 (호출부 finally 가 못 봄 - 리뷰 지적)
    if ($snapshot) { try { $snapshot.Dispose() } catch { } }
    throw
  } finally {
    if ($snapshotG) { try { $snapshotG.Dispose() } catch { } }
  }
  return , $snapshot
}

function Start-LifeSlide {
  param([string]$Slider, [int]$Direction)
  if ($script:lifeSlideActive -or $script:running) { return }
  $slideCards = $(if ($Slider -eq 'target') { $script:lifeTargetCards } else { $script:lifeSkillCards })
  # 페이지 경계 재확인 (화살표 Enabled 가 1차 방어지만 이중 확인)
  $slideItemCount = $(if ($Slider -eq 'target') { @($script:lifeSkills[$script:lifeSkillIndex].Targets).Count } else { @($script:lifeSkills).Count })
  $slidePages = [Math]::Max(1, [Math]::Ceiling($slideItemCount / 3.0))
  $slideCurPage = $(if ($Slider -eq 'target') { $script:lifeTargetPage } else { $script:lifeSkillPage })
  $slideNewPage = $slideCurPage + $Direction
  if ($slideNewPage -lt 0 -or $slideNewPage -ge $slidePages) { return }
  $script:lifeSlideActive = $true
  $slideBefore = $null
  $slideAfter = $null
  $slideStripG = $null
  try {
    # 카드 존은 런타임 값으로 계산 (상수 419 는 실폭 418 과 1px 어긋남 - 리뷰 지적)
    $slideZoneX = [int]$slideCards[0].Left
    $slideZoneY = [int]$slideCards[0].Top
    $slideZoneW = [int]$slideCards[2].Right - $slideZoneX
    $slideZoneH = [int]$slideCards[0].Height
    $slideBefore = New-LifeSlideSnapshot -Cards $slideCards -ZoneX $slideZoneX -ZoneW $slideZoneW -ZoneH $slideZoneH
    # 실제 상태를 새 페이지로 갱신 (Update-LifeSliders 의 화살표 갱신은 canNavigate 게이트가 잠금 유지)
    if ($Slider -eq 'target') { $script:lifeTargetPage = $slideNewPage } else { $script:lifeSkillPage = $slideNewPage }
    Update-LifeSliders
    $slideAfter = New-LifeSlideSnapshot -Cards $slideCards -ZoneX $slideZoneX -ZoneW $slideZoneW -ZoneH $slideZoneH
    # 두 페이지 스트립 구성 (다음 = before|after 왼쪽으로 / 이전 = after|before 오른쪽으로)
    $script:lifeSlideStrip = New-Object System.Drawing.Bitmap(($slideZoneW * 2), $slideZoneH)
    $slideStripG = [System.Drawing.Graphics]::FromImage($script:lifeSlideStrip)
    if ($Direction -gt 0) {
      $slideStripG.DrawImage($slideBefore, 0, 0)
      $slideStripG.DrawImage($slideAfter, $slideZoneW, 0)
    } else {
      $slideStripG.DrawImage($slideAfter, 0, 0)
      $slideStripG.DrawImage($slideBefore, $slideZoneW, 0)
    }
    # 임시 클리핑 Panel + 스트립 PictureBox (dots/화살표는 존 밖이라 안 덮임)
    $script:lifeSlideOverlayPanel = New-Object System.Windows.Forms.Panel
    $script:lifeSlideOverlayPanel.Location = New-Object System.Drawing.Point($slideZoneX, $slideZoneY)
    $script:lifeSlideOverlayPanel.Size = New-Object System.Drawing.Size($slideZoneW, $slideZoneH)
    $script:lifeSlideOverlayPanel.BackColor = $script:themeBack
    $grpContentDetail.Controls.Add($script:lifeSlideOverlayPanel)
    $script:lifeSlideOverlayPanel.BringToFront()
    $script:lifeSlidePicture = New-Object System.Windows.Forms.PictureBox
    $script:lifeSlidePicture.BorderStyle = 'None'
    $script:lifeSlidePicture.Location = New-Object System.Drawing.Point($(if ($Direction -gt 0) { 0 } else { -$slideZoneW }), 0)
    $script:lifeSlidePicture.Size = New-Object System.Drawing.Size(($slideZoneW * 2), $slideZoneH)
    $script:lifeSlidePicture.Image = $script:lifeSlideStrip
    $script:lifeSlideOverlayPanel.Controls.Add($script:lifeSlidePicture)
    $script:lifeSlideDirection = $Direction
    $script:lifeSlideWidth = $slideZoneW
    $script:lifeSlideSw = [System.Diagnostics.Stopwatch]::StartNew()
    $script:lifeSlideTimer.Start()
  } catch {
    # 어떤 실패도 즉시 스냅 + 잠금 해제로 수렴 (페이지 값은 이미 반영돼 있어 즉시 전환과 동일)
    Stop-LifeSlideNow
  } finally {
    if ($slideStripG) { try { $slideStripG.Dispose() } catch { } }
    if ($slideBefore) { try { $slideBefore.Dispose() } catch { } }
    if ($slideAfter) { try { $slideAfter.Dispose() } catch { } }
  }
}

$btnLifeSkillPrev.Add_Click({ Start-LifeSlide -Slider 'skill' -Direction -1 })
$btnLifeSkillNext.Add_Click({ Start-LifeSlide -Slider 'skill' -Direction 1 })
$btnLifeTargetPrev.Add_Click({ Start-LifeSlide -Slider 'target' -Direction -1 })
$btnLifeTargetNext.Add_Click({ Start-LifeSlide -Slider 'target' -Direction 1 })
$rbLifeGather.Add_CheckedChanged({ if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels } })

function Update-MainCategoryVisual {
  # 대분류 버튼의 활성/비활성 스타일 전체 재설정 (활성 = 시작 버튼과 같은 꿀색 강조.
  # 전환 시 비활성 쪽의 폰트/테두리까지 원상 복구 - 리뷰 조건 E)
  # 기타 버튼도 2026-08-15 부터 아이콘(catEtc = work1.png 내장) 포함 - 3버튼 모두 Paint 구독
  foreach ($catPair in @(, @($btnCatBattle, 'battle', 'catBattle')) + @(, @($btnCatLife, 'life', 'catLife')) + @(, @($btnCatEtc, 'etc', 'catEtc'))) {
    $catButton = $catPair[0]
    $catActive = ($script:mainCategory -eq [string]$catPair[1])
    $catIconKey = [string]$catPair[2]
    $catButton.FlatStyle = 'Flat'
    if ($catActive) {
      $catButton.BackColor = $script:themeHoney
      $catButton.ForeColor = $script:themeHoneyInk
      $catButton.FlatAppearance.BorderSize = 0
      $catButton.Font = $script:lifeCardFontBold
    } else {
      $catButton.BackColor = $script:themeControl
      $catButton.ForeColor = $script:themeText
      $catButton.FlatAppearance.BorderColor = $script:themeBorder
      $catButton.FlatAppearance.BorderSize = 1
      $catButton.Font = $script:lifeCardFontNormal
    }
    # 아이콘은 Paint(Invoke-MainCatButtonPaint)가 상태별로 직접 그림 - 상태 변경 시 다시 그리기
    $catButton.Invalidate()
  }
}

function Set-MainCategory {
  # 대분류(전투/생활) 전환 단일 진입점 (리뷰 조건 B): 상태 변경 → 버튼 스타일 →
  # 패널/설정/설명서/커스텀 처리와 레이아웃 재계산은 updateCategoryPanels 가 일괄 담당.
  # 실행 중에는 전환 금지 (Set-UiRunning 이 버튼을 잠그지만 이중 방어 - 리뷰 조건 C)
  param([string]$Category)
  # 진행 중 슬라이드는 즉시 정리 (같은 카테고리 재클릭의 조기 반환보다 먼저 - 리뷰 조건:
  # 조기 반환 경로에서 잠금이 남지 않게 Stop 이 스스로 UI 복원)
  if ($script:lifeSlideActive) { Stop-LifeSlideNow }
  if ($script:running) { return }
  if ($Category -ne 'life' -and $Category -ne 'etc') { $Category = 'battle' }
  if ($script:mainCategory -eq $Category) { return }
  $script:mainCategory = $Category
  Update-MainCategoryVisual
  if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
}

function Test-LifeStartBlocked {
  # 생활 대분류 시작 게이트 (v2.0.0): 낚시를 제외한 채집 8종만 시작 허용
  # (2026-08-07 양털 깎기·추수·호미질·곤충 채집 추가 - 전 대상 전수 배치 검증 완료).
  # 채집 자동화 자체는 2026-08-05 워커 단독 실기 1사이클 통과로 차단 해제 (설계 합의 조건).
  # 가공·미지원 스킬은 워커가 어차피 코드 4로 안내 정지하지만, 시작 전에 즉답 팝업으로
  # 알려 주는 쪽이 무인 반복 진입을 막습니다. 팝업은 GUI 팝업 금지 규칙의 허용 예외 ②
  # (사용자 버튼 클릭 즉답 - F9 도 PerformClick 경유라 같은 경로).
  # 승인 비동기 콜백의 우회 시작을 막기 위해 Invoke-StartAutomation 서두에서도 호출 (리뷰 조건 D)
  if ($script:mainCategory -ne 'life') { return $false }
  if ($rbLifeProcess.Checked) {
    [System.Windows.Forms.MessageBox]::Show(
      '가공 자동화는 아직 개발 중입니다. 현재는 채집만 사용할 수 있습니다.',
      '가공 준비 중',
      [System.Windows.Forms.MessageBoxButtons]::OK,
      [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    return $true
  }
  # 커스텀 반복에서는 슬라이더가 '담기용'이라 실제 실행 대상이 아닙니다 - 리스트가 결정하므로
  # 슬라이더 선택으로 시작을 막으면 안 됩니다 (리스트에 미지원 스킬이 들어갈 수 없게
  # [추가] 시점에서 이미 차단합니다. 빈 리스트 검사는 커스텀 시작 게이트 담당 - 2026-08-08)
  if ($rbCustomRepeat.Checked) { return $false }
  $selectedLifeSkill = $script:lifeSkills[$script:lifeSkillIndex]
  if ($script:lifeSupportedSkillIds -notcontains [string]$selectedLifeSkill.Id) {
    [System.Windows.Forms.MessageBox]::Show(
      ("'" + [string]$selectedLifeSkill.Name + "' 자동화는 아직 지원하지 않습니다." + [Environment]::NewLine +
        "현재 지원: 낚시를 제외한 채집 8종"),
      '채집 스킬 준비 중',
      [System.Windows.Forms.MessageBoxButtons]::OK,
      [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    return $true
  }
  return $false
}

function Test-HuntingStartBlocked {
  # 사냥터 시작 게이트 (2026-12-25 사용자 결정): '은동전 사용'이 꺼져 있으면 안내 창 하나를 띄우고 시작하지 않습니다.
  # 은동전 없이 들어가면 사냥 임무가 없어 워커가 들어간 것을 알 수 없습니다(12-25 실측). 그대로 두면 45초(바로 입장)나 300초(파티찾기) 뒤 오류입니다.
  # 부르는 두 자리와 팝업 예외 근거는 위 Test-LifeStartBlocked 와 같습니다. 워커도 같은 뜻으로 멈춥니다(Invoke-HuntingGroundCycle 시작)
  if ($script:mainCategory -ne 'battle' -or -not $rbCatHunting.Checked -or $chkHtCoin.Checked) { return $false }
  [System.Windows.Forms.MessageBox]::Show(
    ("사냥터는 '은동전 사용'을 켜야 시작할 수 있습니다." + [Environment]::NewLine +
      '은동전을 쓰지 않으면 사냥 임무 없이 들어가게 되어 한 판이 시작되지 않습니다.' + [Environment]::NewLine +
      '(한 판에 은동전 10개, 더블 루팅까지 쓰면 20개)' + [Environment]::NewLine + [Environment]::NewLine +
      "'은동전 사용'을 켠 뒤 다시 [시작]을 눌러 주세요."),
    '사냥터 - 시작 불가',
    [System.Windows.Forms.MessageBoxButtons]::OK,
    [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
  return $true
}

# --- 설정 (on/off) ---
$grpSettings = New-Object System.Windows.Forms.GroupBox
$grpSettings.Text = '설정'
$grpSettings.Location = New-Object System.Drawing.Point(15, 340)
$grpSettings.Size = New-Object System.Drawing.Size(514, 178)
$form.Controls.Add($grpSettings)

$chkSpace = New-Object System.Windows.Forms.CheckBox
$chkSpace.Text = '자동출발 (Space)'
$chkSpace.Location = New-Object System.Drawing.Point(15, 25)
$chkSpace.Size = New-Object System.Drawing.Size(150, 22)
$grpSettings.Controls.Add($chkSpace)

$chkFood = New-Object System.Windows.Forms.CheckBox
$chkFood.Text = '음식 자동 먹기 (B)'
$chkFood.Location = New-Object System.Drawing.Point(183, 25)   # 체크 가로 배치 (2026-08-13 시안 - 버튼 열과 같은 x)
$chkFood.Size = New-Object System.Drawing.Size(150, 22)
$grpSettings.Controls.Add($chkFood)

$chkRevive = New-Object System.Windows.Forms.CheckBox
$chkRevive.Text = '자동부활 (불사의 가루)'
$chkRevive.Location = New-Object System.Drawing.Point(15, 52)
$chkRevive.Size = New-Object System.Drawing.Size(185, 22)
$grpSettings.Controls.Add($chkRevive)

# 거점 부활 상한 (2026-09-26 사용자 요청: "캠프파이어·여신상 4번째면 나가기" 를 GUI 에서 조절 - 기본 3, 0 = 첫 거점 부활 필요 시 바로 퇴장).
# config revive.checkpointReviveLimit(0~1000) 과 1:1. 자동부활 체크 해제 시 비활성이지만 값은 유지·항상 저장 (설계 리뷰 조건). 어비스만 적용 -
# 던전·심층·사냥터는 상한 없음(워커 -LeaveOnLimit). 유휴 상태에서 시작하면 시작 직전 저장으로 첫 회차부터 적용. 실행 중에는 숫자만 바꿔선 반영되지
# 않고(Start-NextCycle 은 config 를 저장하지 않음) '설정 저장' 을 눌러야 그 뒤에 시작하는 워커부터 적용 (구현 리뷰 P3).
$lblCheckpointLimit = New-Object System.Windows.Forms.Label
$lblCheckpointLimit.Text = '거점 부활 상한(회):'
$lblCheckpointLimit.Location = New-Object System.Drawing.Point(15, 82)
$lblCheckpointLimit.Size = New-Object System.Drawing.Size(118, 20)
$grpSettings.Controls.Add($lblCheckpointLimit)
$numCheckpointLimit = New-Object System.Windows.Forms.NumericUpDown
$numCheckpointLimit.Location = New-Object System.Drawing.Point(135, 79)
$numCheckpointLimit.Size = New-Object System.Drawing.Size(58, 24)
$numCheckpointLimit.Minimum = 0
$numCheckpointLimit.Maximum = 1000
$numCheckpointLimit.Value = 3
$grpSettings.Controls.Add($numCheckpointLimit)
$lblCheckpointHint = New-Object System.Windows.Forms.Label
$lblCheckpointHint.Text = '(어비스, 0=즉시 퇴장)'   # 폭 150 안에 들어가는 길이 - 캡처 확인 13:40 에서 '…0=바로 퇴' 로 잘렸음
$lblCheckpointHint.Location = New-Object System.Drawing.Point(198, 82)
$lblCheckpointHint.Size = New-Object System.Drawing.Size(150, 20)   # x198 + 150 = 348 - 우측 '저장됨(HH:mm:ss)' 라벨(x353~, y88~)과 겹치지 않게 (구현 리뷰 P3)
$grpSettings.Controls.Add($lblCheckpointHint)
# 체크 해제 시 숫자만 비활성 (값·저장은 유지) - 최상위 스코프의 이벤트 핸들러라 컨트롤 변수를 그대로 봄
$chkRevive.Add_CheckedChanged({ $numCheckpointLimit.Enabled = $chkRevive.Checked })

# 어시스트 자동 켜기 (2026-07-28 사용자 요청): 전투 중 우측 ASSIST 토글이 꺼져 있으면 H키로 켬.
# 배치는 체크 가로 1줄의 3번째 열 (2026-08-13 시안 - 버튼 열과 같은 x 15/183/351 정렬)
$chkAssist = New-Object System.Windows.Forms.CheckBox
$chkAssist.Text = '어시스트 자동 켜기 (H)'
$chkAssist.Location = New-Object System.Drawing.Point(351, 25)
$chkAssist.Size = New-Object System.Drawing.Size(158, 22)
$grpSettings.Controls.Add($chkAssist)

# 권장 창 모드 버튼: 클릭하면 크기 선택 메뉴(1272 추천 / 1908)가 버튼 아래 열리고, 항목을
# 누르면 게임 창을 그 크기로 즉시 변경합니다 (2026-08-13 시안 확정 - 기존 자동 결정에서
# 사용자 선택으로 변경). 한 번 맞춰두면 매 회차 자동 보정이 그 크기를 그대로 유지합니다.
# 1272 추천 근거: 캡처 확대가 '기준 크기(1272)×배율' 고정이라 1908은 실효 배율이 1.5로
# 나뉘어 떨어짐 - 제목 열화 계열 실사고 전부가 1908 창 (이슈 이력 08-11~13).
$btnRecommendedWindow = New-Object System.Windows.Forms.Button
$btnRecommendedWindow.Text = '권장 창 모드 ▾'
$btnRecommendedWindow.Location = New-Object System.Drawing.Point(15, 138)   # 아래 가로 1줄 (2026-08-13 시안 - 생활과 동일 배치)
$btnRecommendedWindow.Size = New-Object System.Drawing.Size(158, 28)
$grpSettings.Controls.Add($btnRecommendedWindow)

# 크기 선택 드롭다운 - 버튼 클릭 즉답 UI 라 GUI 팝업 금지 규칙의 예외 ②에 해당.
# 열 때마다 현재 게임 창의 물리 크기를 읽어 일치하는 항목에 체크(✓)를 표시합니다.
$menuRecommendedWindow = New-Object System.Windows.Forms.ContextMenuStrip
$menuItemWin1272 = New-Object System.Windows.Forms.ToolStripMenuItem
$menuItemWin1272.Text = '1272 x 717   (추천)'
$menuItemWin1908 = New-Object System.Windows.Forms.ToolStripMenuItem
$menuItemWin1908.Text = '1908 x 1076  (큰 모니터용)'
[void]$menuRecommendedWindow.Items.Add($menuItemWin1272)
[void]$menuRecommendedWindow.Items.Add($menuItemWin1908)
# 실행 중 크기 변경 금지 (교차 리뷰): 워커의 좌표 계산·캡처와 리사이즈가 경쟁하면 이전
# 좌표를 클릭할 수 있음. 버튼(메뉴 열기)과 항목 클릭 양쪽에서 막습니다 (이중 가드 -
# 메뉴를 열어 둔 채 시작을 누르는 틈까지 차단).
function Test-ResizeBlockedByRunning {
  if ($script:running) {
    Add-GuiLog '[안내] 자동화 실행 중에는 창 크기를 바꾸지 않습니다 (판독·클릭 좌표와 충돌 방지) - 중지 후 다시 눌러 주세요'
    return $true
  }
  if ($script:resizePending) {
    # 직전 변경의 헬퍼가 아직 끝나지 않음 - 연속 선택이 서로 덮어쓰는 경쟁 방지 (교차 리뷰)
    Add-GuiLog '[안내] 직전 창 크기 변경이 진행 중입니다 - 몇 초 뒤 다시 눌러 주세요'
    return $true
  }
  return $false
}
$menuItemWin1272.Add_Click({ if (Test-ResizeBlockedByRunning) { return }; Apply-RecommendedWindowSize -Width 1272 -Height 717 })
$menuItemWin1908.Add_Click({ if (Test-ResizeBlockedByRunning) { return }; Apply-RecommendedWindowSize -Width 1908 -Height 1076 })
$menuRecommendedWindow.Add_Opening({
    # 체크 갱신 - 판독 실패($null)면 둘 다 체크 없음 (적용 동작에는 영향 없음)
    $physicalSize = Get-GameWindowPhysicalSize
    $sizeMatch = if ($physicalSize) { Get-RecommendedSizeMatch -PhysicalWidth $physicalSize.Width -PhysicalHeight $physicalSize.Height } else { '' }
    $menuItemWin1272.Checked = ($sizeMatch -eq '1272')
    $menuItemWin1908.Checked = ($sizeMatch -eq '1908')
  })

# 크기 변경 결과 타이머: DPI 헬퍼(별도 프로세스)가 남긴 결과 파일을 읽어 로그로 안내합니다
# (성공 / 모니터보다 커서 거부 / 게임 없음). 0.5초 x 8회 안에 없으면 안내 후 종료.
$script:resizeResultPath = ''   # 요청마다 GUID 파일로 새로 발급 (Apply-RecommendedWindowSize)
$script:resizeResultTicks = 0
$script:resizePending = $false  # 리사이즈 헬퍼 진행 중 표시 - 시작·추가 리사이즈를 잠깐 차단
$script:timerResizeResult = New-Object System.Windows.Forms.Timer
$script:timerResizeResult.Interval = 500
$script:timerResizeResult.Add_Tick({
    # 타이머 틱은 통째로 try/catch (교차 리뷰 - 이 저장소 실측 계약: 타이머 예외는 PS 5.1
    # 모달 오류창으로 이어져 무인 자동화 전체를 멈춤. TEMP 접근 오류 등도 여기서 삼킴)
    try {
      $script:resizeResultTicks++
      $resizeResultLine = $null
      if ($script:resizeResultPath -and (Test-Path -LiteralPath $script:resizeResultPath)) {
        $resizeResultLine = ([string](Get-Content -LiteralPath $script:resizeResultPath -ErrorAction SilentlyContinue | Select-Object -First 1)).Trim()
      }
      if ($resizeResultLine) {
        $script:timerResizeResult.Stop()
        $script:resizePending = $false
        Remove-Item -LiteralPath $script:resizeResultPath -ErrorAction SilentlyContinue
        if ($resizeResultLine -like 'ok *') {
          Add-GuiLog "[안내] 게임 창 크기 변경 완료: $($resizeResultLine.Substring(3))"
        } elseif ($resizeResultLine -like 'too-big *') {
          Add-GuiLog "[경고] 선택한 크기($($resizeResultLine.Substring(8)))가 모니터 작업 영역보다 큽니다 - 적용하지 않았습니다. 1272 x 717을 사용해 주세요"
        } elseif ($resizeResultLine -like 'failed *') {
          Add-GuiLog "[경고] 창 크기 변경이 적용되지 않았습니다 (현재 $($resizeResultLine.Substring(7)) - 게임이 크기를 거부했을 수 있음) - 게임 창을 직접 확인해 주세요"
        } elseif ($resizeResultLine -eq 'no-game') {
          Add-GuiLog '[경고] 게임 창을 찾지 못해 크기를 변경하지 못했습니다 - 게임 실행 후 다시 눌러 주세요'
        }
        return
      }
      if ($script:resizeResultTicks -ge 8) {
        $script:timerResizeResult.Stop()
        $script:resizePending = $false
        Add-GuiLog '[안내] 창 크기 변경 결과를 확인하지 못했습니다 - 게임 창 크기를 직접 확인해 주세요'
      }
    } catch {
      $script:resizePending = $false
      try { $script:timerResizeResult.Stop() } catch { }
    }
  })

# '적용된 설정' 버튼: 설정 그룹에서 켜 둔 항목과 기본 설정 기능(항상 자동 동작)을
# 한 팝업으로 보여줍니다 (설정 저장 버튼 위). 콘텐츠/난이도 등은 화면에서 바로
# 보이므로 팝업에는 넣지 않습니다. 켠 항목만 누를 때 상태를 읽어 표시합니다.
$btnAlwaysOn = New-Object System.Windows.Forms.Button
$btnAlwaysOn.Text = '적용된 설정'
$btnAlwaysOn.Location = New-Object System.Drawing.Point(183, 138)
$btnAlwaysOn.Size = New-Object System.Drawing.Size(158, 28)
$grpSettings.Controls.Add($btnAlwaysOn)

function Get-RaiseIdleNotice {
  # [적용된 설정]에 적는 한 줄 - 다른 창이 게임을 가렸을 때의 동작 (전투·생활 공용). 손을 뗀 것은 2.5초가 지나야 알 수 있어, 3초보다 짧게 두면 '바로' 입니다 (워커의 로그와 같은 말)
  param([int]$Seconds)
  return " - 다른 창에 가려지면 기다렸다가, $(if ($Seconds -lt 3) { '손을 떼면 바로 게임을 올림' } else { "손을 뗀 지 ${Seconds}초 뒤 게임을 올림" })"
}

$btnAlwaysOn.Add_Click({
    # 생활 대분류: 전투 체크박스 대신 생활 설정만 표시 (리뷰 조건 G.
    # 가공 선택 중에는 채집 전용 항목을 생략해 화면 상태와 일치 - 리뷰 권고)
    if ($script:mainCategory -eq 'life') {
      # '준비 중' 안내는 **아직 지원하지 않는 것에만** 붙입니다 (2026-08-08 사용자 지시).
      # 채집 8종은 전 대상 실기 검증까지 끝났는데 머리글이 계속 '준비 중'이라 사실과 달랐습니다.
      $lifeLines = New-Object System.Collections.Generic.List[string]
      $lifeLines.Add('[생활 설정]')
      if ($rbLifeProcess.Checked) {
        $lifeLines.Add(' - 콘텐츠: 가공 (아직 지원하지 않습니다 - 시작할 수 없음)')
      } else {
        $lifeSkillNow = $script:lifeSkills[$script:lifeSkillIndex]
        $lifeTargetsNow = @($lifeSkillNow.Targets)
        $lifeTargetName = $(if ($script:lifeTargetIndex -lt $lifeTargetsNow.Count) { [string]$lifeTargetsNow[$script:lifeTargetIndex] } else { '' })
        $lifeLines.Add(' - 콘텐츠: 채집')
        $lifeSkillNote = $(if ($script:lifeSupportedSkillIds -contains [string]$lifeSkillNow.Id) { '' } else { ' (아직 지원하지 않습니다 - 시작할 수 없음)' })
        $lifeLines.Add(" - 채집 스킬: $([string]$lifeSkillNow.Name)$lifeSkillNote")
        $lifeLines.Add(" - 채집 대상: $lifeTargetName")
        $lifeLines.Add(" - 진행 없음 한도: $([int]$numGatherWait.Value)초 (총 시간 제한 아님)")
        $lifeLines.Add((Get-RaiseIdleNotice -Seconds ([int]$numRaiseIdle.Value)))
      }
      [System.Windows.Forms.MessageBox]::Show(($lifeLines -join "`n"), '적용된 설정',
        [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
      return
    }
    # 체크박스 항목은 켠 것만 표시합니다 (꺼진 항목은 줄 자체를 생략)
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('[내가 선택한 설정] (켠 항목만 표시)')
    $lines.Add(" - 클리어 대기: $([int]$numClearWait.Value)초")
    if ($chkSpace.Checked) { $lines.Add(" - $($chkSpace.Text)") }
    if ($chkFood.Checked) { $lines.Add(" - $($chkFood.Text)") }
    if ($chkRevive.Checked) { $lines.Add(" - $($chkRevive.Text), 거점 부활 상한 $([int]$numCheckpointLimit.Value)회 (어비스)") }
    if ($chkAssist.Checked) { $lines.Add(" - $($chkAssist.Text)") }
    $lines.Add('')
    $lines.Add('[기본 설정 기능]')
    $lines.Add('<화면/창 관리>')
    $lines.Add(' - 게임 창 자동 정렬 (크기·위치 보정)')
    $lines.Add((Get-RaiseIdleNotice -Seconds ([int]$numRaiseIdle.Value)))
    $lines.Add(' - 화면 캡처 실패 시 일시정지 후 자동 복구 (최소화/끊김/재접속 구분 안내)')
    $lines.Add('')
    $lines.Add('<진행 자동 처리>')
    $lines.Add(' - 출석 자동 넘기기(우편보상지급)')
    $lines.Add(' - 오늘의 스텔라 픽 자동 확정')
    $lines.Add(' - 공지/이벤트 팝업 자동 닫기')
    $lines.Add(' - 보스방/엔딩 컷신 자동 스킵')
    $lines.Add(' - 구매 안내 팝업(물약 부족 등) 자동 닫기')
    $lines.Add(' - 자동사냥 꺼짐 감시 (꺼져 있으면 자동출발)')
    $lines.Add(' - 클릭이 빗나가면 확인 후 자동 재클릭')
    $lines.Add(" - 던전 입장 확인 팝업 '일주일 동안 보지 않기' 자동 체크")
    $lines.Add(' - 은동전 소탕 전리품 공개 화면 자동 진행')
    $lines.Add(' - 부활 재료(불사의 가루) 부족 시 여신상 부활로 자동 전환')
    $appliedText = ($lines -join "`n")
    [System.Windows.Forms.MessageBox]::Show($appliedText, '적용된 설정',
      [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
  })

# '?' 도움말 버튼: 파란 원형 배지, 클릭하면 클리어 대기 시간 설명 팝업
$btnClearHelp = New-Object System.Windows.Forms.Button
$btnClearHelp.Text = '?'
$btnClearHelp.Location = New-Object System.Drawing.Point(210, 52)   # 클리어 대기 줄을 자동부활 오른쪽으로 (2026-08-13 시안)
$btnClearHelp.Size = New-Object System.Drawing.Size(18, 18)
$btnClearHelp.FlatStyle = 'Flat'
$btnClearHelp.FlatAppearance.BorderSize = 0
$btnClearHelp.BackColor = [System.Drawing.Color]::SteelBlue
$btnClearHelp.ForeColor = [System.Drawing.Color]::White
$btnClearHelp.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
$btnClearHelp.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnClearHelp.TextAlign = 'MiddleCenter'
# 버튼을 원형으로 잘라냅니다
$helpCirclePath = New-Object System.Drawing.Drawing2D.GraphicsPath
$helpCirclePath.AddEllipse(0, 0, $btnClearHelp.Width, $btnClearHelp.Height)
$btnClearHelp.Region = New-Object System.Drawing.Region($helpCirclePath)
$grpSettings.Controls.Add($btnClearHelp)

$btnClearHelp.Add_Click({
    # 파티원(⑥e)은 이 값을 파티장의 다음 입장 요청 대기 한도로도 씁니다(워커 M = 클리어 대기 설정 - 사용자
    # 결정 09-29 ⑶). 넘기면 '나가기'로 필드에 나온 뒤 정지하므로 그 뜻을 도움말에 한 줄 더합니다.
    $helpText = "던전에 입장한 뒤 '던전 클리어!' 화면이 뜰 때까지 기다리는 최대 시간입니다.`n`n" +
    "- 클리어가 감지되면 즉시 다음 단계로 넘어갑니다 (설정한 시간을 다 기다리지 않음)`n" +
    "- 이 시간을 넘겨도 클리어 화면이 안 나오면 문제가 생긴 것으로 판단하고 그 회차를 중단합니다`n" +
    "- 매칭 '파티' · 역할 '파티원'에서는 파티장의 다음 입장 요청을 기다리는 한도로도 씁니다 (넘기면 '나가기' 뒤 정지)`n`n" +
    "즉, '한 판이 아무리 길어도 이 시간 안에는 끝난다'는 안전 한도입니다.`n" +
    "보통 한 판에 3~4분 걸리므로 기본값 600초(10분)면 충분하고,`n" +
    "더 오래 걸리는 던전이라면 여유 있게 늘려 주세요."
    [System.Windows.Forms.MessageBox]::Show($helpText, '클리어 대기 시간이란?',
      [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
  })

$toolTip = New-Object System.Windows.Forms.ToolTip
$toolTip.SetToolTip($btnClearHelp, '클릭하면 자세한 설명이 나옵니다')
$toolTip.SetToolTip($chkRevive, "전투 중 행동불능이 되면 남은 부활 횟수를 확인해 R키(여기서 부활)로 자동 부활합니다.`r`n남은 횟수가 없으면 거점(캠프파이어/여신상) 부활을 클릭해 이어갑니다. 전멸도 '여신상에서 부활'로 재도전합니다.`r`n어비스는 한 판에서 거점 부활이 설정 횟수(기본 3회, config revive.checkpointReviveLimit)에 닿은 뒤 다시 거점 부활이 필요하면`r`n부활하지 않고 던전을 나가 새 파티로 재입장합니다. 부활 입력을 3번 보내도 사망 화면이 그대로면 정지합니다.`r`n불사의 가루 등 부활 재화가 소모될 수 있으니 원치 않으면 꺼 두세요.")
$toolTip.SetToolTip($numCheckpointLimit, "어비스에서 한 판에 거점 부활(캠프파이어/여신상/전멸 재도전)이 이 횟수에 닿은 뒤 다시 거점 부활이 필요하면`r`n부활하지 않고 던전을 나가 새 파티로 재입장합니다. 0 = 첫 거점 부활이 필요한 시점에 바로 퇴장.`r`n던전·심층·사냥터에는 적용되지 않습니다. 실행 중에는 바꾼 뒤 '설정 저장'을 눌러야 다음 회차부터 적용됩니다.")
$toolTip.SetToolTip($lblCheckpointLimit, "어비스 거점 부활 상한 - 넘으면 던전을 나가 새 파티로 재입장 (0 = 첫 거점 부활 필요 시 바로 퇴장). 자동부활이 꺼져 있으면 무관.`r`n실행 중에는 바꾼 뒤 '설정 저장'을 눌러야 다음 회차부터 적용됩니다.")
$toolTip.SetToolTip($chkAssist, "전투 중 화면 우측의 ASSIST(어시스트 모드) 토글이 꺼져 있으면 자동으로 H키를 눌러 켭니다.`r`n분홍(클래스 특화)/초록(일반) 어느 쪽이든 켜져 있으면 건드리지 않습니다.")
$toolTip.SetToolTip($chkCrRandom, "켜면 매 바퀴 시작 때 리스트 순서를 무작위로 섞어 진행합니다 (항목 구성은 동일).`r`n1층·2층이 섞인 리스트에서는 사용할 수 없습니다.")
$toolTip.SetToolTip($chkDcrRandom, "켜면 매 바퀴 시작 때 리스트 순서를 무작위로 섞어 진행합니다 (항목 구성은 동일).`r`n1층·2층이 섞인 리스트에서는 사용할 수 없습니다.")
$toolTip.SetToolTip($chkAcrRandom, "켜면 매 바퀴 시작 때 리스트 순서를 무작위로 섞어 진행합니다 (항목 구성은 동일).")

$lblClearWait = New-Object System.Windows.Forms.Label
$lblClearWait.Text = '클리어 대기(초):'
$lblClearWait.Location = New-Object System.Drawing.Point(236, 53)
$lblClearWait.Size = New-Object System.Drawing.Size(95, 20)
$grpSettings.Controls.Add($lblClearWait)

$numClearWait = New-Object System.Windows.Forms.NumericUpDown
$numClearWait.Location = New-Object System.Drawing.Point(333, 50)
$numClearWait.Size = New-Object System.Drawing.Size(65, 24)
$numClearWait.Minimum = 60
$numClearWait.Maximum = 10800
$numClearWait.Value = 600
$grpSettings.Controls.Add($numClearWait)

# 초 → 분·초 환산 표시 (값이 바뀔 때마다 자동 갱신)
$lblClearHuman = New-Object System.Windows.Forms.Label
$lblClearHuman.Location = New-Object System.Drawing.Point(404, 53)
$lblClearHuman.Size = New-Object System.Drawing.Size(105, 20)   # x404 + 105 = 509 (그룹 폭 514 안 - 교차 리뷰)
$lblClearHuman.ForeColor = [System.Drawing.Color]::SteelBlue
$grpSettings.Controls.Add($lblClearHuman)

# 생활(채집) 전용: '진행 없음(초)' 줄 - 전투의 체크박스/클리어 대기 줄과 교대 표시
# (updateCategoryPanels 가 mainCategory 에 따라 Visible 전환)
# 의미는 '총 시간'이 아니라 **진행이 멈춘 채로 견디는 시간**입니다 (2026-08-08 설계 변경 -
# 총 시간으로 재면 대상별 소요(실측 100~520초)를 사용자가 미리 알아야 숫자를 정할 수 있음).
$lblGatherWait = New-Object System.Windows.Forms.Label
$lblGatherWait.Text = '진행 없음(초):'
$lblGatherWait.Location = New-Object System.Drawing.Point(15, 28)
$lblGatherWait.Size = New-Object System.Drawing.Size(95, 20)
$lblGatherWait.Visible = $false
$grpSettings.Controls.Add($lblGatherWait)

$numGatherWait = New-Object System.Windows.Forms.NumericUpDown
$numGatherWait.Location = New-Object System.Drawing.Point(112, 25)
$numGatherWait.Size = New-Object System.Drawing.Size(65, 24)
$numGatherWait.Minimum = 60
$numGatherWait.Maximum = 3600
$numGatherWait.Value = 600
$numGatherWait.Visible = $false
$grpSettings.Controls.Add($numGatherWait)
$toolTip.SetToolTip($numGatherWait, ("채집 수량이 늘지 않은 채로 이 시간이 지나면 멈춥니다." + [Environment]::NewLine +
    "수량이 오르는 동안은 오래 걸려도 자르지 않습니다 (총 시간 제한이 아닙니다)." + [Environment]::NewLine +
    "이동이 아주 먼 대상에서 멈추면 늘려 주세요. 기본 600초 권장."))
$toolTip.SetToolTip($lblGatherWait, ("채집 수량이 늘지 않은 채로 이 시간이 지나면 멈춥니다." + [Environment]::NewLine +
    "수량이 오르는 동안은 오래 걸려도 자르지 않습니다 (총 시간 제한이 아닙니다)."))

$lblGatherHuman = New-Object System.Windows.Forms.Label
$lblGatherHuman.Location = New-Object System.Drawing.Point(185, 28)
$lblGatherHuman.Size = New-Object System.Drawing.Size(160, 20)
$lblGatherHuman.Visible = $false
$grpSettings.Controls.Add($lblGatherHuman)

$updateGatherHuman = {
  $gatherSeconds = [int]$numGatherWait.Value
  $gatherMinutes = [Math]::Floor($gatherSeconds / 60)
  $gatherRemain = $gatherSeconds % 60
  $lblGatherHuman.Text = $(if ($gatherMinutes -gt 0 -and $gatherRemain -gt 0) { "= ${gatherMinutes}분 ${gatherRemain}초" }
    elseif ($gatherMinutes -gt 0) { "= ${gatherMinutes}분" } else { "= ${gatherSeconds}초" })
}
$numGatherWait.Add_ValueChanged($updateGatherHuman)
& $updateGatherHuman

$updateClearHuman = {
  $totalSeconds = [int]$numClearWait.Value
  $hours = [Math]::Floor($totalSeconds / 3600)
  $minutes = [Math]::Floor(($totalSeconds % 3600) / 60)
  $seconds = $totalSeconds % 60
  $parts = @()
  if ($hours -gt 0) { $parts += "${hours}시간" }
  if ($minutes -gt 0) { $parts += "${minutes}분" }
  if ($seconds -gt 0 -or $parts.Count -eq 0) { $parts += "${seconds}초" }
  $lblClearHuman.Text = '= ' + ($parts -join ' ')
}
$numClearWait.Add_ValueChanged($updateClearHuman)

# 다른 창이 게임을 가렸을 때, 손을 뗀 뒤 게임을 앞으로 올리기까지의 초 (config focus.onlyWhenUserIdleSeconds). 세 대분류에 모두 해당하므로 숨기지 않고, 자리만 updateCategoryPanels 가 정합니다
$lblRaiseIdle = New-Object System.Windows.Forms.Label
$lblRaiseIdle.Text = '다른 창에 가려지면, 손을 뗀 지'
$lblRaiseIdle.Location = New-Object System.Drawing.Point(15, 110)
$lblRaiseIdle.Size = New-Object System.Drawing.Size(186, 20)
$grpSettings.Controls.Add($lblRaiseIdle)

$numRaiseIdle = New-Object System.Windows.Forms.NumericUpDown
$numRaiseIdle.Location = New-Object System.Drawing.Point(203, 107)
$numRaiseIdle.Size = New-Object System.Drawing.Size(58, 24)
$numRaiseIdle.Minimum = 0
$numRaiseIdle.Maximum = 3600
$numRaiseIdle.Value = 60
$grpSettings.Controls.Add($numRaiseIdle)

$lblRaiseIdleTail = New-Object System.Windows.Forms.Label
$lblRaiseIdleTail.Text = '초 뒤에 게임을 앞으로 올림  (0 = 바로)'
$lblRaiseIdleTail.Location = New-Object System.Drawing.Point(265, 110)
$lblRaiseIdleTail.Size = New-Object System.Drawing.Size(244, 20)   # x265 + 244 = 509 (그룹 폭 514 안)
$grpSettings.Controls.Add($lblRaiseIdleTail)

$btnSave = New-Object System.Windows.Forms.Button
$btnSave.Text = '설정 저장'
$btnSave.Location = New-Object System.Drawing.Point(351, 138)
$btnSave.Size = New-Object System.Drawing.Size(158, 28)
$grpSettings.Controls.Add($btnSave)

$lblSaveInfo = New-Object System.Windows.Forms.Label
$lblSaveInfo.Text = ''
$lblSaveInfo.Location = New-Object System.Drawing.Point(353, 88)
$lblSaveInfo.Size = New-Object System.Drawing.Size(156, 20)   # x353 + 156 = 509 (그룹 폭 안 - 교차 리뷰)
$lblSaveInfo.ForeColor = [System.Drawing.Color]::SeaGreen
$grpSettings.Controls.Add($lblSaveInfo)

# --- 로그 ---
$txtLog = New-Object System.Windows.Forms.RichTextBox
$txtLog.Location = New-Object System.Drawing.Point(15, 498)
$txtLog.Size = New-Object System.Drawing.Size(514, 300)
# 창 크기를 조절하면 로그 영역이 함께 늘어나고 줄어듭니다
$txtLog.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$txtLog.ScrollBars = 'Vertical'
$txtLog.ReadOnly = $true
$txtLog.Font = New-Object System.Drawing.Font('Consolas', 9)
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(28, 28, 30)
$txtLog.ForeColor = [System.Drawing.Color]::Gainsboro
$form.Controls.Add($txtLog)

$btnOpenLog = New-Object System.Windows.Forms.Button
$btnOpenLog.Text = 'Log 폴더 열기'
$btnOpenLog.Location = New-Object System.Drawing.Point(15, 806)
$btnOpenLog.Size = New-Object System.Drawing.Size(100, 28)   # [설정] 토글과 동일 폭 (2026-08-04 요청)
$btnOpenLog.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
$form.Controls.Add($btnOpenLog)

$lblFontSize = New-Object System.Windows.Forms.Label
$lblFontSize.Text = '로그 글자 크기:'
$lblFontSize.Location = New-Object System.Drawing.Point(140, 812)
$lblFontSize.Size = New-Object System.Drawing.Size(88, 20)
$lblFontSize.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
$form.Controls.Add($lblFontSize)

$numFontSize = New-Object System.Windows.Forms.NumericUpDown
$numFontSize.Location = New-Object System.Drawing.Point(230, 809)
$numFontSize.Size = New-Object System.Drawing.Size(48, 24)
$numFontSize.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
$numFontSize.Minimum = 8
$numFontSize.Maximum = 20
$numFontSize.Value = 9
$form.Controls.Add($numFontSize)

$numFontSize.Add_ValueChanged({
    # Font 속성을 바꾸면 기존 색상 서식이 리셋되므로, 색을 보존하는 확대 배율로 크기를 조절합니다
    $txtLog.ZoomFactor = [float]([int]$numFontSize.Value / 9.0)
    if ($script:uiReady) {
      # 선택한 크기를 config 에 저장해 다음 실행에도 유지
      $cfg = Read-Config
      if ($cfg) {
        if ($cfg.PSObject.Properties['ui']) {
          if ($cfg.ui.PSObject.Properties['logFontSize']) { $cfg.ui.logFontSize = [int]$numFontSize.Value }
          else { $cfg.ui | Add-Member -NotePropertyName 'logFontSize' -NotePropertyValue ([int]$numFontSize.Value) }
        } else {
          $cfg | Add-Member -NotePropertyName 'ui' -NotePropertyValue ([pscustomobject]@{ logFontSize = [int]$numFontSize.Value })
        }
        try { Save-Config $cfg }
        catch { Add-GuiLog "[경고] 로그 글자 크기 저장 실패: $($_.Exception.Message)" }
      }
    }
  })

$btnClearLog = New-Object System.Windows.Forms.Button
$btnClearLog.Text = '로그 지우기'
$btnClearLog.Location = New-Object System.Drawing.Point(280, 806)
$btnClearLog.Size = New-Object System.Drawing.Size(80, 28)
$btnClearLog.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
$form.Controls.Add($btnClearLog)

# 앱 버전 표시 (로그 지우기 버튼 옆 - 제목줄보다 눈에 잘 띄는 위치)
$lblVersion = New-Object System.Windows.Forms.Label
$lblVersion.Text = "v$appVersion"
$lblVersion.Location = New-Object System.Drawing.Point(369, 812)
$lblVersion.Size = New-Object System.Drawing.Size(160, 20)
$lblVersion.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
$lblVersion.ForeColor = [System.Drawing.Color]::DimGray
$lblVersion.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
$form.Controls.Add($lblVersion)

# 새 버전 안내 링크 (평소 숨김 - 시작 시 최신 버전 확인에서 새 버전이 감지되면
# 버전 표시 대신 이 링크가 나타나고, 클릭하면 GitHub 릴리스 페이지가 열립니다)
$lnkUpdate = New-Object System.Windows.Forms.LinkLabel
$lnkUpdate.Location = New-Object System.Drawing.Point(369, 812)
$lnkUpdate.Size = New-Object System.Drawing.Size(160, 20)
$lnkUpdate.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
$lnkUpdate.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
$lnkUpdate.Visible = $false
$lnkUpdate.Add_LinkClicked({ Start-Process 'https://github.com/Myodong/HoneyNogi/releases/latest' })
$form.Controls.Add($lnkUpdate)

# ----- 해/달 아이콘: 라이트 ↔ 다크 화면 전환 (2026-11-12 다크 모드 - 설계 v3 2.5 · 사용자 결정 ②) -----
# 버전 글자(새 버전 링크가 뜨면 그 글자) 바로 왼쪽의 28x28 테두리 버튼('Log 폴더 열기' 와 같은 테두리). 지금 모드의 반대를 그립니다
# (라이트 = 달 · 다크 = 해). 글꼴 · 이모지 없이 GDI+ 로 직접 그려 PC 마다 모양이 같고, 누르면 바로 다시 칠하고 저장합니다.
# 실행 중에는 잠깁니다(Set-UiRunning). 생성 자리가 여기여야 탭 순서가 링크 다음 · '설정' 토글 앞이고, 아래쪽 앵커 거리가
# 'Log 폴더 열기' 와 같은 폼 크기에서 잡힙니다. 처리기 · 배치 함수는 생성 호출보다 먼저 정의합니다 - 첫 배치를 생성 함수 안에서 바로 부릅니다
$script:themeIconPaintError = $null   # 아이콘 그리기 예외 원인 - Paint 는 자주 불려 매번 쓰면 로그가 넘치므로 첫 1회만 [경고]

function Get-ThemeIconSpec {
  # 아이콘 모양 · 색 (순수 - 진리표 대상). 지금 모드의 반대 모드를 나타냅니다: 라이트 = 달(섹션 제목색) · 다크 = 해(꿀색).
  # 잠기면(실행 중) 흐린 글자색으로 눌리지 않는다는 것을 보여 줍니다. hashtable 1개라 파이프라인에서 풀리지 않습니다
  param([string]$Theme, [bool]$Enabled)
  $iconShape = $(if ($Theme -eq 'dark') { 'sun' } else { 'moon' })
  $iconColor = $(if (-not $Enabled) { $script:themeMuted } elseif ($Theme -eq 'dark') { $script:themeHoney } else { $script:themeTitle })
  return @{ Shape = $iconShape; Color = $iconColor }
}

function Get-ThemeIconLeft {
  # 아이콘 왼쪽 위치 (순수 - 진리표 대상) = 글자 오른쪽 끝 - 글자 폭 - 간격 2 - 아이콘 28. 버전 라벨 · 새 버전 링크는 폭 160 에
  # 오른쪽 정렬이라 글자가 라벨 오른쪽 끝에 붙어 있고, 아이콘은 그 글자 바로 왼쪽에 둡니다(시안 하단 줄과 같은 식)
  param([int]$LabelRight, [int]$TextWidth)
  return ($LabelRight - $TextWidth - 2 - 28)
}

function Update-ThemeIconPlacement {
  # 아이콘을 기준 글자(버전 라벨 또는 새 버전 링크) 바로 왼쪽으로 옮깁니다. 생성 때 1번(버전 라벨), 새 버전 링크가 뜬 틱에서
  # 1번(링크) 부릅니다. Visible 로 기준을 고르지 않습니다 - 창이 뜨기 전에는 둘 다 거짓입니다.
  # 안에서 예외를 받지 않습니다: 업데이트 틱에서 실패하면 그 틱의 바깥 처리기가 [오류] 로 남기고, 생성 때 첫 배치는 회귀 테스트가 실행으로 지킵니다
  param($Button, $Label)
  $labelTextWidth = [System.Windows.Forms.TextRenderer]::MeasureText($Label.Text, $Label.Font).Width
  $Button.Left = Get-ThemeIconLeft -LabelRight $Label.Right -TextWidth $labelTextWidth
}

function Invoke-ThemeIconPaint {
  # 해/달 그리기 (Paint 처리기 본체). 32px 기준 모양을 버튼 크기(28)에 맞춰 줄입니다: 해 = 반지름 5 원 + 광선 8개(반지름 8~11, 펜 2),
  # 달 = 반지름 8 원에서 (+6, -3) 자리의 같은 원을 뺀 초승달. 달을 바탕색 원으로 덮어 깎으면 마우스 올림 · 누름 바탕에서 깎은 자국이
  # 드러나므로, 두 원의 교점을 잇는 두 호로 초승달 테두리 자체를 만들어 칠합니다.
  # 예외는 여기서 멈춥니다 - 처리기 밖으로 새면 모달 오류 창이 떠 메시지 루프가 멈춥니다(2026-08-10 10차 점검 - 실행으로 확인한
  # 타이머 처리기 관측과 같은 경계). Paint 는 자주 불려 첫 1회만 [경고] 로 남기고(로그 호출도 감쌈), 원인은 themeIconPaintError 에 둡니다
  param($Sender, $PaintArgs)
  $iconBrush = $null
  $rayPen = $null
  $moonPath = $null
  try {
    $iconSpec = Get-ThemeIconSpec -Theme $script:uiTheme -Enabled ([bool]$Sender.Enabled)
    $iconGraphics = $PaintArgs.Graphics
    $iconGraphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $iconCenterX = $Sender.ClientSize.Width / 2.0
    $iconCenterY = $Sender.ClientSize.Height / 2.0
    $iconScale = [Math]::Min($Sender.ClientSize.Width, $Sender.ClientSize.Height) / 32.0
    $iconBrush = New-Object System.Drawing.SolidBrush($iconSpec.Color)
    if ($iconSpec.Shape -eq 'sun') {
      $sunRadius = 5.0 * $iconScale
      $iconGraphics.FillEllipse($iconBrush, [float]($iconCenterX - $sunRadius), [float]($iconCenterY - $sunRadius), [float](2 * $sunRadius), [float](2 * $sunRadius))
      $rayPen = New-Object System.Drawing.Pen($iconSpec.Color, [float]2)
      for ($rayIndex = 0; $rayIndex -lt 8; $rayIndex++) {
        $rayAngle = $rayIndex * [Math]::PI / 4
        $iconGraphics.DrawLine($rayPen,
          [float]($iconCenterX + [Math]::Cos($rayAngle) * 8 * $iconScale), [float]($iconCenterY + [Math]::Sin($rayAngle) * 8 * $iconScale),
          [float]($iconCenterX + [Math]::Cos($rayAngle) * 11 * $iconScale), [float]($iconCenterY + [Math]::Sin($rayAngle) * 11 * $iconScale))
      }
    } else {
      # 초승달 테두리 = 바깥 원(중심 = 버튼 가운데)에서 깎는 원 반대쪽 호 + 깎는 원(중심 +6, -3)에서 바깥 원 안에 든 호.
      # 두 원은 반지름 8 · 중심 거리 √45 라, 교점은 바깥 원 중심에서 깎는 원 쪽 방향 θ = atan2(-3, 6) 의 ±α (cos α = (√45 / 2) / 8) 에 있습니다.
      # 각도는 GDI+ 화면 좌표(아래가 +y, 시계 방향이 +)라 atan2 를 그대로 씁니다. 크기를 줄여도 두 원이 닮은꼴이라 θ · α 는 그대로입니다
      $moonRadius = 8.0 * $iconScale
      $moonTheta = [Math]::Atan2(-3, 6) * 180 / [Math]::PI
      $moonAlpha = [Math]::Acos([Math]::Sqrt(45) / 16) * 180 / [Math]::PI
      $moonPath = New-Object System.Drawing.Drawing2D.GraphicsPath
      $moonPath.AddArc([float]($iconCenterX - $moonRadius), [float]($iconCenterY - $moonRadius), [float](2 * $moonRadius), [float](2 * $moonRadius),
        [float]($moonTheta + $moonAlpha), [float](360 - 2 * $moonAlpha))
      $moonPath.AddArc([float]($iconCenterX - $moonRadius + 6 * $iconScale), [float]($iconCenterY - $moonRadius - 3 * $iconScale), [float](2 * $moonRadius), [float](2 * $moonRadius),
        [float]($moonTheta + 180 + $moonAlpha), [float](-2 * $moonAlpha))
      $moonPath.CloseFigure()
      $iconGraphics.FillPath($iconBrush, $moonPath)
    }
  } catch {
    $isFirstPaintError = ($null -eq $script:themeIconPaintError)
    $script:themeIconPaintError = $_.Exception.Message
    if ($isFirstPaintError) {
      try { Add-GuiLog "[경고] 화면 색 아이콘을 그리지 못했습니다 (이후 예외는 기록하지 않음): $($script:themeIconPaintError)" } catch { }
    }
  } finally {
    if ($iconBrush) { try { $iconBrush.Dispose() } catch { } }
    if ($rayPen) { try { $rayPen.Dispose() } catch { } }
    if ($moonPath) { try { $moonPath.Dispose() } catch { } }
  }
}

function Invoke-ThemeToggleClick {
  # 해/달 아이콘 클릭 처리기 (설계 v3 1.3). 진행 중인 생활 슬라이드를 먼저 정리합니다 - 슬라이드 오버레이는 시작 때 바탕색 한 번으로 칠해
  # 두므로 그대로 두면 옛 색이 남습니다(대분류 전환 Set-MainCategory 와 같은 순서). 실행 중에는 아이콘이 잠기지만(Set-UiRunning)
  # running 이면 아무것도 하지 않는 이중 방어를 둡니다. 전환 트랜잭션은 상태 · 적용 · 되돌림 · 기록에서 예외를 내지 않으므로 바깥 catch 가
  # 받는 것은 앞 두 문장과 저장 함수의 관측 밖 예외뿐입니다. 그 로그 호출도 감쌉니다 - 처리기 밖으로 새면 모달 오류 창이 뜹니다
  try {
    if ($script:lifeSlideActive) { Stop-LifeSlideNow }
    if ($script:running) { return }
    Invoke-ThemeSwitch -From $script:uiTheme -To (Get-NextUiTheme -Theme $script:uiTheme) -Save
  } catch { try { Add-GuiLog "[경고] 화면 색 전환 처리 중 예외: $($_.Exception.Message)" } catch { } }
}

function Update-ThemeIconStyle {
  # 아이콘 단장 - 시작 · 전환 공통(갱신 6번). 테두리 · 바탕은 테마 일괄 적용의 일반 버튼 모양을 그대로 쓰고, 이 버튼만 마우스 올림 · 누름
  # 바탕을 팔레트 색으로 정합니다(다른 버튼의 올림 색은 범위 밖). 말풍선과 접근성 이름은 같은 문구입니다 - 글자가 없는 버튼이라 화면 낭독 ·
  # UI 자동화가 이 이름으로 버튼을 찾습니다(실기 판정의 포커스 대상). 안에서 예외를 받지 않습니다 - 시작에서는 회귀 테스트가 시작 모드를
  # 실행해 막고, 전환에서는 Invoke-ThemeSwitch 가 받아 되돌립니다(직접 호출이라 처리기 경계의 모달 창 관측과 다름 - 규칙 8)
  $themeIconTip = $(if ($script:uiTheme -eq 'dark') { '라이트 모드로 바꾸기' } else { '다크 모드로 바꾸기' })
  $btnThemeToggle.FlatAppearance.MouseOverBackColor = $script:themeHover
  $btnThemeToggle.FlatAppearance.MouseDownBackColor = $script:themeHover
  $btnThemeToggle.Cursor = [System.Windows.Forms.Cursors]::Hand
  $toolTip.SetToolTip($btnThemeToggle, $themeIconTip)
  $btnThemeToggle.AccessibleName = $themeIconTip
  $btnThemeToggle.Invalidate()
}

function Initialize-ThemeToggleButton {
  # 아이콘 버튼 생성 (최상위 1문장에서만 부름 - 회귀 테스트가 그 대입문을 헤드리스 폼에서 그대로 실행합니다). 순서가 계약입니다:
  # 이름(UI 자동화 식별자) → 글자 없음 · 크기 · 위치 · 앵커 → 처리기(명명 함수 한 줄 - 메시지 루프에서 불릴 때 스크립트 범위 함수를 찾음) →
  # 폼에 추가 → 맨 앞으로(폭 160 버전 라벨 · 링크가 아이콘 자리를 덮음 - 시안 그림 1차 관측) → 첫 배치(버전 글자 기준)
  param($Form, $AnchorLabel, [int]$Top)
  $themeButton = New-Object System.Windows.Forms.Button
  $themeButton.Name = 'btnThemeToggle'
  $themeButton.Text = ''
  $themeButton.Size = New-Object System.Drawing.Size(28, 28)
  $themeButton.Top = $Top
  $themeButton.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
  $themeButton.Add_Click({ Invoke-ThemeToggleClick })
  $themeButton.Add_Paint({ Invoke-ThemeIconPaint -Sender $this -PaintArgs $_ })
  $Form.Controls.Add($themeButton)
  $themeButton.BringToFront()
  Update-ThemeIconPlacement -Button $themeButton -Label $AnchorLabel
  return $themeButton
}
$btnThemeToggle = Initialize-ThemeToggleButton -Form $form -AnchorLabel $lblVersion -Top $btnOpenLog.Top

# ----- 대기 중 잠긴 평면 버튼의 글자 (다크) (2026-11-13 다크 모드 - 사용자 결정 '흐린 회색 글자로' · 시안_12 · 시안_13) -----
# 잠긴(Enabled 거짓) 평면 버튼은 WinForms 가 글자를 바탕을 어둡게 만든 색으로 그립니다(ForeColor 를 쓰지 않음 - '시작 중…' 과 같은 원리).
# 다크 일반 버튼 바탕 44,44,48 에서는 그 글자가 14,14,16 이라 대비 1.39:1 로 사라집니다(시안_12 실측 - 라이트는 3.65:1).
# 멈춰 있을 때 잠기는 평면 버튼은 둘뿐입니다: 층이 섞인 커스텀 리스트의 '랜덤' 토글(던전 · 심층 - Update-CustomRandomMixGate)과
# 생활 끝 페이지의 화살표(Update-LifeSliders - 저장된 스킬 · 대상이 첫 페이지에 있으면 생활 화면을 열 때부터 '◀' 가 잠겨 있음).
# 이 여섯 컨트롤만, 다크 · 대기 중 · 잠긴 동안에만 같은 자리에 흐린 글자색으로 글자를 덧그립니다(실측 4.97:1). 라이트와 실행 중에는
# 아무것도 그리지 않아 화소가 지금과 같습니다(계약 L · 사용자 결정 ④ '실행 중 잠긴 글자는 그대로').
$script:lockedTextPaintError = $null   # 덧그리기 예외 원인 - Paint 는 자주 불려 매번 쓰면 로그가 넘치므로 첫 1회만 [경고]

function Test-LockedTextOverdraw {
  # 덧그릴지 판정 (순수 - 진리표 대상): 다크 + 대기 중 + 잠김일 때만 참
  param([string]$Theme, [bool]$Running, [bool]$Enabled)
  return (($Theme -eq 'dark') -and (-not $Running) -and (-not $Enabled))
}

function Invoke-LockedTextPaint {
  # 잠긴 글자 덧그리기 (Paint 처리기 본체 - 컨트롤이 스스로 그린 뒤에 불립니다). 원래 글자는 바탕과 거의 같은 색이라 아래에 묻힙니다.
  # 가운데 정렬 한 줄 = 여섯 컨트롤의 글자 배치입니다('랜덤' · '◀' · '▶'). 컨트롤이 스스로 그린 글자와 자리가 화소까지 같지는 않습니다 -
  # 가운데 차이 가로 1 · 세로 1.5 화소 이내(회귀 T17 '자리' 행 실측: 컨트롤은 제 글자를 GDI+ 로, 덧그리기는 GDI 로 그림). '▶' 는 원래 글자
  # 화소 5개가 덮이지 않고 남지만 바탕과 거의 같은 색(1.39:1)입니다.
  # 예외는 여기서 멈춥니다 - 처리기 밖으로 새면 모달 오류 창이 떠 메시지 루프가 멈춥니다(해/달 아이콘 Paint 와 같은 경계).
  # 첫 1회만 [경고] 를 남기고(로그 호출도 감쌈) 원인은 lockedTextPaintError 에 둡니다
  param($Sender, $PaintArgs)
  try {
    if (-not (Test-LockedTextOverdraw -Theme $script:uiTheme -Running ([bool]$script:running) -Enabled ([bool]$Sender.Enabled))) { return }
    $lockedTextFlags = [System.Windows.Forms.TextFormatFlags]::HorizontalCenter -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
    [System.Windows.Forms.TextRenderer]::DrawText($PaintArgs.Graphics, [string]$Sender.Text, $Sender.Font, $Sender.ClientRectangle, $script:themeMuted, $lockedTextFlags)
  } catch {
    $isFirstLockedTextError = ($null -eq $script:lockedTextPaintError)
    $script:lockedTextPaintError = $_.Exception.Message
    if ($isFirstLockedTextError) {
      try { Add-GuiLog "[경고] 잠긴 버튼 글자를 그리지 못했습니다 (이후 예외는 기록하지 않음): $($script:lockedTextPaintError)" } catch { }
    }
  }
}

function Update-LockedTextRepaint {
  # 여섯 컨트롤을 다시 그리게 합니다 - 실행 시작 · 정지(Set-UiRunning 끝)에서 부릅니다. 대기 중에 이미 잠겨 있던 컨트롤은 실행이 시작돼도
  # Enabled 가 거짓 그대로라 스스로 다시 그리지 않아, 그대로 두면 대기 중에 덧그린 글자가 실행 중에도 남습니다
  foreach ($lockedTextControl in $script:lockedTextControls) { $lockedTextControl.Invalidate() }
}

# 등록 - 여섯 컨트롤이 모두 만들어진 뒤 한 곳에서 (처리기는 명명 함수 한 줄 - 메시지 루프에서 불릴 때 스크립트 범위 함수를 찾음)
$script:lockedTextControls = @($chkCrRandom, $chkDcrRandom, $btnLifeSkillPrev, $btnLifeSkillNext, $btnLifeTargetPrev, $btnLifeTargetNext)
foreach ($lockedTextControl in $script:lockedTextControls) {
  $lockedTextControl.Add_Paint({ Invoke-LockedTextPaint -Sender $this -PaintArgs $_ })
}

# ----- 탭 토글: 설정/로그 표시 (2026-08-04 시안 확정 - 각각 독립 열림/닫힘, 설정 위·로그 아래) -----
# CheckBox Appearance='Button' = 눌린 상태 유지 시각을 공짜로 얻음. 실행 중에도 사용해야
# 하므로 Set-UiRunning 잠금 그룹(반복/콘텐츠/상세)에 넣지 않습니다. 배치·폼 높이는
# updateCategoryPanels 끝의 적용부가, 순수 계산은 Get-TabToggleLayout(진리표 테스트 대상)이 담당.
$script:logViewHeight = 150      # 로그 뷰포트 기억값 - 총 폼 높이가 아니라 로그 영역 높이만 기억해 설정을 접으면 폼도 함께 줄어듦 (리뷰 계약. 기본 150 = 2026-08-04 사용자 조정 - 300은 너무 높음, 늘리면 그 높이가 유지됨)
$script:logLayoutOpen = $null    # 직전 레이아웃의 로그 상태 3상태 토큰 (null=최초) - 열림이었을 때만 뷰포트를 흡수
$script:hiddenLogErrors = 0      # 로그 접힘 중 발생한 미열람 오류/경고 수 (토글 배지)
$script:hiddenLogWarns = 0
# 배지 시작 잔상 표시 (2026-11-12 다크 모드 - K3): 창을 띄우기 전에 쌓인 [경고]/[오류] 배지 글자는 시작 테마 적용이 기본 글자색으로
# 덮어 둡니다(라이트는 지금 화면 그대로 둠 - 계약 L). 그 상태를 표시 하나로 기록해 다크에서만 배지 글자색으로 다시 칠합니다.
# 시작 갱신이 배지 수로 켜고, 배지를 다시 칠하거나 지우는 순간(Update-LogTabBadge · Reset-LogTabBadge) 꺼지며, 전환은 잡아 둔 값으로 되살립니다
$script:logBadgeStartAfterimage = $false
$script:footerGap = 36           # ClientHeight - 하단 줄 Top = 버튼 높이 28 + 아래 여백 8 (아래에서 실측으로 갱신 - Bottom 앵커 지연과 무관하게 직접 계산용. 2026-11-14 까지는 초기값 28 · 실측 27 이라 버튼 맨 아랫줄이 잘렸음)

$chkTabSettings = New-Object System.Windows.Forms.CheckBox
$chkTabSettings.Appearance = 'Button'
$chkTabSettings.Text = '설정'
$chkTabSettings.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$chkTabSettings.Size = New-Object System.Drawing.Size(100, 32)
$chkTabSettings.FlatStyle = 'Flat'
$chkTabSettings.FlatAppearance.BorderColor = $script:themeBorder
$chkTabSettings.FlatAppearance.BorderSize = 1
$chkTabSettings.UseVisualStyleBackColor = $false   # 커스텀 배경색 확실 적용 (리뷰 조건)
$chkTabSettings.BackColor = $script:themeControl
$form.Controls.Add($chkTabSettings)

$chkTabLog = New-Object System.Windows.Forms.CheckBox
$chkTabLog.Appearance = 'Button'
$chkTabLog.Text = '로그'
$chkTabLog.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$chkTabLog.Size = New-Object System.Drawing.Size(100, 32)
$chkTabLog.FlatStyle = 'Flat'
$chkTabLog.FlatAppearance.BorderColor = $script:themeBorder
$chkTabLog.FlatAppearance.BorderSize = 1
$chkTabLog.UseVisualStyleBackColor = $false
$chkTabLog.BackColor = $script:themeControl
$form.Controls.Add($chkTabLog)

# 접힘 중 마지막 경고/오류 1줄 미리보기 (토글 줄 우측)
$lblLogPreview = New-Object System.Windows.Forms.Label
$lblLogPreview.Size = New-Object System.Drawing.Size(299, 20)
$lblLogPreview.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
$lblLogPreview.AutoEllipsis = $true
$lblLogPreview.Text = ''
$form.Controls.Add($lblLogPreview)

function Update-LogTabBadge {
  # 접힘 중 미열람 오류/경고 배지 (오류 우선). 리셋은 로그를 실제로 열 때/로그 지우기 때만 -
  # 배지는 '새 회차'가 아니라 '마지막으로 로그를 본 뒤'의 의미라 회차 시작에 지우지 않음 (리뷰)
  # 배지를 지금 값으로 다시 칠하므로 시작 잔상은 여기서 끝납니다 (다크 모드 K3)
  $script:logBadgeStartAfterimage = $false
  if ($script:hiddenLogErrors -gt 0) {
    $chkTabLog.Text = "로그 ● 오류 $($script:hiddenLogErrors)"
    $chkTabLog.BackColor = $script:themeDanger
    $chkTabLog.ForeColor = [System.Drawing.Color]::White
  } elseif ($script:hiddenLogWarns -gt 0) {
    $chkTabLog.Text = "로그 ● 경고 $($script:hiddenLogWarns)"
    $chkTabLog.BackColor = [System.Drawing.Color]::Gold
    $chkTabLog.ForeColor = $script:themeHoneyInk
  }
}

function Get-LogBadgeTextColor {
  # 배지 글자색 - Update-LogTabBadge 와 같은 값 · 같은 우선순위(오류 우선). 다크로 바꿀 때 시작 잔상 배지 글자를 읽히는 색으로
  # 칠하는 데만 씁니다(Restore-ThemeState - 다크 모드 K3). 두 함수가 같은 값을 내는지는 회귀 테스트가 실행으로 대조합니다
  if ($script:hiddenLogErrors -gt 0) { return [System.Drawing.Color]::White }
  return $script:themeHoneyInk
}

function Update-TabToggleStyle {
  # 토글 눌림 배경 = 팔레트의 눌린 토글 색(themeTabOn · 글자 themeTabOnText - 라이트는 캐러멜, 2026-08-04 C안 확정: 연크림은 기본색과
  # 구분이 안 됨). 로그 배지가 활성일 때는 배지 색이 우선.
  # 테두리와 눌린 상태 바탕(CheckedBackColor)은 테마 일괄 적용이 CheckBox 를 다루지 않아 여기서 팔레트로 다시 칠합니다(배지 return 앞 -
  # 2026-11-12 다크 모드). 눌린 바탕은 다크만 칠합니다 - 비워 두면 BackColor 를 밝게 섞은 색이 나와 다크에서는 밝은 황토 + 밝은 글자가
  # 되고(시안 그림 1차 관측), 라이트는 지금 화면 그대로 빈 값입니다(계약 L)
  $tabCheckedBack = $(if ($script:uiTheme -eq 'dark') { $script:themeTabOn } else { [System.Drawing.Color]::Empty })
  foreach ($tabToggle in @($chkTabSettings, $chkTabLog)) {
    $tabToggle.FlatAppearance.BorderColor = $script:themeBorder
    $tabToggle.FlatAppearance.CheckedBackColor = $tabCheckedBack
  }
  $chkTabSettings.BackColor = $(if ($chkTabSettings.Checked) { $script:themeTabOn } else { $script:themeControl })
  $chkTabSettings.ForeColor = $(if ($chkTabSettings.Checked) { $script:themeTabOnText } else { $script:themeText })
  if ($script:hiddenLogErrors -gt 0 -or $script:hiddenLogWarns -gt 0) { Update-LogTabBadge; return }
  $chkTabLog.BackColor = $(if ($chkTabLog.Checked) { $script:themeTabOn } else { $script:themeControl })
  $chkTabLog.ForeColor = $(if ($chkTabLog.Checked) { $script:themeTabOnText } else { $script:themeText })
}

function Reset-LogTabBadge {
  # 배지를 지우므로 시작 잔상도 여기서 끝납니다 (다크 모드 K3)
  $script:logBadgeStartAfterimage = $false
  $script:hiddenLogErrors = 0
  $script:hiddenLogWarns = 0
  $chkTabLog.Text = '로그'
  $chkTabLog.ForeColor = $script:themeText
  $lblLogPreview.Text = ''
  Update-TabToggleStyle
}

function Save-UiToggleState {
  # 두 토글 상태를 항상 함께 저장 (ui.logFontSize 즉시 저장 패턴, 단일 헬퍼 통일 - 리뷰 조건)
  if (-not $script:uiReady) { return }
  $cfg = Read-Config
  if (-not $cfg) { return }
  if (-not $cfg.PSObject.Properties['ui']) {
    $cfg | Add-Member -NotePropertyName 'ui' -NotePropertyValue ([pscustomobject]@{})
  }
  foreach ($togglePair in @(, @('settingsOpen', [bool]$chkTabSettings.Checked)) + @(, @('logOpen', [bool]$chkTabLog.Checked))) {
    if ($cfg.ui.PSObject.Properties[[string]$togglePair[0]]) { $cfg.ui.([string]$togglePair[0]) = [bool]$togglePair[1] }
    else { $cfg.ui | Add-Member -NotePropertyName ([string]$togglePair[0]) -NotePropertyValue ([bool]$togglePair[1]) }
  }
  try { Save-Config $cfg }
  catch { Add-GuiLog "[경고] 설정/로그 표시 상태 저장 실패: $($_.Exception.Message)" }
}

function Save-UiThemeState {
  # 화면 색(ui.theme) 즉시 저장 - 아이콘 클릭의 전환이 성공했을 때만 Invoke-ThemeSwitch 가 부릅니다(시작 경로에는 저장이 없음).
  # Save-UiToggleState 와 같은 읽기 → 병합 → 쓰기지만, 읽기 실패도 원인을 담은 [경고] 1줄로 알립니다 - 조용히 돌아가면 다음 실행에
  # 색이 왜 안 남았는지 알 길이 없습니다. 문구가 다음 실행을 단정하지 않는 이유: 파일이 없으면 런처가 기본 config 를 다시 꺼내고, 손상이면
  # 설정 읽기가 일찍 끝나 둘 다 라이트로 시작합니다('이전 색' 은 일시적 읽기 실패에서만 맞음).
  # 경고 기록도 감쌉니다 - 기록 실패가 전환 결과를 바꾸거나 처리기 밖으로 새지 않게(다크 모드 K1). ui 추가 · 값 대입의 관측 밖 예외는
  # Save-UiToggleState 와 같은 꼴로 막지 않고(규칙 8) 클릭 처리기의 바깥 catch 가 [경고] 1줄로 받습니다
  if (-not $script:uiReady) { return }
  $cfg = Read-Config
  if ($null -eq $cfg) {
    try { Add-GuiLog "[경고] 설정 파일을 읽지 못해 화면 색을 저장하지 못했습니다 (원인: $($script:configReadError)) - 다음 실행에는 이 색이 유지되지 않을 수 있습니다" } catch { }
    return
  }
  if (-not $cfg.PSObject.Properties['ui']) {
    $cfg | Add-Member -NotePropertyName 'ui' -NotePropertyValue ([pscustomobject]@{})
  }
  if ($cfg.ui.PSObject.Properties['theme']) { $cfg.ui.theme = [string]$script:uiTheme }
  else { $cfg.ui | Add-Member -NotePropertyName 'theme' -NotePropertyValue ([string]$script:uiTheme) }
  $themeSaveError = $null
  try { Save-Config $cfg } catch { $themeSaveError = $_.Exception.Message }
  if ($null -ne $themeSaveError) {
    try { Add-GuiLog "[경고] 화면 색 저장 실패: $themeSaveError" } catch { }
  }
}

$chkTabSettings.Add_CheckedChanged({
    Update-TabToggleStyle
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
    Save-UiToggleState
  })
$chkTabLog.Add_CheckedChanged({
    if ($chkTabLog.Checked) { Reset-LogTabBadge }   # 여는 순간 미열람 배지 해소
    Update-TabToggleStyle
    if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels }
    if ($chkTabLog.Checked) {
      # 숨김 중 생략했던 표시 상태 복구: 확대 배율 재적용 + 끝으로 스크롤 1회
      $txtLog.ZoomFactor = [float]([int]$numFontSize.Value / 9.0)
      $txtLog.SelectionStart = $txtLog.TextLength
      $txtLog.ScrollToCaret()
    }
    Save-UiToggleState
  })

# 하단 줄 간격 실측: ClientHeight - 하단 버튼 Top. 레이아웃이 폼 높이를 바꿔도 이 값으로
# 로그 높이를 직접 계산합니다 (SuspendLayout 중 Bottom 앵커 재배치 지연과 무관 - 리뷰 조건)
$script:footerGap = $form.ClientSize.Height - $btnOpenLog.Top

$btnClearLog.Add_Click({
    $txtLog.Clear()
    # Clear() 후에는 확대 배율이 1.0으로 초기화되므로 다시 적용합니다
    $txtLog.ZoomFactor = [float]([int]$numFontSize.Value / 9.0)
    # 지운 내용의 미열람 배지를 남기면 모순이므로 함께 리셋합니다 (리뷰 조건)
    Reset-LogTabBadge
    # 화면 표시만 지웁니다. Log 폴더의 파일 기록은 그대로 남습니다.
  })

# ============================================================
#  동작 로직
# ============================================================
function Add-ColoredLogLine {
  param([string]$Text)

  # 내용에 따라 색을 입혀 로그창에 한 줄 추가합니다. 색과 접힘 배지가 같은 심각도 판정을
  # 공유합니다 (2026-08-04 탭 토글 - 리뷰 계약).
  # ★ **태그를 먼저** 봅니다. 예전에는 '실패' 라는 낱말을 태그보다 앞서 검사해서, 워커의
  #   정상 로그가 빨강 오류로 뜨고 접힘 배지에도 오류로 계상됐습니다. 예를 들어
  #   `[안내] 커서 위치 확인이 정상으로 돌아왔습니다 (… 확인 실패 3회는 기록을 생략했습니다)`,
  #   `[완료] 화면 캡처 실패가 2분 이상 지속 - …`, 그리고 이번에 정직성을 높이며 새로 넣은
  #   `구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀` 같은 줄이 전부 걸렸습니다.
  #   **로그를 정직하게 만들수록 오류 배지가 부푸는** 구조였습니다 (2026-08-09 5차 점검).
  #   태그가 붙은 줄은 태그가 정본이고, '실패' 휴리스틱은 태그 없는 줄에만 적용합니다.
  $severity = ''
  $lineColor = [System.Drawing.Color]::Gainsboro                                  # 기본(회백색)
  if ($Text -match '\[오류\]') {
    $lineColor = [System.Drawing.Color]::FromArgb(255, 110, 110)                  # 오류 = 빨강
    $severity = 'error'
  } elseif ($Text -match '\[경고\]') {
    $lineColor = [System.Drawing.Color]::Gold                                     # 경고 = 노랑
    $severity = 'warn'
  } elseif ($Text -match '\[안내\]|\[진단\]|\[중단\]') {
    $lineColor = [System.Drawing.Color]::SkyBlue                                  # 안내 = 하늘색
  } elseif ($Text -match '\[완료\]|회차 완료|===|복귀 확인') {
    $lineColor = [System.Drawing.Color]::LightGreen                               # 완료 = 초록
  } elseif ($Text -match '\[준비\]') {
    $lineColor = [System.Drawing.Color]::MediumPurple                             # 준비 = 보라
  } elseif ($Text -match '\[(던전|어비스|심층|사냥터|생활|기타|커스텀|파티원|설정)\]') {
    # 콘텐츠(도메인) 태그도 **태그가 붙은 줄**입니다. 워커의 계약은 '심각도는 [오류]/[경고]
    # 로만 표시한다' 이므로, 도메인 태그만 달린 줄은 정상 진행 기록입니다.
    # 5차에서 '태그 우선'으로 고쳤지만 심각도 태그 7종만 앞세웠고 도메인 태그는 빠져 있어,
    # 6차 AST 전수 스캔에서 **7줄**이 여전히 빨강 + 오류 배지로 새는 것을 확인했습니다:
    #   `[던전] 템플릿 좌표의 카드 픽셀 확인 실패 - 좌표는 실측 매핑이라 그대로 시도합니다`,
    #   `[생활] 목록 스크롤: 게임 전면화 실패로 건너뜀`,
    #   `[던전] 공물 소모량 재판독 실패 - 교차 검증을 건너뜁니다` 등 전부 정상 폴백입니다.
    # 낱말 하나씩 고쳐 봐야 새 로그가 생길 때마다 재발하므로 분류 규칙에서 닫습니다
    # (2026-08-09 6차 점검. 태그 목록의 완전성은 tests\test_log_severity.ps1 이 감시합니다).
    $lineColor = [System.Drawing.Color]::Gainsboro
  } elseif ($Text -match '오류 종료|실패') {
    # 태그가 전혀 없는 줄(GUI 자체 메시지 등)에만 낱말로 판정합니다
    $lineColor = [System.Drawing.Color]::FromArgb(255, 110, 110)
    $severity = 'error'
  }
  $txtLog.SelectionStart = $txtLog.TextLength
  $txtLog.SelectionLength = 0
  $txtLog.SelectionColor = $lineColor
  $txtLog.AppendText($Text + "`r`n")
  $txtLog.SelectionColor = $txtLog.ForeColor
  # 로그 접힘 판정은 논리 상태(토글 Checked)로 - $txtLog.Visible 은 폼 표시 전엔 열림
  # 상태여도 false 라 배지가 오작동합니다 (리뷰 지적)
  if (-not $chkTabLog.Checked) {
    if ($severity -eq 'error') { $script:hiddenLogErrors++ }
    elseif ($severity -eq 'warn') { $script:hiddenLogWarns++ }
    if ($severity) {
      $lblLogPreview.Text = $Text
      Update-LogTabBadge
    }
    return   # 접힘 중에는 ScrollToCaret 생략 (열 때 1회 수행)
  }
  $txtLog.ScrollToCaret()
}

function Add-GuiLog {
  param([string]$Message)
  Add-ColoredLogLine "$(Get-Date -Format 'HH:mm:ss') $Message"
}

function Get-TabToggleLayout {
  param(
    [int]$DetailBottom,
    [bool]$SettingsOpen,
    [bool]$LogOpen,
    [int]$LogViewHeight,
    [int]$SettingsHeight,
    [int]$FooterGap,
    [int]$NonClientHeight,
    [int]$WorkAreaHeight
  )

  # 탭 토글 줄 이하의 세로 배치 순수 계산 (진리표 테스트 대상 - 2026-08-04 시안 확정, 설계 합의):
  #  토글 줄(높이 32) → [설정 그룹(열림 시)] → [로그(열림 시)] → 하단 줄. 접힌 섹션만큼
  #  ClientHeight 가 줄어듭니다. 로그는 총 폼 높이가 아니라 '뷰포트 높이'를 기억값으로 받아
  #  설정을 접으면 폼도 함께 줄어듭니다 (리뷰 지적 반영). 작업 영역을 넘으면 로그 뷰포트를
  #  최소 100까지 축소합니다 (100 보장이 우선 - 화면 이탈은 적용부의 Top 보정이 마무리).
  # 반환: TabRowTop / SettingsTop·LogTop(-1 = 숨김) / LogHeight / ClientHeight /
  #        LockHeight(접힘 = 높이 잠금) / MinOuterHeight(열림 시 동적 최소 - 로그 100 보장)
  $tabRowTop = $DetailBottom + 8
  $stackBottom = $tabRowTop + 32
  $settingsTop = -1
  if ($SettingsOpen) {
    $settingsTop = $stackBottom + 8
    $stackBottom = $settingsTop + $SettingsHeight
  }
  if ($LogOpen) {
    $logTop = $stackBottom + 8
    $logView = [Math]::Max(100, $LogViewHeight)
    $clientHeight = $logTop + $logView + 8 + $FooterGap
    $maxClient = $WorkAreaHeight - $NonClientHeight
    if ($clientHeight -gt $maxClient) {
      $logView = [Math]::Max(100, $maxClient - $logTop - 8 - $FooterGap)
      $clientHeight = $logTop + $logView + 8 + $FooterGap
    }
    return @{
      TabRowTop = $tabRowTop; SettingsTop = $settingsTop; LogTop = $logTop; LogHeight = $logView
      ClientHeight = $clientHeight; LockHeight = $false
      MinOuterHeight = ($logTop + 100 + 8 + $FooterGap + $NonClientHeight)
    }
  }
  $clientHeight = $stackBottom + 8 + $FooterGap
  return @{
    TabRowTop = $tabRowTop; SettingsTop = $settingsTop; LogTop = -1; LogHeight = 0
    ClientHeight = $clientHeight; LockHeight = $true
    MinOuterHeight = ($clientHeight + $NonClientHeight)
  }
}

# ============================================================
#  커스텀 반복 - 순수 판정 함수 (UI/파일 접근 없음. tests\ 의 진리표 테스트가 이 함수들의
#  사본으로 전진/완주/오류 재시도/지문 판정을 검증합니다 - 판정식을 고치면 사본도 함께 갱신)
# ============================================================
function Format-CustomItemToken {
  # 던전 항목 → "어려움|1-3|1|1|0|1" 6조각(기존 형식 유지),
  # 어비스 항목 → "A|party|어려움|허상의 정박지|우연한 만남" 5조각.
  # 완료 마커 소유자·진행 지문·워커 환경변수가 모두 이 단일 토큰을 사용합니다.
  param($Item)
  # 생활(채집) 항목 → "L|daily|사과 나무|3" 4조각 (skill 은 config 저장용 Id, count 는 반복 횟수).
  # 던전/어비스보다 먼저 판정합니다 - 생활 항목에는 stage/dungeon 이 없어 아래 분기가
  # 전부 빈 문자열 토큰을 만들어 서로 다른 항목이 같은 지문을 갖게 됩니다
  $isLifeItem = $false
  try {
    $isLifeItem = (([string]$Item.kind -eq 'life') -or $null -ne $Item.PSObject.Properties['skill'])
  } catch { }
  if ($isLifeItem) {
    $lifeCount = 1
    try { $lifeCount = [int]$Item.count } catch { $lifeCount = 1 }
    if ($lifeCount -lt 1) { $lifeCount = 1 }
    if ($lifeCount -gt 99) { $lifeCount = 99 }
    return ('L|{0}|{1}|{2}' -f [string]$Item.skill, [string]$Item.target, $lifeCount)
  }
  $isAbyssItem = $false
  try {
    $isAbyssItem = (([string]$Item.kind -eq 'abyss') -or $null -ne $Item.PSObject.Properties['dungeon'])
  } catch { }
  if ($isAbyssItem) {
    $mode = $(if ([string]$Item.mode -eq 'party') { 'party' } else { 'solo' })
    $difficulty = [string]$Item.difficulty
    if ([string]::IsNullOrWhiteSpace($difficulty)) { $difficulty = '게임 그대로' }
    $matching = $(if ($mode -eq 'party') { [string]$Item.matching } else { '없음' })
    if ([string]::IsNullOrWhiteSpace($matching)) { $matching = '없음' }
    return ('A|{0}|{1}|{2}|{3}' -f $mode, $difficulty, [string]$Item.dungeon, $matching)
  }
  $coinFlag = $(if ([bool]$Item.coin) { '1' } else { '0' })
  $doubleFlag = $(if ([bool]$Item.doubleLoot) { '1' } else { '0' })
  $exhaustFlag = $(if ([bool]$Item.exhaustContinue) { '1' } else { '0' })
  $noDoubleFlag = $(if ([bool]$Item.noDoubleSweep) { '1' } else { '0' })
  return ('{0}|{1}|{2}|{3}|{4}|{5}' -f [string]$Item.difficulty, [string]$Item.stage,
    $coinFlag, $doubleFlag, $exhaustFlag, $noDoubleFlag)
}

function Get-CustomFingerprint {
  # 리스트 전체 → 지문 문자열 (항목 토큰을 ';' 로 연결). 진행 기록 저장 시와 시작 시
  # 이어가기 대조 양쪽에서 이 단일 구현을 사용합니다 (형식 불일치 사고 차단).
  param($Items)
  $tokens = @()
  foreach ($fpItem in @($Items)) {
    if ($null -eq $fpItem) { continue }
    $tokens += (Format-CustomItemToken -Item $fpItem)
  }
  return ($tokens -join ';')
}

function Get-CustomCanonicalOwner {
  # 커스텀 컨텍스트(Get-CustomCurrentContext 반환) → 그 판의 owner @{ fingerprint; orderKey; lap; index; item; generation }
  # (설계 v10 0.5 canonical 5필드 + 진행 세대). 완료 마커 소유자 JSON(New-CustomMarkerOwnerJson)과 기동 때 완료 기록 후보 대조
  # (Resolve-HandoffEnvForContext)가 같은 값을 보도록 한 곳에서 만듭니다 - 둘이 따로 계산하면 한쪽만 바뀌어 같은 판을 다른 판으로 봅니다
  param($Context)
  return @{
    fingerprint = (Get-CustomFingerprint -Items $Context.Items)
    orderKey    = (Get-CustomOrderKey -Order $Context.Order)
    lap         = [int]$Context.Lap
    index       = [int]$Context.Index
    item        = (Format-CustomItemToken -Item $Context.Item)
    generation  = [int]$Context.Generation
  }
}

function ConvertTo-CustomMarkerOwnerJson {
  # owner(5필드 + generation - 해시테이블·JSON 객체 공용) → 완료 마커 소유자 JSON(version 3, 필드 순서 고정).
  # 마커 소유자(New-CustomMarkerOwnerJson)와 마무리 실행 기동의 HONEYNOGI_CUSTOM_OWNER(보류 Owner - config 를 다시 읽지 않음,
  # Get-FinishOnlyCustomEnv)가 이 직렬화 하나를 씁니다. 어긋나면 그 워커가 쓴 마커를 Read-CustomMarkerOwner(version 3·필수 6필드)가
  # 무효로 보고 GUI 재시작 뒤의 마무리 복구가 사라집니다(구현 명세 ① 2.5 ⑥)
  param($Owner)
  $ownerObject = [pscustomobject]@{
    version     = 3
    fingerprint = [string]$Owner.fingerprint
    orderKey    = [string]$Owner.orderKey
    lap         = [int]$Owner.lap
    index       = [int]$Owner.index
    item        = [string]$Owner.item
    generation  = [int]$Owner.generation
  }
  return ($ownerObject | ConvertTo-Json -Compress)
}

function New-CustomMarkerOwnerJson {
  # 완료 마커 소유자: 같은 항목 토큰이 리스트에 중복될 수 있어 항목만으로는 부족합니다.
  # 리스트 전체 지문 + lap/index + 현재 항목 토큰을 함께 기록해 재시작 후에도 정확히 대조합니다.
  param($Context)
  if (-not $Context -or -not $Context.Item) { return '' }
  # version 2 (2026-08-04 랜덤 진행): orderKey = 이번 바퀴 순열 식별자 (순차는 '').
  # 진행 초기화 후 우연히 같은 lap/index 가 재현돼도 다른 순열의 낡은 마커가 일치하지 않게 함
  # version 3 (스키마 11 - 설계 v10 1.7): generation = 그 섹션의 진행 세대(progressGeneration, Get-CustomCurrentContext 의 Generation).
  # 순차 목록은 진행 초기화 뒤 1바퀴 0번이 5필드 그대로 다시 맞아서, 초기화 전에 남은 마커가 지금 판의 마무리로 오인될 수 있었습니다.
  # 초기화마다 세대가 1씩 오르므로 세대까지 같아야 같은 판입니다.
  # owner 계산·직렬화는 두 헬퍼에 있습니다 - 마무리 실행 기동이 보류 Owner 로 같은 JSON 을 만들어야 해서 나눴습니다(구현 명세 ① 2.5 ⑥)
  return (ConvertTo-CustomMarkerOwnerJson -Owner (Get-CustomCanonicalOwner -Context $Context))
}

function Get-CustomNextHandoffEnv {
  # 커스텀 다음 판의 이어받기 env 두 값 (구현 명세 ⑤b5 · ⑤b6 · 설계 v10 6.1 env 목록 · 사용자 결정 U-⑤-2 (가)) → @{ Owner; Boundary }. 어비스 '다시 하기' 의
  # 보상 결정(순위 ④ 입장 방식 미정 'mixed' · ⑥ 바퀴 경계 '1' · ⑧ 다음 판 owner)과 클리어 기록의 nextOwner 가 씁니다. 다른 콘텐츠의 워커는 [설정] 스냅샷에만 적습니다.
  #  Owner    = HONEYNOGI_CUSTOM_NEXT_OWNER - 같은 바퀴의 다음 칸(index+1)의 owner JSON(완료 마커 소유자와 같은 version 3 직렬화 - 워커 ConvertTo-AbyssJournalOwner
  #             가 읽음). 지문·순서 키·바퀴·세대는 이 판과 같고 item 은 실행 순서의 다음 칸입니다. 바퀴 끝 판(index+1 = 칸 수 - 1항목 리스트는 매 판)이면 빈 값 -
  #             커스텀 반복은 바퀴 끝 판을 '다른 던전 가기'(같은 입장 방식) 또는 '나가기'(멈출 때 · 다음 판 입장 방식이 다르거나 모를 때 - 구현 명세 ⑤b6)로 마치고 다음 바퀴 owner·바퀴 넘김을 만들지 않습니다(U-⑤-2 (가))
  #  Boundary = HONEYNOGI_CUSTOM_NEXT_BOUNDARY - 바퀴 끝 판이면 '1'(순차 · 입장 방식이 한 가지인 랜덤 - 섞인 랜덤은 아래 'mixed'), 아니면 빈 값. 랜덤 진행의 바퀴 끝 NEXT 는 이번 순열의 첫 칸이라(다음 바퀴의
  #             새 순열이 아님) 워커가 그 판을 '같은 항목' 으로 잇지 않게 합니다. 랜덤 진행의 바퀴 끝 판인데 등록 항목의 입장 방식(혼자하기·함께하기와
  #             매칭)이 섞여 있으면 'mixed' - 다음 바퀴 첫 칸의 입장 방식을 아직 모르므로(순열은 Step 의 바퀴 전환이 만듦) 워커가 '나가기' 로 필드에
  #             나가 다음 판이 필드에서 연 선택 화면에서 시작하게 합니다(2026-10-26 사용자 결정 '랜덤 + 섞인 리스트 바퀴 경계 = 필드'). 순차 진행의
  #             바퀴 끝 NEXT 는 다음 바퀴 첫 칸 그대로라 '1' 이고 입장 방식 대조는 워커가 NEXT 로 합니다
  # 컨텍스트 값만 읽는 순수 판정입니다(config·파일 0)
  param($Context)
  $nextIndex = [int]$Context.Index + 1
  if ($nextIndex -ge [int]$Context.Total) {
    $entryKindList = @()
    if (($null -ne $Context.Order) -or [bool]$Context.RandomOrder) {
      foreach ($registeredItem in @($Context.Items)) {
        # 입장 방식 = 어비스 토큰(A|방식|난이도|던전|매칭)의 방식 · 매칭(공백 무시). 어비스가 아닌 토큰은 한 종류로 셉니다(그 워커는 이 값을 읽지 않음)
        $entryParts = @((Format-CustomItemToken -Item $registeredItem) -split '\|')
        $entryKindList += $(if (($entryParts.Count -eq 5) -and ($entryParts[0] -eq 'A')) { '{0}|{1}' -f $entryParts[1], ($entryParts[4] -replace '\s', '') } else { '' })
      }
    }
    $entryKindCount = @($entryKindList | Select-Object -Unique).Count
    return @{ Owner = ''; Boundary = $(if ($entryKindCount -gt 1) { 'mixed' } else { '1' }) }
  }
  $nextContext = @{ Items = $Context.Items; Order = $Context.Order; Lap = $Context.Lap; Index = $nextIndex
    Item = @($Context.ExecutionItems)[$nextIndex]; Generation = $Context.Generation }
  return @{ Owner = (ConvertTo-CustomMarkerOwnerJson -Owner (Get-CustomCanonicalOwner -Context $nextContext)); Boundary = '' }
}

function Read-CustomMarkerOwner {
  # 구버전 타임스탬프 마커나 부분 파일은 소유자를 확인할 수 없으므로 $null 처리합니다.
  # version 3 만 인정합니다(스키마 11 - 설계 v10 1.7): 필수 6필드 = 5필드(fingerprint·orderKey·lap·index·item) + 진행 세대
  # generation(0 이상 정수). version 2 이하는 세대가 없어 지금 진행의 기록인지 증명할 수 없으므로 '판단 불가 = 무효'($null)이고,
  # 10→11 설정 이전과 시작 게이트가 그런 마커를 폐기합니다.
  # -Path 는 10→11 이전이 섹션별 마커 경로를 읽을 때만 넘깁니다 - 기존 호출부는 인자 없이 '마지막으로 시작한 섹션' 의 전역 마커를 읽습니다.
  param([string]$Path = $customMarkerFile)
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  try {
    $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop
    $owner = $raw | ConvertFrom-Json -ErrorAction Stop
    if (-not $owner.PSObject.Properties['version'] -or ([int]$owner.version -ne 3)) { return $null }
    foreach ($required in @('fingerprint', 'orderKey', 'lap', 'index', 'item', 'generation')) {
      if (-not $owner.PSObject.Properties[$required]) { return $null }
    }
    # 정수 판정은 순열 검증(Test-CustomShuffleOrder)과 같은 모양 - 소수·불리언·null·음수는 세대로 보지 않습니다
    if (([string]$owner.generation) -notmatch '^\d+$') { return $null }
    return $owner
  } catch {
    return $null
  }
}

function Test-CustomMarkerOwnerMatchesContext {
  # 마커 소유자와 지금 컨텍스트가 같은 판인가: 5필드 AND 진행 세대(version 3 - 설계 v10 1.7). 한 필드라도 다르면 거짓입니다.
  # orderKey 가 없는 소유자를 순차('')로 보는 처리는 그대로 둡니다 - 파일 읽기(Read-CustomMarkerOwner)가 version 3(orderKey 필수)만
  # 넘기므로 실제로는 쓰이지 않습니다(구현 명세 ① 5절 C10)
  param($Owner, $Context)
  if (-not $Owner -or -not $Context -or -not $Context.Item) { return $false }
  try {
    $ownerOrderKey = ''
    if ($Owner.PSObject.Properties['orderKey']) { $ownerOrderKey = [string]$Owner.orderKey }
    return (([string]$Owner.fingerprint -eq (Get-CustomFingerprint -Items $Context.Items)) -and
      ($ownerOrderKey -eq (Get-CustomOrderKey -Order $Context.Order)) -and
      ([int]$Owner.lap -eq [int]$Context.Lap) -and
      ([int]$Owner.index -eq [int]$Context.Index) -and
      ([string]$Owner.item -eq (Format-CustomItemToken -Item $Context.Item)) -and
      ([int]$Owner.generation -eq [int]$Context.Generation))
  } catch {
    return $false
  }
}

function Test-CustomMarkerValidForCurrent {
  # 완료 마커가 **지금 항목의 유효한 마커인가**. 파일 존재만 보면 안 됩니다.
  #
  # Clear-CustomMarkerFile 은 파일이 잠겨 삭제가 막히면 내용을 '{}' 로 덮어 **소유자 형식을
  # 무효화**하고 성공으로 끝냅니다(그게 그 폴백의 목적). 그런데 종료 코드 처리부가
  # Test-Path 만 보면 그 '{}' 를 '이번 판 클리어 확정'으로 읽어, **돌지도 않은 항목을 완료로
  # 계상하고 건너뜁니다** (2026-08-09 6차 점검). 이어가기 복구가 쓰는 판정과 같은 것을
  # 쓰게 해서 두 경로가 같은 사실을 보게 만듭니다 - 한쪽만 인정하면 계상과 복구가 어긋납니다.
  if (-not (Test-Path -LiteralPath $customMarkerFile)) { return $false }
  $owner = Read-CustomMarkerOwner
  # 소유자 형식이 아니면 무조건 거절합니다 - '{}' 무효화 잔존, 구버전 타임스탬프 마커,
  # 깨진 파일이 전부 여기서 걸립니다. 6차에서 닫으려던 구멍이 바로 이것입니다.
  if (-not $owner) { return $false }
  $context = Get-CustomCurrentContext
  if (-not $context) {
    # ★ '컨텍스트를 못 읽음'은 **'마커가 틀렸다'가 아니라 '판단 불가'** 입니다.
    #   Get-CustomCurrentContext 는 부를 때마다 Read-Config 로 **디스크를 다시 읽습니다.**
    #   그 읽기가 한 번 실패하면(백신 스캔·외부 점유 등 일시 공유 위반) $null 이 되는데,
    #   이걸 '무효'로 처리하면 **정당하게 끝낸 판을 안 세고 그 항목을 한 번 더 돌립니다**
    #   = 은동전/마족공물 이중 소모. 이 프로젝트에서 가장 나쁜 결과입니다.
    #   6차 수정(파일 존재 → 소유자 대조)이 새로 만든 위험이라 7차에서 막습니다.
    #   소유자 형식은 위에서 이미 확인했으므로 '{}' 잔존은 이 경로로 새지 않습니다.
    #   판단 불가일 때만 예전 계약(존재하면 인정)으로 되돌아가고, 사실을 로그로 남깁니다.
    Add-GuiLog '[경고] 커스텀 진행 정보를 읽지 못해 완료 마커를 소유자 형식만으로 인정합니다 (설정 파일 접근 실패 - 다음 회차에 다시 확인합니다).'
    return $true
  }
  return [bool](Test-CustomMarkerOwnerMatchesContext -Owner $owner -Context $context)
}

function Get-CustomNextProgress {
  # 진행(lap/index)을 한 칸 전진시킨 결과를 반환합니다 (저장은 호출부 몫).
  # lap 은 1부터, index 는 0부터(= 다음 실행할 항목). 리스트 끝이면 index=0 으로 감고 lap+1.
  param($Progress, [int]$ItemCount)
  $lap = 1; $index = 0
  if ($Progress) {
    try { $lap = [int]$Progress.lap } catch { $lap = 1 }
    try { $index = [int]$Progress.index } catch { $index = 0 }
  }
  if ($lap -lt 1) { $lap = 1 }
  if ($index -lt 0) { $index = 0 }
  if ($ItemCount -lt 1) { $ItemCount = 1 }
  $index++
  if ($index -ge $ItemCount) { $index = 0; $lap++ }
  return [pscustomobject]@{ lap = $lap; index = $index }
}

function New-CustomShuffleOrder {
  # 랜덤 진행: 이번 바퀴의 실행 순서(등록 인덱스 순열)를 만듭니다. 생성 지점은 시작 게이트
  # (Confirm-CustomShuffleReady)와 Step 의 바퀴 전환 두 곳뿐 - getter/복구 경로는 읽기 전용
  # (호출 횟수에 따라 순서가 바뀌는 사고 방지 - 리뷰 계약).
  param([int]$ItemCount)
  if ($ItemCount -lt 1) { return @() }
  if ($ItemCount -eq 1) { return @(0) }
  return @(Get-Random -InputObject @(0..($ItemCount - 1)) -Count $ItemCount)
}

function Test-CustomShuffleOrder {
  # 순열 검증 (순수 - 진리표 대상): 길이 = 항목 수, 정수, 0..N-1 범위, 중복 없음.
  param($Order, [int]$ItemCount)
  $orderArr = @($Order)
  if ($ItemCount -lt 1 -or $orderArr.Count -ne $ItemCount) { return $false }
  $seenIdx = @{}
  foreach ($orderVal in $orderArr) {
    if ($null -eq $orderVal -or (([string]$orderVal) -notmatch '^\d+$')) { return $false }
    $orderNum = [int]$orderVal
    if ($orderNum -lt 0 -or $orderNum -ge $ItemCount) { return $false }
    if ($seenIdx.ContainsKey($orderNum)) { return $false }
    $seenIdx[$orderNum] = $true
  }
  return $true
}

function Get-CustomOrderKey {
  # 완료 마커 대조용 순서 식별자. 순차 모드는 '' - v1 마커의 '필드 없음'과 동치 (하위 호환)
  param($Order)
  if ($null -eq $Order) { return '' }
  return (@($Order) -join ',')
}

function Get-CustomExecutionItems {
  # 등록 항목 배열 -> 실행 순서 배열 (열거용 - 호출부 @() 규약. 중복 항목도 인덱스 치환이라
  # 정확히 1회씩 실행됩니다)
  param($Items, $Order)
  $execItems = @()
  foreach ($regIndex in @($Order)) { $execItems += @($Items)[[int]$regIndex] }
  return $execItems
}

function Get-CustomRandomOrderEnabled {
  # 섹션 노드의 randomOrder (JSON 불리언만 인정 - ConvertTo-StrictBoolean 계약)
  param($Node)
  if (-not $Node -or -not $Node.PSObject.Properties['randomOrder']) { return $false }
  return (ConvertTo-StrictBoolean $Node.randomOrder $false)
}

function Test-CustomLapComplete {
  # count 모드 완주 판정: 전진 '후'의 lap 이 목표 바퀴 수를 넘는 순간 완주입니다.
  # lap 은 1 시작이므로 N=1 이면 전진 후 lap 이 2가 되는 순간 (off-by-one 주의:
  # '전진 전 lap -ge N' 으로 쓰면 마지막 판을 계상하기 전에 정지하는 사고).
  # 시작 시 '무한으로 돌다 N 축소' 검사도 같은 식(저장된 lap -gt N)을 사용합니다.
  param([string]$ListRepeat, [int]$ListRepeatCount, [int]$Lap)
  if ($ListRepeat -ne 'count') { return $false }
  if ($ListRepeatCount -lt 1) { $ListRepeatCount = 1 }
  return ($Lap -gt $ListRepeatCount)
}

function Get-CustomErrorAction {
  # 오류 종료(코드 1) 대응 판정. ErrorStreak = 지금까지의 같은 항목 연속 오류 횟수(이번 오류 제외).
  # 반환: 'recover' = 완료 마커 있음 - 전진하지 않고 같은 항목의 마무리만 자동 복구
  #       'retry'   = 같은 항목 자동 재시작 (2회까지)
  #       'stop'    = 재시도 상한 초과(같은 항목 3회째 실패) - 정지
  param([bool]$MarkerExists, [int]$ErrorStreak)
  if (($ErrorStreak + 1) -gt 2) { return 'stop' }
  if ($MarkerExists) { return 'recover' }
  return 'retry'
}

function Get-CustomPositionText {
  # 진행 위치 표기: '2바퀴째 3/4번' (index 는 0 시작이므로 표기는 +1)
  param([int]$Lap, [int]$Index, [int]$Total)
  return ('{0}바퀴째 {1}/{2}번' -f $Lap, ($Index + 1), $Total)
}

function Get-CustomItemLabel {
  # 던전/어비스 공용 로그용 항목 표기.
  param($Item)
  $isAbyssItem = $false
  try { $isAbyssItem = ([string]$Item.kind -eq 'abyss') } catch { }
  if ($isAbyssItem) {
    $modeText = $(if ([string]$Item.mode -eq 'party') { '함께하기' } else { '혼자하기' })
    $label = ('{0} {1} {2}' -f $modeText, [string]$Item.difficulty, [string]$Item.dungeon)
    if ([string]$Item.mode -eq 'party') { $label += (", 매칭 '{0}'" -f [string]$Item.matching) }
    return $label
  }
  $label = ('{0} {1}' -f [string]$Item.difficulty, [string]$Item.stage)
  if ([bool]$Item.coin -and [bool]$Item.doubleLoot) { $label += ' (은동전·더블 루팅)' }
  elseif ([bool]$Item.coin) { $label += ' (은동전)' }
  return $label
}

function Get-CustomListCompact {
  # 던전/어비스 리스트 압축 표기 (워커 [설정] 스냅샷 한 줄 기록용).
  # 항목당 '어1-3(20,소·진)' 형식: 괄호 안은 판당 소모량(20/10/0),
  # 더블 루팅이면 noDoubleSweep 를 소(소탕만 진행)/멈(멈춤)으로, 이어서 소진 분기에 도달
  # 가능하면 ·진/·멈(exhaustContinue)을 붙입니다. 소모량 0(미사용)은 '(0)' 만.
  # 예: '1.어1-3(20,소·진) 2.어1-3(20,멈) 3.일2-1(10,멈) 4.일2-3(0)'
  param($Items)
  $parts = @()
  $seq = 0
  foreach ($compactItem in @($Items)) {
    if ($null -eq $compactItem) { continue }
    $seq++
    $isAbyssItem = $false
    try { $isAbyssItem = ([string]$compactItem.kind -eq 'abyss') } catch { }
    if ($isAbyssItem) {
      $modeText = $(if ([string]$compactItem.mode -eq 'party') { '함께' } else { '혼자' })
      $matchingText = $(if ([string]$compactItem.mode -eq 'party') { "/$([string]$compactItem.matching)" } else { '' })
      $parts += ('{0}.{1}/{2}/{3}{4}' -f $seq, $modeText, [string]$compactItem.difficulty,
        [string]$compactItem.dungeon, $matchingText)
      continue
    }
    $difficultyChar = $(switch ([string]$compactItem.difficulty) {
        '어려움' { '어' } '매우 어려움' { '매' } default { '일' }
      })
    $exhaustChar = $(if ([bool]$compactItem.exhaustContinue) { '진' } else { '멈' })
    $suffix = if (-not [bool]$compactItem.coin) { '(0)' }
    elseif (-not [bool]$compactItem.doubleLoot) { ('(10,{0})' -f $exhaustChar) }
    elseif ([bool]$compactItem.noDoubleSweep) { ('(20,소·{0})' -f $exhaustChar) }
    else { '(20,멈)' }   # 더블+멈춤: 소진 분기 도달 불가 - exhaust 표기 생략
    $parts += ('{0}.{1}{2}{3}' -f $seq, $difficultyChar, [string]$compactItem.stage, $suffix)
  }
  return ($parts -join ' ')
}

function Get-CustomCoinTotalPerLap {
  # 리스트 1바퀴에 필요한 은동전 합계 (더블 루팅 20 / 소탕만 10 / 미사용 0).
  # 정상 진행 기준 예산 표시용 - 소진 대응으로 강등되면 실소모는 이보다 적을 수 있음.
  param($Items)
  $total = 0
  foreach ($totalItem in @($Items)) {
    if ($null -eq $totalItem) { continue }
    if ([bool]$totalItem.coin) { $total += $(if ([bool]$totalItem.doubleLoot) { 20 } else { 10 }) }
  }
  return $total
}

function Update-CustomRepeatMixLock {
  # 혼합 리스트 자동 잠금 (2026-07-30 사용자 요청, 리뷰 승인): 마지막→첫 항목의 바퀴 순환이
  # 게임에서 불가능한 층 조합(Get-CustomTransitionIssues 의 Wrap 이슈)이면 리스트 반복을
  # '횟수 1바퀴'로 강제하고 무한 라디오·바퀴 수 입력을 잠급니다. 혼합이 해소되면 자동 해제.
  # 기존에는 시작 게이트가 거부하고 수동 변경을 안내했음 - 그 게이트는 config 직접 편집
  # 방어선으로 유지. 호출: 던전/심층 저장 함수 서두(모든 리스트 변경이 저장을 경유) +
  # config 로드 직후. 잠금 중 컨트롤 강제는 crLoading 가드로 저장 이벤트를 억제하고,
  # 이 함수 자신은 저장을 부르지 않아 재귀가 없습니다.
  param($Items, $RbInfinite, $RbCount, $NumLaps, [string]$StateKey)
  $mixLockNeeded = $false
  if (@($Items).Count -ge 2) {
    $mixWrapIssues = @(@(Get-CustomTransitionIssues -Items $Items -ListRepeat 'infinite' -ListRepeatCount 1) |
        Where-Object { [bool]$_.Wrap })
    $mixLockNeeded = ($mixWrapIssues.Count -gt 0)
  }
  $mixState = $script:crMixLockState[$StateKey]
  $mixWasLocked = [bool]$mixState.Locked
  if ($mixLockNeeded -and -not $mixWasLocked) {
    # 잠금 진입 시에만 이전 반복 상태를 저장합니다 (2026-08-01 3차 점검: 해제 때 Enabled 만
    # 복원하고 무한/바퀴 수는 잠금이 바꾼 '횟수 1바퀴'로 남아, 저장 실패 롤백 등으로 잠금이
    # 풀리면 사용자의 원래 반복 설정이 유실됐음 - 리뷰 조건: 진입 시 저장/해제 시 복원)
    $mixState.PrevInfinite = -not [bool]$RbCount.Checked
    $mixState.PrevLaps = [int]$NumLaps.Value
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      # '횟수' 강제 - CheckedChanged 핸들러가 NumLaps.Enabled 를 켜지만 아래에서 다시 잠급니다
      if (-not $RbCount.Checked) { $RbCount.Checked = $true }
      $NumLaps.Value = 1
    } finally { $script:crLoading = $prevLoading }
    $RbInfinite.Enabled = $false
    $NumLaps.Enabled = $false
    $mixState.Locked = $true
    # 생활 대분류에서는 커스텀 리스트 안내를 표시하지 않습니다 (잠금 상태 관리는 전투 복귀
    # 대비로 그대로 - 2026-08-06 00:06 실기 제보: 생활 시작 중 이 안내가 떠 혼란)
    if ($script:mainCategory -ne 'life') {
      Add-GuiLog "[안내] 층이 섞인 혼합 리스트라 반복을 '횟수 1바퀴'로 고정합니다 (마지막→첫 항목 순환이 게임에서 불가능)."
    }
  } elseif ((-not $mixLockNeeded) -and $mixWasLocked) {
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      # 이전 반복 상태 복원 (범위 보정: NumericUpDown 한계 밖 값 방어 - 리뷰 조건)
      if ([bool]$mixState.PrevInfinite) { $RbInfinite.Checked = $true }
      $restoreLaps = [int]$mixState.PrevLaps
      if ($restoreLaps -lt [int]$NumLaps.Minimum) { $restoreLaps = [int]$NumLaps.Minimum }
      if ($restoreLaps -gt [int]$NumLaps.Maximum) { $restoreLaps = [int]$NumLaps.Maximum }
      $NumLaps.Value = $restoreLaps
    } finally { $script:crLoading = $prevLoading }
    $RbInfinite.Enabled = $true
    $NumLaps.Enabled = [bool]$RbCount.Checked   # 기존 규칙 복원: '횟수' 선택 시만 활성
    $mixState.Locked = $false
    if ($script:mainCategory -ne 'life') {
      Add-GuiLog '[안내] 혼합 리스트가 해소돼 반복 방식 잠금을 풀고 이전 반복 설정을 복원했습니다.'
    }
  }
}

function Get-CustomTransitionIssues {
  # 리스트 전환 규칙 검사 (2026-07-20 실기 실측 근거: '다시 하기'로 돌아온 화면은 같은 층
  # 구역만 선택 가능(역방향 포함), 1층→2층은 1-3 결과 화면의 '다음 층으로'로만 가능,
  # 2층→1층은 '나가기(필드행)' 없이는 불가능 - 나가기는 금지이므로 전환 자체를 사전 차단).
  # 검사 대상: 연속 항목 전환(i → i+1) 전부 + 바퀴 순환 전환(마지막 → 첫 항목 - 리스트 반복이
  # 무한이거나 2바퀴 이상일 때만. 1바퀴면 마지막 항목 후 정지라 순환 전환이 발생하지 않음).
  # 위반 규칙: ① 2층 → 1층 전환 금지 ② 1층 → 2층 전환은 출발 항목이 1-3일 때만 허용.
  # 같은 층 전환·같은 구역은 항상 허용 (난이도 차이는 알약 클릭으로 해소 가능 - 제약 없음).
  # 반환: 위반 배열 [{From; To; Wrap; Reason}] (From/To 는 'N번(난이도 구역)' 표기, 없으면 빈 배열).
  # PS 5.1 배열 풀림 주의: 열거용이므로 return $issues 그대로 + 호출부 @() 감싸기 규약.
  param($Items, [string]$ListRepeat, [int]$ListRepeatCount)
  $issues = @()
  $tiList = @()
  foreach ($tiItem in @($Items)) { if ($null -ne $tiItem) { $tiList += $tiItem } }
  if ($tiList.Count -lt 1) { return $issues }
  $tiCheckWrap = (($ListRepeat -ne 'count') -or ($ListRepeatCount -ge 2))
  for ($tiIdx = 0; $tiIdx -lt $tiList.Count; $tiIdx++) {
    $tiWrap = ($tiIdx -eq ($tiList.Count - 1))
    if ($tiWrap -and -not $tiCheckWrap) { continue }
    $tiToIdx = ($tiIdx + 1) % $tiList.Count
    $fromItem = $tiList[$tiIdx]
    $toItem = $tiList[$tiToIdx]
    $fromStage = [string]$fromItem.stage
    $toStage = [string]$toItem.stage
    # 층 번호 추출 ('1-3' → 1). 형식 밖 값은 판정 불가이므로 검사를 건너뜁니다 (방어적 통과 -
    # 실제 리스트는 콤보박스 고정값이라 도달하지 않음)
    $fromFloor = 0; $toFloor = 0
    if ($fromStage -match '^(\d+)-') { $fromFloor = [int]$Matches[1] }
    if ($toStage -match '^(\d+)-') { $toFloor = [int]$Matches[1] }
    if ($fromFloor -lt 1 -or $toFloor -lt 1) { continue }
    if ($fromFloor -eq $toFloor) { continue }
    $tiReason = $null
    if ($fromFloor -gt $toFloor) {
      $tiReason = ('{0}층에서 {1}층으로 내려가는 전환은 게임에서 불가능합니다' -f $fromFloor, $toFloor)
    } elseif ($fromStage -ne '1-3') {
      $tiReason = "1층에서 2층으로 올라가는 전환은 1-3에서만('다음 층으로' 버튼) 가능합니다"
    }
    if ($tiReason) {
      $issues += [pscustomobject]@{
        From   = ('{0}번({1} {2})' -f ($tiIdx + 1), [string]$fromItem.difficulty, $fromStage)
        To     = ('{0}번({1} {2})' -f ($tiToIdx + 1), [string]$toItem.difficulty, $toStage)
        Wrap   = [bool]$tiWrap
        Reason = $tiReason
      }
    }
  }
  return $issues
}

# ============================================================
#  커스텀 반복 - 리스트뷰/설정/진행 기록 헬퍼 (UI·config 접근)
# ============================================================
# ============================================================
#  커스텀 리스트 셀 편집 - 오버레이 표시/적용 (2026-07-25)
# ============================================================
function Hide-CellEditCombo {
  $script:cellEditCombo.Visible = $false
  if ($script:cellEditCombo.Parent) { $script:cellEditCombo.Parent.Controls.Remove($script:cellEditCombo) }
}

function Show-CellEditCombo {
  param($ListView, [int]$RowIndex, [int]$ColumnIndex, [string[]]$Options, [string]$Current)
  $script:cellEditSession++
  $ListView.EnsureVisible($RowIndex)   # 부분 노출 셀 대비 - bounds 를 읽기 전에 행을 화면 안으로
  $cellBounds = $ListView.Items[$RowIndex].SubItems[$ColumnIndex].Bounds
  # ListView 자식으로 붙여 셀 좌표계를 그대로 사용합니다 (좌표 변환 불필요)
  $ListView.Controls.Add($script:cellEditCombo)
  $script:cellEditCombo.SetBounds($cellBounds.X, $cellBounds.Y, [Math]::Max($cellBounds.Width, 48), $cellBounds.Height)
  $script:cellEditCombo.DropDownWidth = [Math]::Max($cellBounds.Width, 170)   # '함께하기 · 우연한 만남' 등 긴 문구 대응
  # 기본 8줄이면 생활 횟수(99개)·약초 대상(18개)이 전부 스크롤에
  # 갇힙니다. 상한 16 은 드롭다운이 패널을 덮지 않게 정한 값이고(20줄로 실기해 보고 낮춤 - 2026-08-08),
  # 가장 긴 약초(18개)는 끝의 둘을 굴려서 봅니다. 짧은 목록은 그대로
  $script:cellEditCombo.MaxDropDownItems = [Math]::Max(8, [Math]::Min(16, @($Options).Count))
  $script:cellEditCombo.Items.Clear()
  foreach ($comboOption in $Options) { [void]$script:cellEditCombo.Items.Add($comboOption) }
  $script:cellEditCombo.SelectedItem = $Current
  $script:cellEditContext = @{
    List = $ListView; RowIndex = $RowIndex; ColumnIndex = $ColumnIndex
    Session = $script:cellEditSession; Applied = $false; Value = ''
  }
  $script:cellEditCombo.Visible = $true
  $script:cellEditCombo.BringToFront()
  [void]$script:cellEditCombo.Focus()
  # Visible/Focus 가 자리잡은 뒤 드롭다운을 여는 편이 안정적. 예약 시점 세션을 지역 변수로
  # 캡처해, 그 사이 상태가 바뀌었으면(다른 편집 시작/숨김/실행 시작) 열지 않습니다.
  #
  # 검사 자체는 반드시 **함수 안에서** 해야 합니다 (2026-08-08 실측 수정):
  # PS 5.1 의 GetNewClosure() 는 새 동적 모듈을 만들고 **지역 변수만** 복사하므로,
  # 함수 안에서 만든 클로저에서는 $script: 변수가 그 빈 모듈을 가리켜 전부 $null 로 읽힙니다.
  # 그래서 예전 코드의 `[int]$script:cellEditSession -ne $openSession` 은 항상
  # `0 -ne N` = 참이 되어 **드롭다운이 한 번도 열린 적이 없었습니다**(셀을 눌러도 콤보만
  # 뜨고 목록이 안 펼쳐짐). 함수 호출은 실제 스크립트 스코프에서 실행되므로 안전합니다
  # - 바로 위 Add_SelectionChangeCommitted 가 Invoke-CellEditApply 를 부르는 것과 같은 패턴.
  $openSession = [int]$script:cellEditSession
  $null = $script:cellEditCombo.BeginInvoke([Action] ({
        Open-CellEditDropDown -ExpectedSession $openSession
      }.GetNewClosure()))
}

function Open-CellEditDropDown {
  # 예약된 드롭다운 펼침의 실행부. $script: 상태를 '지금' 다시 읽어야 하므로 클로저가 아니라
  # 함수로 둡니다 (위 Show-CellEditCombo 주석의 GetNewClosure 함정 참고).
  param([int]$ExpectedSession)
  if ([int]$script:cellEditSession -ne $ExpectedSession) { return }
  if (-not $script:cellEditCombo.Visible -or -not $script:cellEditCombo.Parent) { return }
  if ($script:running) { return }
  $script:cellEditCombo.DroppedDown = $true
}

function Invoke-CellEditApply {
  # SelectionChangeCommitted 가 예약한 적용 실행부. 지연 실행 사이에 행이 사라졌거나
  # 세션이 바뀐 경우를 방어합니다. 검증이 전부 통과한 뒤에만 컨텍스트를 제거합니다 -
  # 오래된 예약이 새 세션의 컨텍스트를 지우지 못하게 (리뷰 지적).
  param([int]$ExpectedSession = -1)
  $applyContext = $script:cellEditContext
  if (-not $applyContext -or -not $applyContext.Applied) { return }
  if ($ExpectedSession -ge 0 -and [int]$applyContext.Session -ne $ExpectedSession) { return }
  if ([int]$applyContext.Session -ne [int]$script:cellEditSession) { return }
  $script:cellEditContext = $null
  $applyList = $applyContext.List
  if ($applyContext.RowIndex -lt 0 -or $applyContext.RowIndex -ge $applyList.Items.Count) { return }
  # 위 $cellEditMouseUp 의 분기와 **반드시 쌍으로** 유지합니다. 한쪽만 고치면 '클릭은 생활
  # 옵션이 뜨는데 적용은 어비스 리스트를 통째로 바꾸는' 최악 조합이 됩니다
  # (Invoke-AcrCellEdit 는 대상 리스트를 인자로 받지 않고 $lvAcrList 를 직접 씁니다).
  if ($applyList -eq $lvCrList) {
    Invoke-CrCellEdit -RowIndex $applyContext.RowIndex -ColumnIndex $applyContext.ColumnIndex -Value $applyContext.Value
  } elseif ($applyList -eq $lvDcrList) {
    Invoke-DcrCellEdit -RowIndex $applyContext.RowIndex -ColumnIndex $applyContext.ColumnIndex -Value $applyContext.Value
  } elseif ($applyList -eq $lvLcrList) {
    Invoke-LcrCellEdit -RowIndex $applyContext.RowIndex -ColumnIndex $applyContext.ColumnIndex -Value $applyContext.Value
  } elseif ($applyList -eq $lvAcrList) {
    Invoke-AcrCellEdit -RowIndex $applyContext.RowIndex -ColumnIndex $applyContext.ColumnIndex -Value $applyContext.Value
  } else {
    return   # 알 수 없는 리스트는 적용하지 않음 (어비스 폴백 금지)
  }
}

function Invoke-CrCellEdit {
  # 던전 리스트 행 단위 셀 편집 적용: 정규화 → 행 텍스트 갱신 → 저장(실패 시 원복) →
  # 전환 규칙 경고 (이동(↑↓)과 동일 취급 - 차단하지 않고 시작 게이트가 최종 방어).
  param([int]$RowIndex, [int]$ColumnIndex, [string]$Value)
  $editItems = @(Get-CustomItemsFromList)
  if ($RowIndex -ge $editItems.Count) { return }
  $beforeItem = $editItems[$RowIndex]
  $afterItem = Set-CrItemCellValue -Item $beforeItem -ColumnIndex $ColumnIndex -Value $Value
  if (([string]$beforeItem.difficulty -eq [string]$afterItem.difficulty) -and
      ([string]$beforeItem.stage -eq [string]$afterItem.stage) -and
      ([bool]$beforeItem.coin -eq [bool]$afterItem.coin) -and
      ([bool]$beforeItem.doubleLoot -eq [bool]$afterItem.doubleLoot) -and
      ([bool]$beforeItem.exhaustContinue -eq [bool]$afterItem.exhaustContinue) -and
      ([bool]$beforeItem.noDoubleSweep -eq [bool]$afterItem.noDoubleSweep)) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try { Set-CustomListRowTexts -Row $lvCrList.Items[$RowIndex] -Item $afterItem } finally { $script:crLoading = $prevLoading }
  $script:lastCustomSaveOk = $true
  if ($script:uiReady) { Save-CustomRepeatToConfig }
  if (-not $script:lastCustomSaveOk) {
    # 저장 실패: 화면과 config 이 어긋나지 않게 행을 원복하고 은동전 합계도 되돌립니다
    # (저장 시도 중 변경된 행 기준으로 합계가 이미 갱신됐음 - 리뷰 지적)
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { Set-CustomListRowTexts -Row $lvCrList.Items[$RowIndex] -Item $beforeItem } finally { $script:crLoading = $prevLoading }
    Update-CustomCoinTotalLabel
    # 롤백이 끝난 실제 리스트 기준으로 혼합 잠금을 다시 계산합니다 (2026-07-31 점검 - 저장
    # 함수가 먼저 잠금을 바꿔 놓은 뒤 행만 되돌리면 잠금 상태가 리스트와 어긋남)
    Update-CustomRepeatMixLock -Items @(Get-CustomItemsFromList) `
      -RbInfinite $rbCrInfinite -RbCount $rbCrCount -NumLaps $numCrLaps -StateKey 'cr'
    Update-CustomRandomMixGate -Toggle $chkCrRandom -Items @(Get-CustomItemsFromList) -SectionName 'customRepeat'
    Add-GuiLog '[경고] 셀 수정 저장에 실패해 항목을 되돌렸습니다.'
    return
  }
  Add-GuiLog ('[안내] 항목 {0} 수정: {1} → {2}' -f ($RowIndex + 1),
    (Get-CustomItemLabel -Item $beforeItem), (Get-CustomItemLabel -Item $afterItem))
  # 전환 규칙 사전 경고 ([추가]와 같은 로그 - 최종 차단은 시작 게이트)
  $editRepeat = $(if ($rbCrCount.Checked) { 'count' } else { 'infinite' })
  $editIssues = @(Get-CustomTransitionIssues -Items @(Get-CustomItemsFromList) `
      -ListRepeat $editRepeat -ListRepeatCount ([int]$numCrLaps.Value))
  foreach ($editIssue in $editIssues) {
    $editWrapTag = $(if ([bool]$editIssue.Wrap) { ' [바퀴 순환: 마지막 → 첫 항목]' } else { '' })
    Add-GuiLog ('[경고] {0} → {1}{2}: {3} - 이대로는 시작할 수 없습니다 (순서 조정 또는 항목 수정으로 해소해 주세요).' -f `
        $editIssue.From, $editIssue.To, $editWrapTag, $editIssue.Reason)
  }
}

function Invoke-AcrCellEdit {
  # 어비스 리스트 셀 편집 적용. 난이도/어비스 던전/방식/매칭 모두 그 행 하나만 바꿉니다 (2026-10-27 사용자 결정 - 방식·매칭 칸 하나로
  # 리스트 전체를 바꾸던 일괄 변경은 없앰). 방식·매칭을 바꾼 결과가 리스트 규칙(파티 찾기·파티장 항목이 든 리스트는 전체가 같은
  # 방식·매칭 - 시작 게이트와 같은 Get-AbyssMatchingIssues)에 어긋나도 막지 않고 그대로 바꾼 뒤 로그에 경고 한 줄을 남깁니다. 최종 차단은
  # 시작 게이트입니다(2026-10-28 사용자 결정 - 커스텀 던전 칸 편집 Invoke-CrCellEdit 와 같은 방식 · 10-27 의 '알림 뒤 그대로'를 거둠).
  # 함께→혼자 전환으로 그 행이 지옥 난이도면 확인창 없이 '매우 어려움'으로 바꾸고 행 로그에 강등 건수를 적습니다 (2026-10-30 사용자 결정 -
  # 2026-07-25 셀 편집의 사전 확인창을 없앰. 되돌리려면 방식 칸을 함께하기로 바꾼 뒤 난이도 칸에서 지옥을 다시 고릅니다).
  param([int]$RowIndex, [int]$ColumnIndex, [string]$Value)
  $editItems = @(Get-AbyssCustomItemsFromList)
  if ($RowIndex -ge $editItems.Count) { return }
  if ($ColumnIndex -eq 3 -or $ColumnIndex -eq 4) {
    $beforeItem = $editItems[$RowIndex]
    # 던전을 바꿔 그 줄의 난이도가 새 던전에 없으면 그 던전의 가장 높은 난이도로 함께 바꾸고 로그에 적습니다 (2026-12-23 결정)
    $newDungeon = $(if ($ColumnIndex -eq 4) { ConvertFrom-AbyssDungeonLabel -Label $Value } else { [string]$beforeItem.dungeon })
    $newDifficulty = $(if ($ColumnIndex -eq 3) { $Value } else {
        Resolve-AbyssDifficulty -Dungeon $newDungeon -Difficulty ([string]$beforeItem.difficulty) -Party ([string]$beforeItem.mode -eq 'party')
      })
    $afterItem = [pscustomobject]@{
      kind = 'abyss'; mode = [string]$beforeItem.mode
      difficulty = $newDifficulty
      dungeon = $newDungeon
      matching = [string]$beforeItem.matching
    }
    if (([string]$beforeItem.difficulty -eq [string]$afterItem.difficulty) -and
        ([string]$beforeItem.dungeon -eq [string]$afterItem.dungeon)) { return }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { Set-AbyssListRowTexts -Row $lvAcrList.Items[$RowIndex] -Item $afterItem } finally { $script:crLoading = $prevLoading }
    $script:lastCustomSaveOk = $true
    if ($script:uiReady) { Save-CustomRepeatToConfig }
    if (-not $script:lastCustomSaveOk) {
      $prevLoading = $script:crLoading
      $script:crLoading = $true
      try { Set-AbyssListRowTexts -Row $lvAcrList.Items[$RowIndex] -Item $beforeItem } finally { $script:crLoading = $prevLoading }
      Add-GuiLog '[경고] 셀 수정 저장에 실패해 항목을 되돌렸습니다.'
      return
    }
    $difficultyTag = $(if ($ColumnIndex -eq 4 -and [string]$afterItem.difficulty -ne [string]$beforeItem.difficulty) {
        " (이 던전에 없는 난이도 '$([string]$beforeItem.difficulty)' → '$([string]$afterItem.difficulty)')" } else { '' })
    Add-GuiLog ('[안내] 어비스 항목 {0} 수정: {1}/{2}{3}' -f ($RowIndex + 1), [string]$afterItem.difficulty, [string]$afterItem.dungeon, $difficultyTag)
    return
  }
  if ($ColumnIndex -ne 2 -and $ColumnIndex -ne 5) { return }
  # 방식(2)/매칭(5) = 그 행 하나만 (2026-10-27). 바꾼 결과가 리스트 규칙에 어긋나도 막지 않습니다(2026-10-28) - 경고는 저장이 끝난 뒤 아래 꼬리에서
  $editTarget = $(if ($ColumnIndex -eq 2) { ConvertFrom-AcrModeOption -OptionText $Value }
    else { @{ Mode = 'party'; Matching = $Value } })
  if (-not $editTarget) { return }
  $convertResult = Convert-AcrItemsForModeEdit -Items $editItems -RowIndex $RowIndex -Mode ([string]$editTarget.Mode) -Matching ([string]$editTarget.Matching)
  $convertedItems = @($convertResult.Items)
  $isSame = ($convertedItems.Count -eq $editItems.Count)
  if ($isSame) {
    for ($sameIndex = 0; $sameIndex -lt $editItems.Count; $sameIndex++) {
      if (([string]$editItems[$sameIndex].mode -ne [string]$convertedItems[$sameIndex].mode) -or
          ([string]$editItems[$sameIndex].difficulty -ne [string]$convertedItems[$sameIndex].difficulty) -or
          ([string]$editItems[$sameIndex].matching -ne [string]$convertedItems[$sameIndex].matching)) { $isSame = $false; break }
    }
  }
  if ($isSame) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    for ($applyIndex = 0; $applyIndex -lt $lvAcrList.Items.Count -and $applyIndex -lt $convertedItems.Count; $applyIndex++) {
      Set-AbyssListRowTexts -Row $lvAcrList.Items[$applyIndex] -Item $convertedItems[$applyIndex]
    }
  } finally { $script:crLoading = $prevLoading }
  $script:lastCustomSaveOk = $true
  if ($script:uiReady) { Save-CustomRepeatToConfig }
  if (-not $script:lastCustomSaveOk) {
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      for ($revertIndex = 0; $revertIndex -lt $lvAcrList.Items.Count -and $revertIndex -lt $editItems.Count; $revertIndex++) {
        Set-AbyssListRowTexts -Row $lvAcrList.Items[$revertIndex] -Item $editItems[$revertIndex]
      }
    } finally { $script:crLoading = $prevLoading }
    Update-AbyssInputLock
    Add-GuiLog '[경고] 셀 수정 저장에 실패해 항목을 되돌렸습니다.'
    return
  }
  Update-AbyssInputLock
  $modeLabel = $(if ([string]$editTarget.Mode -eq 'party') { "함께하기/$([string]$editTarget.Matching)" } else { '혼자하기' })
  $downgradeTag = $(if ([int]$convertResult.DowngradeCount -gt 0) { " (지옥 → 매우 어려움 강등 $([int]$convertResult.DowngradeCount)건)" } else { '' })
  Add-GuiLog ('[안내] 어비스 항목 {0} 방식 변경: {1}{2}' -f ($RowIndex + 1), $modeLabel, $downgradeTag)
  # 리스트 규칙 경고 (2026-10-28 사용자 결정 - 막지 않고 로그 한 줄, 팝업 없음 · 최종 차단은 시작 게이트의 로그 줄 + '커스텀 반복 - 시작 불가' 팝업).
  # 경고 판정과 [시작] 게이트 판정이 같은 술어(Get-AbyssMatchingIssues)라, 방식·매칭 칸 편집이 적용·저장된 직후에 이 경고가 없으면 그 리스트는 이 규칙으로는
  # [시작]에서 거부되지 않습니다(같은 값 · 저장 실패로 바뀌지 않은 편집과 다른 칸 편집은 경고를 내지 않음 - 그때의 리스트는 게이트가 봄).
  # 위반이 여럿이어도 한 줄이고(위반 항목별 줄은 [시작] 때 게이트가 남김), 번호는 리스트를 고정으로 만든 항목(게이트 C-11 줄과 같은 Get-AbyssFixedItemNumbers)입니다.
  if (@(Get-AbyssMatchingIssues -Items $convertedItems).Count -gt 0) {
    Add-GuiLog ("[경고] 어비스 항목 {0} 변경 뒤 지금 리스트로는 시작할 수 없습니다 - '파티 찾기'·'파티장' 항목({1}번)이 있는 리스트는 모든 항목이 같은 방식·매칭이어야 합니다 (나머지 항목도 방금 바꾼 {0}번 항목과 같은 방식·매칭으로 바꾸면 시작할 수 있습니다)." -f ($RowIndex + 1), (@(Get-AbyssFixedItemNumbers -Items $convertedItems) -join ', '))
  }
}

# ============================================================
#  커스텀 리스트 셀 편집 판정 (2026-07-25) - 순수 함수 (진리표 테스트 대상)
#  셀 클릭 → 오버레이 드롭다운으로 값 변경. 어비스의 방식/매칭 열도 그 행만 바꿉니다 (2026-10-27 사용자 결정 - 옛 '리스트 전체 일괄 변경'은 없앰).
#  바꾼 결과가 리스트 규칙(파티 찾기·파티장 항목이 든 리스트는 전체가 같은 방식·매칭)에 어긋나도 막지 않고 적용 쪽(Invoke-AcrCellEdit)이 로그에
#  경고 한 줄을 남깁니다 - 최종 차단은 시작 게이트 (2026-10-28 사용자 결정 - 커스텀 던전 칸 편집과 같은 방식).
# ============================================================
function Get-CrCellEditPlan {
  # 던전 리스트 셀 편집 계획: 편집 가능하면 @{ Options; Current }, 아니면 $null.
  # 소진 시 열은 소진 분기에 도달 가능한 조합(coin && (!double || noDoubleSweep))에서만,
  # 더블 불가 시 열은 더블 루팅 항목에서만 편집할 수 있습니다 ('—' 표기 상태는 편집 무의미).
  param([int]$ColumnIndex, $Item)
  switch ($ColumnIndex) {
    2 { return @{ Options = @('일반', '어려움', '매우 어려움'); Current = [string]$Item.difficulty } }
    3 { return @{ Options = @('1-1', '1-2', '1-3', '2-1', '2-2', '2-3'); Current = [string]$Item.stage } }
    4 {
      $planCurrent = $(if ([bool]$Item.coin -and [bool]$Item.doubleLoot) { '20개' } elseif ([bool]$Item.coin) { '10개' } else { '0개' })
      return @{ Options = @('0개', '10개', '20개'); Current = $planCurrent }
    }
    5 {
      if (-not [bool]$Item.coin) { return $null }
      if ([bool]$Item.doubleLoot -and -not [bool]$Item.noDoubleSweep) { return $null }
      $planCurrent = $(if ([bool]$Item.exhaustContinue) { '진행' } else { '멈춤' })
      return @{ Options = @('진행', '멈춤'); Current = $planCurrent }
    }
    6 {
      if (-not [bool]$Item.doubleLoot) { return $null }
      $planCurrent = $(if ([bool]$Item.noDoubleSweep) { '소탕만' } else { '멈춤' })
      return @{ Options = @('소탕만', '멈춤'); Current = $planCurrent }
    }
  }
  return $null
}

function Set-CrItemCellValue {
  # 선택값을 항목에 적용하고 [추가]와 동일한 일관성 정규화를 수행합니다
  # (coin=false → 전부 false / double 아니면 noDouble=false / 더블+멈춤이면 exhaust=false).
  param($Item, [int]$ColumnIndex, [string]$Value)
  $newDifficulty = [string]$Item.difficulty
  $newStage = [string]$Item.stage
  $newCoin = [bool]$Item.coin
  $newDouble = [bool]$Item.doubleLoot
  $newExhaust = [bool]$Item.exhaustContinue
  $newNoDouble = [bool]$Item.noDoubleSweep
  switch ($ColumnIndex) {
    2 { $newDifficulty = $Value }
    3 { $newStage = $Value }
    4 { $newCoin = ($Value -ne '0개'); $newDouble = ($Value -eq '20개') }
    5 { $newExhaust = ($Value -eq '진행') }
    6 { $newNoDouble = ($Value -eq '소탕만') }
  }
  $newDouble = ($newCoin -and $newDouble)
  $newNoDouble = ($newDouble -and $newNoDouble)
  $newExhaust = ($newCoin -and $newExhaust -and ((-not $newDouble) -or $newNoDouble))
  return [pscustomobject]@{
    difficulty = $newDifficulty; stage = $newStage; coin = $newCoin; doubleLoot = $newDouble
    exhaustContinue = $newExhaust; noDoubleSweep = $newNoDouble
  }
}

function Get-AcrCellEditPlan {
  # 어비스 리스트 셀 편집 계획. Scope 는 늘 'row'(난이도/어비스 던전/방식/매칭 모두 그 행 하나 - 2026-10-27 사용자 결정으로 방식/매칭의
  # 옛 'all'(리스트 전체 일괄)을 없앰. 읽는 코드가 없는 정보 값이고, 방식/매칭이 리스트 규칙에 어긋나는지는 적용 뒤 Invoke-AcrCellEdit 가 봄 - 경고만, 2026-10-28).
  # 혼자하기 항목의 매칭 열은 편집 불가. 방식 열은 방식+매칭을 한 번에 고르는 원자 옵션 4개 (혼자→함께 전환 시 매칭 명시 선택 보장).
  param([int]$ColumnIndex, $Item)
  $planMode = $(if ([string]$Item.mode -eq 'party') { 'party' } else { 'solo' })
  switch ($ColumnIndex) {
    2 {
      $planCurrent = $(if ($planMode -eq 'party') { "함께하기 · $([string]$Item.matching)" } else { '혼자하기' })
      return @{ Options = @('혼자하기', '함께하기 · 우연한 만남', '함께하기 · 파티 찾기', '함께하기 · 파티장')
                Current = $planCurrent; Scope = 'row' }
    }
    3 {
      # 그 줄의 던전에 있는 난이도만 보여 줍니다
      return @{ Options = @(Get-AbyssDifficultyOptions -Dungeon ([string]$Item.dungeon) -Party ($planMode -eq 'party'))
                Current = [string]$Item.difficulty; Scope = 'row' }
    }
    4 {
      # 고르는 목록에는 시즌 표기를 붙입니다(적용 쪽 Invoke-AcrCellEdit 가 이름으로 되돌림 - 목록과 설정에는 이름만)
      return @{ Options = @($script:abyssDungeonTable.Keys | ForEach-Object { Get-AbyssDungeonLabel -Dungeon $_ })
                Current = (Get-AbyssDungeonLabel -Dungeon ([string]$Item.dungeon)); Scope = 'row' }
    }
    5 {
      if ($planMode -ne 'party') { return $null }
      return @{ Options = @('우연한 만남', '파티 찾기', '파티장'); Current = [string]$Item.matching; Scope = 'row' }
    }
  }
  return $null
}

function ConvertFrom-AcrModeOption {
  # 방식 열 드롭다운 표시 문구 → 구조화 키 (파싱 대신 고정 매핑 - 설계 합의)
  param([string]$OptionText)
  switch ([string]$OptionText) {
    '혼자하기'                { return @{ Mode = 'solo'; Matching = '없음' } }
    '함께하기 · 우연한 만남'   { return @{ Mode = 'party'; Matching = '우연한 만남' } }
    '함께하기 · 파티 찾기'     { return @{ Mode = 'party'; Matching = '파티 찾기' } }
    '함께하기 · 파티장'        { return @{ Mode = 'party'; Matching = '파티장' } }
  }
  return $null
}

function Convert-AcrItemsForGlobalSetting {
  # 방식/매칭 리스트 일괄 변환 (순수). 함께→혼자 전환 시 함께하기 전용 난이도(지옥N)는
  # '매우 어려움'으로 강등하고 강등 건수를 반환합니다 (건수는 Convert-AcrItemsForModeEdit 를 거쳐 Invoke-AcrCellEdit 의 행 로그
  # 꼬리표에만 쓰임 - 확인창 없음, 2026-10-30 사용자 결정).
  # 2026-10-27 부터 칸 편집은 고친 행 하나만 넘깁니다 (Convert-AcrItemsForModeEdit - 리스트 전체 일괄 변경은 없앰).
  # 반환: 단일 해시테이블 @{ Items = [array]; DowngradeCount = N } (PS 5.1 배열 풀림 방지)
  param($Items, [string]$Mode, [string]$Matching)
  $convertedItems = @()
  $downgradeCount = 0
  foreach ($convertItem in @($Items)) {
    if ($null -eq $convertItem) { continue }
    $convertDifficulty = [string]$convertItem.difficulty
    if ($Mode -ne 'party' -and $convertDifficulty -like '지옥*') {
      $convertDifficulty = '매우 어려움'
      $downgradeCount++
    }
    $convertedItems += [pscustomobject]@{
      kind = 'abyss'; mode = $Mode; difficulty = $convertDifficulty
      dungeon = [string]$convertItem.dungeon
      matching = $(if ($Mode -eq 'party') { $Matching } else { '없음' })
    }
  }
  return @{ Items = $convertedItems; DowngradeCount = $downgradeCount }
}

function Convert-AcrItemsForModeEdit {
  # 방식(2)/매칭(5) 칸 편집의 결과 (순수 - 2026-10-26 섞기 허용 · 2026-10-27 그 행만 · 2026-10-28 사용자 결정 '막지 않음'):
  #  - 늘 그 행 하나만 바꾼 후보를 돌려줍니다(함께→혼자로 그 행이 지옥이면 그 행만 강등). 방식·매칭 칸 하나로 리스트 전체를 한 번에
  #    바꾸던 일괄 변경(2026-07-25 셀 편집 설계)은 없앴습니다.
  #  - 후보가 리스트 규칙(파티 찾기·파티장 항목이 든 리스트는 전체가 같은 방식·매칭)에 어긋나는지는 여기서 보지 않습니다 - 적용 쪽
  #    Invoke-AcrCellEdit 가 저장 뒤 시작 게이트와 같은 Get-AbyssMatchingIssues 로 보고 로그에 경고 한 줄을 남깁니다(10-27 의 Scope 'blocked' ·
  #    Reason · FixedMatching 은 없앰).
  #  - 행 번호가 범위 밖이면 바꾸지 않습니다(Scope = 'none' - 호출부가 범위를 먼저 거릅니다).
  # 반환: 단일 해시테이블 @{ Items = [array]; DowngradeCount = N; Scope = 'row' | 'none' } (PS 5.1 배열 풀림 방지 - Scope 는 읽는 코드가 없는 정보 값)
  param($Items, [int]$RowIndex, [string]$Mode, [string]$Matching)
  $meList = @()
  foreach ($meItem in @($Items)) { if ($null -ne $meItem) { $meList += $meItem } }
  if (($RowIndex -lt 0) -or ($RowIndex -ge $meList.Count)) {
    return @{ Items = $meList; DowngradeCount = 0; Scope = 'none' }
  }
  $meOne = Convert-AcrItemsForGlobalSetting -Items @($meList[$RowIndex]) -Mode $Mode -Matching $Matching
  $meRowItem = @($meOne.Items)[0]
  $meOut = @()
  for ($meIndex = 0; $meIndex -lt $meList.Count; $meIndex++) {
    if ($meIndex -eq $RowIndex) { $meOut += $meRowItem } else { $meOut += $meList[$meIndex] }
  }
  return @{ Items = $meOut; DowngradeCount = [int]$meOne.DowngradeCount; Scope = 'row' }
}

function Set-CustomListRowTexts {
  # 던전 리스트 1행의 표시 텍스트를 항목 값으로 갱신합니다 - 표시 규칙의 단일 소스
  # ([추가]와 셀 편집이 공용. 읽기는 Get-CustomItemsFromList 가 이 문자열을 역해석하므로
  # 표기 변경 시 함께 수정):
  # 은동전 열 = 더블 루팅까지면 '20개', 소탕만이면 '10개', 미사용이면 '0개'.
  # 소진 시 열 = 은동전 미사용 '—' / 더블+멈춤 '—'(소진 분기 도달 불가) / 그 외 진행·멈춤.
  # 더블 불가 시 열 = 더블 루팅 아니면 '—' / noDoubleSweep 이면 '소탕만', 아니면 '멈춤'.
  param($Row, $Item)
  $rowCoin = [bool]$Item.coin
  $rowDouble = [bool]$Item.doubleLoot
  $rowExhaust = [bool]$Item.exhaustContinue
  $rowNoDouble = [bool]$Item.noDoubleSweep
  $Row.SubItems[2].Text = [string]$Item.difficulty
  $Row.SubItems[3].Text = [string]$Item.stage
  $Row.SubItems[4].Text = $(if ($rowCoin -and $rowDouble) { '20개' } elseif ($rowCoin) { '10개' } else { '0개' })
  $Row.SubItems[5].Text = $(if (-not $rowCoin) { '—' }
    elseif ($rowDouble -and -not $rowNoDouble) { '—' }
    elseif ($rowExhaust) { '진행' } else { '멈춤' })
  $Row.SubItems[6].Text = $(if (-not $rowDouble) { '—' }
    elseif ($rowNoDouble) { '소탕만' } else { '멈춤' })
}

function Add-CustomListRow {
  # 리스트뷰에 항목 1행 추가 (열: 체크빈칸 / # / 난이도 / 구역 / 은동전 판당 소모량 / 소진 시 / 더블 불가 시).
  # 표시 규칙은 Set-CustomListRowTexts 가 단일 소스입니다.
  param([string]$Difficulty, [string]$Stage, [bool]$Coin, [bool]$DoubleLoot,
    [bool]$ExhaustContinue, [bool]$NoDoubleSweep)
  $row = New-Object System.Windows.Forms.ListViewItem('')
  [void]$row.SubItems.Add([string]($lvCrList.Items.Count + 1))
  for ($fillIndex = 2; $fillIndex -le 6; $fillIndex++) { [void]$row.SubItems.Add('') }
  Set-CustomListRowTexts -Row $row -Item ([pscustomobject]@{
      difficulty = $Difficulty; stage = $Stage; coin = $Coin; doubleLoot = $DoubleLoot
      exhaustContinue = $ExhaustContinue; noDoubleSweep = $NoDoubleSweep
    })
  [void]$lvCrList.Items.Add($row)
}

function Update-CustomListNumbers {
  # 각 행의 # 열을 1부터 다시 매깁니다 (추가/삭제/이동 직후 호출. crLoading 가드로 이벤트 재발화 억제)
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    for ($rowIndex = 0; $rowIndex -lt $lvCrList.Items.Count; $rowIndex++) {
      $lvCrList.Items[$rowIndex].SubItems[1].Text = [string]($rowIndex + 1)
    }
  } finally { $script:crLoading = $prevLoading }
}

function Move-CustomListRow {
  # 선택한 1줄을 위(-1)/아래(+1)로 이동합니다
  param([int]$Delta)
  if ($lvCrList.SelectedItems.Count -eq 0) { return }
  $row = $lvCrList.SelectedItems[0]
  $fromIndex = $row.Index
  $toIndex = $fromIndex + $Delta
  if ($toIndex -lt 0 -or $toIndex -ge $lvCrList.Items.Count) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    $lvCrList.Items.RemoveAt($fromIndex)
    [void]$lvCrList.Items.Insert($toIndex, $row)
    Update-CustomListNumbers
    $row.Selected = $true
    $lvCrList.EnsureVisible($toIndex)
  } finally { $script:crLoading = $prevLoading }
  if ($script:uiReady) { Save-CustomRepeatToConfig }
}

function Get-CustomItemsFromList {
  # 리스트뷰 → 계약 형태 항목 배열(@{difficulty; stage; coin; doubleLoot; exhaustContinue; noDoubleSweep}).
  # 소진 시/더블 불가 시 열의 '—' 는 false 로 읽습니다 ([추가] 시 정규화와 일치 - 도달 불가/무의미 상태).
  # PS 5.1 배열 풀림 주의: 열거용이므로 return $items 그대로 두고 호출부에서 @()로 감쌉니다.
  $items = @()
  $crSourceRows = @($lvCrList.Items)
  if ($script:customViewShuffled) { $crSourceRows = @($crSourceRows | Sort-Object { $(if ($null -ne $_.Tag) { [int]$_.Tag } else { [int]$_.Index }) }) }
  foreach ($listRow in $crSourceRows) {
    $items += [pscustomobject]@{
      difficulty      = [string]$listRow.SubItems[2].Text
      stage           = [string]$listRow.SubItems[3].Text
      coin            = ($listRow.SubItems[4].Text -ne '0개')
      doubleLoot      = ($listRow.SubItems[4].Text -eq '20개')
      exhaustContinue = ($listRow.SubItems[5].Text -eq '진행')
      noDoubleSweep   = ($listRow.SubItems[6].Text -eq '소탕만')
    }
  }
  return $items
}

function Set-AbyssListRowTexts {
  # 어비스 리스트 1행의 표시 텍스트를 항목 값으로 갱신합니다 - 표시 규칙의 단일 소스
  # ([추가]와 셀 편집 공용. Get-AbyssCustomItemsFromList 가 역해석하므로 표기 변경 시 함께 수정)
  param($Row, $Item)
  $rowMode = $(if ([string]$Item.mode -eq 'party' -or [string]$Item.mode -eq '함께하기') { 'party' } else { 'solo' })
  $rowMatching = [string]$Item.matching
  $Row.SubItems[2].Text = $(if ($rowMode -eq 'party') { '함께하기' } else { '혼자하기' })
  $Row.SubItems[3].Text = [string]$Item.difficulty
  $Row.SubItems[4].Text = [string]$Item.dungeon
  $Row.SubItems[5].Text = $(if ($rowMode -eq 'party' -and -not [string]::IsNullOrWhiteSpace($rowMatching) -and $rowMatching -ne '없음') { $rowMatching } else { '—' })
}

function Add-AbyssCustomListRow {
  param([string]$Mode, [string]$Difficulty, [string]$Dungeon, [string]$Matching)
  $normalizedMode = $(if ($Mode -eq 'party' -or $Mode -eq '함께하기') { 'party' } else { 'solo' })
  $row = New-Object System.Windows.Forms.ListViewItem('')
  [void]$row.SubItems.Add([string]($lvAcrList.Items.Count + 1))
  for ($fillIndex = 2; $fillIndex -le 5; $fillIndex++) { [void]$row.SubItems.Add('') }
  Set-AbyssListRowTexts -Row $row -Item ([pscustomobject]@{
      kind = 'abyss'; mode = $normalizedMode; difficulty = $Difficulty; dungeon = $Dungeon
      matching = $(if ($normalizedMode -eq 'party') { $Matching } else { '없음' })
    })
  [void]$lvAcrList.Items.Add($row)
}

function Update-AbyssCustomListNumbers {
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    for ($rowIndex = 0; $rowIndex -lt $lvAcrList.Items.Count; $rowIndex++) {
      $lvAcrList.Items[$rowIndex].SubItems[1].Text = [string]($rowIndex + 1)
    }
  } finally { $script:crLoading = $prevLoading }
}

function Move-AbyssCustomListRow {
  param([int]$Delta)
  if ($lvAcrList.SelectedItems.Count -eq 0) { return }
  $row = $lvAcrList.SelectedItems[0]
  $fromIndex = $row.Index
  $toIndex = $fromIndex + $Delta
  if ($toIndex -lt 0 -or $toIndex -ge $lvAcrList.Items.Count) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    $lvAcrList.Items.RemoveAt($fromIndex)
    [void]$lvAcrList.Items.Insert($toIndex, $row)
    Update-AbyssCustomListNumbers
    $row.Selected = $true
    $lvAcrList.EnsureVisible($toIndex)
  } finally { $script:crLoading = $prevLoading }
  # 순서가 바뀌면 기준이 되는 첫 항목도 바뀔 수 있어 잠금을 다시 계산합니다
  Update-AbyssInputLock
  if ($script:uiReady) { Save-CustomRepeatToConfig }
}

function Get-AbyssCustomItemsFromList {
  $items = @()
  $acrSourceRows = @($lvAcrList.Items)
  if ($script:customViewShuffled) { $acrSourceRows = @($acrSourceRows | Sort-Object { $(if ($null -ne $_.Tag) { [int]$_.Tag } else { [int]$_.Index }) }) }
  foreach ($listRow in $acrSourceRows) {
    $mode = $(if ($listRow.SubItems[2].Text -eq '함께하기') { 'party' } else { 'solo' })
    $items += [pscustomobject]@{
      kind       = 'abyss'
      mode       = $mode
      difficulty = [string]$listRow.SubItems[3].Text
      dungeon    = [string]$listRow.SubItems[4].Text
      matching   = $(if ($mode -eq 'party') { [string]$listRow.SubItems[5].Text } else { '없음' })
    }
  }
  return $items
}

# ============================================================
#  심층던전 커스텀 반복 - 헬퍼 (2026-07-28, 경량안 합의로 던전 커스텀과 분리)
#  항목 계약은 던전과 동일한 6필드(difficulty/stage/coin/doubleLoot/exhaustContinue/
#  noDoubleSweep)를 쓰되 difficulty='어려움'/doubleLoot=false/noDoubleSweep=false 고정 -
#  토큰·지문·마커·워커 env 계약(Format-CustomItemToken)을 그대로 재사용하기 위함입니다.
# ============================================================
function Get-DeepStageInternal {
  # 표시용 'D1-1' → 내부 표기 '1-1'. 형식 밖 값은 '' (호출부가 추가/저장을 건너뜀)
  param([string]$Display)
  if ([string]$Display -match '^D([12]-[123])$') { return $Matches[1] }
  return ''
}

function Get-DeepStageDisplay {
  # 내부 표기 '1-1' → 표시용 'D1-1'. 형식 밖 값은 그대로 반환 (방어적 표시)
  param([string]$Stage)
  if ([string]$Stage -match '^[12]-[123]$') { return ('D' + $Stage) }
  return [string]$Stage
}

function Get-DeepCustomItemLabel {
  # 심층 항목 로그 표기: 'D1-1 (마족공물)' / 'D1-1'
  param($Item)
  $label = Get-DeepStageDisplay -Stage ([string]$Item.stage)
  if ([bool]$Item.coin) { $label += ' (마족공물)' }
  return $label
}

function Get-DeepTributeTotalPerLap {
  # 리스트 1바퀴에 필요한 마족공물 합계 (심층 커스텀은 어려움 고정 - 소탕 1개/미사용 0개)
  param($Items)
  $total = 0
  foreach ($totalItem in @($Items)) {
    if ($null -eq $totalItem) { continue }
    if ([bool]$totalItem.coin) { $total += 1 }
  }
  return $total
}

function Get-DeepCustomListCompact {
  # 심층 리스트 압축 표기 (워커 [설정] 스냅샷 한 줄 기록용).
  # 항목당 'D1-1(1,멈)' 형식: 괄호 안은 판당 공물 소모량(1/0)과 소진 대응(진/멈).
  param($Items)
  $parts = @()
  $seq = 0
  foreach ($compactItem in @($Items)) {
    if ($null -eq $compactItem) { continue }
    $seq++
    $suffix = if (-not [bool]$compactItem.coin) { '(0)' }
    elseif ([bool]$compactItem.exhaustContinue) { '(1,진)' } else { '(1,멈)' }
    $parts += ('{0}.{1}{2}' -f $seq, (Get-DeepStageDisplay -Stage ([string]$compactItem.stage)), $suffix)
  }
  return ($parts -join ' ')
}

function Set-DeepListRowTexts {
  # 심층 리스트 1행의 표시 텍스트 갱신 - 표시 규칙의 단일 소스
  # ([추가]와 셀 편집 공용. Get-DeepCustomItemsFromList 가 역해석하므로 표기 변경 시 함께 수정):
  # 구역 열 = 'D1-1' 표기. 마족공물 열 = 사용 '1개' / 미사용 '0개'.
  # 소진 시 열 = 공물 미사용 '—' / 그 외 진행·멈춤.
  param($Row, $Item)
  $rowCoin = [bool]$Item.coin
  $Row.SubItems[2].Text = Get-DeepStageDisplay -Stage ([string]$Item.stage)
  $Row.SubItems[3].Text = $(if ($rowCoin) { '1개' } else { '0개' })
  $Row.SubItems[4].Text = $(if (-not $rowCoin) { '—' }
    elseif ([bool]$Item.exhaustContinue) { '진행' } else { '멈춤' })
}

function Add-DeepCustomListRow {
  # 심층 리스트뷰에 항목 1행 추가 (열: 체크빈칸 / # / 구역 / 마족공물 / 소진 시)
  param([string]$Stage, [bool]$Coin, [bool]$ExhaustContinue)
  $row = New-Object System.Windows.Forms.ListViewItem('')
  [void]$row.SubItems.Add([string]($lvDcrList.Items.Count + 1))
  for ($fillIndex = 2; $fillIndex -le 4; $fillIndex++) { [void]$row.SubItems.Add('') }
  Set-DeepListRowTexts -Row $row -Item ([pscustomobject]@{
      difficulty = '어려움'; stage = $Stage; coin = $Coin; doubleLoot = $false
      exhaustContinue = $ExhaustContinue; noDoubleSweep = $false
    })
  [void]$lvDcrList.Items.Add($row)
}

function Update-DeepCustomListNumbers {
  # 각 행의 # 열을 1부터 다시 매깁니다 (추가/삭제/이동 직후 호출. crLoading 가드로 이벤트 재발화 억제)
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    for ($rowIndex = 0; $rowIndex -lt $lvDcrList.Items.Count; $rowIndex++) {
      $lvDcrList.Items[$rowIndex].SubItems[1].Text = [string]($rowIndex + 1)
    }
  } finally { $script:crLoading = $prevLoading }
}

function Move-DeepCustomListRow {
  # 선택한 1줄을 위(-1)/아래(+1)로 이동합니다
  param([int]$Delta)
  if ($lvDcrList.SelectedItems.Count -eq 0) { return }
  $row = $lvDcrList.SelectedItems[0]
  $fromIndex = $row.Index
  $toIndex = $fromIndex + $Delta
  if ($toIndex -lt 0 -or $toIndex -ge $lvDcrList.Items.Count) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    $lvDcrList.Items.RemoveAt($fromIndex)
    [void]$lvDcrList.Items.Insert($toIndex, $row)
    Update-DeepCustomListNumbers
    $row.Selected = $true
    $lvDcrList.EnsureVisible($toIndex)
  } finally { $script:crLoading = $prevLoading }
  if ($script:uiReady) { Save-DeepCustomRepeatToConfig }
}

function Get-DeepCustomItemsFromList {
  # 심층 리스트뷰 → 계약 형태 항목 배열 (던전과 동일 6필드 - 고정값 포함).
  # PS 5.1 배열 풀림 주의: 열거용이므로 return $items 그대로 두고 호출부에서 @()로 감쌉니다.
  $items = @()
  $dcrSourceRows = @($lvDcrList.Items)
  if ($script:customViewShuffled) { $dcrSourceRows = @($dcrSourceRows | Sort-Object { $(if ($null -ne $_.Tag) { [int]$_.Tag } else { [int]$_.Index }) }) }
  foreach ($listRow in $dcrSourceRows) {
    $items += [pscustomobject]@{
      difficulty      = '어려움'
      stage           = (Get-DeepStageInternal -Display ([string]$listRow.SubItems[2].Text))
      coin            = ($listRow.SubItems[3].Text -ne '0개')
      doubleLoot      = $false
      exhaustContinue = ($listRow.SubItems[4].Text -eq '진행')
      noDoubleSweep   = $false
    }
  }
  return $items
}

function Get-DcrCellEditPlan {
  # 심층 리스트 셀 편집 계획: 편집 가능하면 @{ Options; Current }, 아니면 $null (순수 - 진리표 대상).
  # 소진 시 열은 마족공물 사용 항목에서만 편집할 수 있습니다 ('—' 표기 상태는 편집 무의미).
  param([int]$ColumnIndex, $Item)
  switch ($ColumnIndex) {
    2 {
      return @{ Options = @('D1-1', 'D1-2', 'D1-3', 'D2-1', 'D2-2', 'D2-3')
                Current = (Get-DeepStageDisplay -Stage ([string]$Item.stage)) }
    }
    3 {
      $planCurrent = $(if ([bool]$Item.coin) { '1개' } else { '0개' })
      return @{ Options = @('0개', '1개'); Current = $planCurrent }
    }
    4 {
      if (-not [bool]$Item.coin) { return $null }
      $planCurrent = $(if ([bool]$Item.exhaustContinue) { '진행' } else { '멈춤' })
      return @{ Options = @('진행', '멈춤'); Current = $planCurrent }
    }
  }
  return $null
}

function Set-DcrItemCellValue {
  # 선택값을 심층 항목에 적용하고 [추가]와 동일한 정규화를 수행합니다 (coin=false → exhaust=false).
  # 고정 필드(difficulty/doubleLoot/noDoubleSweep)는 항상 고정값으로 되돌립니다 (순수 - 진리표 대상).
  param($Item, [int]$ColumnIndex, [string]$Value)
  $newStage = [string]$Item.stage
  $newCoin = [bool]$Item.coin
  $newExhaust = [bool]$Item.exhaustContinue
  switch ($ColumnIndex) {
    2 {
      $parsedStage = Get-DeepStageInternal -Display $Value
      if ($parsedStage) { $newStage = $parsedStage }
    }
    3 { $newCoin = ($Value -ne '0개') }
    4 { $newExhaust = ($Value -eq '진행') }
  }
  $newExhaust = ($newCoin -and $newExhaust)
  return [pscustomobject]@{
    difficulty = '어려움'; stage = $newStage; coin = $newCoin; doubleLoot = $false
    exhaustContinue = $newExhaust; noDoubleSweep = $false
  }
}

function Invoke-DcrCellEdit {
  # 심층 리스트 행 단위 셀 편집 적용: 정규화 → 행 텍스트 갱신 → 저장(실패 시 원복) →
  # 전환 규칙 경고 (던전 Invoke-CrCellEdit 와 동일 구조 - 심층 전용 저장/라벨만 다름)
  param([int]$RowIndex, [int]$ColumnIndex, [string]$Value)
  $editItems = @(Get-DeepCustomItemsFromList)
  if ($RowIndex -ge $editItems.Count) { return }
  $beforeItem = $editItems[$RowIndex]
  $afterItem = Set-DcrItemCellValue -Item $beforeItem -ColumnIndex $ColumnIndex -Value $Value
  if (([string]$beforeItem.stage -eq [string]$afterItem.stage) -and
      ([bool]$beforeItem.coin -eq [bool]$afterItem.coin) -and
      ([bool]$beforeItem.exhaustContinue -eq [bool]$afterItem.exhaustContinue)) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try { Set-DeepListRowTexts -Row $lvDcrList.Items[$RowIndex] -Item $afterItem } finally { $script:crLoading = $prevLoading }
  $script:lastCustomSaveOk = $true
  if ($script:uiReady) { Save-DeepCustomRepeatToConfig }
  if (-not $script:lastCustomSaveOk) {
    # 저장 실패: 화면과 config 이 어긋나지 않게 행을 원복하고 공물 합계도 되돌립니다
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { Set-DeepListRowTexts -Row $lvDcrList.Items[$RowIndex] -Item $beforeItem } finally { $script:crLoading = $prevLoading }
    Update-DeepTributeTotalLabel
    # 롤백이 끝난 실제 리스트 기준으로 혼합 잠금을 다시 계산합니다 (2026-07-31 점검)
    Update-CustomRepeatMixLock -Items @(Get-DeepCustomItemsFromList) `
      -RbInfinite $rbDcrInfinite -RbCount $rbDcrCount -NumLaps $numDcrLaps -StateKey 'dcr'
    Update-CustomRandomMixGate -Toggle $chkDcrRandom -Items @(Get-DeepCustomItemsFromList) -SectionName 'deepCustomRepeat'
    Add-GuiLog '[경고] 셀 수정 저장에 실패해 항목을 되돌렸습니다.'
    return
  }
  Add-GuiLog ('[안내] 심층 항목 {0} 수정: {1} → {2}' -f ($RowIndex + 1),
    (Get-DeepCustomItemLabel -Item $beforeItem), (Get-DeepCustomItemLabel -Item $afterItem))
  $editRepeat = $(if ($rbDcrCount.Checked) { 'count' } else { 'infinite' })
  $editIssues = @(Get-CustomTransitionIssues -Items @(Get-DeepCustomItemsFromList) `
      -ListRepeat $editRepeat -ListRepeatCount ([int]$numDcrLaps.Value))
  foreach ($editIssue in $editIssues) {
    $editWrapTag = $(if ([bool]$editIssue.Wrap) { ' [바퀴 순환: 마지막 → 첫 항목]' } else { '' })
    Add-GuiLog ('[경고] {0} → {1}{2}: {3} - 이대로는 시작할 수 없습니다 (순서 조정 또는 항목 수정으로 해소해 주세요).' -f `
        $editIssue.From, $editIssue.To, $editWrapTag, $editIssue.Reason)
  }
}

function Invoke-LcrCellEdit {
  # 생활 리스트 행 단위 셀 편집 적용 (Invoke-DcrCellEdit 와 같은 골격 - 생활 전용 저장/라벨만 다름).
  # 롤백에서 부르면 안 되는 것: Update-CustomRepeatMixLock('lcr' 키가 $script:crMixLockState 에
  # 없어 $null 참조 예외) / Update-CustomRandomMixGate(생활에 없는 stage 의존 + 진행 기록·마커를
  # 비가역으로 지울 수 있음). 생활이 되돌릴 것은 행 텍스트와 합계 라벨 둘뿐입니다.
  param([int]$RowIndex, [int]$ColumnIndex, [string]$Value)
  $editItems = @(Get-LifeCustomItemsFromList)
  if ($RowIndex -ge $editItems.Count) { return }
  $beforeItem = $editItems[$RowIndex]
  $afterItem = Set-LcrItemCellValue -Item $beforeItem -ColumnIndex $ColumnIndex -Value $Value
  # 비교는 **정규화가 끝난 after 기준**입니다: 스킬만 바꿔도 대상이 함께 폴백되므로
  # '내가 고른 열'만 비교하면 오판합니다. 같은 스킬을 다시 고르면 3필드가 전부 같아
  # 여기서 조용히 끝납니다 (불필요한 저장·로그 없음 - 기존 3리스트와 같은 계약)
  if (([string]$beforeItem.skill -eq [string]$afterItem.skill) -and
      ([string]$beforeItem.target -eq [string]$afterItem.target) -and
      ([int]$beforeItem.count -eq [int]$afterItem.count)) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try { Set-LifeListRowTexts -Row $lvLcrList.Items[$RowIndex] -Item $afterItem } finally { $script:crLoading = $prevLoading }
  $script:lastCustomSaveOk = $true
  if ($script:uiReady) { Save-LifeCustomRepeatToConfig }
  if (-not $script:lastCustomSaveOk) {
    # 저장 실패: 화면과 config 이 어긋나지 않게 행을 원복하고 합계 라벨도 되돌립니다
    # (저장 함수 말미의 라벨 갱신이 try/catch 밖이라 실패해도 이미 새 값으로 바뀌어 있음).
    # 순서는 반드시 행 복원 → 라벨 (라벨이 리스트뷰를 다시 읽으므로 역순이면 무의미)
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { Set-LifeListRowTexts -Row $lvLcrList.Items[$RowIndex] -Item $beforeItem } finally { $script:crLoading = $prevLoading }
    Update-LifeCustomTotalLabel
    Add-GuiLog '[경고] 셀 수정 저장에 실패해 항목을 되돌렸습니다.'
    return
  }
  Add-GuiLog ('[안내] 생활 항목 {0} 수정: {1} → {2}' -f ($RowIndex + 1),
    (Get-LifeCustomItemLabel -Item $beforeItem), (Get-LifeCustomItemLabel -Item $afterItem))
}

function Update-DeepTributeTotalLabel {
  # 심층 하단 줄의 마족공물 예산 라벨 갱신 (리스트 편집·리스트 반복 설정 변경·복원 시 호출)
  $totalItems = @(Get-DeepCustomItemsFromList)
  $perLap = Get-DeepTributeTotalPerLap -Items $totalItems
  if ($rbDcrCount.Checked) {
    $lblDcrTributeTotal.Text = ('바퀴당 {0:N0} · 총 {1:N0}개' -f $perLap, ($perLap * [int]$numDcrLaps.Value))
  } else {
    $lblDcrTributeTotal.Text = ('바퀴당 마족공물 {0:N0}개' -f $perLap)
  }
}

function Set-DeepCustomRepeatOnConfig {
  # deepCustomRepeat 섹션을 현재 UI 상태로 갱신합니다 (Save-Config 는 호출부 몫).
  # progress 는 절대 건드리지 않고 그대로 옮겨 담습니다 (진행 기록 비파괴 원칙).
  # 진행 세대도 같은 원칙 (Set-CustomRepeatOnConfig 와 같은 이유 - 구현 명세 ① 5절 A1)
  param($Config)
  $prevProgress = $null
  if ($Config.PSObject.Properties['deepCustomRepeat'] -and $Config.deepCustomRepeat -and
      $Config.deepCustomRepeat.PSObject.Properties['progress']) {
    $prevProgress = $Config.deepCustomRepeat.progress
  }
  $prevGeneration = 0
  if ($Config.PSObject.Properties['deepCustomRepeat'] -and $Config.deepCustomRepeat -and
      $Config.deepCustomRepeat.PSObject.Properties['progressGeneration']) {
    try { $prevGeneration = [int]$Config.deepCustomRepeat.progressGeneration } catch { $prevGeneration = 0 }
  }
  $node = [pscustomobject]@{
    '_설명'         = "'심층던전 커스텀 반복' 모드 설정입니다. items 리스트를 위에서부터 순서대로 1판씩 실행합니다. progress 는 이어가기용 진행 기록이므로 직접 수정하지 마세요."
    '_items'        = "각 항목: difficulty(항상 '어려움')/stage/coin(마족공물 사용)/doubleLoot(항상 false) + exhaustContinue(공물 소진 시 true=미사용으로 진행, false=멈춤) / noDoubleSweep(항상 false). 던전 커스텀과 같은 항목 계약을 사용합니다"
    items           = [array]@(Get-DeepCustomItemsFromList)
    randomOrder     = [bool]$chkDcrRandom.Checked
    listRepeat      = $(if ($rbDcrCount.Checked) { 'count' } else { 'infinite' })
    listRepeatCount = [int]$numDcrLaps.Value
    progress        = $prevProgress
    '_progressGeneration' = '진행 초기화 세대 번호입니다. 진행 기록이 처음부터로 돌아갈 때(진행 초기화·랜덤 켬/끔·리스트 변경·업데이트 등)와 시작할 때 랜덤 순서 기록이 없거나 손상돼 새로 섞을 때 자동으로 1씩 오르며(바퀴가 넘어가며 새로 섞을 때는 그대로), 완료 기록이 지금 진행의 것인지 가리는 데 씁니다. 직접 수정하지 마세요.'
    progressGeneration = $prevGeneration
  }
  if ($Config.PSObject.Properties['deepCustomRepeat']) { $Config.deepCustomRepeat = $node }
  else { $Config | Add-Member -NotePropertyName 'deepCustomRepeat' -NotePropertyValue $node }
}

function Save-DeepCustomRepeatToConfig {
  # 심층 커스텀 즉시 저장 경로 (던전/어비스 공용 Save-CustomRepeatToConfig 와 분리 -
  # 경량안 합의: 기존 저장 경로 무접촉. 실패 신호는 같은 부채널을 사용합니다)
  # 혼합 리스트면 저장 전에 반복을 '횟수 1바퀴'로 강제해 그 값이 저장되게 합니다
  Update-CustomRepeatMixLock -Items @(Get-DeepCustomItemsFromList) `
    -RbInfinite $rbDcrInfinite -RbCount $rbDcrCount -NumLaps $numDcrLaps -StateKey 'dcr'
  Update-CustomRandomMixGate -Toggle $chkDcrRandom -Items @(Get-DeepCustomItemsFromList) -SectionName 'deepCustomRepeat'
  $script:lastCustomSaveOk = $false
  $cfg = Read-Config
  if (-not $cfg) {
    Add-GuiLog '[경고] config.json 을 읽지 못해 심층 커스텀 반복 설정을 저장하지 못했습니다 - 화면 목록과 저장된 설정이 다를 수 있습니다. 목록을 한 번 더 변경하면 다시 저장을 시도합니다.'
    return
  }
  Set-DeepCustomRepeatOnConfig -Config $cfg
  try {
    Save-Config $cfg
    $script:lastCustomSaveOk = $true
  }
  catch {
    # 셀 편집 외 경로(추가/삭제/이동 등)는 롤백이 없어 화면과 저장 파일이 어긋난 채 남을 수
    # 있습니다 - 어긋남과 복구 방법을 문구로 명시 (2026-08-01 전수 점검. 다음 저장 성공 시 해소)
    Add-GuiLog "[경고] 심층 커스텀 반복 설정 저장 실패: $($_.Exception.Message) - 화면 목록과 저장된 설정이 다를 수 있습니다. 목록을 한 번 더 변경하면 다시 저장을 시도합니다."
  }
  Update-DeepTributeTotalLabel
}

# ============================================================
#  생활(채집) 커스텀 반복 - 데이터 계층 (v2.0.0 - 2026-08-08)
#  던전/어비스/심층과 다른 점 하나: **항목마다 반복 횟수**를 가집니다.
#  진행 기록(lap/index)은 공용 계약 그대로 '실행 단위 1칸 = index 1칸'이므로,
#  count 를 컨텍스트 계산 시점에 펼쳐서(Expand-LifeCustomItems) 그 배열 위에서 셉니다.
#  등록 목록(items)은 펼치지 않고 그대로 저장 - 지문/랜덤 순열은 등록 단위입니다.
# ============================================================
function Get-LifeSkillNameById {
  # 스킬 Id → 표시명 ('daily' → '일상 채집'). 못 찾으면 Id 를 그대로 돌려줍니다
  # (config 를 직접 편집해 모르는 Id 가 들어와도 로그가 비지 않게)
  param([string]$Id)
  foreach ($skillDef in @($script:lifeSkills)) {
    if ([string]$skillDef.Id -eq $Id) { return [string]$skillDef.Name }
  }
  return $Id
}

function Get-LifeSkillIdByName {
  # 표시명 → 스킬 Id (리스트뷰는 표시명을 담으므로 역해석에 필요). 못 찾으면 빈 문자열
  param([string]$Name)
  foreach ($skillDef in @($script:lifeSkills)) {
    if ([string]$skillDef.Name -eq $Name) { return [string]$skillDef.Id }
  }
  return ''
}

function Get-LifeCustomItemLabel {
  # 로그·팝업용 항목 표기: '일상 채집 - 사과 나무 3회' (1회면 횟수 생략)
  param($Item)
  $label = ('{0} - {1}' -f (Get-LifeSkillNameById -Id ([string]$Item.skill)), [string]$Item.target)
  $labelCount = 1
  try { $labelCount = [int]$Item.count } catch { $labelCount = 1 }
  if ($labelCount -gt 1) { $label += (' {0}회' -f $labelCount) }
  return $label
}

function Expand-LifeCustomItems {
  # 등록 항목(항목마다 count 회) → 실행 단위 배열. 한 항목의 count 사이클을 모두 끝내야
  # 다음 항목으로 넘어가는 계약이라 같은 항목을 count 개 연속으로 놓습니다.
  # 각 원소에 rep(몇 번째인지) / repTotal / sourceIndex(등록 순번)를 함께 실어
  # 로그의 '(2/3회)' 표기와 리스트 하이라이트가 원본 항목을 찾을 수 있게 합니다.
  # 열거용이라 return $expanded + 호출부 @() 규약 (PS 5.1 배열 풀림).
  param($Items)
  $expanded = @()
  $sourceIndex = 0
  foreach ($srcItem in @($Items)) {
    if ($null -eq $srcItem) { continue }
    $repTotal = 1
    try { $repTotal = [int]$srcItem.count } catch { $repTotal = 1 }
    if ($repTotal -lt 1) { $repTotal = 1 }
    if ($repTotal -gt 99) { $repTotal = 99 }
    for ($rep = 1; $rep -le $repTotal; $rep++) {
      $expanded += [pscustomobject]@{
        kind        = 'life'
        skill       = [string]$srcItem.skill
        target      = [string]$srcItem.target
        count       = $repTotal
        rep         = $rep
        repTotal    = $repTotal
        sourceIndex = $sourceIndex
      }
    }
    $sourceIndex++
  }
  return $expanded
}

function Get-LifeCustomPositionText {
  # 진행 위치 표기: '2바퀴째 3/7번 (일상 채집 - 사과 나무 2/3회)'.
  # 앞부분은 공용 표기(실행 단위 기준)를 그대로 쓰고, 뒤에 '이 항목의 몇 번째 사이클'인지를
  # 덧붙입니다 - 실행 단위로만 세면 리스트의 어느 줄인지 알 수 없기 때문입니다.
  param([int]$Lap, [int]$Index, [int]$Total, $Item)
  $text = Get-CustomPositionText -Lap $Lap -Index $Index -Total $Total
  if ($null -eq $Item) { return $text }
  $repNow = 1; $repAll = 1
  try { $repNow = [int]$Item.rep } catch { $repNow = 1 }
  try { $repAll = [int]$Item.repTotal } catch { $repAll = 1 }
  if ($repAll -lt 1) { $repAll = 1 }
  return ('{0} ({1} - {2} {3}/{4}회)' -f $text,
    (Get-LifeSkillNameById -Id ([string]$Item.skill)), [string]$Item.target, $repNow, $repAll)
}

function Get-LifeCustomListCompact {
  # 생활 리스트 압축 표기 (워커 [설정] 스냅샷 한 줄 기록용).
  # 항목당 '1.일상 채집/사과 나무x3' 형식
  param($Items)
  $parts = @()
  $seq = 0
  foreach ($compactItem in @($Items)) {
    if ($null -eq $compactItem) { continue }
    $seq++
    $compactCount = 1
    try { $compactCount = [int]$compactItem.count } catch { $compactCount = 1 }
    $parts += ('{0}.{1}/{2}x{3}' -f $seq, (Get-LifeSkillNameById -Id ([string]$compactItem.skill)),
      [string]$compactItem.target, $compactCount)
  }
  return ($parts -join ' ')
}

function Set-LifeListRowTexts {
  # 생활 리스트 1행의 표시 텍스트 갱신 - 표시 규칙의 단일 소스
  # (열: 체크빈칸 / # / 스킬 / 대상 / 횟수. Get-LifeCustomItemsFromList 가 역해석하므로
  #  표기를 바꾸면 그쪽도 함께 고쳐야 합니다)
  param($Row, $Item)
  $rowCount = 1
  try { $rowCount = [int]$Item.count } catch { $rowCount = 1 }
  if ($rowCount -lt 1) { $rowCount = 1 }
  $Row.SubItems[2].Text = Get-LifeSkillNameById -Id ([string]$Item.skill)
  $Row.SubItems[3].Text = [string]$Item.target
  $Row.SubItems[4].Text = ('{0}회' -f $rowCount)
}

function Add-LifeCustomListRow {
  # 생활 리스트뷰에 항목 1행 추가
  param([string]$Skill, [string]$Target, [int]$Count)
  $row = New-Object System.Windows.Forms.ListViewItem('')
  [void]$row.SubItems.Add([string]($lvLcrList.Items.Count + 1))
  for ($fillIndex = 2; $fillIndex -le 4; $fillIndex++) { [void]$row.SubItems.Add('') }
  Set-LifeListRowTexts -Row $row -Item ([pscustomobject]@{
      kind = 'life'; skill = $Skill; target = $Target; count = $Count
    })
  [void]$lvLcrList.Items.Add($row)
}

function Update-LifeCustomListNumbers {
  # 각 행의 # 열을 1부터 다시 매깁니다 (추가/삭제/이동 직후. crLoading 가드로 이벤트 재발화 억제)
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    for ($rowIndex = 0; $rowIndex -lt $lvLcrList.Items.Count; $rowIndex++) {
      $lvLcrList.Items[$rowIndex].SubItems[1].Text = [string]($rowIndex + 1)
    }
  } finally { $script:crLoading = $prevLoading }
}

function Move-LifeCustomListRow {
  # 선택한 1줄을 위(-1)/아래(+1)로 이동합니다
  param([int]$Delta)
  if ($lvLcrList.SelectedItems.Count -eq 0) { return }
  $row = $lvLcrList.SelectedItems[0]
  $fromIndex = $row.Index
  $toIndex = $fromIndex + $Delta
  if ($toIndex -lt 0 -or $toIndex -ge $lvLcrList.Items.Count) { return }
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  try {
    $lvLcrList.Items.RemoveAt($fromIndex)
    [void]$lvLcrList.Items.Insert($toIndex, $row)
    Update-LifeCustomListNumbers
    $row.Selected = $true
    $lvLcrList.EnsureVisible($toIndex)
  } finally { $script:crLoading = $prevLoading }
  if ($script:uiReady) { Save-LifeCustomRepeatToConfig }
}

function Get-LifeCustomItemsFromList {
  # 생활 리스트뷰 → 계약 형태 항목 배열 (skill 은 Id 로 되돌립니다).
  # PS 5.1 배열 풀림 주의: 열거용이므로 return $items 그대로 두고 호출부에서 @()로 감쌉니다.
  $items = @()
  $lcrSourceRows = @($lvLcrList.Items)
  if ($script:customViewShuffled) { $lcrSourceRows = @($lcrSourceRows | Sort-Object { $(if ($null -ne $_.Tag) { [int]$_.Tag } else { [int]$_.Index }) }) }
  foreach ($listRow in $lcrSourceRows) {
    $rowCount = 1
    try { $rowCount = [int](([string]$listRow.SubItems[4].Text) -replace '[^\d]', '') } catch { $rowCount = 1 }
    if ($rowCount -lt 1) { $rowCount = 1 }
    if ($rowCount -gt 99) { $rowCount = 99 }
    $items += [pscustomobject]@{
      kind   = 'life'
      skill  = (Get-LifeSkillIdByName -Name ([string]$listRow.SubItems[2].Text))
      target = [string]$listRow.SubItems[3].Text
      count  = $rowCount
    }
  }
  return $items
}

function Get-LifeCustomCycleTotal {
  # 리스트 1바퀴에 실제로 도는 사이클 수 (항목 count 합계) - 하단 줄 안내 라벨용
  param($Items)
  $total = 0
  foreach ($totalItem in @($Items)) {
    if ($null -eq $totalItem) { continue }
    $itemCount = 1
    try { $itemCount = [int]$totalItem.count } catch { $itemCount = 1 }
    if ($itemCount -lt 1) { $itemCount = 1 }
    if ($itemCount -gt 99) { $itemCount = 99 }
    $total += $itemCount
  }
  return $total
}

function Set-LifeCustomRepeatOnConfig {
  # lifeCustomRepeat 섹션을 현재 UI 상태로 갱신합니다 (Save-Config 는 호출부 몫).
  # progress 는 절대 건드리지 않고 그대로 옮겨 담습니다 (진행 기록 비파괴 원칙).
  param($Config)
  $prevProgress = $null
  if ($Config.PSObject.Properties['lifeCustomRepeat'] -and $Config.lifeCustomRepeat -and
      $Config.lifeCustomRepeat.PSObject.Properties['progress']) {
    $prevProgress = $Config.lifeCustomRepeat.progress
  }
  $node = [pscustomobject]@{
    '_설명'         = "'생활(채집) 커스텀 반복' 모드 설정입니다. items 리스트를 위에서부터 순서대로 실행하며, 한 항목의 count 사이클을 모두 끝낸 뒤 다음 항목으로 넘어갑니다. progress 는 이어가기용 진행 기록이므로 직접 수정하지 마세요."
    '_items'        = "각 항목: skill(채집 스킬 Id - daily/wood/mining/herb/wool/harvest/hoe/insect/fishing) / target(채집 대상 이름, 게임 표기 그대로) / count(반복 횟수 1~99)"
    items           = [array]@(Get-LifeCustomItemsFromList)
    randomOrder     = [bool]$chkLcrRandom.Checked
    listRepeat      = $(if ($rbLcrCount.Checked) { 'count' } else { 'infinite' })
    listRepeatCount = [int]$numLcrLaps.Value
    progress        = $prevProgress
  }
  if ($Config.PSObject.Properties['lifeCustomRepeat']) { $Config.lifeCustomRepeat = $node }
  else { $Config | Add-Member -NotePropertyName 'lifeCustomRepeat' -NotePropertyValue $node }
}

function Save-LifeCustomRepeatToConfig {
  # 생활 커스텀 즉시 저장 경로 (던전/어비스/심층 저장 경로 무접촉 - 실패 신호는 같은 부채널).
  # 던전의 '층 혼합 → 1바퀴 강제' 잠금은 적용하지 않습니다: 생활은 사이클마다 C키부터
  # 새로 시작해 스킬을 섞어도 기술적 제약이 없습니다 (시안 확정)
  $script:lastCustomSaveOk = $false
  $cfg = Read-Config
  if (-not $cfg) {
    Add-GuiLog '[경고] config.json 을 읽지 못해 생활 커스텀 반복 설정을 저장하지 못했습니다 - 화면 목록과 저장된 설정이 다를 수 있습니다. 목록을 한 번 더 변경하면 다시 저장을 시도합니다.'
    return
  }
  Set-LifeCustomRepeatOnConfig -Config $cfg
  try {
    Save-Config $cfg
    $script:lastCustomSaveOk = $true
  }
  catch {
    Add-GuiLog "[경고] 생활 커스텀 반복 설정 저장 실패: $($_.Exception.Message) - 화면 목록과 저장된 설정이 다를 수 있습니다. 목록을 한 번 더 변경하면 다시 저장을 시도합니다."
  }
  Update-LifeCustomTotalLabel
}

function Update-LifeCustomTotalLabel {
  # 하단 줄의 사이클 수 라벨 갱신 (리스트 편집·반복 설정 변경·복원 시 호출).
  # 횟수 모드에서는 **총합만** 씁니다 (2026-08-08 사용자 지적): 바퀴 수는 바로 왼쪽
  # 입력칸에 보이므로 '바퀴당 N · 총 M' 은 중복인데다, 라벨 폭 119px 를 넘겨(127px)
  # 두 줄로 깨졌습니다. 무한 모드는 총합이 없으므로 '바퀴당' 표기가 정보 그 자체라 유지합니다.
  # 단위는 '사이클'이 아니라 **'회'** - 오른쪽 [횟수] 열('3회')과 위쪽 [반복 횟수 N 회]
  # 입력이 이미 '회'를 쓰고 있어 한 화면에서 같은 것을 두 이름으로 부르지 않게 합니다
  # (2026-08-08 사용자 지적).
  $totalItems = @(Get-LifeCustomItemsFromList)
  $perLap = Get-LifeCustomCycleTotal -Items $totalItems
  if ($rbLcrCount.Checked) {
    $lblLcrCycleTotal.Text = ('총 {0:N0}회' -f ($perLap * [int]$numLcrLaps.Value))
  } else {
    $lblLcrCycleTotal.Text = ('바퀴당 {0:N0}회' -f $perLap)
  }
}

# ============================================================
#  생활(채집) 커스텀 반복 - 셀 편집 (2026-08-08)
#  아래 두 함수는 **순수 함수(진리표 대상)** 입니다. 컨트롤($lvLcrList/$numLcrCount 등)을
#  한 번이라도 참조하면 tests/source_test_helpers.ps1 의 AST 추출 단독 실행이 불가능해져
#  진리표 자체를 못 돌립니다. 참조 허용은 $script:lifeSkills / $script:lifeSupportedSkillIds
#  와 Get-LifeSkillNameById / Get-LifeSkillIdByName 뿐입니다.
# ============================================================
function Get-LifeSkillTargets {
  # 스킬 Id → 그 스킬의 대상 배열. 모르는 Id 면 빈 배열.
  # 열거용이라 return $targets + 호출부 @() 규약 (PS 5.1 배열 풀림)
  param([string]$SkillId)
  $targets = @()
  foreach ($skillDef in @($script:lifeSkills)) {
    if ([string]$skillDef.Id -eq $SkillId) { $targets = @($skillDef.Targets); break }
  }
  return $targets
}

function Get-LcrCellEditPlan {
  # 생활 리스트 셀 편집 계획: 편집 가능하면 @{ Options; Current }, 아니면 $null (순수 - 진리표 대상).
  # 어비스 계획의 Scope 키(정보 값 - 2026-10-27 부터 어비스도 전 열 'row')는 쓰지 않습니다 - 생활은 스킬 혼합이 자유라
  # 전 열이 행 단위입니다 (Save-LifeCustomRepeatToConfig 주석의 계약).
  # 현재값이 옵션에 없으면 **목록 끝에** 덧붙입니다: 콤보가 DropDownList 라 현재값이 목록에
  # 없으면 선택이 비어 사용자가 지금 값을 못 봅니다. 끝에 붙이는 이유는 낚시 같은 미지원
  # 값이 목록 첫 줄에 와서 '고르라는 것'처럼 보이지 않게 하기 위함입니다.
  param([int]$ColumnIndex, $Item)
  switch ($ColumnIndex) {
    2 {
      # 스킬: **지원 8종만** 옵션에 넣습니다. [추가] 버튼과 시작 게이트가 막는 낚시를
      # 셀 편집이 우회하는 뒷문이 되지 않게 (미지원 스킬은 새로 들어올 수 없음).
      # 옵션은 Id 가 아니라 표시명이어야 합니다 - 리스트 셀에 들어가는 값이 표시명이고
      # Get-LifeCustomItemsFromList 가 그 문자열을 Id 로 역해석하기 때문입니다.
      $skillOptions = @()
      foreach ($supportedId in @($script:lifeSupportedSkillIds)) {
        $skillOptions += (Get-LifeSkillNameById -Id ([string]$supportedId))
      }
      $skillCurrent = Get-LifeSkillNameById -Id ([string]$Item.skill)
      if ((-not [string]::IsNullOrWhiteSpace($skillCurrent)) -and ($skillOptions -notcontains $skillCurrent)) {
        $skillOptions += $skillCurrent
      }
      return @{ Options = @($skillOptions); Current = [string]$skillCurrent }
    }
    3 {
      # 대상: 그 행의 스킬이 가진 목록만 (어비스 난이도 열이 항목의 mode 를 보고 옵션을
      # 바꾸는 것과 같은 '행 상태의 함수'). 모르는 스킬 Id 면 고를 대상 자체가 없어 편집 불가
      $targetOptions = @(Get-LifeSkillTargets -SkillId ([string]$Item.skill))
      if ($targetOptions.Count -eq 0) { return $null }
      $targetCurrent = [string]$Item.target
      if ((-not [string]::IsNullOrWhiteSpace($targetCurrent)) -and ($targetOptions -notcontains $targetCurrent)) {
        $targetOptions += $targetCurrent
      }
      return @{ Options = @($targetOptions); Current = $targetCurrent }
    }
    4 {
      # 횟수: 1~99 (config·펼침 함수와 같은 범위). 현재값도 같은 범위로 클램프해
      # 손편집된 0/300 같은 값에서도 선택이 비지 않게 합니다
      $countOptions = @()
      foreach ($countValue in 1..99) { $countOptions += ('{0}회' -f $countValue) }
      $countNow = 1
      try { $countNow = [int]$Item.count } catch { $countNow = 1 }
      if ($countNow -lt 1) { $countNow = 1 }
      if ($countNow -gt 99) { $countNow = 99 }
      return @{ Options = @($countOptions); Current = ('{0}회' -f $countNow) }
    }
  }
  return $null
}

function Set-LcrItemCellValue {
  # 선택값을 생활 항목에 적용하고 [추가]와 같은 조합 정규화를 수행합니다 (순수 - 진리표 대상).
  # 입력 $Item 은 변형하지 않고 새 객체를 돌려줍니다.
  param($Item, [int]$ColumnIndex, [string]$Value)
  $newSkill = [string]$Item.skill
  $newTarget = [string]$Item.target
  $newCount = 1
  try { $newCount = [int]$Item.count } catch { $newCount = 1 }
  switch ($ColumnIndex) {
    2 {
      # 모르는 표시명이면 이전 스킬을 유지합니다 - skill 이 빈 값으로 저장되면 워커가
      # 스킬 창에서 아무것도 찾지 못합니다 (심층 Set-DcrItemCellValue 의 stage 방어와 같은 결)
      $parsedSkillId = Get-LifeSkillIdByName -Name $Value
      if ($parsedSkillId) { $newSkill = $parsedSkillId }
    }
    3 { $newTarget = $Value }
    4 {
      # 숫자가 하나도 없으면(형식 오류) 이전 값을 유지하고, 숫자가 있으면 그 값을 쓴 뒤
      # 아래에서 1~99 로 클램프합니다 - '0회'와 '300회'가 같은 규칙을 따르게
      $parsedText = ($Value -replace '[^\d]', '')
      if ($parsedText) { try { $newCount = [int]$parsedText } catch { } }
    }
  }
  if ($newCount -lt 1) { $newCount = 1 }
  if ($newCount -gt 99) { $newCount = 99 }
  # 조합 무결성 재확정 (어느 열을 고쳤든 매번): 스킬과 대상은 종속 관계라 스킬을 바꾸면
  # 이전 대상이 새 스킬에 없을 수 있고, 그대로 두면 워커가 대상 행을 못 찾아 반드시 멈춥니다.
  # 판정은 '스킬이 바뀌었는가'가 아니라 **'지금 대상이 새 스킬에 있는가'** 입니다 - 같은 스킬을
  # 다시 골랐을 때 대상이 보존돼야 '변경 없음' 조기 반환이 성립합니다(조용한 재저장 방지).
  # 슬라이더도 같은 규칙을 씁니다(스킬 변경 시 대상은 첫 항목으로 폴백 - 설계 합의).
  $newTargets = @(Get-LifeSkillTargets -SkillId $newSkill)
  if ($newTargets.Count -gt 0 -and ($newTargets -notcontains $newTarget)) {
    $newTarget = [string]$newTargets[0]
  }
  return [pscustomobject]@{
    kind   = 'life'
    skill  = $newSkill
    target = $newTarget
    count  = $newCount
  }
}

function Get-AbyssListLock {
  # 어비스 커스텀 리스트의 '방식·매칭 고정값'을 첫 항목에서 뽑습니다 (2026-07-22 사용자 확정: 리스트 전체가 같은 방식+매칭 - 항목마다
  # 다르면 파티 상태가 항목 간에 꼬임). 2026-10-26 사용자 결정으로 좁힘: 혼자하기와 함께하기·우연한 만남(던전이 끝나면 풀리는 임시 파티)은
  # 한 리스트에 섞을 수 있고, 파티 찾기·파티장 항목이 하나라도 있으면 지금처럼 리스트 전체가 같은 방식+매칭입니다(파티가 있으면
  # 혼자하기를 할 수 없음). Fixed = 그 '전체 고정' 리스트인지 - 함께하기인데 매칭이 우연한 만남이 아닌 항목(파티 찾기·파티장·직접 편집된
  # 모르는 값)이 하나라도 있으면 참. 섞인 리스트의 입장 방식 전환은 워커 보상 결정이 '나가기' 로 필드에 나가 받습니다(던전 안 선택 화면에서는
  # 혼자하기 ↔ 함께하기 탭이 바뀌지 않음 - 2026-10-26 실기 관측, 구현 명세 ⑤b6).
  # 반환: 리스트가 비었으면 $null, 아니면 단일 해시테이블 @{ Mode; Matching; Fixed }
  #       (Mode = 'solo'/'party', Matching = 혼자하기면 '없음', 함께하기면 GUI 표기 문구 - 둘 다 첫 항목 값, Fixed 가 거짓이면 잠금값이 아님).
  # 단일 객체 반환이라 PS 5.1 배열 풀림과 무관합니다 - 호출부는 $null 검사만 하면 됩니다.
  param($Items)
  $alList = @()
  foreach ($alItem in @($Items)) { if ($null -ne $alItem) { $alList += $alItem } }
  if ($alList.Count -lt 1) { return $null }
  $alFirst = $alList[0]
  $alMode = $(if ([string]$alFirst.mode -eq 'party' -or [string]$alFirst.mode -eq '함께하기') { 'party' } else { 'solo' })
  $alMatching = '없음'
  if ($alMode -eq 'party') {
    # config 를 직접 편집해 '파티찾기'(공백 없음)처럼 적혀 있어도 같은 값으로 보도록 공백을 지워 비교하고,
    # 라디오에 되돌려 맞출 수 있게 GUI 표기 문구로 정규화합니다.
    $alKey = ([string]$alFirst.matching) -replace '\s', ''
    switch ($alKey) {
      '파티찾기'     { $alMatching = '파티 찾기' }
      '파티장'       { $alMatching = '파티장' }
      default        { $alMatching = '우연한 만남' }
    }
  }
  $alFixed = $false
  foreach ($alEach in $alList) {
    $alEachParty = ([string]$alEach.mode -eq 'party' -or [string]$alEach.mode -eq '함께하기')
    if ($alEachParty -and ((([string]$alEach.matching) -replace '\s', '') -ne '우연한만남')) { $alFixed = $true; break }
  }
  return @{ Mode = $alMode; Matching = $alMatching; Fixed = $alFixed }
}

function Get-AbyssFixedItemNumbers {
  # 어비스 커스텀 리스트를 '전체 고정'으로 만드는 항목(Get-AbyssListLock 의 Fixed 와 같은 판정 - 함께하기인데 매칭(공백 무시)이
  # 우연한 만남이 아닌 항목)의 번호(1부터, null 을 뺀 순번 - Get-AbyssMatchingIssues 의 Index 와 같은 기준)를 돌려줍니다.
  # 시작 게이트의 [경고] 한 줄 · 팝업 머리(구현 명세 ⑤b6 C-11 · B-14 둘째 안 · ⑤b7)와 칸 편집 경고 한 줄(Invoke-AcrCellEdit - ⑤b7)이 씁니다.
  # 반환: 번호 배열(없으면 빈 배열). PS 5.1 배열 풀림 주의: 열거용이므로 return 그대로 + 호출부 @() 감싸기 규약.
  param($Items)
  $fnNumbers = @()
  $fnList = @()
  foreach ($fnItem in @($Items)) { if ($null -ne $fnItem) { $fnList += $fnItem } }
  for ($fnIdx = 0; $fnIdx -lt $fnList.Count; $fnIdx++) {
    $fnEach = $fnList[$fnIdx]
    $fnEachParty = ([string]$fnEach.mode -eq 'party' -or [string]$fnEach.mode -eq '함께하기')
    if ($fnEachParty -and ((([string]$fnEach.matching) -replace '\s', '') -ne '우연한만남')) { $fnNumbers += ($fnIdx + 1) }
  }
  return $fnNumbers
}

function Get-AbyssMatchingIssues {
  # '전체 고정' 리스트(파티 찾기·파티장 항목이 든 리스트 - Get-AbyssListLock 의 Fixed)에서 첫 항목과 방식·매칭이 다른 항목들을 찾아
  # 돌려줍니다 - 시작 게이트(거부: 로그 줄 + '커스텀 반복 - 시작 불가' 팝업)와 칸 편집 경고(Invoke-AcrCellEdit - 막지 않고 로그 한 줄,
  # 2026-10-28 사용자 결정)가 같은 이 함수로 봅니다. 어긋난 리스트는 칸 편집(그 행만 바꿈)과 config 직접 편집으로 생깁니다([추가]는 라디오 잠금이 막음).
  # 혼자하기·함께하기 우연한 만남만 든 리스트는 섞여 있어도 위반이 아닙니다(2026-10-26 사용자 결정).
  # 반환: 위반 배열 [{Index; Mode; Matching; Reason}] (없으면 빈 배열).
  # PS 5.1 배열 풀림 주의: 열거용이므로 return $issues 그대로 + 호출부 @() 감싸기 규약.
  param($Items)
  $issues = @()
  $amList = @()
  foreach ($amItem in @($Items)) { if ($null -ne $amItem) { $amList += $amItem } }
  if ($amList.Count -lt 2) { return $issues }
  $amLock = Get-AbyssListLock -Items $amList
  if ($null -eq $amLock) { return $issues }
  if (-not [bool]$amLock.Fixed) { return $issues }
  $amLockKey = ([string]$amLock.Matching) -replace '\s', ''
  for ($amIdx = 1; $amIdx -lt $amList.Count; $amIdx++) {
    $amItemCur = $amList[$amIdx]
    $amMode = $(if ([string]$amItemCur.mode -eq 'party' -or [string]$amItemCur.mode -eq '함께하기') { 'party' } else { 'solo' })
    $amMatching = $(if ($amMode -eq 'party') { [string]$amItemCur.matching } else { '없음' })
    $amKey = $amMatching -replace '\s', ''
    $amModeText = $(if ($amMode -eq 'party') { '함께하기' } else { '혼자하기' })
    $amLockModeText = $(if ($amLock.Mode -eq 'party') { '함께하기' } else { '혼자하기' })
    $amReason = $null
    if ($amMode -ne $amLock.Mode) {
      $amReason = ("리스트의 방식은 '{0}'인데 이 항목은 '{1}'입니다" -f $amLockModeText, $amModeText)
    } elseif ($amMode -eq 'party' -and $amKey -ne $amLockKey) {
      $amReason = ("리스트의 매칭은 '{0}'인데 이 항목은 '{1}'입니다" -f [string]$amLock.Matching, $amMatching)
    }
    if ($amReason) {
      $issues += [pscustomobject]@{
        Index    = ($amIdx + 1)
        Mode     = $amModeText
        Matching = $amMatching
        Reason   = $amReason
      }
    }
  }
  return $issues
}

function Update-AbyssInputLock {
  # 어비스 커스텀 입력 줄 잠금 (팝업 대신 애초에 못 고르게 하는 방식 - 사용자 확정):
  #  - '전체 고정' 리스트(파티 찾기·파티장 항목이 있음 - Get-AbyssListLock 의 Fixed): 그 리스트의 방식·매칭으로 라디오를 맞추고 다섯 다 비활성
  #  - 섞을 수 있는 리스트(혼자하기·함께하기 우연한 만남만 - 2026-10-26 사용자 결정): 혼자하기·함께하기·우연한 만남은 그대로 두고
  #    파티 찾기·파티장만 비활성(골라져 있었으면 우연한 만남으로)
  #  - 빈 리스트: 전부 다시 활성화. 항목 추가/삭제/이동/설정 복원/카테고리 전환/칸 편집 후 호출.
  # 라디오 Checked 를 코드로 바꾸면 CheckedChanged → 패널 갱신 → 이 함수 재호출로 이어질 수
  # 있어 $script:acrLockUpdating 로 재진입을 막습니다.
  if ($script:acrLockUpdating) { return }
  $script:acrLockUpdating = $true
  try {
    $acrLock = Get-AbyssListLock -Items @(Get-AbyssCustomItemsFromList)
    $acrLockOn = ($null -ne $acrLock)
    $acrFixed = ($acrLockOn -and [bool]$acrLock.Fixed)
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try {
      if ($acrLockOn -and -not $acrFixed) {
        # 섞을 수 있는 리스트: 파티 찾기·파티장이 골라져 있으면 우연한 만남으로 (비활성 라디오가 Checked 로 남으면 [추가]가 그 값을 씁니다)
        if ($rbAcrFindParty.Checked -or $rbAcrPartyLead.Checked) { $rbAcrChance.Checked = $true }
      }
      if ($acrFixed) {
        if ($acrLock.Mode -eq 'party') {
          if (-not $rbAcrParty.Checked) { $rbAcrParty.Checked = $true }
          if ($acrLock.Matching -eq '파티 찾기') {
            if (-not $rbAcrFindParty.Checked) { $rbAcrFindParty.Checked = $true }
          } elseif ($acrLock.Matching -eq '파티장') {
            if (-not $rbAcrPartyLead.Checked) { $rbAcrPartyLead.Checked = $true }
          } else {
            if (-not $rbAcrChance.Checked) { $rbAcrChance.Checked = $true }
          }
        } else {
          if (-not $rbAcrSolo.Checked) { $rbAcrSolo.Checked = $true }
        }
      }
      $rbAcrSolo.Enabled = -not $acrFixed
      $rbAcrParty.Enabled = -not $acrFixed
      $rbAcrChance.Enabled = -not $acrFixed
      $rbAcrFindParty.Enabled = -not $acrLockOn
      $rbAcrPartyLead.Enabled = -not $acrLockOn
    } finally { $script:crLoading = $prevLoading }
    # 잠긴 이유 안내: 항상 보이는 라벨이 주 수단입니다.
    # (툴팁은 비활성 컨트롤에 안 뜨는 WinForms 특성 때문에 라디오+패널에 겹쳐 걸었더니
    #  마우스가 둘 사이를 오갈 때 깜박였음 - 2026-07-22 실기 확인 → 패널에만 남깁니다)
    # 툴팁은 아래 MouseMove 핸들러가 잠긴 라디오 위에서만 직접 띄웁니다
    # (비활성 컨트롤은 마우스 이벤트를 받지 못해 SetToolTip 이 동작하지 않는 WinForms 특성)
    $script:acrLockOn = $acrLockOn
    # 잠긴 라디오 위 툴팁 문구 - 전체 고정 리스트는 같아야 한다는 안내, 섞을 수 있는 리스트는 파티 찾기·파티장이 막힌 이유
    $script:acrLockTipText = $(if ($acrFixed) { $script:acrLockTipTextFixed } else { $script:acrLockTipTextMixable })
    if (-not $acrLockOn -and $script:acrTipShownFor) {
      $script:acrTipShownFor = $null
      $toolTip.Hide($pnlAcrInput)
      $toolTip.Hide($pnlAcrMatching)
    }
  } finally { $script:acrLockUpdating = $false }
}

function Update-CustomRandomToggleStyle {
  # 랜덤 토글 눌림 배경 (설정/로그 탭 토글과 같은 팔레트 색 - 활성 상태를 색으로 표시)
  param($Toggle)
  # 활성 = 눌린 토글 색 themeTabOn · themeTabOnText (설정/로그 탭 토글과 동일 - 라이트는 캐러멜, 2026-08-04 C안 확정).
  # 테두리 · 눌린 상태 바탕은 탭 토글(Update-TabToggleStyle)과 같은 이유로 여기서 다시 칠합니다 - 눌린 바탕은 다크만, 라이트는 빈 값 그대로
  $Toggle.FlatAppearance.BorderColor = $script:themeBorder
  $Toggle.FlatAppearance.CheckedBackColor = $(if ($script:uiTheme -eq 'dark') { $script:themeTabOn } else { [System.Drawing.Color]::Empty })
  $Toggle.BackColor = $(if ($Toggle.Checked) { $script:themeTabOn } else { $script:themeControl })
  $Toggle.ForeColor = $(if ($Toggle.Checked) { $script:themeTabOnText } else { $script:themeText })
}

function Save-CustomRandomOrder {
  # 랜덤 토글 즉시 저장 + 진행/완료 마커 무효화. 켜고 끄는 것 자체가 실행 순서의 의미를
  # 바꾸므로 진행 기록은 처음부터 - 같은 저장에서 원자적으로 처리합니다 (리뷰 조건)
  param([string]$SectionName, [bool]$Enabled)
  $cfg = Read-Config
  if (-not $cfg -or -not $cfg.PSObject.Properties[$SectionName] -or -not $cfg.$SectionName) {
    Add-GuiLog '[경고] config 를 읽지 못해 랜덤 진행 설정을 저장하지 못했습니다.'
    return
  }
  $node = $cfg.$SectionName
  if ($node.PSObject.Properties['randomOrder']) { $node.randomOrder = $Enabled }
  else { $node | Add-Member -NotePropertyName 'randomOrder' -NotePropertyValue $Enabled }
  if ($node.PSObject.Properties['progress']) { $node.progress = $null }
  else { $node | Add-Member -NotePropertyName 'progress' -NotePropertyValue $null }
  # 진행 초기화와 같은 순서 ②①③ (설계 v10 6.3 · 구현 명세 ① 2.3 ③): ② 진행을 지우는 같은 노드·같은 저장에서 진행 세대 +1(전투
  #   3섹션만) → ① 저장 성공 뒤 어비스 완료 기록 폐기 → ③ 마커 정리. 저장이 실패하면 아무것도 바꾸지 않습니다(경고 + 그대로 반환)
  Step-CustomProgressGeneration -Node $node -SectionName $SectionName
  try {
    Save-Config $cfg
  } catch {
    Add-GuiLog "[경고] 랜덤 진행 설정 저장 실패: $($_.Exception.Message) - 토글을 한 번 더 눌러 다시 시도해 주세요."
    return
  }
  Remove-AbyssJournalSectionEntries -SectionName $SectionName
  # 전역($customMarkerFile = 마지막으로 시작한 섹션)이 아니라 **이 토글이 속한 섹션**의
  # 마커만 지웁니다 (2026-08-09 감사 - 다른 콘텐츠의 유효 마커 파괴 방지).
  # 삭제 실패 시 '{}' 무효화까지 하는 공용 계약을 씁니다 (Clear-CustomMarkerFile).
  if (-not (Clear-CustomMarkerFile -Path (Get-CustomMarkerFileForSection -SectionName $SectionName))) {
    # 전투 3섹션은 위 저장에서 진행 세대가 올라 옛 마커가 지금 진행과 맞지 않으므로 복구에 쓰이지 않고, 세대가 없는 생활은 옛 경고가
    # 그대로 맞습니다(구현 리뷰 2.2·2.3 P3)
    Add-GuiLog $(if (@('customRepeat', 'abyssCustomRepeat', 'deepCustomRepeat') -contains $SectionName) {
        '[경고] 이전 완료 기록 파일을 지우지 못했습니다 - 다음 시작에서 다시 정리하며, 옛 세대 기록이라 복구에 쓰이지 않습니다.'
      } else { '[경고] 이전 완료 기록 파일을 지우지 못했습니다 - 다음 시작에서 이미 끝낸 판을 복구하려 할 수 있습니다.' })
  }
  Add-GuiLog $(if ($Enabled) { '[안내] 랜덤 진행 켬 - 매 바퀴 시작 때 리스트 순서를 무작위로 섞습니다 (진행 기록은 처음부터).' }
    else { '[안내] 랜덤 진행 끔 - 등록 순서로 진행합니다 (진행 기록은 처음부터).' })
}

function Update-CustomRandomMixGate {
  # 층 혼합 리스트의 랜덤 게이트: 혼합이면 토글 비활성 + 켜져 있으면 자동 해제 (리뷰 정책:
  # 편집 차단 대신 자동 해제 + 안내. 혼합 해소 시 재활성만 - 자동으로 다시 켜지는 않음)
  param($Toggle, $Items, [string]$SectionName)
  $mixGateNeeded = $false
  if (@($Items).Count -ge 2) {
    $mixGateIssues = @(@(Get-CustomTransitionIssues -Items $Items -ListRepeat 'infinite' -ListRepeatCount 1) |
        Where-Object { [bool]$_.Wrap })
    $mixGateNeeded = ($mixGateIssues.Count -gt 0)
  }
  if ($mixGateNeeded -and $Toggle.Checked) {
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    try { $Toggle.Checked = $false } finally { $script:crLoading = $prevLoading }
    Update-CustomRandomToggleStyle -Toggle $Toggle
    if ($script:uiReady) { Save-CustomRandomOrder -SectionName $SectionName -Enabled $false }
    Add-GuiLog '[안내] 층이 섞인 혼합 리스트라 랜덤 진행을 해제했습니다 (1층·2층 혼합은 랜덤 사용 불가).'
  }
  $Toggle.Enabled = -not $mixGateNeeded
}

function Get-CustomActiveListView {
  param([string]$SectionName = $script:customConfigSection)
  if ($SectionName -eq 'abyssCustomRepeat') { return $lvAcrList }
  if ($SectionName -eq 'deepCustomRepeat') { return $lvDcrList }
  if ($SectionName -eq 'lifeCustomRepeat') { return $lvLcrList }
  return $lvCrList
}

function Set-CustomListRandomView {
  # 실행 중 표시 (확정 시안): 이번 바퀴 순열 순서로 행을 재배열하고 # 열을 '진행순서 (등록번호)'
  # 로, 현재 항목 행을 '지금 판' 색(themeListCurrent - 라이트 크림 · 다크 진한 꿀색)으로, 나머지 행은 평소 행 색(themeListRow)으로
  # 표시합니다(색은 팔레트 값 - 2026-11-12 다크 모드). 행 객체를 재사용(Tag=등록 인덱스)해 체크/셀
  # 텍스트 손실이 없고, 저장 함수는 Tag 순 정렬로 등록 순서를 보존합니다 (실행 중 [설정 저장]
  # 이 화면 순서를 그대로 저장하는 사고 방어 - 리뷰 조건)
  param($Context)
  if (-not $Context) { return }
  $view = Get-CustomActiveListView -SectionName ([string]$Context.SectionName)
  if (-not $Context.RandomOrder) {
    # 등록 순서(비랜덤) 바퀴에서도 현재 항목 행 색을 표시합니다 (2026-08-15 사용자 요청 -
    # 기존에는 랜덤 바퀴 전용). 재배열·'진행순서 (등록번호)' 표기·열 폭 변경은 하지 않고
    # **행 색만** 바꿉니다. 현재 행 인덱스는 전투 = Index(비랜덤은 실행 순서 = 등록 순서),
    # 생활 = RegisteredIndex(비랜덤이면 sourceIndex = 등록 순번) - getter 계약 그대로.
    # 정지 시 색 복원은 랜덤과 같은 공용 경로(Restore-CustomListRegisteredView)를 쓰도록
    # Tag(등록 인덱스 identity)와 플래그를 동일하게 세팅합니다 - 복원의 Tag 순 정렬은
    # 비랜덤에서 순서 불변이고, 열 폭 28/32 재설정도 원값이라 무해 (설계 합의).
    $plainTotal = [int]$Context.RegisteredTotal
    $plainIndex = $(if ([string]$Context.SectionName -eq 'lifeCustomRepeat') { [int]$Context.RegisteredIndex } else { [int]$Context.Index })
    if ($view.Items.Count -ne $plainTotal) { return }              # 화면-config 불일치면 표시만 생략 (안전)
    if ($plainIndex -lt 0 -or $plainIndex -ge $view.Items.Count) { return }   # 인덱스 범위 확인 후에만 Tag/플래그 (리뷰 조건)
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    $view.BeginUpdate()
    try {
      if (-not $script:customViewShuffled) {
        foreach ($viewRow in $view.Items) { $viewRow.Tag = [int]$viewRow.Index }   # 등록 인덱스 고정 (복원 경로 공용)
      }
      foreach ($viewRow in $view.Items) { $viewRow.BackColor = $script:themeListRow }
      $view.Items[$plainIndex].BackColor = $script:themeListCurrent
      $view.Items[$plainIndex].EnsureVisible()
      $script:customViewShuffled = $true   # '실행 중 표시/Tag 관리 상태' 플래그 (재배열 여부가 아님)
    } finally {
      $view.EndUpdate()
      $script:crLoading = $prevLoading
    }
    return
  }
  if (-not $Context.Order) { return }   # 랜덤일 때만 순열 유효성 요구
  # 리스트 행 수 기준은 '등록 항목 수'입니다. 생활만 Total 이 펼친 실행 칸 수라 다르므로
  # RegisteredTotal/RegisteredIndex 를 씁니다 (리스트에는 항목이 한 줄씩만 있음)
  $viewTotal = [int]$Context.Total
  $viewIndex = [int]$Context.Index
  if ([string]$Context.SectionName -eq 'lifeCustomRepeat') {
    $viewTotal = [int]$Context.RegisteredTotal
    $viewIndex = [int]$Context.RegisteredIndex
    # 등록 인덱스는 '등록 순서'의 번호라 화면(순열 순서) 행 위치로 한 번 되짚어야 합니다
    $viewIndex = @($Context.Order).IndexOf([int]$Context.RegisteredIndex)
    if ($viewIndex -lt 0) { $viewIndex = 0 }
  }
  if ($view.Items.Count -ne $viewTotal) { return }   # 화면-config 불일치면 표시만 생략 (안전)
  $prevLoading = $script:crLoading
  $script:crLoading = $true
  $view.BeginUpdate()
  try {
    if (-not $script:customViewShuffled) {
      foreach ($viewRow in $view.Items) { $viewRow.Tag = [int]$viewRow.Index }   # 등록 인덱스 고정 (실행 중 편집 잠김)
      $view.Columns[1].Width = 52   # '12 (12)' 잘림 방지 - 복원 시 원래 폭
    }
    $orderedRows = @()
    foreach ($regIdx in @($Context.Order)) {
      $foundRow = $null
      foreach ($viewRow in $view.Items) { if ($null -ne $viewRow.Tag -and [int]$viewRow.Tag -eq [int]$regIdx) { $foundRow = $viewRow; break } }
      if (-not $foundRow) { return }
      $orderedRows += $foundRow
    }
    $view.Items.Clear()
    for ($vi = 0; $vi -lt $orderedRows.Count; $vi++) {
      [void]$view.Items.Add($orderedRows[$vi])
      $orderedRows[$vi].SubItems[1].Text = ('{0} ({1})' -f ($vi + 1), ([int]$orderedRows[$vi].Tag + 1))
      $orderedRows[$vi].BackColor = $script:themeListRow
    }
    if ($viewIndex -ge 0 -and $viewIndex -lt $view.Items.Count) {
      $view.Items[$viewIndex].BackColor = $script:themeListCurrent
      $view.Items[$viewIndex].EnsureVisible()
    }
    $script:customViewShuffled = $true
  } finally {
    $view.EndUpdate()
    $script:crLoading = $prevLoading
  }
}

function Restore-CustomListRegisteredView {
  # 등록 순서 표기 복원 - 모든 정지 경로 공용 (Set-UiRunning(false) 서두에서 호출)
  if (-not $script:customViewShuffled) { return }
  foreach ($view in @($lvCrList, $lvAcrList, $lvDcrList, $lvLcrList)) {
    if ($view.Items.Count -eq 0) { continue }
    $tagsOk = $true
    foreach ($viewRow in $view.Items) { if ($null -eq $viewRow.Tag) { $tagsOk = $false; break } }
    if (-not $tagsOk) { continue }
    $prevLoading = $script:crLoading
    $script:crLoading = $true
    $view.BeginUpdate()
    try {
      $restoreRows = @($view.Items | Sort-Object { [int]$_.Tag })
      $view.Items.Clear()
      for ($vi = 0; $vi -lt $restoreRows.Count; $vi++) {
        [void]$view.Items.Add($restoreRows[$vi])
        $restoreRows[$vi].SubItems[1].Text = [string]($vi + 1)
        $restoreRows[$vi].BackColor = $script:themeListRow
        $restoreRows[$vi].Tag = $null
      }
      $view.Columns[1].Width = $(if ($view -eq $lvAcrList) { 28 } else { 32 })
    } finally {
      $view.EndUpdate()
      $script:crLoading = $prevLoading
    }
  }
  $script:customViewShuffled = $false
}

function Update-ListThemeColors {
  # 커스텀 리스트 표 4개 + 셀 편집 콤보의 색 (화면 색 전환 때만 - 갱신 8번, 2026-11-12 다크 모드). 테마 일괄 적용은 ListView 를 다루지 않고,
  # 셀 편집 콤보는 편집하는 동안만 표 안에 붙어 일괄 적용에 닿지 않습니다. 다크 = 입력 바탕 + 기본 글자, 라이트 = 시스템 기본으로 되돌림(Reset) -
  # 라이트 시작은 표에 색을 칠한 적이 없어, 칠하면 표 글자가 지금과 달라집니다(계약 L).
  # 행 바탕은 전부 평소 행 색입니다 - 아이콘은 실행 중 잠겨 있어 이 함수가 도는 동안 '지금 판' 강조 행이 없습니다
  $listIsDark = ($script:uiTheme -eq 'dark')
  foreach ($themeListControl in @($lvCrList, $lvAcrList, $lvDcrList, $lvLcrList, $script:cellEditCombo)) {
    if ($listIsDark) {
      $themeListControl.BackColor = $script:themeInput
      $themeListControl.ForeColor = $script:themeText
    } else {
      $themeListControl.ResetBackColor()
      $themeListControl.ResetForeColor()
    }
  }
  foreach ($themeListView in @($lvCrList, $lvAcrList, $lvDcrList, $lvLcrList)) {
    foreach ($themeListItem in $themeListView.Items) { $themeListItem.BackColor = $script:themeListRow }
  }
}

function Set-CustomRepeatOnConfig {
  # customRepeat 섹션을 현재 UI 상태로 갱신합니다 (Save-Config 는 호출부 몫).
  # progress 는 절대 건드리지 않고 그대로 옮겨 담습니다 (진행 기록 비파괴 원칙).
  # 진행 세대(progressGeneration)도 같은 원칙으로 옮겨 담습니다 - 이 함수는 매 시작 저장(Save-SettingsFromUi)이 부르므로 버리면
  # 세대가 늘 0 으로 돌아가 정당한 완료 마커(owner version 3)가 세대 불일치로 폐기됩니다 (구현 명세 ① 5절 A1 - 탐침 실측)
  # enabled 는 라디오가 아니라 $script:customEnabledWish 를 기록합니다 - 던전 외 카테고리에서
  # 라디오가 표시상 무한 반복으로 폴백해 있어도 선택 의도가 보존되게 (요청사항 확정 스펙).
  param($Config)
  $prevProgress = $null
  if ($Config.PSObject.Properties['customRepeat'] -and $Config.customRepeat -and
      $Config.customRepeat.PSObject.Properties['progress']) {
    $prevProgress = $Config.customRepeat.progress
  }
  # 세대는 정수로만 옮깁니다 - 키 없음·해석 실패 = 0 (Get-CustomCurrentContext 가 읽는 규칙과 같게)
  $prevGeneration = 0
  if ($Config.PSObject.Properties['customRepeat'] -and $Config.customRepeat -and
      $Config.customRepeat.PSObject.Properties['progressGeneration']) {
    try { $prevGeneration = [int]$Config.customRepeat.progressGeneration } catch { $prevGeneration = 0 }
  }
  $node = [pscustomobject]@{
    '_설명'         = "'던전 커스텀 반복' 설정입니다. items 리스트를 위에서부터 순서대로 1판씩 실행합니다. enabled 는 던전/어비스 공용 커스텀 반복 선택 상태이며 progress 는 이어가기용 진행 기록입니다."
    enabled         = [bool]$script:customEnabledWish
    '_items'        = '각 항목: difficulty/stage/coin/doubleLoot + exhaustContinue(동전 소진 시 true=미사용으로 진행, false=멈춤) / noDoubleSweep(더블 루팅 불가 시 true=소탕만 진행, false=멈춤). 소진/더블 대응은 항목별 속성입니다'
    items           = [array]@(Get-CustomItemsFromList)
    randomOrder     = [bool]$chkCrRandom.Checked
    listRepeat      = $(if ($rbCrCount.Checked) { 'count' } else { 'infinite' })
    listRepeatCount = [int]$numCrLaps.Value
    progress        = $prevProgress
    '_progressGeneration' = '진행 초기화 세대 번호입니다. 진행 기록이 처음부터로 돌아갈 때(진행 초기화·랜덤 켬/끔·리스트 변경·업데이트 등)와 시작할 때 랜덤 순서 기록이 없거나 손상돼 새로 섞을 때 자동으로 1씩 오르며(바퀴가 넘어가며 새로 섞을 때는 그대로), 완료 기록이 지금 진행의 것인지 가리는 데 씁니다. 직접 수정하지 마세요.'
    progressGeneration = $prevGeneration
  }
  if ($Config.PSObject.Properties['customRepeat']) { $Config.customRepeat = $node }
  else { $Config | Add-Member -NotePropertyName 'customRepeat' -NotePropertyValue $node }
}

function Set-AbyssCustomRepeatOnConfig {
  # abyssCustomRepeat 섹션 갱신 - progress·진행 세대는 그대로 옮겨 담습니다 (Set-CustomRepeatOnConfig 와 같은 원칙, 구현 명세 ① 5절 A1)
  param($Config)
  $prevProgress = $null
  if ($Config.PSObject.Properties['abyssCustomRepeat'] -and $Config.abyssCustomRepeat -and
      $Config.abyssCustomRepeat.PSObject.Properties['progress']) {
    $prevProgress = $Config.abyssCustomRepeat.progress
  }
  $prevGeneration = 0
  if ($Config.PSObject.Properties['abyssCustomRepeat'] -and $Config.abyssCustomRepeat -and
      $Config.abyssCustomRepeat.PSObject.Properties['progressGeneration']) {
    try { $prevGeneration = [int]$Config.abyssCustomRepeat.progressGeneration } catch { $prevGeneration = 0 }
  }
  $node = [pscustomobject]@{
    '_설명'         = "'어비스 커스텀 반복' 모드 설정입니다. items 리스트를 위에서부터 순서대로 1판씩 실행합니다. progress 는 이어가기용 진행 기록이므로 직접 수정하지 마세요."
    '_items'        = "각 항목: kind=abyss / mode(solo 또는 party) / difficulty / dungeon / matching. 혼자하기 항목의 matching 은 '없음'입니다."
    items           = [array]@(Get-AbyssCustomItemsFromList)
    randomOrder     = [bool]$chkAcrRandom.Checked
    listRepeat      = $(if ($rbAcrCount.Checked) { 'count' } else { 'infinite' })
    listRepeatCount = [int]$numAcrLaps.Value
    progress        = $prevProgress
    '_progressGeneration' = '진행 초기화 세대 번호입니다. 진행 기록이 처음부터로 돌아갈 때(진행 초기화·랜덤 켬/끔·리스트 변경·업데이트 등)와 시작할 때 랜덤 순서 기록이 없거나 손상돼 새로 섞을 때 자동으로 1씩 오르며(바퀴가 넘어가며 새로 섞을 때는 그대로), 완료 기록이 지금 진행의 것인지 가리는 데 씁니다. 직접 수정하지 마세요.'
    progressGeneration = $prevGeneration
  }
  if ($Config.PSObject.Properties['abyssCustomRepeat']) { $Config.abyssCustomRepeat = $node }
  else { $Config | Add-Member -NotePropertyName 'abyssCustomRepeat' -NotePropertyValue $node }
}

function Save-CustomRepeatToConfig {
  # 던전/어비스 커스텀 설정 공용 즉시 저장 경로.
  # 성공 여부를 $script:lastCustomSaveOk 로 남깁니다 (반환값으로 바꾸면 기존 호출부 전체가
  # 파이프라인 오염 방어를 해야 해서 부채널 사용 - 셀 편집이 실패 시 원복에 사용).
  # 혼합 리스트면 저장 전에 반복을 '횟수 1바퀴'로 강제해 그 값이 저장되게 합니다
  # (어비스 저장 경유 호출에서도 던전 리스트 기준으로만 동작 - 무해)
  Update-CustomRepeatMixLock -Items @(Get-CustomItemsFromList) `
    -RbInfinite $rbCrInfinite -RbCount $rbCrCount -NumLaps $numCrLaps -StateKey 'cr'
  Update-CustomRandomMixGate -Toggle $chkCrRandom -Items @(Get-CustomItemsFromList) -SectionName 'customRepeat'
  $script:lastCustomSaveOk = $false
  $cfg = Read-Config
  if (-not $cfg) {
    Add-GuiLog '[경고] config.json 을 읽지 못해 커스텀 반복 설정을 저장하지 못했습니다 - 화면 목록과 저장된 설정이 다를 수 있습니다. 목록을 한 번 더 변경하면 다시 저장을 시도합니다.'
    return
  }
  Set-CustomRepeatOnConfig -Config $cfg
  Set-AbyssCustomRepeatOnConfig -Config $cfg
  try {
    Save-Config $cfg
    $script:lastCustomSaveOk = $true
  }
  catch {
    # 셀 편집 외 경로(추가/삭제/이동 등)는 롤백이 없어 화면과 저장 파일이 어긋난 채 남을 수
    # 있습니다 - 어긋남과 복구 방법을 문구로 명시 (2026-08-01 전수 점검. 다음 저장 성공 시 해소)
    Add-GuiLog "[경고] 커스텀 반복 설정 저장 실패: $($_.Exception.Message) - 화면 목록과 저장된 설정이 다를 수 있습니다. 목록을 한 번 더 변경하면 다시 저장을 시도합니다."
  }
  Update-CustomCoinTotalLabel
}

function Update-CustomCoinTotalLabel {
  # 하단 줄의 은동전 예산 라벨 갱신 (리스트 편집·리스트 반복 설정 변경·복원 시 호출).
  # 무한이면 바퀴당 합계, 횟수 N바퀴면 총합(합계 x N)을 표시합니다.
  $totalItems = @(Get-CustomItemsFromList)
  $perLap = Get-CustomCoinTotalPerLap -Items $totalItems
  if ($rbCrCount.Checked) {
    # 횟수 모드: 바퀴당과 총합(x N)을 같이 표시
    $lblCrCoinTotal.Text = ('바퀴당 {0:N0} · 총 {1:N0}개' -f $perLap, ($perLap * [int]$numCrLaps.Value))
  } else {
    $lblCrCoinTotal.Text = ('바퀴당 은동전 {0:N0}개' -f $perLap)
  }
}

function Test-CustomLastRun {
  param([string]$ListRepeat, [int]$ListRepeatCount, [int]$Lap, [int]$Index, [int]$Total)

  # '마지막 판' 판정 (2026-07-25 마지막 판 나가기 기능): 횟수(count) 모드에서 마지막 바퀴의
  # 마지막 항목일 때만 true. 무한 반복은 마지막이 없습니다. 워커가 이 신호를 받으면 던전
  # 결과 화면에서 '다시 하기' 대신 '나가기'로 필드에 나가며 자동화를 마칩니다.
  if ($ListRepeat -ne 'count') { return $false }
  if ($ListRepeatCount -lt 1 -or $Total -lt 1) { return $false }
  return (($Lap -ge $ListRepeatCount) -and ($Index -ge ($Total - 1)))
}

function Get-CustomCurrentContext {
  # 이번 회차에 실행할 항목/위치 정보를 config 에서 읽습니다 (단일 해시테이블 반환 - 배열 풀림 무관).
  # 반환: @{ Items; Total; Lap; Index; Item; ListRepeat; ListRepeatCount; Position; Generation } 또는 $null
  # Generation = 그 섹션의 진행 세대(progressGeneration, [int] - 키 없음·해석 실패 = 0: 스키마 11 이전 config·생활). 완료 마커
  # owner version 3 의 generation 과 대조합니다(설계 v10 1.7)
  param([string]$SectionName = $script:customConfigSection)
  $cfg = Read-Config
  if ([string]::IsNullOrWhiteSpace($SectionName)) { $SectionName = 'customRepeat' }
  if (-not $cfg -or -not $cfg.PSObject.Properties[$SectionName] -or -not $cfg.$SectionName) { return $null }
  $node = $cfg.$SectionName
  $items = @()
  if ($node.PSObject.Properties['items']) { $items = @($node.items) }
  if ($items.Count -eq 0) { return $null }
  $lap = 1; $index = 0
  if ($node.PSObject.Properties['progress'] -and $node.progress) {
    try { $lap = [int]$node.progress.lap } catch { $lap = 1 }
    try { $index = [int]$node.progress.index } catch { $index = 0 }
  }
  if ($lap -lt 1) { $lap = 1 }
  # 상한 검사는 아래 '실행 단위' 개수가 확정된 뒤에 합니다 (생활은 count 만큼 펼쳐서
  # 실행 칸이 등록 항목 수보다 많음 - 여기서 등록 수로 자르면 정상 진행이 1번으로 되감김)
  if ($index -lt 0) { $index = 0 }
  $listRepeat = 'infinite'
  if ($node.PSObject.Properties['listRepeat']) { try { $listRepeat = [string]$node.listRepeat } catch { } }
  $listRepeatCount = 1
  if ($node.PSObject.Properties['listRepeatCount']) { try { $listRepeatCount = [int]$node.listRepeatCount } catch { } }
  # 진행 세대는 새 함수 없이 이 자리에서 읽습니다 - 이 함수를 추출해 돌리는 회귀(test_life_custom_repeat)의 함수 목록이 그대로이게
  $generation = 0
  if ($node.PSObject.Properties['progressGeneration']) { try { $generation = [int]$node.progressGeneration } catch { $generation = 0 } }
  # 랜덤 진행 (2026-08-04): Items 는 항상 '등록 순서'로 유지(지문/마커 계약 불변)하고,
  # 실행 순서는 ExecutionItems/Order 로 분리합니다. 이 getter 는 읽기·매핑만 담당 -
  # 순열 생성은 시작 게이트와 Step 의 바퀴 전환에서만 (리뷰 계약).
  $randomOrder = Get-CustomRandomOrderEnabled -Node $node
  $shuffleOrder = $null
  $shuffleValid = $true
  if ($randomOrder) {
    $savedOrder = $null
    if ($node.PSObject.Properties['progress'] -and $node.progress -and
        $node.progress.PSObject.Properties['shuffleOrder']) { $savedOrder = $node.progress.shuffleOrder }
    if (Test-CustomShuffleOrder -Order $savedOrder -ItemCount $items.Count) {
      $shuffleOrder = @([int[]]@($savedOrder))
    } else {
      $shuffleValid = $false
    }
  }
  $executionItems = $items
  if ($randomOrder -and $shuffleOrder) { $executionItems = @(Get-CustomExecutionItems -Items $items -Order $shuffleOrder) }
  # 생활만 '항목 1개 = count 사이클'이라 실행 단위로 펼칩니다 (셔플 뒤에 펼쳐야 한 항목의
  # count 사이클이 연속으로 붙습니다). 등록 목록/지문/순열은 그대로 - 펼침은 실행용입니다
  $isLifeSection = ($SectionName -eq 'lifeCustomRepeat')
  if ($isLifeSection) { $executionItems = @(Expand-LifeCustomItems -Items $executionItems) }
  # 진행 index 는 '실행 단위' 위에서 셉니다 - 생활은 펼친 개수가 총 칸 수입니다
  $executionTotal = @($executionItems).Count
  if ($executionTotal -lt 1) { return $null }
  if ($index -ge $executionTotal) { $index = 0 }
  $currentItem = @($executionItems)[$index]
  if ($isLifeSection) {
    $positionText = Get-LifeCustomPositionText -Lap $lap -Index $index -Total $executionTotal -Item $currentItem
  } else {
    $positionText = Get-CustomPositionText -Lap $lap -Index $index -Total $executionTotal
  }
  if ($randomOrder) { $positionText += ' (랜덤)' }
  return @{
    Items           = $items
    ExecutionItems  = $executionItems
    Total           = $executionTotal
    RegisteredTotal = $items.Count
    Lap             = $lap
    Index           = $index
    Item            = $currentItem
    # 생활은 index 가 '펼친 칸' 번호라 등록 순번을 항목이 실어 온 sourceIndex 로 되짚습니다
    # (sourceIndex 는 셔플된 실행 순서에서의 위치 - 순열을 한 번 더 통과시켜야 등록 번호)
    RegisteredIndex = $(if ($isLifeSection) {
        $lifeSourceIndex = 0
        try { $lifeSourceIndex = [int]$currentItem.sourceIndex } catch { $lifeSourceIndex = 0 }
        if ($randomOrder -and $shuffleOrder -and $lifeSourceIndex -lt @($shuffleOrder).Count) { [int]$shuffleOrder[$lifeSourceIndex] } else { $lifeSourceIndex }
      } elseif ($randomOrder -and $shuffleOrder) { [int]$shuffleOrder[$index] } else { $index })
    RandomOrder     = $randomOrder
    Order           = $shuffleOrder
    ShuffleValid    = $shuffleValid
    ListRepeat      = $listRepeat
    ListRepeatCount = $listRepeatCount
    SectionName     = $SectionName
    Position        = $positionText
    Generation      = $generation
  }
}

function Step-CustomProgress {
  # 판 완료 계상: progress 를 한 칸 전진시키고 '즉시' 디스크에 저장합니다.
  # 전진 후 progress 를 반환합니다 (호출부가 Test-CustomLapComplete 로 완주를 판정).
  # 저장 실패(파일 잠금 등)는 $null을 반환해 호출부가 다음 회차를 시작하지 않게 합니다.
  param([string]$SectionName = $script:customConfigSection)
  $cfg = Read-Config
  if ([string]::IsNullOrWhiteSpace($SectionName)) { $SectionName = 'customRepeat' }
  if (-not $cfg -or -not $cfg.PSObject.Properties[$SectionName] -or -not $cfg.$SectionName) {
    Add-GuiLog '[경고] config 를 읽지 못해 커스텀 진행 기록을 전진시키지 못했습니다.'
    return $null
  }
  $node = $cfg.$SectionName
  $items = @()
  if ($node.PSObject.Properties['items']) { $items = @($node.items) }
  $prevProgress = $null
  if ($node.PSObject.Properties['progress'] -and $node.progress) { $prevProgress = $node.progress }
  # 전진 칸 수 = '실행 단위' 개수. 생활만 항목마다 count 사이클이라 펼친 개수를 씁니다
  # (등록 수로 전진하면 count 2 이상인 항목이 1회만 돌고 다음 항목으로 넘어갑니다).
  # 셔플 순열은 여전히 등록 항목 단위 - 펼침은 순열과 무관하게 개수만 바꿉니다
  $stepUnitCount = $items.Count
  if ($SectionName -eq 'lifeCustomRepeat') { $stepUnitCount = @(Expand-LifeCustomItems -Items $items).Count }
  $next = Get-CustomNextProgress -Progress $prevProgress -ItemCount $stepUnitCount
  $newProgress = [pscustomobject]@{
    lap         = [int]$next.lap
    index       = [int]$next.index
    fingerprint = (Get-CustomFingerprint -Items $items)
  }
  # 랜덤 진행: 바퀴 전환(index=0 복귀)에서만 새 순열, 같은 바퀴 전진은 기존 순열 그대로 복사
  # (재시도/복구 경로는 Step 을 부르지 않으므로 재셔플 없음 - 리뷰 계약)
  if (Get-CustomRandomOrderEnabled -Node $node) {
    if ([int]$next.index -eq 0) {
      $stepShuffle = @(New-CustomShuffleOrder -ItemCount $items.Count)
    } else {
      $stepShuffle = $null
      if ($prevProgress -and $prevProgress.PSObject.Properties['shuffleOrder']) { $stepShuffle = $prevProgress.shuffleOrder }
      if (-not (Test-CustomShuffleOrder -Order $stepShuffle -ItemCount $items.Count)) {
        Add-GuiLog '[오류] 랜덤 진행 순서 기록이 손상돼 진행을 전진시키지 못했습니다 - [진행 초기화] 후 다시 시작해 주세요.'
        return $null
      }
      $stepShuffle = @([int[]]@($stepShuffle))
    }
    $newProgress | Add-Member -NotePropertyName 'shuffleOrder' -NotePropertyValue ([array]$stepShuffle)
  }
  if ($node.PSObject.Properties['progress']) { $node.progress = $newProgress }
  else { $node | Add-Member -NotePropertyName 'progress' -NotePropertyValue $newProgress }
  try {
    Save-Config $cfg
  } catch {
    Add-GuiLog "[오류] 커스텀 진행 기록 저장 실패: $($_.Exception.Message) - 중복 실행 방지를 위해 다음 판을 시작하지 않습니다."
    return $null
  }
  return $newProgress
}

function Remove-AbyssJournalSectionEntries {
  # 진행 초기화의 ① - 어비스 완료 기록(journal) 폐기 (설계 v10 6.3 '진행 초기화·재구성 경로의 journal·pending 폐기' · 구현 명세 ① 2.3 ①).
  # 호출부(진행 초기화·랜덤 토글·새 랜덤 순열)는 ② 진행 null + 세대 +1 저장에 성공한 뒤 이 함수를 부릅니다. 세대가 이미 올라 옛 기록은
  # 지금 진행과 맞지 않으므로 이 정리는 파일을 작게 유지하는 일일 뿐입니다 - 실패해도 [경고] 한 줄로 끝내고 호출부는 성공을 그대로
  # 돌려줍니다(파일이 손상('corrupt')이어도 고치지 않고 경고만 - 시작은 시작 게이트가 막습니다, 명세 5절 B6).
  # journal 은 어비스 커스텀 전용이라 다른 섹션이면 파일을 열지도 않습니다. 어비스면 저장 1회로 section 이 abyssCustomRepeat 인 항목과
  # pending 전부(pending 에는 section 필드가 없고 어비스 커스텀 전용 - 명세 5절 C6)를 걷어 내고, 걷어 낸 항목의 nonce 만 applied 에서
  # 뺍니다(남은 항목의 nonce 를 빼면 그 기록이 '아직 반영 안 됨' 으로 되살아나 두 번 계상됩니다). 지울 것이 없으면 바꾸지 않아 이 호출의
  # 논리 변경 쓰기는 0 입니다(파일이 하나도 없으면 생성도 0). 잠금 아래 직전본·임시본 복구는 저장소 몫이고(구현 명세 ① 2.1 읽기 규칙
  # (b)(c) - 그 쓰기는 별개), 그 경고는 저장소가 돌려준 Warnings 로 받아 남깁니다.
  # 예외는 밖으로 내지 않습니다 - 진행 초기화 버튼 처리기에는 try 가 없어 예외가 나가면 모달 오류 창이 뜹니다(명세 5절 A4). 반환값 없음
  # (호출부가 한 줄로 부름 - 출력이 새면 호출부의 bool 반환에 섞입니다).
  param([string]$SectionName)
  if ($SectionName -ne 'abyssCustomRepeat') { return }
  $journalSection = 'abyssCustomRepeat'
  # mutator 는 클로저로 만듭니다 - 클로저가 아니면 저장 함수의 지역 변수가 같은 이름의 이 함수 변수를 가립니다(동적 스코프 - 실측).
  # 클로저 안에서는 $script: 를 읽지 않고(빈 값으로 읽힘) 함수도 부르지 않습니다 - 필요한 값은 위 지역 변수로 잡았습니다(체크리스트 5·6)
  $mutator = {
    param($journal, $change)
    $keptEntries = @()
    $removedNonces = @{}
    $removedCount = 0
    foreach ($entry in @($journal.entries)) {
      if ($null -ne $entry -and [string]$entry.section -eq $journalSection) {
        $removedCount++
        $removedNonces[[string]$entry.nonce] = $true
      } else {
        $keptEntries += $entry
      }
    }
    if ($removedCount -eq 0 -and @($journal.pending).Count -eq 0) { return }
    $keptApplied = @()
    foreach ($appliedNonce in @($journal.applied)) {
      if (-not $removedNonces.ContainsKey([string]$appliedNonce)) { $keptApplied += $appliedNonce }
    }
    # 남길 항목은 읽은 객체 그대로 담습니다 - 고정 필드로 다시 만들면 모르는 필드가 사라집니다(저장소 계약)
    $journal.entries = $keptEntries
    $journal.pending = @()
    $journal.applied = $keptApplied
    $change.Changed = $true
  }.GetNewClosure()
  try {
    $cleanup = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
    # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
    foreach ($cleanupWarning in @($cleanup.Warnings)) { Add-GuiLog ([string]$cleanupWarning) }
    $cleanupTag = [string]$cleanup.Tag
    if ($cleanupTag -ne 'changed' -and $cleanupTag -ne 'unchanged') {
      # 실패 종류 문구는 워커의 완료 기록 경고와 같은 낱말(설계 R2 3.6 - locked 파일 사용 중 / corrupt 파일 손상 / io-failed 기록 실패)
      $failureKind = switch ($cleanupTag) {
        'locked' { '파일 사용 중' }
        'corrupt' { '파일 손상' }
        'io-failed' { '기록 실패' }
        default { $cleanupTag }
      }
      Add-GuiLog ('[경고] 완료 기록 정리 실패({0}) - 옛 세대 기록은 무시됩니다' -f $failureKind)
    }
  } catch {
    Add-GuiLog ('[경고] 완료 기록 정리 실패(예외: {0}) - 옛 세대 기록은 무시됩니다' -f $_.Exception.Message)
  }
}

function Get-AbyssJournalTagText {
  # 완료 기록 저장소의 실패 태그(Status·Tag) → 로그 괄호 안 낱말. 진행 초기화의 정리 경고와 같은 낱말입니다(설계 R2 3.6 - locked 파일
  # 사용 중 · corrupt 파일 손상 · io-failed 기록 실패). expect-failed 는 대기열 반영에서만 나옵니다 - 판단한 원소를 지우려는 순간 대기열
  # 맨 앞이 그 원소가 아닌 경우(Invoke-AbyssPendingAdvance ③). 모르는 태그는 그대로 적습니다
  param([string]$Tag)
  switch ($Tag) {
    'locked' { return '파일 사용 중' }
    'corrupt' { return '파일 손상' }
    'io-failed' { return '기록 실패' }
    'expect-failed' { return '대기열이 바뀜' }
    default { return $Tag }
  }
}

function Get-AbyssPendingStopReason {
  # 완료 기록 대기열 기록·반영이 실패해 멈출 때의 정지 사유 (단계 2.6 구현 리뷰 - 단계 2.6 구현 검증 '알고 두기 ③'). 대기열 함수는 반환값
  # ($true/$false)을 그대로 두고 실패한 저장소 태그를 $script:abyssPendingLastTag 에 남깁니다 - 그 태그가 'locked'(파일 사용 중)면 다른 '사용 중'
  # 정지 문구와 같은 잠금 파일 안내(Get-AbyssJournalLockedGuide)를 끝에 붙이고, 그 밖(손상·기록 실패·대기열이 바뀜, 태그 없는 실패 - 진행 저장
  # 실패·형식 오류·예외)은 문구 그대로 돌려줍니다. 대기열 함수를 부른 바로 뒤에 불러야 합니다(다음 대기열 호출이 태그를 비움).
  # 재입장 꼬리(Get-InsideHandoffStopReason)는 부른 쪽이 이 결과에 붙입니다 - 꼬리가 늘 맨 끝(다른 '사용 중' 문구와 같은 자리)
  param([string]$Reason)
  if ([string]$script:abyssPendingLastTag -eq 'locked') { return ($Reason + ' ' + (Get-AbyssJournalLockedGuide)) }
  return $Reason
}

function Add-AbyssPendingEntry {
  # 완료 기록 대기열(pending-advance 큐)에 원소 1개를 끝에 덧붙입니다 (설계 v10 6.1 'pending-advance 큐' · 구현 명세 ① 2.5a ①).
  # 대기열 = 클리어(또는 재입장)까지 확인한 판인데 진행 기록 전진(Step-CustomProgress)을 아직 못 한 판의 '전진할 일' 목록입니다. 재입장
  # 직후 진행 저장이 실패한 판을 즉시 정지로 버리지 않고 여기 남겨 두면, 마무리 실행 완주 처리(또는 다음 시작의 S0)가 순서대로 반영합니다
  # (Invoke-AbyssPendingAdvance). 원소 = { owner(5필드 fingerprint·orderKey·lap·index·item), generation, nonce, stage, createdAt } - 세대는
  # journal 항목처럼 owner 의 형제 필드라 반영 쪽이 항목과 같은 대조(Test-AbyssJournalOwnerMatch)를 씁니다.
  #  -Stage      : inside-handoff(재입장 실행부의 진행 저장 실패) · code1-routed(코드 1 재입장 경로의 같은 실패) · finish-only-complete(마무리
  #                실행 완주) 셋만 받습니다(명세 5절 B7)
  #  -Owner      : 그 판의 owner(Get-CustomCanonicalOwner 반환·보류 Owner·journal 의 nextOwner - 해시테이블·JSON 객체 공용). 5필드만 옮깁니다
  #  -Generation : 그 판의 진행 세대(0 이상 정수)   -Nonce : 그 판의 완료 기록 nonce(반영 때 applied 에 들어감 - 같은 판의 원소 둘이 같은
  #                nonce 일 수 있음)
  # 모양을 먼저 확인합니다 - 반영 쪽 대조가 읽지 못하는 원소(필드 없음·세대가 정수 아님)는 영영 건너뛰어져 그 판의 전진을 잃습니다. 모자라면
  # 쓰지 않고 실패입니다. 반환 $true = 저장함 / $false = 넣지 못함(이 호출이 바꾼 기록 0 - 잠금 아래 직전본 복구는 저장소 몫, 사유는 [오류]
  # 한 줄, 정지는 부른 쪽이 정합니다).
  # 저장이 실패하면 저장소 태그(locked·corrupt·io-failed)를 $script:abyssPendingLastTag 에 남깁니다 - 반환값은 그대로이고, 부른 쪽이 정지
  # 문구에 잠금 파일 안내를 붙일지 이 값으로 정합니다(Get-AbyssPendingStopReason - 단계 2.6 구현 리뷰). 성공·그 밖 실패(형식 오류·예외)는 빈 값.
  # 예외를 밖으로 내지 않습니다 - 부르는 자리(종료 처리 타이머)에서 예외가 나가면 다음 워커 없이 실행 상태로 남습니다(명세 5절 A4).
  # 세대는 형식 없이 받습니다 - [int] 로 받으면 빠뜨린 인자가 조용히 0 이 되어 세대 1 이상인 판을 영영 못 맞춥니다
  param([string]$Stage, $Owner, $Generation = $null, [string]$Nonce = '')
  # 실패 태그는 호출마다 처음부터 - 앞 호출이 남긴 'locked' 가 이번의 다른 실패(형식 오류·예외) 정지 문구에 안내를 붙이지 않게
  $script:abyssPendingLastTag = ''
  try {
    $shapeError = ''
    if (@('inside-handoff', 'code1-routed', 'finish-only-complete') -cnotcontains $Stage) {
      $shapeError = "단계 '$Stage'"
    } elseif (([string]$Generation) -notmatch '^\d+$') {
      $shapeError = "세대 '$Generation'"
    } elseif ([string]::IsNullOrWhiteSpace($Nonce)) {
      $shapeError = 'nonce 없음'
    } else {
      foreach ($ownerField in @('fingerprint', 'orderKey', 'lap', 'index', 'item')) {
        if (-not (Get-AbyssJournalField -Object $Owner -Name $ownerField).Has) { $shapeError = "owner 의 $ownerField 없음"; break }
      }
    }
    if ($shapeError) {
      Add-GuiLog ('[오류] 완료 기록 대기열 저장 실패(형식 오류: {0})' -f $shapeError)
      return $false
    }
    # 캐스트는 마커 소유자 JSON(ConvertTo-CustomMarkerOwnerJson)과 같게 - 같은 판을 같은 값으로 적어야 반영 때 대조가 맞습니다
    $pendingElement = [pscustomobject]@{
      owner      = [pscustomobject]@{
        fingerprint = [string]$Owner.fingerprint
        orderKey    = [string]$Owner.orderKey
        lap         = [int]$Owner.lap
        index       = [int]$Owner.index
        item        = [string]$Owner.item
      }
      generation = [int]$Generation
      nonce      = [string]$Nonce
      stage      = [string]$Stage
      createdAt  = (Get-AbyssJournalTimeText)
    }
    # mutator 는 클로저로 만듭니다 - 클로저가 아니면 저장 함수의 지역 변수가 같은 이름의 이 함수 변수를 가립니다(동적 스코프 - 실측).
    # 클로저 안에서는 $script: 를 읽지 않고 함수도 부르지 않습니다 - 넣을 원소는 위 지역 변수로 잡았습니다(명세 ① 2.0 체크리스트 5·6)
    $mutator = {
      param($journal, $change)
      $journal.pending = @(@($journal.pending) + $pendingElement)
      $change.Changed = $true
    }.GetNewClosure()
    $record = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
    # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
    foreach ($recordWarning in @($record.Warnings)) { Add-GuiLog ([string]$recordWarning) }
    if ([string]$record.Tag -eq 'changed') { return $true }
    $script:abyssPendingLastTag = [string]$record.Tag
    Add-GuiLog ('[오류] 완료 기록 대기열 저장 실패({0})' -f (Get-AbyssJournalTagText -Tag ([string]$record.Tag)))
    return $false
  } catch {
    Add-GuiLog ('[오류] 완료 기록 대기열 저장 실패(예외: {0})' -f $_.Exception.Message)
    return $false
  }
}

function Invoke-AbyssPendingAdvance {
  # 완료 기록 대기열을 순서대로 진행 기록에 반영합니다 (설계 v10 6.1 'pending-advance 큐' 반영 규칙 · 구현 명세 ① 2.5a ②). 부르는 곳:
  #  -Caller start  : 시작 게이트 S0(어비스 커스텀 시작 - 앞 세션이 남긴 대기열). 전진할 때마다 [경고] 한 줄(dev:909 - 그 전진이 설정 파일을
  #                   손으로 되돌린 뒤의 재일치인지 나중에 가릴 근거)
  #  -Caller finish : 마무리 실행 완주 처리(대기열 끝 = 방금 넣은 완주 원소). 대기열을 비우면 완료 마커를 정리합니다
  # 대기열 맨 앞 원소부터 하나씩:
  #  ① 지금 진행(디스크)의 owner 5필드 + 세대가 원소와 모두 같으면 Step-CustomProgress(저장) → 성공 뒤 그 원소 제거 + nonce applied(저장 1회).
  #     하나라도 다르면 전진 없이 제거 + applied(이미 반영·진행 초기화·순서 변경 뒤의 기록 - [안내] 한 줄). 대조는 journal 항목과 같은
  #     Test-AbyssJournalOwnerMatch 입니다 - 지문까지 봅니다: S0 는 지문 불일치 초기화(S1)보다 앞이라, 멈춘 사이 리스트가 바뀌었는데 칸만
  #     맞는 원소로 전진하면 Step 이 새 리스트 지문을 진행에 적어 S1 이 바뀐 리스트를 알아채지 못합니다
  #  ② 파일 순서 = config(전진) → journal(제거·applied) → 마커. 사이 어디서 끊겨도 다음 반영이 같은 대조로 다시 판단합니다 - 전진을 마친
  #     원소는 진행이 이미 다음 칸이라 owner 가 달라 건너뛰고(이중 전진 없음), 제거 전에 끊긴 원소는 남아 있어 잃지 않습니다
  #  ③ 지울 때는 맨 앞이 판단한 그 원소(nonce·단계·만든 시각)인지 확인하고 지웁니다(-Expect). 같은 판의 원소 둘(재입장 기록·완주 기록)이
  #     같은 nonce 를 가질 수 있어 nonce 만으로 지우면 둘 다 사라집니다. 맨 앞이 바뀌었으면 지우지 않고 실패입니다
  # 완료 마커는 finish 가 이 호출에서 원소를 반영해 대기열이 빈 뒤에만 지웁니다. start 는 지우지 않습니다 - 앞 세션이 마무리 실행 완주 직후에
  # 끊겼으면 대기열(진행 저장에 실패한 판)을 반영한 뒤의 진행 = 완주한 판이고, 그 판의 완료 마커가 시작 게이트의 마무리 복구 근거입니다(설계
  # v11 R1 3.7 '마커·큐 삭제는 완주 처리의 큐 반영 뒤에만' · dev:990 '완주 직후 GUI 재시작 → 마커로 마무리 복구 → 전진 총 2'). 진행과
  # 맞지 않는 마커는 시작 게이트가 폐기합니다.
  # 반환 $true = 대기열을 다 반영함(비어 있었음 포함) / $false = 반영 실패 - 실패한 원소부터 뒤 원소·마커는 그대로이고 사유는 [오류] 한 줄
  # (정지·시작 거부는 부른 쪽). 예외를 밖으로 내지 않습니다(명세 5절 A4 - 부르는 자리는 시작 버튼 처리기·종료 처리 타이머).
  # 실패 태그는 Add-AbyssPendingEntry 와 같은 계약입니다 - 읽기 Status(locked·corrupt·io-failed)와 지우기 저장 태그(locked·corrupt·io-failed·
  # expect-failed)를 $script:abyssPendingLastTag 에 남기고, 그 밖 실패(진행 저장 실패·진행 위치 없음·알 수 없는 호출·예외)·성공은 빈 값입니다.
  # 읽기도 남기는 이유: 반영의 '사용 중' 은 대개 원소마다 먼저 하는 잠금 읽기에서 납니다(단계 2.6 구현 리뷰 - 부른 쪽의 잠금 파일 안내)
  param([string]$Caller)
  # 실패 태그는 호출마다 처음부터(앞 호출이 남긴 값이 이번 정지 문구에 닿지 않게)
  $script:abyssPendingLastTag = ''
  # 대기열은 어비스 커스텀 전용입니다(원소에 섹션 필드가 없음 - 명세 5절 C6). 진행·마커도 이 섹션 것만 씁니다 - 마지막으로 시작한 섹션을
  # 가리키는 전역 마커 경로가 아니라 섹션으로 고릅니다(진행 초기화 2026-08-09 감사와 같은 이유)
  $pendingSection = 'abyssCustomRepeat'
  try {
    if ($Caller -cne 'start' -and $Caller -cne 'finish') {
      Add-GuiLog ("[오류] 완료 기록 대기열 반영 실패(알 수 없는 호출 '{0}') - 대기열·마커를 보존합니다" -f $Caller)
      return $false
    }
    $consumedCount = 0
    while ($true) {
      $read = Read-AbyssJournal -Path $abyssJournalPath
      foreach ($readWarning in @($read.Warnings)) { Add-GuiLog ([string]$readWarning) }
      if ([string]$read.Status -ne 'ok') {
        $script:abyssPendingLastTag = [string]$read.Status
        Add-GuiLog ('[오류] 완료 기록 대기열 반영 실패({0}) - 대기열·마커를 보존합니다' -f (Get-AbyssJournalTagText -Tag ([string]$read.Status)))
        return $false
      }
      $pendingNow = @($read.Journal.pending)
      if ($pendingNow.Count -eq 0) { break }
      $head = $pendingNow[0]
      # 원소마다 진행을 다시 읽습니다 - 앞 원소의 전진으로 진행이 한 칸 옮겨 갔습니다
      $context = Get-CustomCurrentContext -SectionName $pendingSection
      if ($null -eq $context) {
        Add-GuiLog '[오류] 완료 기록 대기열 반영 실패(커스텀 진행 위치를 읽지 못함) - 대기열·마커를 보존합니다'
        return $false
      }
      $ownerMatched = Test-AbyssJournalOwnerMatch -Entry $head -Owner (Get-CustomCanonicalOwner -Context $context) -Generation ([int]$context.Generation)
      if ($ownerMatched) {
        # Step-CustomProgress 는 실패 사유를 스스로 [오류]/[경고] 로 남깁니다
        if ($null -eq (Step-CustomProgress -SectionName $pendingSection)) {
          Add-GuiLog '[오류] 완료 기록 대기열 반영 실패(진행 기록 저장 실패) - 대기열·마커를 보존합니다'
          return $false
        }
        if ($Caller -ceq 'start') { Add-GuiLog ('[경고] 이전 세션의 미반영 완료 기록으로 진행을 전진({0})' -f [string]$context.Position) }
      } else {
        Add-GuiLog ('[안내] 완료 기록 대기열의 지난 기록을 건너뜁니다({0}) - 지금 진행 위치와 맞지 않습니다 (이미 반영됐거나 진행 초기화·순서 변경 뒤의 기록)' -f [string]$head.stage)
      }
      # 지울 원소의 표지 - 클로저가 지역 변수로 잡습니다. 클로저 안에서는 $script: 를 읽지 않고 함수도 부르지 않습니다(명세 ① 2.0 체크리스트 5·6)
      $headNonce = [string]$head.nonce
      $headStage = [string]$head.stage
      $headCreatedAt = [string]$head.createdAt
      $expect = {
        param($journal)
        $currentHead = @($journal.pending)[0]
        return [bool](($null -ne $currentHead) -and ([string]$currentHead.nonce -ceq $headNonce) -and
          ([string]$currentHead.stage -ceq $headStage) -and ([string]$currentHead.createdAt -ceq $headCreatedAt))
      }.GetNewClosure()
      $mutator = {
        param($journal, $change)
        $pendingItems = @($journal.pending)
        $keptPending = @()
        for ($pendingIndex = 1; $pendingIndex -lt $pendingItems.Count; $pendingIndex++) { $keptPending += $pendingItems[$pendingIndex] }
        $journal.pending = $keptPending
        # applied 는 같은 nonce 를 두 번 넣지 않습니다 - 같은 판의 원소 둘이 같은 nonce 이거나 재입장 처리가 이미 넣었을 수 있습니다
        if ($headNonce -and (@(@($journal.applied) | ForEach-Object { [string]$_ }) -notcontains $headNonce)) {
          $journal.applied = @(@($journal.applied) + $headNonce)
        }
        $change.Changed = $true
      }.GetNewClosure()
      $removal = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator -Expect $expect
      foreach ($removalWarning in @($removal.Warnings)) { Add-GuiLog ([string]$removalWarning) }
      if ([string]$removal.Tag -ne 'changed') {
        $script:abyssPendingLastTag = [string]$removal.Tag
        Add-GuiLog ('[오류] 완료 기록 대기열 반영 실패({0}) - 대기열·마커를 보존합니다' -f (Get-AbyssJournalTagText -Tag ([string]$removal.Tag)))
        return $false
      }
      $consumedCount++
    }
    if ($Caller -ceq 'finish' -and $consumedCount -gt 0) {
      # 정리 실패는 반영 실패가 아닙니다 - 진행은 이미 마커의 판을 지나 다음 시작 게이트가 그 마커를 맞지 않는 것으로 폐기합니다(묘비 계약은
      # Clear-CustomMarkerFile 몫). 경고는 코드 4 마커 경로(전진 뒤 정지)의 정리 실패와 같은 글자입니다 - 둘 다 정지 뒤라 '다음 시작'
      if (-not (Clear-CustomMarkerFile -Path (Get-CustomMarkerFileForSection -SectionName $pendingSection))) {
        Add-GuiLog '[경고] 완료 마커 파일을 정리하지 못했습니다 - 다음 시작 때 다시 정리합니다.'
      }
    }
    return $true
  } catch {
    Add-GuiLog ('[오류] 완료 기록 대기열 반영 실패(예외: {0}) - 대기열·마커를 보존합니다' -f $_.Exception.Message)
    return $false
  }
}

function Reset-CustomProgress {
  # 진행 기록 삭제(progress = null). 진행 초기화 버튼 / 시작 시 지문 불일치 / 완주 / lap 초과 4곳 공용
  # 반환: 디스크 저장까지 성공했으면 $true, 읽기/저장 실패면 $false.
  param([string]$LogMessage = '', [string]$SectionName = $script:customConfigSection)
  $cfg = Read-Config
  if ([string]::IsNullOrWhiteSpace($SectionName)) { $SectionName = 'customRepeat' }
  if (-not $cfg -or -not $cfg.PSObject.Properties[$SectionName] -or -not $cfg.$SectionName) {
    Add-GuiLog '[오류] config 를 읽지 못해 커스텀 진행 기록을 초기화하지 못했습니다.'
    return $false
  }
  $node = $cfg.$SectionName
  if ($node.PSObject.Properties['progress']) { $node.progress = $null }
  else { $node | Add-Member -NotePropertyName 'progress' -NotePropertyValue $null }
  # 순서 ②①③ (설계 v10 6.3 · 구현 명세 ① 2.3 ②): ② 진행을 지우는 같은 노드·같은 저장에서 진행 세대 +1(전투 3섹션만 - 생활 노드에는
  #   키를 만들지 않음). 저장 직후부터 옛 완료 마커·완료 기록은 세대가 달라 지금 진행과 맞지 않으므로 아래 ①③ 전에 종료돼도 되살아나지
  #   않습니다 → ① 어비스 완료 기록 폐기(실패는 경고만 - 옛 세대는 이미 무효) → ③ 마커 정리. ① 을 ② 앞에 두면 ② 가 실패했을 때
  #   pending(클리어했는데 전진 못 한 판)만 사라져 그 항목을 다시 돕니다
  Step-CustomProgressGeneration -Node $node -SectionName $SectionName
  try {
    Save-Config $cfg
  } catch {
    Add-GuiLog "[오류] 커스텀 진행 초기화 저장 실패: $($_.Exception.Message)"
    return $false
  }
  Remove-AbyssJournalSectionEntries -SectionName $SectionName
  # 완료 마커도 함께 무효화 (랜덤 진행: 초기화 후 우연히 같은 순열이 재현돼 낡은 마커가
  # 일치하는 사고 방지 - 리뷰 조건. 순차 모드에서도 초기화 = 새 출발 의도라 무해)
  # progress 는 위에서 $SectionName 으로 정확히 분기하는데 마커만 전역을 쓰고 있었습니다
  # (2026-08-09 감사 - 파라미터 컨텍스트와 전역 상태가 한 함수 안에 공존하면 반드시 갈라짐)
  if (-not (Clear-CustomMarkerFile -Path (Get-CustomMarkerFileForSection -SectionName $SectionName))) {
    # 전투 3섹션은 위 저장에서 진행 세대가 올라 옛 마커가 지금 진행과 맞지 않으므로 복구에 쓰이지 않고, 세대가 없는 생활은 옛 경고가
    # 그대로 맞습니다(구현 리뷰 2.2·2.3 P3)
    Add-GuiLog $(if (@('customRepeat', 'abyssCustomRepeat', 'deepCustomRepeat') -contains $SectionName) {
        '[경고] 이전 완료 기록 파일을 지우지 못했습니다 - 다음 시작에서 다시 정리하며, 옛 세대 기록이라 복구에 쓰이지 않습니다.'
      } else { '[경고] 이전 완료 기록 파일을 지우지 못했습니다 - 다음 시작에서 이미 끝낸 판을 복구하려 할 수 있습니다.' })
  }
  if ($LogMessage) { Add-GuiLog $LogMessage }
  return $true
}

function Confirm-CustomShuffleReady {
  # 랜덤 진행 시작 게이트: 이번 바퀴 순열을 '시작 전에' 확보하고 디스크에 저장합니다
  # (저장 실패 = 시작 금지). 층 혼합 리스트 + randomOrder(config 직접 편집)는 랜덤을
  # 해제·정규화하고 순차로 진행합니다 (던전/심층 한정 - 어비스는 층 제약 없음).
  # 반환: 시작 가능 여부. 순차 모드는 항상 $true.
  param([string]$SectionName = $script:customConfigSection)
  $cfg = Read-Config
  if ([string]::IsNullOrWhiteSpace($SectionName)) { $SectionName = 'customRepeat' }
  if (-not $cfg -or -not $cfg.PSObject.Properties[$SectionName] -or -not $cfg.$SectionName) { return $false }
  $node = $cfg.$SectionName
  if (-not (Get-CustomRandomOrderEnabled -Node $node)) { return $true }
  $gateItems = @()
  if ($node.PSObject.Properties['items']) { $gateItems = @($node.items) }
  if ($gateItems.Count -lt 1) { return $false }
  # 층 전환 규칙은 던전/심층에만 있습니다. 어비스는 층 제약이 없고, 생활은 항목에 stage 가
  # 아예 없어 이 검사를 돌리면 빈 값끼리 비교한 헛 위반이 나옵니다 (2026-08-08 생활 커스텀 신설)
  if ($SectionName -ne 'abyssCustomRepeat' -and $SectionName -ne 'lifeCustomRepeat') {
    $gateWrapIssues = @(@(Get-CustomTransitionIssues -Items $gateItems -ListRepeat 'infinite' -ListRepeatCount 1) |
        Where-Object { [bool]$_.Wrap })
    if ($gateWrapIssues.Count -gt 0) {
      $node.randomOrder = $false
      try { Save-Config $cfg } catch {
        Add-GuiLog "[오류] 랜덤 진행 해제 저장 실패: $($_.Exception.Message) - 시작하지 않습니다."
        return $false
      }
      Add-GuiLog '[안내] 층이 섞인 혼합 리스트는 랜덤 진행을 쓸 수 없어 해제했습니다 - 등록 순서로 진행합니다.'
      return $true
    }
  }
  $gateProgress = $null
  if ($node.PSObject.Properties['progress'] -and $node.progress) { $gateProgress = $node.progress }
  $gateOrder = $null
  if ($gateProgress -and $gateProgress.PSObject.Properties['shuffleOrder']) { $gateOrder = $gateProgress.shuffleOrder }
  if ($gateProgress -and (Test-CustomShuffleOrder -Order $gateOrder -ItemCount $gateItems.Count)) { return $true }
  $gateLap = 1
  $gateIndex = 0
  if ($gateProgress) {
    try { $gateLap = [int]$gateProgress.lap } catch { $gateLap = 1 }
    try { $gateIndex = [int]$gateProgress.index } catch { $gateIndex = 0 }
  }
  if ($gateLap -lt 1) { $gateLap = 1 }
  if ($gateProgress -and $gateIndex -gt 0) {
    # 바퀴 중간의 순열 유실/손상: 기존 index 를 새 순열에 적용하면 중복/누락이 생기므로
    # 진행 전체를 처음부터 (리뷰 조건: index>0 이면 전체 초기화)
    Add-GuiLog '[안내] 랜덤 진행 순서 기록이 없거나 손상돼 처음(1바퀴)부터 새로 시작합니다.'
    $gateLap = 1
    $gateIndex = 0
  }
  $gateNewProgress = [pscustomobject]@{
    lap          = $gateLap
    index        = $gateIndex
    fingerprint  = (Get-CustomFingerprint -Items $gateItems)
    shuffleOrder = [array]@(New-CustomShuffleOrder -ItemCount $gateItems.Count)
  }
  if ($node.PSObject.Properties['progress']) { $node.progress = $gateNewProgress }
  else { $node | Add-Member -NotePropertyName 'progress' -NotePropertyValue $gateNewProgress }
  # 새 순열 = orderKey 가 바뀌는 진행 재구성(설계 v10 6.3 · 구현 명세 ① 2.3 ④): 새 순열을 쓰는 같은 저장에서 진행 세대 +1(전투 3섹션만)
  #   → 저장 성공 뒤 어비스 완료 기록 폐기. 마커 정리는 하지 않습니다 - 시작 게이트의 마커 대조가 세대로 거릅니다. 위의 '순열이 이미
  #   유효' 와 '혼합 리스트 랜덤 해제' 는 진행을 처음부터로 돌리지 않아 세대를 올리지 않습니다(바퀴 전환과 같은 성격 - 명세 5절 C8)
  Step-CustomProgressGeneration -Node $node -SectionName $SectionName
  try {
    Save-Config $cfg
  } catch {
    Add-GuiLog "[오류] 랜덤 진행 순서 저장 실패: $($_.Exception.Message) - 시작하지 않습니다."
    return $false
  }
  Remove-AbyssJournalSectionEntries -SectionName $SectionName
  return $true
}

function Clear-CustomEnv {
  # GUI 프로세스의 환경변수는 회차/모드 전환 뒤에도 남습니다. HONEYNOGI_CUSTOM_ITEM 이 남아
  # 있으면 워커가 '존재 = 커스텀 모드' 규약 때문에 어비스/사냥터 회차를 커스텀으로 오동작하므로,
  # 비커스텀 회차 시작 전과 정지(Stop-AllRun) 시 반드시 전부 제거합니다.
  # (HONEYNOGI_REPEAT_INFO 는 기존 변수라 매 회차 덮어쓰므로 정리 불필요)
  # HONEYNOGI_CUSTOM_GENERATION(진행 세대 - OWNER 와 같은 계산, 구현 명세 ① 5절 A3)도 커스텀 전용이라 여기서 지웁니다 - 남으면 다음
  # 비커스텀 회차 워커의 [설정] 스냅샷에 앞 실행의 세대가 찍힙니다
  # 다음 판 이어받기 env 둘(NEXT_OWNER · NEXT_BOUNDARY - 구현 명세 ⑤b5)도 커스텀 기동만 넣으므로 여기서 지웁니다
  foreach ($envName in @('HONEYNOGI_CUSTOM_ITEM', 'HONEYNOGI_CUSTOM_PREV', 'HONEYNOGI_CUSTOM_NEXT',
      'HONEYNOGI_CUSTOM_RESTART', 'HONEYNOGI_CUSTOM_RECOVERY', 'HONEYNOGI_CUSTOM_POSITION',
      'HONEYNOGI_CUSTOM_LIST', 'HONEYNOGI_CUSTOM_MARKER', 'HONEYNOGI_CUSTOM_OWNER',
      'HONEYNOGI_CUSTOM_GENERATION', 'HONEYNOGI_CUSTOM_NEXT_OWNER', 'HONEYNOGI_CUSTOM_NEXT_BOUNDARY', 'HONEYNOGI_LAST_RUN')) {
    Remove-Item -LiteralPath "Env:\$envName" -ErrorAction SilentlyContinue
  }
}

function Clear-HandoffEnv {
  # handoff env 무리 - HONEYNOGI_HANDOFF_NONCE · HONEYNOGI_RESUME_REENTRY · HONEYNOGI_FINISH_ONLY (설계 v11 R1 3.8 ④ · v10 6.1 env 목록).
  # 기동마다 먼저 지우고 그 기동에 해당할 때만 다시 넣으며, 정지(Stop-AllRun)도 지웁니다 - UNTIL 의 '먼저 비움' 과 같은 이유로 이전 기동
  # 값이 실패 갈래·다른 콘텐츠의 워커로 새지 않게 합니다. FINISH_ONLY 를 커스텀 전용 목록(Clear-CustomEnv)이 아니라 여기 두는 이유:
  # 비커스텀 마무리 실행도 씁니다
  foreach ($envName in @('HONEYNOGI_HANDOFF_NONCE', 'HONEYNOGI_RESUME_REENTRY', 'HONEYNOGI_FINISH_ONLY')) {
    Remove-Item -LiteralPath "Env:\$envName" -ErrorAction SilentlyContinue
  }
}

function Load-SettingsToUi {
  $cfg = Read-Config
  if (-not $cfg) {
    $causeText = $(if ($script:configReadError) { " (원인: $($script:configReadError))" } else { '' })
    Add-GuiLog "config.json 을 읽지 못해 기본값으로 표시합니다.$causeText"
    return
  }
  $spaceEntry = Get-KeyEntry $cfg 32
  $foodEntry = Get-KeyEntry $cfg 66
  if ($spaceEntry -and $spaceEntry.PSObject.Properties['enabled']) { $chkSpace.Checked = ConvertTo-StrictBoolean $spaceEntry.enabled $true } else { $chkSpace.Checked = $true }
  if ($foodEntry -and $foodEntry.PSObject.Properties['enabled']) { $chkFood.Checked = ConvertTo-StrictBoolean $foodEntry.enabled $true } else { $chkFood.Checked = $true }
  # 자동부활 설정 복원 (revive 항목이 없던 예전 config 는 기본 켜짐)
  if ($cfg.PSObject.Properties['revive'] -and $cfg.revive.PSObject.Properties['enabled']) {
    $chkRevive.Checked = ConvertTo-StrictBoolean $cfg.revive.enabled $true
  } else {
    $chkRevive.Checked = $true
  }
  # 거점 부활 상한 복원 - 0~1000 정수만 인정, 그 외(누락·문자열·범위 밖)는 3 (PS 5.1: 초기화한 정수 변수에 TryParse - 설계 리뷰 조건)
  $checkpointLimitParsed = 0
  if ($cfg.PSObject.Properties['revive'] -and $cfg.revive.PSObject.Properties['checkpointReviveLimit'] -and
      [int]::TryParse([string]$cfg.revive.checkpointReviveLimit, [ref]$checkpointLimitParsed) -and $checkpointLimitParsed -ge 0 -and $checkpointLimitParsed -le 1000) {
    $numCheckpointLimit.Value = $checkpointLimitParsed
  } else {
    $numCheckpointLimit.Value = 3
  }
  $numCheckpointLimit.Enabled = $chkRevive.Checked
  # 다른 창에 가려졌을 때 게임을 올리기까지의 초 - 0~3600 정수만 인정, 그 외(누락·문자열·범위 밖)는 60 (거점 부활 상한과 같은 꼴)
  $raiseIdleParsed = 0
  if ($cfg.PSObject.Properties['focus'] -and $cfg.focus.PSObject.Properties['onlyWhenUserIdleSeconds'] -and
      [int]::TryParse([string]$cfg.focus.onlyWhenUserIdleSeconds, [ref]$raiseIdleParsed) -and $raiseIdleParsed -ge 0 -and $raiseIdleParsed -le 3600) {
    $numRaiseIdle.Value = $raiseIdleParsed
  } else {
    $numRaiseIdle.Value = 60
  }
  # 어시스트 자동 켜기 설정 복원 (assist 항목이 없던 예전 config 는 기본 켜짐)
  if ($cfg.PSObject.Properties['assist'] -and $cfg.assist.PSObject.Properties['autoEnable']) {
    $chkAssist.Checked = ConvertTo-StrictBoolean $cfg.assist.autoEnable $true
  } else {
    $chkAssist.Checked = $true
  }
  # 저장된 선택 던전 복원 (던전 표에 있는 이름만 - 없거나 모르는 이름이면 지금까지처럼 허상의 정박지)
  $savedDungeon = ''
  try { $savedDungeon = [string]$cfg.dungeons.selected } catch { }
  if (-not $script:abyssDungeonTable.Contains($savedDungeon)) { $savedDungeon = '허상의 정박지' }
  $cboDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon $savedDungeon)
  # 저장된 입장 방식 복원
  try {
    if ([string]$cfg.dungeons.mode -eq 'party') { $rbModeParty.Checked = $true } else { $rbModeSolo.Checked = $true }
  } catch { $rbModeSolo.Checked = $true }
  # 저장된 어비스 매칭 방식 · 파티 역할 복원 (함께하기 전용 설정 - 2026-12-10 ⑥b).
  # 값 해석은 Resolve-AbyssPartyConfig(워커와 같은 본문)가 맡습니다 - 새 값(매칭 '파티' + dungeons.partyRole)과 옛 값(매칭
  # '파티(파티장)'·'파티(파티원)' · 과도기 dungeons.partyState)을 함께 읽습니다. 스키마 13 이전이 돌지 않는 갈래(이전 저장 실패 ·
  # 되돌린 뒤 다시 새 버전)에서 옛 값을 모르면 우연한 만남 라디오로 보이고 [시작] 직전 저장이 그 값을 써서 파티 설정이 조용히 사라집니다.
  # 모르는 값의 Warning 은 버립니다 - 지금처럼 말없이 우연한 만남으로 둡니다(사용자 결정 2026-12-10). 역할 라디오는 매칭과 무관하게
  # 맞춥니다 - 숨긴 역할이 다음에 '파티' 를 고를 때 그대로 보이게.
  try {
    $savedParty = Resolve-AbyssPartyConfig -Matching ([string]$cfg.dungeons.matching) -PartyRole ([string]$cfg.dungeons.partyRole) `
      -PartyState ([string]$cfg.dungeons.partyState)
    switch ($savedParty.Matching) {
      '파티찾기' { $rbAbyssFindParty.Checked = $true }
      '파티장' { $rbAbyssParty.Checked = $true }
      '파티원' { $rbAbyssParty.Checked = $true }
      default { $rbAbyssChance.Checked = $true }
    }
    if ($savedParty.PartyRole -eq 'member') { $rbAbyssRoleMember.Checked = $true } else { $rbAbyssRoleLeader.Checked = $true }
  } catch { $rbAbyssChance.Checked = $true; $rbAbyssRoleLeader.Checked = $true }
  # 저장된 콘텐츠 카테고리 복원 (abyss = 어비스 / dungeon = 던전 / deepdungeon = 심층던전 / hunting = 사냥터)
  try {
    switch ([string]$cfg.contentCategory) {
      'dungeon'     { $rbCatDungeon.Checked = $true }
      'deepdungeon' { $rbCatDeep.Checked = $true }
      'hunting'     { $rbCatHunting.Checked = $true }
      default       { $rbCatAbyss.Checked = $true }
    }
  } catch { $rbCatAbyss.Checked = $true }
  # 저장된 대분류(전투/생활)와 생활 설정 복원 (v2.0.0. 잘못된 값은 전부 기본값 폴백 - 리뷰 조건 F)
  try {
    $lifeCfg = $null
    if ($cfg.PSObject.Properties['life']) { $lifeCfg = $cfg.life }
    if ($lifeCfg) {
      $rbLifeProcess.Checked = ([string]$lifeCfg.content -eq 'process')
      $rbLifeGather.Checked = -not $rbLifeProcess.Checked
      $savedSkillId = [string]$lifeCfg.skill
      $script:lifeSkillIndex = 0
      foreach ($skillIdx in 0..(@($script:lifeSkills).Count - 1)) {
        if ([string]$script:lifeSkills[$skillIdx].Id -eq $savedSkillId) { $script:lifeSkillIndex = $skillIdx; break }
      }
      $script:lifeSkillPage = [Math]::Floor($script:lifeSkillIndex / 3)
      $savedTarget = [string]$lifeCfg.target
      $savedTargets = @($script:lifeSkills[$script:lifeSkillIndex].Targets)
      $script:lifeTargetIndex = 0
      foreach ($targetIdx in 0..($savedTargets.Count - 1)) {
        if ([string]$savedTargets[$targetIdx] -eq $savedTarget) { $script:lifeTargetIndex = $targetIdx; break }
      }
      $script:lifeTargetPage = [Math]::Floor($script:lifeTargetIndex / 3)
      $gatherWaitSaved = 600
      try { $gatherWaitSaved = [int]$lifeCfg.gatherWaitSeconds } catch { }
      $numGatherWait.Value = [Math]::Min([Math]::Max($gatherWaitSaved, [int]$numGatherWait.Minimum), [int]$numGatherWait.Maximum)
    }
  } catch {
    Add-GuiLog "[경고] 생활 설정 복원 중 오류 - 기본값으로 시작합니다 ($($_.Exception.Message))"
  }
  # 저장된 기타(냥코인 뽑기) 설정 복원 (2026-08-15)
  try {
    if ($cfg.PSObject.Properties['etc'] -and $cfg.etc) {
      $etcCfg = $cfg.etc
      $etcTargetSaved = 10
      try { if ($etcCfg.PSObject.Properties['nyanTargetCoins']) { $etcTargetSaved = [int64]$etcCfg.nyanTargetCoins } } catch { }
      $numEtcTarget.Value = [Math]::Min([Math]::Max($etcTargetSaved, [int64]$numEtcTarget.Minimum), [int64]$numEtcTarget.Maximum)
      try { if ($etcCfg.PSObject.Properties['goldLimitEnabled']) { $chkEtcGoldLimit.Checked = ConvertTo-StrictBoolean $etcCfg.goldLimitEnabled $false } } catch { }
      $etcGoldSaved = 1000000
      try { if ($etcCfg.PSObject.Properties['goldLimitGold']) { $etcGoldSaved = [int64]$etcCfg.goldLimitGold } } catch { }
      $numEtcGoldLimit.Value = [Math]::Min([Math]::Max($etcGoldSaved, [int64]$numEtcGoldLimit.Minimum), [int64]$numEtcGoldLimit.Maximum)
      $numEtcGoldLimit.Enabled = [bool]$chkEtcGoldLimit.Checked
    }
  } catch {
    Add-GuiLog "[경고] 기타 설정 복원 중 오류 - 기본값으로 시작합니다 ($($_.Exception.Message))"
  }
  # 대분류 복원은 생활 세부 값 복원과 분리 - 세부 복원이 실패해도 사용자가 쓰던 화면(생활)은
  # 유지되게 합니다 (리뷰 권고. Set-MainCategory 는 같은 값이면 조기 반환)
  try {
    if ([string]$cfg.mainCategory -eq 'life') { Set-MainCategory -Category 'life' }
    elseif ([string]$cfg.mainCategory -eq 'etc') { Set-MainCategory -Category 'etc' }
  } catch { }
  # 저장된 사냥터 설정 복원
  try {
    $ht = $cfg.huntingGround
    if ($ht) {
      switch ([string]$ht.difficulty) {
        '어려움'      { $rbHtHard.Checked = $true }
        '매우 어려움' { $rbHtVeryHard.Checked = $true }
        default       { $rbHtNormal.Checked = $true }
      }
      $chkHtCoin.Checked = ConvertTo-StrictBoolean $ht.useOffering $false
      $chkHtDoubleLoot.Checked = ConvertTo-StrictBoolean $ht.doubleLoot $false
      # '소탕만 계속'은 더블 루팅이 켜져 있을 때만 의미가 있으므로 함께 확인합니다
      try { $chkHtLootFallback.Checked = ((ConvertTo-StrictBoolean $ht.continueSweepOnly $false) -and $chkHtDoubleLoot.Checked) } catch { $chkHtLootFallback.Checked = $false }
      if ([string]$ht.matching -eq '바로 입장') { $rbHtDirect.Checked = $true } else { $rbHtParty.Checked = $true }
    }
  } catch { }
  # 저장된 일반 던전 설정 복원
  try {
    $nd = $cfg.normalDungeon
    if ($nd) {
      switch ([string]$nd.difficulty) {
        '어려움' { $rbNdHard.Checked = $true }
        '매우 어려움' { $rbNdVeryHard.Checked = $true }
        default { $rbNdNormal.Checked = $true }
      }
      $stageValue = [string]$nd.stage
      if ($stageValue) {
        if (-not $cboNdStage.Items.Contains($stageValue)) { [void]$cboNdStage.Items.Add($stageValue) }
        $cboNdStage.SelectedItem = $stageValue
      }
      $chkNdCoin.Checked = ConvertTo-StrictBoolean $nd.useSilverCoin $false
      $chkNdDoubleLoot.Checked = ConvertTo-StrictBoolean $nd.doubleLoot $false
      try { $rbNdExhaustGo.Checked = ConvertTo-StrictBoolean $nd.continueWithoutCoin $false } catch { $rbNdExhaustStop.Checked = $true }
      # 두 번째 단계는 더블 루팅이 켜져 있을 때만 유효합니다.
      try { $rbNdNoDoubleSweep.Checked = ((ConvertTo-StrictBoolean $nd.continueSweepOnly $false) -and $chkNdDoubleLoot.Checked) } catch { $rbNdNoDoubleStop.Checked = $true }
      if ([string]$nd.matching -eq '우연한 만남') { $rbNdChance.Checked = $true } else { $rbNdFindParty.Checked = $true }
    }
  } catch { }
  # 저장된 심층던전 설정 복원 (difficulty '매우 어려움' = 주간 단일 구역 반복.
  # stage 는 내부 표기('1-1')로 저장되고 콤보는 'D1-1' 표시라 변환해 선택합니다)
  try {
    $dd = $cfg.deepDungeon
    if ($dd) {
      if ([string]$dd.difficulty -eq '매우 어려움') { $rbDdWeeklyVeryHard.Checked = $true } else { $rbDdHard.Checked = $true }
      $ddStageDisplay = Get-DeepStageDisplay -Stage ([string]$dd.stage)
      if ($ddStageDisplay -and $cboDdStage.Items.Contains($ddStageDisplay)) { $cboDdStage.SelectedItem = $ddStageDisplay }
      $chkDdTribute.Checked = ConvertTo-StrictBoolean $dd.useTribute $false
      try { $rbDdExhaustGo.Checked = ConvertTo-StrictBoolean $dd.continueWithoutTribute $false } catch { $rbDdExhaustStop.Checked = $true }
      if ([string]$dd.matching -eq '파티찾기') { $rbDdFindParty.Checked = $true } else { $rbDdChance.Checked = $true }
    }
  } catch { }
  # 저장된 커스텀 반복 설정 복원 (리스트/반복 방식/소진 대응. progress 는 UI에 표시하지 않고
  # 시작 시 판정합니다. 카테고리 복원이 위에서 먼저 실행되므로 이 위치가 안전 - 던전이면 라디오 복원)
  try {
    if ($cfg.PSObject.Properties['customRepeat'] -and $cfg.customRepeat) {
      $cr = $cfg.customRepeat
      $script:crLoading = $true
      try {
        $lvCrList.Items.Clear()
        if ($cr.PSObject.Properties['items']) {
          foreach ($crSavedItem in @($cr.items)) {
            if ($null -eq $crSavedItem) { continue }
            # 계약 밖 stage 값(직접 편집 등)은 행으로 넣지 않습니다 - 심층 로드(4890 부근)와
            # 같은 규칙 (2026-08-01 전수 점검: 일반 던전만 미검증이라 범위 밖 구역이 시작
            # 게이트(층 해석 불가 → 방어적 통과)를 지나 워커까지 전달될 수 있었음)
            if (([string]$crSavedItem.stage) -notmatch '^[12]-[123]$') { continue }
            # 구버전(계약 v1) config 항목에는 exhaustContinue/noDoubleSweep 가 없음 - 기본 false(멈춤)
            Add-CustomListRow -Difficulty ([string]$crSavedItem.difficulty) -Stage ([string]$crSavedItem.stage) `
              -Coin (ConvertTo-StrictBoolean $crSavedItem.coin $false) `
              -DoubleLoot (ConvertTo-StrictBoolean $crSavedItem.doubleLoot $false) `
              -ExhaustContinue (ConvertTo-StrictBoolean $crSavedItem.exhaustContinue $false) `
              -NoDoubleSweep (ConvertTo-StrictBoolean $crSavedItem.noDoubleSweep $false)
          }
        }
        Update-CustomListNumbers
        if ([string]$cr.listRepeat -eq 'count') { $rbCrCount.Checked = $true } else { $rbCrInfinite.Checked = $true }
        try { $numCrLaps.Value = [Math]::Min(999, [Math]::Max(1, [int]$cr.listRepeatCount)) } catch { $numCrLaps.Value = 1 }
        Update-CustomCoinTotalLabel
        # 선택 의도 복원: 던전이 아닌 카테고리로 저장돼 있어도 enabled 는 의도로 보존하고,
        # 던전/어비스 카테고리일 때 라디오를 실제로 켭니다 (사냥터는 커스텀 미지원).
        $script:customEnabledWish = $false
        if ($cr.PSObject.Properties['enabled'] -and (ConvertTo-StrictBoolean $cr.enabled $false)) { $script:customEnabledWish = $true }
        if ($script:customEnabledWish -and -not $rbCatHunting.Checked) { $rbCustomRepeat.Checked = $true }
      } finally { $script:crLoading = $false }
      # 복원된 리스트가 혼합이면 반복을 '횟수 1바퀴'로 즉시 고정 (저장은 다음 변경 때 반영)
      Update-CustomRepeatMixLock -Items @(Get-CustomItemsFromList) `
        -RbInfinite $rbCrInfinite -RbCount $rbCrCount -NumLaps $numCrLaps -StateKey 'cr'
    }
  } catch { $script:crLoading = $false }
  # 저장된 어비스 커스텀 반복 목록/반복 방식 복원. 진행 기록은 시작 시 지문과 함께 판정합니다.
  try {
    if ($cfg.PSObject.Properties['abyssCustomRepeat'] -and $cfg.abyssCustomRepeat) {
      $acr = $cfg.abyssCustomRepeat
      $script:crLoading = $true
      try {
        $lvAcrList.Items.Clear()
        $acrDifficultyChanges = @()
        if ($acr.PSObject.Properties['items']) {
          foreach ($acrSavedItem in @($acr.items)) {
            if ($null -eq $acrSavedItem) { continue }
            # 지금 고를 수 없는 난이도(게임에서 사라진 지옥 등)는 고를 수 있는 것으로 바꿔 올리고 아래에서 한 줄로 알립니다 (2026-12-23 사용자 결정)
            $acrSavedDifficulty = [string]$acrSavedItem.difficulty
            $acrUsableDifficulty = Resolve-AbyssDifficulty -Dungeon ([string]$acrSavedItem.dungeon) -Difficulty $acrSavedDifficulty `
              -Party ([string]$acrSavedItem.mode -eq 'party' -or [string]$acrSavedItem.mode -eq '함께하기')
            if ($acrUsableDifficulty -ne $acrSavedDifficulty) { $acrDifficultyChanges += "$acrSavedDifficulty → $acrUsableDifficulty" }
            # 옛 매칭 토큰 '파티(파티장)' 은 '파티장' 으로 바꿔 올립니다(그 밖의 값은 글자 그대로). 스키마 13 이전(2-0c)이 돌지 않는 갈래(이전
            # 저장 실패 · 되돌린 뒤 다시 새 버전)에서는 여기가 유일한 정규화입니다 - 빠지면 옛 토큰이 [시작] 저장으로 그대로 쓰여 시작 게이트가
            # 막거나(항목 2개 이상) 워커 항목 해석이 형식 오류로 받아 코드 1 로 끝납니다(항목 1개) (2026-12-10 ⑥b)
            Add-AbyssCustomListRow -Mode ([string]$acrSavedItem.mode) `
              -Difficulty $acrUsableDifficulty -Dungeon ([string]$acrSavedItem.dungeon) `
              -Matching (ConvertTo-AbyssCustomMatchingValue -Matching ([string]$acrSavedItem.matching))
          }
        }
        if ($acrDifficultyChanges.Count -gt 0) {
          Add-GuiLog "[안내] 어비스 커스텀 항목 $($acrDifficultyChanges.Count)개의 난이도를 지금 고를 수 있는 것으로 바꿨습니다 ($(@($acrDifficultyChanges | Select-Object -Unique) -join ' · '))"
        }
        Update-AbyssCustomListNumbers
        if ([string]$acr.listRepeat -eq 'count') { $rbAcrCount.Checked = $true } else { $rbAcrInfinite.Checked = $true }
        try { $numAcrLaps.Value = [Math]::Min(999, [Math]::Max(1, [int]$acr.listRepeatCount)) } catch { $numAcrLaps.Value = 1 }
        $numAcrLaps.Enabled = $rbAcrCount.Checked
      } finally { $script:crLoading = $false }
      # 복원된 리스트 기준으로 방식·매칭 입력 잠금을 맞춥니다 (파티 찾기·파티장 리스트는 다섯 다, 섞을 수 있는 리스트는 파티 찾기·파티장만)
      Update-AbyssInputLock
    }
  } catch { $script:crLoading = $false }
  # 저장된 심층 커스텀 반복 목록/반복 방식 복원. 진행 기록은 시작 시 지문과 함께 판정합니다.
  try {
    if ($cfg.PSObject.Properties['deepCustomRepeat'] -and $cfg.deepCustomRepeat) {
      $dcr = $cfg.deepCustomRepeat
      $script:crLoading = $true
      try {
        $lvDcrList.Items.Clear()
        if ($dcr.PSObject.Properties['items']) {
          foreach ($dcrSavedItem in @($dcr.items)) {
            if ($null -eq $dcrSavedItem) { continue }
            # 계약 밖 stage 값(직접 편집 등)은 행으로 넣지 않습니다 - 내부 형식('1-1'~'2-3')만 인정
            # (리뷰 지적: D 접두 검사만으로는 'D3-1' 같은 범위 밖 값이 통과해 워커 파싱에서 실패)
            $dcrSavedStage = [string]$dcrSavedItem.stage
            if ($dcrSavedStage -notmatch '^[12]-[123]$') { continue }
            $dcrSavedCoin = ConvertTo-StrictBoolean $dcrSavedItem.coin $false
            Add-DeepCustomListRow -Stage $dcrSavedStage -Coin $dcrSavedCoin `
              -ExhaustContinue ($dcrSavedCoin -and (ConvertTo-StrictBoolean $dcrSavedItem.exhaustContinue $false))
          }
        }
        Update-DeepCustomListNumbers
        if ([string]$dcr.listRepeat -eq 'count') { $rbDcrCount.Checked = $true } else { $rbDcrInfinite.Checked = $true }
        try { $numDcrLaps.Value = [Math]::Min(999, [Math]::Max(1, [int]$dcr.listRepeatCount)) } catch { $numDcrLaps.Value = 1 }
        $numDcrLaps.Enabled = $rbDcrCount.Checked
        Update-DeepTributeTotalLabel
      } finally { $script:crLoading = $false }
      # 복원된 리스트가 혼합이면 반복을 '횟수 1바퀴'로 즉시 고정 (저장은 다음 변경 때 반영)
      Update-CustomRepeatMixLock -Items @(Get-DeepCustomItemsFromList) `
        -RbInfinite $rbDcrInfinite -RbCount $rbDcrCount -NumLaps $numDcrLaps -StateKey 'dcr'
    }
  } catch { $script:crLoading = $false }
  # 저장된 생활(채집) 커스텀 반복 목록/반복 방식 복원. 진행 기록은 시작 시 지문과 함께 판정합니다.
  # 심층과 달리 '혼합 리스트 1바퀴 고정'은 적용하지 않습니다 (생활은 스킬을 섞어도 무제약)
  try {
    if ($cfg.PSObject.Properties['lifeCustomRepeat'] -and $cfg.lifeCustomRepeat) {
      $lcr = $cfg.lifeCustomRepeat
      $script:crLoading = $true
      try {
        $lvLcrList.Items.Clear()
        if ($lcr.PSObject.Properties['items']) {
          foreach ($lcrSavedItem in @($lcr.items)) {
            if ($null -eq $lcrSavedItem) { continue }
            # 계약 밖 값(직접 편집 등)은 행으로 넣지 않습니다 - 모르는 스킬 Id 나 빈 대상은
            # 워커가 스킬 창에서 찾지 못해 그 항목 차례에 반드시 멈춥니다
            $lcrSavedSkill = [string]$lcrSavedItem.skill
            $lcrSavedTarget = [string]$lcrSavedItem.target
            if ([string]::IsNullOrWhiteSpace($lcrSavedSkill) -or [string]::IsNullOrWhiteSpace($lcrSavedTarget)) { continue }
            if ([string](Get-LifeSkillNameById -Id $lcrSavedSkill) -eq $lcrSavedSkill) { continue }
            $lcrSavedCount = 1
            try { $lcrSavedCount = [int]$lcrSavedItem.count } catch { $lcrSavedCount = 1 }
            if ($lcrSavedCount -lt 1) { $lcrSavedCount = 1 }
            if ($lcrSavedCount -gt 99) { $lcrSavedCount = 99 }
            Add-LifeCustomListRow -Skill $lcrSavedSkill -Target $lcrSavedTarget -Count $lcrSavedCount
          }
        }
        Update-LifeCustomListNumbers
        if ([string]$lcr.listRepeat -eq 'count') { $rbLcrCount.Checked = $true } else { $rbLcrInfinite.Checked = $true }
        try { $numLcrLaps.Value = [Math]::Min(999, [Math]::Max(1, [int]$lcr.listRepeatCount)) } catch { $numLcrLaps.Value = 1 }
        $numLcrLaps.Enabled = $rbLcrCount.Checked
        Update-LifeCustomTotalLabel
      } finally { $script:crLoading = $false }
    }
  } catch { $script:crLoading = $false }
  # 랜덤 진행 토글 복원 (3섹션 - JSON 불리언만 인정. 프로그램적 변경은 crLoading 가드로
  # 저장 이벤트 억제, 복원 후 층 혼합 게이트를 다시 계산합니다)
  $script:crLoading = $true
  try {
    try { $chkCrRandom.Checked = (Get-CustomRandomOrderEnabled -Node $cfg.customRepeat) } catch { }
    try { $chkAcrRandom.Checked = (Get-CustomRandomOrderEnabled -Node $cfg.abyssCustomRepeat) } catch { }
    try { $chkDcrRandom.Checked = (Get-CustomRandomOrderEnabled -Node $cfg.deepCustomRepeat) } catch { }
    try { $chkLcrRandom.Checked = (Get-CustomRandomOrderEnabled -Node $cfg.lifeCustomRepeat) } catch { }
  } finally { $script:crLoading = $false }
  Update-CustomRandomToggleStyle -Toggle $chkCrRandom
  Update-CustomRandomToggleStyle -Toggle $chkAcrRandom
  Update-CustomRandomToggleStyle -Toggle $chkDcrRandom
  Update-CustomRandomToggleStyle -Toggle $chkLcrRandom
  Update-CustomRandomMixGate -Toggle $chkCrRandom -Items @(Get-CustomItemsFromList) -SectionName 'customRepeat'
  Update-CustomRandomMixGate -Toggle $chkDcrRandom -Items @(Get-DeepCustomItemsFromList) -SectionName 'deepCustomRepeat'
  # 저장된 난이도 복원 (없거나 빈 값이면 '게임 그대로'). 지금 그 던전에서 고를 수 없는 난이도(게임에서 사라진 지옥 등)는 고를 수 있는 것으로 바꾸고
  # 한 줄로 알립니다 (2026-12-23 사용자 결정). 던전과 입장 방식을 먼저 복원한 뒤라야 난이도 목록이 맞습니다
  try {
    $savedDifficulty = [string]$cfg.dungeons.difficulty
    $usableDifficulty = Resolve-AbyssDifficulty -Dungeon $savedDungeon -Difficulty $savedDifficulty -Party ([bool]$rbModeParty.Checked)
    $cboDifficulty.SelectedItem = $usableDifficulty
    if ($savedDifficulty -and $usableDifficulty -ne $savedDifficulty) {
      Add-GuiLog "[안내] 저장된 어비스 난이도를 지금 고를 수 있는 것으로 바꿨습니다 ('$savedDifficulty' → '$usableDifficulty')"
    }
  } catch { $cboDifficulty.SelectedIndex = 0 }
  try { $numClearWait.Value = [int]$cfg.timeoutsSeconds.dungeonClear } catch { }
  try { $numCount.Value = [int]$cfg.repeat.defaultCount } catch { }
  # 반복 모드/종료 시각 복원 (숫자만 복원하면 화면과 실제 동작이 어긋납니다 - 10차 점검).
  # 시간 지정은 **오늘 그 시각**으로 되살리되, 이미 지난 시각이면 무한으로 되돌리고 알립니다
  # (그대로 두면 시작하자마자 '지정 시간 도달'로 멈춰 이유를 알기 어렵습니다).
  try {
    $savedUntil = [string]$cfg.repeat.untilTime
    if ($savedUntil -match '^\d{1,2}:\d{2}$') {
      $parsedUntil = [datetime]::ParseExact($savedUntil, 'H:mm', $null)
      $dtpUntil.Value = (Get-Date).Date.AddHours($parsedUntil.Hour).AddMinutes($parsedUntil.Minute)
    }
  } catch { }
  # ★★ [커스텀 반복] 라디오도 **같은 GroupBox($grpRepeat) 소속**이라, 여기서 무한/횟수/시간
  #   중 하나를 켜면 WinForms 자동 배타로 **커스텀 선택이 풀립니다.** 게다가 그
  #   CheckedChanged 가 $script:customEnabledWish 까지 $false 로 덮어 복구 경로마저 끊고,
  #   이후 저장이 config 의 customRepeat.enabled=false 를 디스크에 굳힙니다.
  #   그러면 커스텀 반복을 켜 둔 사용자가 컨트롤 패널을 껐다 켤 때마다 **조용히 단일 콘텐츠
  #   무한 반복으로 돌아갑니다** - 리스트가 통째로 무시되는 배포 차단급 회귀입니다.
  #   (2026-08-10 11차 점검. 10차에 넣은 이 복원이 만든 것이고, 실제 WinForms 하네스로
  #    4가지 저장값 전부에서 재현했습니다. 프로젝트가 8590 부근에서 같은 배타 문제를 이미
  #    crSwitching 가드로 다루고 있었는데 새 코드가 그 교훈을 비껴갔습니다.)
  #   → 커스텀이 선택돼 있으면 상단 모드 복원을 **건너뜁니다.** 커스텀 반복 자체가 이 그룹의
  #     네 번째 모드이므로, 그때는 복원할 '상단 모드'가 없는 것이 맞습니다.
  if (-not $rbCustomRepeat.Checked) {
    try {
      switch ([string]$cfg.repeat.mode) {
        'count' { $rbCount.Checked = $true }
        'time' {
          if ($dtpUntil.Value -gt (Get-Date)) { $rbTime.Checked = $true }
          else {
            $rbInfinite.Checked = $true
            Add-GuiLog "[안내] 저장된 종료 시각($($dtpUntil.Value.ToString('HH:mm')))이 이미 지나 '무한 반복'으로 되돌렸습니다 - 필요하면 다시 지정해 주세요."
          }
        }
        default { $rbInfinite.Checked = $true }
      }
    } catch { }
  }
  try { $numFontSize.Value = [int]$cfg.ui.logFontSize } catch { }
  # 탭 토글 상태 복원 (2026-08-04 시안 - 기본 둘 다 접힘. JSON 불리언만 인정 - 리뷰 조건.
  # 프로그램적 체크 변경의 CheckedChanged 저장은 uiReady 가드가 막음)
  try { $chkTabSettings.Checked = ConvertTo-StrictBoolean $cfg.ui.settingsOpen $false } catch { }
  try { $chkTabLog.Checked = ConvertTo-StrictBoolean $cfg.ui.logOpen $false } catch { }
  # 화면 색 저장값 (2026-11-12 다크 모드 - 이 함수의 마지막 문장). 시작 갱신 뒤 이 값이 다크면 창을 띄우기 전에 아이콘 클릭과 같은 전환을
  # 1회 탑니다(저장 없음). 어떤 값에도 예외가 없어(ConvertTo-UiTheme) 감싸지 않습니다. config 를 못 읽어 위에서 일찍 끝나면 라이트 그대로
  $script:uiThemeAtStart = ConvertTo-UiTheme $cfg.ui.theme
}

function Save-SettingsFromUi {
  $cfg = Read-Config
  if (-not $cfg) {
    # 복구 방법까지 알려 줍니다. 파일이 깨지면 런처는 '파일이 있으니 정상'으로 보고 기본
    # config 를 다시 추출하지 않고, 저장도 읽기가 선행이라 계속 실패합니다. 그러면 [시작]을
    # 눌러도 로그 한 줄만 남고 영영 시작되지 않는데 화면 어디에도 복구 안내가 없었습니다
    # (2026-08-10 8차 점검). 파일을 지우면 다음 실행에서 기본값으로 다시 만들어집니다.
    $causeText = $(if ($script:configReadError) { " (원인: $($script:configReadError))" } else { '' })
    Add-GuiLog "[오류] config.json 을 읽지 못해 저장할 수 없습니다.$causeText"
    Add-GuiLog "[안내] 복구 방법: 컨트롤 패널을 끄고 '$configPath' 파일을 지운 뒤 다시 실행하면 기본 설정으로 새로 만들어집니다 (설정은 초기화됩니다)."
    return $false
  }
  $spaceEntry = Get-KeyEntry $cfg 32
  $foodEntry = Get-KeyEntry $cfg 66
  if ($spaceEntry) { $spaceEntry.enabled = [bool]$chkSpace.Checked }
  if ($foodEntry) { $foodEntry.enabled = [bool]$chkFood.Checked }
  # 자동부활(불사의 가루) 설정 저장. revive 항목이 없던 예전 config 에는 새로 만들어 기록합니다.
  if ($cfg.PSObject.Properties['revive']) {
    if ($cfg.revive.PSObject.Properties['enabled']) { $cfg.revive.enabled = [bool]$chkRevive.Checked }
    else { $cfg.revive | Add-Member -NotePropertyName 'enabled' -NotePropertyValue ([bool]$chkRevive.Checked) }
    # 거점 부활 상한 - 속성만 갱신·추가 (revive 객체 교체 금지: key/resumeKey/설명 키 보존 - 설계 리뷰 조건). 체크 해제여도 값은 저장
    if ($cfg.revive.PSObject.Properties['checkpointReviveLimit']) { $cfg.revive.checkpointReviveLimit = [int]$numCheckpointLimit.Value }
    else { $cfg.revive | Add-Member -NotePropertyName 'checkpointReviveLimit' -NotePropertyValue ([int]$numCheckpointLimit.Value) }
  } else {
    $cfg | Add-Member -NotePropertyName 'revive' -NotePropertyValue ([pscustomobject]@{
      '_설명'  = '던전에서 캐릭터가 행동불능(사망)이 되면 자동으로 부활하는 기능입니다.'
      enabled  = [bool]$chkRevive.Checked
      key      = 82
      checkpointReviveLimit = [int]$numCheckpointLimit.Value   # 거점 부활 상한 - UI 값 (2026-09-25 키 신설, schema 10 / 09-26 GUI 노출)
    })
  }
  # 탭 토글(설정/로그 표시) 상태도 최종 병합 - 즉시 저장(Save-UiToggleState)과 별개로 시작 시
  # 저장 경로에서도 두 값을 함께 보존합니다 (리뷰 조건)
  if (-not $cfg.PSObject.Properties['ui']) {
    $cfg | Add-Member -NotePropertyName 'ui' -NotePropertyValue ([pscustomobject]@{})
  }
  foreach ($togglePair in @(, @('settingsOpen', [bool]$chkTabSettings.Checked)) + @(, @('logOpen', [bool]$chkTabLog.Checked))) {
    if ($cfg.ui.PSObject.Properties[[string]$togglePair[0]]) { $cfg.ui.([string]$togglePair[0]) = [bool]$togglePair[1] }
    else { $cfg.ui | Add-Member -NotePropertyName ([string]$togglePair[0]) -NotePropertyValue ([bool]$togglePair[1]) }
  }
  # 어시스트 자동 켜기 설정 저장. assist 항목이 없던 예전 config 에는 새로 만들어 기록합니다.
  if ($cfg.PSObject.Properties['assist']) {
    if ($cfg.assist.PSObject.Properties['autoEnable']) { $cfg.assist.autoEnable = [bool]$chkAssist.Checked }
    else { $cfg.assist | Add-Member -NotePropertyName 'autoEnable' -NotePropertyValue ([bool]$chkAssist.Checked) }
  } else {
    $cfg | Add-Member -NotePropertyName 'assist' -NotePropertyValue ([pscustomobject]@{
      '_설명'    = '전투 중 우측 ASSIST(어시스트 모드) 토글이 꺼져 있으면 자동으로 켜는 기능입니다.'
      autoEnable = [bool]$chkAssist.Checked
      key        = 72
    })
  }
  # 창 자동 정렬과 가림 대응(가려지면 기다렸다가 올리기)은 안정 동작의 핵심이라 항상 켜둡니다.
  # 게임을 올리는 것은 "실제로 가려짐 + 손을 뗀 지 정한 초(focus.onlyWhenUserIdleSeconds)가 지남"일 때만이라 성가실 일이 없습니다.
  # 아래 섹션들은 구버전/수동 편집 config 에 없을 수 있으므로, 없으면 만들어 넣어 저장이 죽지 않게 합니다.
  if (-not $cfg.PSObject.Properties['window']) { $cfg | Add-Member -NotePropertyName 'window' -NotePropertyValue ([pscustomobject]@{}) }
  if ($cfg.window.PSObject.Properties['normalize']) { $cfg.window.normalize = $true }
  else { $cfg.window | Add-Member -NotePropertyName 'normalize' -NotePropertyValue $true }
  # 창 크기 모드: GUI 는 nearest(사용자 크기 유지 + 비율 보정)를 사용합니다.
  # '권장 창 모드' 버튼은 즉시 1회 적용 방식이라 상시 모드가 필요 없습니다.
  # (과거 체크박스 시절 저장된 recommended 는 nearest 로 되돌리고, 직접 적은 fixed 는 유지)
  if ($cfg.window.PSObject.Properties['mode']) {
    if ([string]$cfg.window.mode -eq 'recommended') { $cfg.window.mode = 'nearest' }
  } else {
    $cfg.window | Add-Member -NotePropertyName 'mode' -NotePropertyValue 'nearest'
  }
  # RDP 자동 전환은 config 값(rdp.autoConsoleRedirect)을 존중합니다. false 로 바꾸면
  # 다음 시작/저장 때 예약 작업이 제거됩니다 (config 주석의 안내와 동작을 일치시킴).
  if (-not $cfg.PSObject.Properties['rdp']) { $cfg | Add-Member -NotePropertyName 'rdp' -NotePropertyValue ([pscustomobject]@{}) }
  if (-not $cfg.rdp.PSObject.Properties['autoConsoleRedirect']) { $cfg.rdp | Add-Member -NotePropertyName 'autoConsoleRedirect' -NotePropertyValue $true }
  # 가림 복구 주기: 문서대로 '0 = 기능 끄기'를 허용합니다. 키가 아예 없을 때만 기본 8초를 넣습니다.
  if (-not $cfg.PSObject.Properties['focus']) { $cfg | Add-Member -NotePropertyName 'focus' -NotePropertyValue ([pscustomobject]@{}) }
  if (-not $cfg.focus.PSObject.Properties['refocusEverySeconds']) { $cfg.focus | Add-Member -NotePropertyName 'refocusEverySeconds' -NotePropertyValue 8 }
  # 게임을 올리기까지의 초 - 속성만 갱신·추가 (focus 객체 교체 금지: 다시 올리는 주기와 설명 키 보존)
  if ($cfg.focus.PSObject.Properties['onlyWhenUserIdleSeconds']) { $cfg.focus.onlyWhenUserIdleSeconds = [int]$numRaiseIdle.Value }
  else { $cfg.focus | Add-Member -NotePropertyName 'onlyWhenUserIdleSeconds' -NotePropertyValue ([int]$numRaiseIdle.Value) }
  if (-not $cfg.PSObject.Properties['timeoutsSeconds']) { $cfg | Add-Member -NotePropertyName 'timeoutsSeconds' -NotePropertyValue ([pscustomobject]@{}) }
  if ($cfg.timeoutsSeconds.PSObject.Properties['dungeonClear']) { $cfg.timeoutsSeconds.dungeonClear = [int]$numClearWait.Value }
  else { $cfg.timeoutsSeconds | Add-Member -NotePropertyName 'dungeonClear' -NotePropertyValue ([int]$numClearWait.Value) }
  if (-not $cfg.PSObject.Properties['repeat']) { $cfg | Add-Member -NotePropertyName 'repeat' -NotePropertyValue ([pscustomobject]@{}) }
  if ($cfg.repeat.PSObject.Properties['defaultCount']) { $cfg.repeat.defaultCount = [int]$numCount.Value }
  else { $cfg.repeat | Add-Member -NotePropertyName 'defaultCount' -NotePropertyValue ([int]$numCount.Value) }
  # ★ 숫자만 저장하고 **모드(무한/횟수/시간)** 는 저장하지 않던 것을 함께 저장합니다.
  #   그러면 다시 켰을 때 칸에는 '50' 이 그대로 보이는데 실제로는 무한 반복이라,
  #   사용자가 '50회로 맞춰 뒀다'고 믿은 채 밤새 도는 상태가 됩니다 (2026-08-10 10차 점검).
  # 커스텀 반복이 선택된 동안에는 상단 모드가 전부 꺼져 있습니다(같은 라디오 그룹).
  # 그때 'infinite' 로 덮어쓰면 사용자가 커스텀을 껐을 때 원래 쓰던 '횟수 50' 이 사라집니다.
  # → 커스텀 중에는 **마지막 비커스텀 모드를 그대로 보존**합니다 (2026-08-10 11차 점검).
  if (-not $rbCustomRepeat.Checked) {
    $repeatMode = $(if ($rbCount.Checked) { 'count' } elseif ($rbTime.Checked) { 'time' } else { 'infinite' })
    if ($cfg.repeat.PSObject.Properties['mode']) { $cfg.repeat.mode = $repeatMode }
    else { $cfg.repeat | Add-Member -NotePropertyName 'mode' -NotePropertyValue $repeatMode }
  } elseif (-not $cfg.repeat.PSObject.Properties['mode']) {
    $cfg.repeat | Add-Member -NotePropertyName 'mode' -NotePropertyValue 'infinite'
  }
  $repeatUntil = $dtpUntil.Value.ToString('HH:mm')
  if ($cfg.repeat.PSObject.Properties['untilTime']) { $cfg.repeat.untilTime = $repeatUntil }
  else { $cfg.repeat | Add-Member -NotePropertyName 'untilTime' -NotePropertyValue $repeatUntil }

  # 선택된 던전을 config 에 기록 (워커가 이 이름의 카드를 목록에서 찾음). 시즌 표기는 떼고 이름만 씁니다
  $dungeonName = ConvertFrom-AbyssDungeonLabel -Label ([string]$cboDungeon.SelectedItem)
  $modeValue = 'solo'
  if ($rbModeParty.Checked) { $modeValue = 'party' }
  # 선택된 난이도 ('' = 게임 그대로, 난이도 클릭 안 함)
  $difficultyValue = ''
  if ($cboDifficulty.SelectedIndex -gt 0 -and $cboDifficulty.SelectedItem) {
    $difficultyValue = [string]$cboDifficulty.SelectedItem
  }
  # 콘텐츠 카테고리 저장 (abyss = 어비스 / dungeon = 던전 / deepdungeon = 심층던전 / hunting = 사냥터)
  $categoryValue = 'abyss'
  if ($rbCatDungeon.Checked) { $categoryValue = 'dungeon' }
  elseif ($rbCatDeep.Checked) { $categoryValue = 'deepdungeon' }
  elseif ($rbCatHunting.Checked) { $categoryValue = 'hunting' }
  if ($cfg.PSObject.Properties['contentCategory']) { $cfg.contentCategory = $categoryValue }
  else { $cfg | Add-Member -NotePropertyName 'contentCategory' -NotePropertyValue $categoryValue }
  # 대분류(전투/생활) 저장 (v2.0.0. contentCategory 는 전투 하위 선택이므로 그대로 두고
  # 별도 키로 저장 - 리뷰 조건 F)
  if ($cfg.PSObject.Properties['mainCategory']) { $cfg.mainCategory = [string]$script:mainCategory }
  else { $cfg | Add-Member -NotePropertyName 'mainCategory' -NotePropertyValue ([string]$script:mainCategory) }
  # 생활 설정 저장 (skill 은 안정 Id, target 은 게임 용어 표시명 그대로 - 설계 합의).
  # 섹션이 이미 있으면 객체 교체가 아니라 값 6개만 갱신합니다 - 교체하면 config.json 의
  # '_설명' 안내 키와 향후 워커 키가 저장 한 번에 삭제됨 (리뷰 지적)
  $lifeSkillSave = $script:lifeSkills[$script:lifeSkillIndex]
  $lifeTargetsSave = @($lifeSkillSave.Targets)
  $lifeValues = @{
    content   = $(if ($rbLifeProcess.Checked) { 'process' } else { 'gather' })
    skill     = [string]$lifeSkillSave.Id
    target    = $(if ($script:lifeTargetIndex -lt $lifeTargetsSave.Count) { [string]$lifeTargetsSave[$script:lifeTargetIndex] } else { '' })
    gatherWaitSeconds = [int]$numGatherWait.Value
  }
  if (-not $cfg.PSObject.Properties['life']) {
    $cfg | Add-Member -NotePropertyName 'life' -NotePropertyValue ([pscustomobject]@{
      '_설명' = "'생활' 대분류 설정입니다 (v2.0.0 - 채집은 낚시를 제외한 8종 지원. 낚시·가공은 개발 중)"
    })
  }
  foreach ($lifeKey in @('content', 'skill', 'target', 'gatherWaitSeconds')) {
    if ($cfg.life.PSObject.Properties[$lifeKey]) { $cfg.life.$lifeKey = $lifeValues[$lifeKey] }
    else { $cfg.life | Add-Member -NotePropertyName $lifeKey -NotePropertyValue $lifeValues[$lifeKey] }
  }
  # 기타(냥코인 뽑기) 설정 저장 (2026-08-15 - 생활과 같은 '값만 갱신' 방식)
  $etcValues = @{
    content          = 'catMerchant'
    nyanTargetCoins  = [int64]$numEtcTarget.Value
    goldLimitEnabled = [bool]$chkEtcGoldLimit.Checked
    goldLimitGold    = [int64]$numEtcGoldLimit.Value
  }
  if (-not $cfg.PSObject.Properties['etc']) {
    $cfg | Add-Member -NotePropertyName 'etc' -NotePropertyValue ([pscustomobject]@{
      '_설명' = "'기타' 대분류 설정입니다 (2026-08-15 - 고양이 상인 냥코인 뽑기)"
    })
  }
  foreach ($etcKey in @('content', 'nyanTargetCoins', 'goldLimitEnabled', 'goldLimitGold')) {
    if ($cfg.etc.PSObject.Properties[$etcKey]) { $cfg.etc.$etcKey = $etcValues[$etcKey] }
    else { $cfg.etc | Add-Member -NotePropertyName $etcKey -NotePropertyValue $etcValues[$etcKey] }
  }
  # 던전 설정 저장 (전체 자동화: 선택 → 옵션 → 입장 → 클리어 → 다시 하기 반복)
  $ndSettings = [pscustomobject]@{
    '_설명'       = "'던전' 카테고리 전용 설정입니다 (던전 전체 자동화 - 은동전/더블 루팅/매칭 포함)"
    difficulty    = $(if ($rbNdVeryHard.Checked) { '매우 어려움' } elseif ($rbNdHard.Checked) { '어려움' } else { '일반' })
    stage         = [string]$cboNdStage.SelectedItem
    useSilverCoin = [bool]$chkNdCoin.Checked
    doubleLoot    = [bool]($chkNdCoin.Checked -and $chkNdDoubleLoot.Checked)
    '_continueWithoutCoin' = '동전 소진 시(잔량 10 미만): true=미사용으로 진행 / false=멈춤'
    continueWithoutCoin = [bool]($chkNdCoin.Checked -and $rbNdExhaustGo.Checked)
    '_continueSweepOnly' = '더블 루팅 불가 시(잔량 10~19): true=소탕만 진행 / false=멈춤'
    continueSweepOnly   = [bool]($chkNdCoin.Checked -and $chkNdDoubleLoot.Checked -and $rbNdNoDoubleSweep.Checked)
    matching      = $(if ($rbNdChance.Checked) { '우연한 만남' } else { '파티찾기' })
  }
  if ($cfg.PSObject.Properties['normalDungeon']) { $cfg.normalDungeon = $ndSettings }
  else { $cfg | Add-Member -NotePropertyName 'normalDungeon' -NotePropertyValue $ndSettings }
  # 심층던전 설정 저장 (던전과 동일 흐름 - 재화만 마족공물. '매우 어려움' = 주간 단일 구역 반복)
  $ddSettings = [pscustomobject]@{
    '_설명'      = "'심층던전' 카테고리 전용 설정입니다 (던전과 동일 흐름 - 재화만 마족공물(어려움 1개/매우 어려움 2개), 더블 루팅 없음. difficulty '매우 어려움'은 주간 단일 구역 반복 - stage 는 무시하고 화면의 매우 어려움 구역을 자동 채택합니다)"
    difficulty   = $(if ($rbDdWeeklyVeryHard.Checked) { '매우 어려움' } else { '어려움' })
    stage        = (Get-DeepStageInternal -Display ([string]$cboDdStage.SelectedItem))
    useTribute   = [bool]$chkDdTribute.Checked
    '_continueWithoutTribute' = '공물 소진 시(잔량 부족): true=미사용으로 진행 / false=멈춤'
    continueWithoutTribute = [bool]($chkDdTribute.Checked -and $rbDdExhaustGo.Checked)
    matching     = $(if ($rbDdChance.Checked) { '우연한 만남' } else { '파티찾기' })
  }
  if ($cfg.PSObject.Properties['deepDungeon']) { $cfg.deepDungeon = $ddSettings }
  else { $cfg | Add-Member -NotePropertyName 'deepDungeon' -NotePropertyValue $ddSettings }
  # 사냥터 설정 저장 (특정 사냥터에 매이지 않음 - 원하는 사냥터 첫 화면을 열어 두고 시작)
  $htSettings = [pscustomobject]@{
    '_설명'      = "'사냥터' 카테고리 설정입니다. 원하는 사냥터의 첫 화면을 열어 두고 시작하면 어느 사냥터든 동작합니다. 은동전 사용(useOffering)을 켜야 시작할 수 있습니다 (한 판에 은동전 10개)"
    difficulty   = $(if ($rbHtVeryHard.Checked) { '매우 어려움' } elseif ($rbHtHard.Checked) { '어려움' } else { '일반' })
    useOffering  = [bool]$chkHtCoin.Checked
    doubleLoot   = [bool]($chkHtCoin.Checked -and $chkHtDoubleLoot.Checked)
    '_continueSweepOnly' = 'true면 은동전이 10~19개(더블 루팅 불가, 소탕은 가능)일 때 더블 루팅만 끄고 소탕(10개)으로 계속합니다. false면 더블 루팅을 켠 경우 그때 사냥터에서 나가고 자동화를 마칩니다. 10개 미만이면 옵션과 무관하게 나가고 마칩니다'
    continueSweepOnly   = [bool]($chkHtCoin.Checked -and $chkHtDoubleLoot.Checked -and $chkHtLootFallback.Checked)
    matching     = $(if ($rbHtDirect.Checked) { '바로 입장' } else { '파티찾기' })
  }
  if ($cfg.PSObject.Properties['huntingGround']) { $cfg.huntingGround = $htSettings }
  else { $cfg | Add-Member -NotePropertyName 'huntingGround' -NotePropertyValue $htSettings }
  # 어비스 매칭 3값 + 파티 역할 (2026-12-10 ⑥b - 매칭 '파티(파티장)'·'파티(파티원)' 을 매칭 '파티' + dungeons.partyRole 로 나눔).
  # 역할은 매칭과 무관하게 늘 씁니다 - 숨긴 역할도 보존해 다음에 '파티' 를 고르면 그대로 보이게 합니다.
  $abyssMatchingValue = '우연한 만남'
  if ($rbAbyssFindParty.Checked) { $abyssMatchingValue = '파티찾기' }
  elseif ($rbAbyssParty.Checked) { $abyssMatchingValue = '파티' }
  $abyssPartyRoleValue = $(if ($rbAbyssRoleMember.Checked) { 'member' } else { 'leader' })
  if ($cfg.PSObject.Properties['dungeons']) {
    $cfg.dungeons.selected = $dungeonName
    if ($cfg.dungeons.PSObject.Properties['mode']) { $cfg.dungeons.mode = $modeValue }
    else { $cfg.dungeons | Add-Member -NotePropertyName 'mode' -NotePropertyValue $modeValue }
    if ($cfg.dungeons.PSObject.Properties['difficulty']) { $cfg.dungeons.difficulty = $difficultyValue }
    else { $cfg.dungeons | Add-Member -NotePropertyName 'difficulty' -NotePropertyValue $difficultyValue }
    if ($cfg.dungeons.PSObject.Properties['matching']) { $cfg.dungeons.matching = $abyssMatchingValue }
    else { $cfg.dungeons | Add-Member -NotePropertyName 'matching' -NotePropertyValue $abyssMatchingValue }
    # partyRole 도 같은 꼴(있으면 대입 · 없으면 Add-Member)로 씁니다 - 스키마 13 이전이 돌지 않은 파일(이전 저장 실패 세션의 스키마 12 등)에는
    # 키가 없어, 대입만 두면 matching '파티' 만 쓰이고 워커가 없는 역할을 기본 'leader' 로 읽어 파티원 PC 를 파티장으로 봅니다 (2026-12-10 ⑥b)
    if ($cfg.dungeons.PSObject.Properties['partyRole']) { $cfg.dungeons.partyRole = $abyssPartyRoleValue }
    else { $cfg.dungeons | Add-Member -NotePropertyName 'partyRole' -NotePropertyValue $abyssPartyRoleValue }
    # 과도기 버전이 남긴 partyState 키는 더 이상 쓰지 않으므로 제거합니다 (매칭에 통합)
    if ($cfg.dungeons.PSObject.Properties['partyState']) { $cfg.dungeons.PSObject.Properties.Remove('partyState') }
    if ($cfg.dungeons.PSObject.Properties['_partyState']) { $cfg.dungeons.PSObject.Properties.Remove('_partyState') }
  } else {
    # 예전 config 에는 dungeons 항목이 없으므로 새로 만듭니다
    $cfg | Add-Member -NotePropertyName 'dungeons' -NotePropertyValue ([pscustomobject]@{
        selected   = $dungeonName
        mode       = $modeValue
        difficulty = $difficultyValue
        matching   = $abyssMatchingValue
        partyRole  = $abyssPartyRoleValue
      })
  }
  # 커스텀 반복 설정도 같은 config 객체에 함께 동기화합니다 (progress 는 보존 -
  # 별도 Read/Save 를 하면 아래 Save-Config 가 되돌려 덮어쓰므로 반드시 이 객체에 병합)
  Set-CustomRepeatOnConfig -Config $cfg
  Set-AbyssCustomRepeatOnConfig -Config $cfg
  Set-DeepCustomRepeatOnConfig -Config $cfg
  Set-LifeCustomRepeatOnConfig -Config $cfg

  try {
    Save-Config $cfg
  } catch {
    Add-GuiLog "[오류] config.json 저장 실패: $($_.Exception.Message)"
    return $false
  }
  return $true
}

function Set-UiRunning {
  param([bool]$IsRunning)
  # 실행 시작 시 진행 중 슬라이드 정리 (상세 Enabled 스냅샷이 오버레이/잠금 상태를 뜨지 않게 -
  # 리뷰 권고. 생활에서는 시작이 차단되지만 향후 생활 실행 대비 방어).
  # 일반 Stop(UI 복원 포함)이어야 함 - SkipUiRefresh 면 화살표 false 가 스냅샷에 저장돼
  # 실행 종료 후 영구 비활성 (리뷰 지적)
  if ($IsRunning -and $script:lifeSlideActive) { Stop-LifeSlideNow }
  $script:running = $IsRunning
  # 랜덤 진행 표시 복원 - 모든 정지 경로가 이 함수를 지나므로 여기서 한 번에 처리
  if (-not $IsRunning) { Restore-CustomListRegisteredView }
  # 시작 버튼은 '미실행 + 사용 승인'의 합성 조건 (실행 종료 후에도 미승인이면 잠금 유지)
  $btnStart.Enabled = (-not $IsRunning) -and (Test-ApprovalAllowsStart)
  # 대분류(전투/생활) 전환은 실행 중 잠금 - 전투 실행 중 생활 화면으로 바뀌면 상세/설정
  # 표시가 실행 내용과 어긋남 (리뷰 조건 C. 미승인 시 잠금은 Update-ApprovalUi 담당)
  $btnCatBattle.Enabled = (-not $IsRunning) -and (Test-ApprovalAllowsStart)
  $btnCatLife.Enabled = (-not $IsRunning) -and (Test-ApprovalAllowsStart)
  $btnCatEtc.Enabled = (-not $IsRunning) -and (Test-ApprovalAllowsStart)
  # 해/달 아이콘도 실행 중 잠금 - 도는 동안 화면 전체를 다시 칠하지 않게 (미승인 · 승인 조회 중은 잠그지 않음 - 2026-11-12 다크 모드)
  $btnThemeToggle.Enabled = -not $IsRunning
  $btnSafeStop.Enabled = $IsRunning
  $btnKill.Enabled = $IsRunning
  # 대기 중에는 시작만, 실행 중에는 중지 2개만 표시 (시작 자리에 중지가 나타남 - 오클릭 방지)
  $btnStart.Visible = -not $IsRunning
  $btnSafeStop.Visible = $IsRunning
  $btnKill.Visible = $IsRunning
  $grpRepeat.Enabled = -not $IsRunning
  $grpContent.Enabled = -not $IsRunning
  # 콘텐츠 상세는 그룹 통째 잠금이 아니라 '자식 개별 잠금': 커스텀 리스트 3개는 실행 중에도
  # 살려 둬 스크롤로 진행 항목을 볼 수 있게 합니다 (2026-08-04 사용자 요청 - WinForms 는
  # 부모 비활성 시 자식 스크롤까지 죽음). 편집은 별도 가드가 전부 차단: 셀 편집/콤보(기존
  # running 가드) + 머리글 전체 토글·체크 토글(running 가드 추가). 스냅샷을 떠서 복원하는
  # 이유: 조건부 Enabled 자식(주간 카드 연동 구역 콤보 등)의 상태 보존. 스냅샷 존재 여부가
  # 전이 토큰이라 중복 호출(true→true 등)에도 원상태가 유실되지 않습니다 (설계 합의 계약).
  if ($IsRunning -and $null -eq $script:contentDetailEnabledSnapshot) {
    $detailSnapshot = @{}
    $scrollableLists = @($lvCrList, $lvAcrList, $lvDcrList, $lvLcrList)
    foreach ($detailChild in $grpContentDetail.Controls) {
      if ($scrollableLists -contains $detailChild) { continue }
      $detailSnapshot[$detailChild] = [bool]$detailChild.Enabled
    }
    # 전부 캡처한 뒤 별도 루프로 비활성 (Enabled 게터는 조상 상태가 반영된 유효값 - 리뷰 지적)
    $script:contentDetailEnabledSnapshot = $detailSnapshot
    foreach ($detailChild in @($detailSnapshot.Keys)) { $detailChild.Enabled = $false }
  } elseif ((-not $IsRunning) -and $null -ne $script:contentDetailEnabledSnapshot) {
    foreach ($detailEntry in $script:contentDetailEnabledSnapshot.GetEnumerator()) {
      if (-not $detailEntry.Key.IsDisposed) { $detailEntry.Key.Enabled = [bool]$detailEntry.Value }
    }
    $script:contentDetailEnabledSnapshot = $null
  }
  if ($IsRunning) {
    # 실행 시작 시: 커밋된(적용 대기) 편집은 즉시 완료하고, 미커밋 편집만 폐기합니다
    # (리뷰 지적 - 사용자가 고른 값이 실행 직전에 유실되지 않게)
    $pendingCellEdit = $script:cellEditContext
    if ($pendingCellEdit -and [bool]$pendingCellEdit.Applied) {
      Invoke-CellEditApply
    } else {
      $script:cellEditContext = $null
    }
    Hide-CellEditCombo
  }
  # 대기 중에 잠겨 있던 '랜덤' 토글 · 생활 화살표는 Enabled 가 바뀌지 않아 스스로 다시 그리지 않습니다 - 덧그린 글자를 실행 상태에 맞춥니다
  # (다크 모드 - Update-LockedTextRepaint. 함수 끝이라 위 잠금 · 복원이 모두 끝난 뒤입니다)
  Update-LockedTextRepaint
}

function Get-CycleWaitSecondsForEstimate {
  # 기타의 시간 지정 판단(시작 거부·다음 회차)에 쓰는 '한 회차 예상 상한' = 클리어 대기. 기타는 반복 설정이 숨겨진 채 시간 지정이
  # 남은 경우만 닿고, '해당 없음' 이라 그 식·문구를 지금과 글자까지 같게 둡니다 (시간 지정 '그 판까지' 설계 6절).
  # 전투·생활은 이 상한을 쓰지 않고 '지금 < 목표 시각' 하나로 판단합니다 - 생활은 진행 없음 한도로 미리 멈추거나 시작을 거부하지 않습니다
  # (2026-10-02 사용자 지시 - 생활 확장 설계 v3 2.6)
  return [int]$numClearWait.Value
}

function Test-TimeAllowsNextCycle {
  # 시간 지정의 '새 회차 시작' 판단 (시간 지정 '그 판까지' 설계 2.1 · 생활 확장 설계 v3 2.1). 목표 시각이 없으면(시간 지정 아님) 늘 허용합니다.
  #  - 전투·생활: 지금 < 목표 시각 - 그 전에 시작한 판·사이클은 끝까지 합니다 (같은 시각이면 새 회차를 시작하지 않음).
  #          전투 워커가 지정 시각 전에 다음 판으로 이어 간 판은 종료 코드 11 로 받아 이 판단을 건너뜁니다 (Get-NextCycleAction).
  #          생활 워커는 한 번에 한 사이클이고 지정 시각을 모릅니다 - 사이클이 끝난 뒤(코드 0) 여기서 한 번 정합니다 (사냥터와 같음)
  #  - 기타: 지금 + 클리어 대기 <= 목표 시각 - 기존 그대로 (반복 설정이 숨겨져 해당 없음 - 숨은 시간 라디오가 남은 경우만 닿음)
  # 기타만 예외로 두는 이유: 시간 지정은 '진행 중인 회차는 끝까지, 새 회차만 안 함' 이 기본입니다 (2026-10-02 사용자 지시).
  # 대분류는 battle/life/etc 셋으로 정규화돼 있습니다 (Set-MainCategory)
  # 시각은 반드시 Get-Date 로 읽습니다 - 진리표가 Get-Date 를 모의해 경계(지정 시각 -1초/같은 시각/+1초)를 만듭니다
  if ($null -eq $script:targetTime) { return $true }
  if ($script:mainCategory -ne 'etc') { return ((Get-Date) -lt $script:targetTime) }
  $estimatedEnd = (Get-Date).AddSeconds((Get-CycleWaitSecondsForEstimate))
  return ($estimatedEnd -le $script:targetTime)
}

function Test-AbyssMemberRunActive {
  # 이번 실행이 어비스 파티원 실행(매칭 '파티' · 역할 '파티원' - 워커의 파티원 상태 기계 D - ⑥e)인지 GUI 쪽에서 판정합니다.
  # 워커 디스패치 조건(비커스텀 + 어비스 + 함께하기 + 워커 안의 매칭 값 '파티원' = 매칭 '파티' · 역할 '파티원')과 같은 뜻을 라디오로 봅니다 -
  # 시작 직전 Save-SettingsFromUi 가 이 라디오 값을 config 에 쓰고 워커는 그 config 로 판정합니다.
  # 대분류를 따로 보는 이유: 생활·기타로 전환해도 전투 라디오의 Checked 는 복귀 대비로 보존됩니다.
  # 함께하기 · 매칭 '파티' 를 따로 보는 이유도 같습니다: 혼자하기에서도 매칭 라디오가, 우연한 만남·파티 찾기(역할 줄 숨김)에서도 역할 라디오가 Checked 를 보존합니다 (2026-12-10 ⑥b).
  # 실행 중에는 Set-UiRunning 이 대분류 버튼과 콘텐츠 라디오를 잠가 회차 사이에 값이 바뀌지 않습니다.
  # 쓰는 곳: Invoke-StartAutomation 의 시작 안내 1줄, Test-AbyssHandoffRunActive(어비스 완료 기록 범위 - 기동·종료 처리·코드 4·코드 1 이 함께 쓰는 술어).
  # (컨트롤 속성 읽기뿐인 순수 판정이라 실패 경로가 없습니다 - 같은 자리의 Get-CycleWaitSecondsForEstimate 와 같음)
  return (($script:mainCategory -eq 'battle') -and $rbCatAbyss.Checked -and $rbModeParty.Checked -and
    $rbAbyssParty.Checked -and $rbAbyssRoleMember.Checked -and (-not $script:customActive))
}

function Test-AbyssHandoffRunActive {
  # 이번 실행이 어비스 완료 기록(handoff journal)을 쓰는 실행인지 (설계 v11 R1 3.2·3.8 ① · 구현 명세 ① 2.5 ①) - 전투 대분류 + 어비스 +
  # 파티원 실행이 아님. 커스텀 어비스도 포함합니다(위 Test-AbyssMemberRunActive 는 커스텀이면 거짓이라 여기서는 참).
  # journal 은 어비스 전용입니다(설계 v10 6.3) - 이 술어가 거짓인 실행(던전·심층·사냥터·생활·기타·어비스 파티원)의 기동·종료 처리·시작
  # 게이트는 journal 을 열지 않습니다. 열면 어비스 journal 의 손상·잠금이 다른 콘텐츠의 기동까지 멈추고, 잠금이면 기동마다 1초를 기다립니다.
  # 판별·기동·끝 처리·코드 4·코드 1·시작 게이트가 이 술어 하나를 씁니다(설계 리뷰 R1 - 판별과 기동이 같은 술어).
  # (컨트롤 속성 읽기뿐인 순수 판정 - 실행 중에는 Set-UiRunning 이 대분류·콘텐츠 라디오를 잠가 회차 사이에 값이 바뀌지 않습니다)
  return (($script:mainCategory -eq 'battle') -and $rbCatAbyss.Checked -and -not (Test-AbyssMemberRunActive))
}

function Test-WorkerTimeJudgeActive {
  # UNTIL 전달 대상 술어 - 이번 실행의 워커에 지정 시각(HONEYNOGI_UNTIL_TIME)을 넘기는지 (시간 지정 '그 판까지' 설계 2.5 · 설계 v11 R3 4.1 - 사용자 결정 10-08 Q3 (나)).
  # 이름과 달리 받은 워커가 모두 스스로 판단하지는 않습니다 - 일부 경로(어비스 옛 나가기 경로 - 파티 찾기 등)는 받기만 하고 GUI 가 판단합니다.
  # 전투 · 비커스텀 · 던전·심층·어비스. 판 끝에서 다음 판을 워커가 확정하는 자리(던전·심층 결과 화면, 어비스 '다시 하기' 경로, 어비스 파티원 경계)는
  # 이 값으로 스스로 판단하고, 받기만 하는 경로('다시 하기' 판단을 쓰지 않는 옛 나가기 경로)는 코드 0 을 내 GUI 가 '지금 < 지정 시각' 으로 판단합니다(무해).
  # 사냥터·생활·기타·커스텀은 받지 않습니다. 어비스는 매칭·역할 라디오를 보지 않습니다.
  # 대분류를 따로 보는 이유: 생활·기타로 전환해도 전투 라디오의 Checked 는 보존됩니다 - 기타 워커는 UNTIL 을 받으면 그 시각에 뽑기를 마칩니다.
  # 실행 중에는 Set-UiRunning 이 대분류·콘텐츠 라디오를 잠가 회차 사이에 값이 바뀌지 않습니다
  # (컨트롤 속성 읽기뿐인 순수 판정이라 실패 경로가 없습니다)
  return (($script:mainCategory -eq 'battle') -and (-not $script:customActive) -and
    ($rbCatDungeon.Checked -or $rbCatDeep.Checked -or $rbCatAbyss.Checked))
}

function Get-TimeStartNotice {
  # 시간 지정 시작 로그 1줄 (시간 지정 '그 판까지' 설계 2.6 · 생활 확장 설계 v3 2.3) - 전투 '판'·생활 '사이클' 말투의 새 규칙 문구, 기타는 기존 문구 그대로 (해당 없음)
  # 시작 게이트를 통과해 목표 시각이 정해진 뒤에만 불리므로 $TargetTime 에 $null 이 오지 않습니다 (그래서 [datetime] 으로 받음)
  param([datetime]$TargetTime, [string]$MainCategory)
  $targetText = $TargetTime.ToString('MM-dd HH:mm')
  if ($MainCategory -eq 'battle') { return "시간 지정 모드: $targetText 지나면 새 판을 시작하지 않습니다 - 그 전에 시작한 판은 끝까지 하고 멈춥니다." }
  if ($MainCategory -eq 'life') { return "시간 지정 모드: $targetText 지나면 새 사이클을 시작하지 않습니다 - 그 전에 시작한 사이클은 끝까지 하고 멈춥니다." }
  return "시간 지정 모드: $targetText 까지 반복합니다."
}

function Get-TimeStatusSuffix {
  # 상태줄의 시간 지정 꼬리 (설계 2.6 · 생활 확장 v3 2.3) - 회차 시작(Start-NextCycle)과 안전 중지 취소 두 곳 공용. 전투 '그 판까지'·생활
  # '그 사이클까지' 새 문구이고, 기타 출력은 옛 꼬리와 글자가 같습니다 (해당 없음). 시간 지정이 아니면(목표 시각 없음) 빈 문자열입니다.
  # 문구에 숫자 바로 뒤 조사(이/가)를 붙이지 않습니다 - HH:mm 끝자리에 따라 조사가 바뀌므로 '지나면'·'까지' 꼴로 씁니다
  param($TargetTime = $null, [string]$MainCategory)   # 타입 없이 받습니다 - [datetime] 이면 $null 인자가 변환 실패로 죽음 (PS 5.1, 워커 G 의 UntilTime 과 같은 이유)
  if ($null -eq $TargetTime) { return '' }
  $untilText = ([datetime]$TargetTime).ToString('HH:mm')
  if ($MainCategory -eq 'battle') { return " ($untilText 지나면 그 판까지)" }
  if ($MainCategory -eq 'life') { return " ($untilText 지나면 그 사이클까지)" }
  return " ($untilText 까지)"
}

function Get-TimeStopNotice {
  # 시간으로 다음 회차를 시작하지 않을 때의 안내 1줄 (설계 2.6 · 생활 확장 v3 2.3) - 전투 '판'·생활 '사이클' 새 문구, 기타는 기존 문구 그대로
  # 전투·생활은 '그 전에 시작한 회차는 끝까지' 규칙이라 '남은 시간이 부족' 이 아니라 '지정 시각 이후' 가 사실입니다.
  # 기타 워커는 코드 0·10·11 을 내지 않아 실제로 기타 갈래에 닿지 않지만, 대분류 갈래는 다른 문구 함수와 같게 둡니다
  param([string]$TargetText, [string]$MainCategory)
  if ($MainCategory -eq 'battle') { return "지정 시간($TargetText) 이후라 새 판을 시작하지 않습니다." }
  if ($MainCategory -eq 'life') { return "지정 시간($TargetText) 이후라 새 사이클을 시작하지 않습니다." }
  return "지정 시간($TargetText)까지 남은 시간이 부족해 다음 회차를 시작하지 않습니다."
}

function Get-NextCycleAction {
  # 비커스텀 회차 종료 뒤 다음 단계 (순수 - 진리표 tests\test_time_until_mode.ps1 T4-a). 코드 0·11(계상 뒤)·10(미계상)·1(어비스 재입장 실행부
  # Invoke-InsideHandoffExit - 계상 뒤, 구현 명세 ① 2.11 · 설계 v11 R1 7.3) 공용.
  # 우선순위: 안전 중지 > (지정 횟수 완료 | 준비 실행 3회 연속) > 지정 시간 > 다음 회차 - 옛 타이머 if/elseif 사슬 순서 그대로입니다.
  #  - 코드 10(준비 실행)은 회차로 세지 않으므로 지정 횟수를 보지 않고 준비 실행 3회 연속만 봅니다 (옛 코드 10 사슬과 같음)
  #  - 코드 11 = 워커가 지정 시각 전에 다음 판으로 이어 가기로 정함 - 지정 시각을 보지 않습니다 (조건 4: 이어 간 판은 반드시 이어받음).
  #    안전 중지는 11 이어도 이깁니다 (횟수·무한 반복과 같은 F9 동작 - 사용자 결정 10-02 Q4)
  # 지정 횟수와 지정 시각은 같은 그룹의 배타 라디오라 'count' 와 'time' 이 함께 의미를 갖는 일은 없습니다 - 순서는 표를 완결하려고 정합니다
  # 반환: 'safe-stop' / 'count' / 'prepared-streak' / 'time' / 'next'
  param([int]$ExitCode, [bool]$StopRequested, [bool]$ReachedTarget, [int]$PreparedStreak, [bool]$TimeAllows)
  if ($StopRequested) { return 'safe-stop' }
  if ($ExitCode -eq 10) {
    if ($PreparedStreak -ge 3) { return 'prepared-streak' }
  } elseif ($ReachedTarget) {
    return 'count'
  }
  if (($ExitCode -ne 11) -and (-not $TimeAllows)) { return 'time' }
  return 'next'
}

function Invoke-NextCycleDecision {
  # 비커스텀 회차 종료 뒤 다음 단계를 실행합니다 (시간 지정 '그 판까지' 설계 2.2). 코드 0·11 은 계상 뒤, 코드 10 은 미계상으로 부릅니다.
  # 타이머 스크립트블록은 이름으로 추출할 수 없어, 판단에 넘기는 인자와 결과 → 동작 매핑을 이 함수에 모아 행동 진리표(T4-f)로 지킵니다
  # (판단은 순수부 Get-NextCycleAction, 실행은 여기 - 타이머에는 호출 한 줄씩만 남습니다).
  # 비교·호출뿐이라 예외 경로가 없습니다 - 타이머 코드 0 분기는 $script:worker = $null 뒤라 여기서 예외가 나면
  # 다음 워커 없이 실행 상태로 남으므로(즉시 중지로만 복구) 이 성질이 계약입니다. 판독·파일 접근을 여기에 더하지 마세요.
  # 단 'next' 갈래가 부르는 Start-NextCycle 은 어비스 완료 기록(journal)을 읽고 쓰며, 그 안의 예외 없음은 기동 함수가 지킵니다(설계 v11 R1 3.8).
  param([int]$ExitCode)
  # 코드 10 에서도 계산하지만 Get-NextCycleAction 이 코드 10 에서는 보지 않습니다. 준비 실행 연속 수는 코드 10 이 아니면
  # 타이머가 이미 0 으로 되돌려 둡니다
  $reachedTarget = ($script:targetCycles -gt 0 -and $script:completedCycles -ge $script:targetCycles)
  $timeAllows = Test-TimeAllowsNextCycle
  # 호출은 한 줄로 둡니다 - 배선 진리표가 이 호출의 인자 원문(공백 정규화)을 그대로 대조합니다
  $nextAction = Get-NextCycleAction -ExitCode $ExitCode -StopRequested $script:stopRequested -ReachedTarget $reachedTarget -PreparedStreak $script:preparedStreak -TimeAllows $timeAllows
  if ($nextAction -eq 'safe-stop') {
    Stop-AllRun '안전 중지'
  } elseif ($nextAction -eq 'count') {
    Stop-AllRun '지정 횟수 완료'
  } elseif ($nextAction -eq 'prepared-streak') {
    # 화면 오판 등으로 준비 실행만 반복되는 무한 루프 방지 (레거시 컨트롤러와 동일한 상한)
    Stop-AllRun -IsError '준비 실행(화면 복귀)이 3회 연속 반복 - 게임 화면 상태를 확인해 주세요'
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
  } elseif ($nextAction -eq 'time') {
    # $timeAllows 가 거짓이면 $script:targetTime 은 반드시 값이 있습니다 (Test-TimeAllowsNextCycle 첫 줄) - ToString 이 안전합니다.
    # 목표 시각 문구는 Stop-AllRun 이 $script:targetTime 을 지우기 전에 만듭니다. 코드 10 의 시간 정지에도 같은 안내 1줄을 남깁니다
    # (코드 10 은 전투 전용이라 늘 전투 문구 - 옛 코드 10 사슬에는 안내 줄이 없었음)
    $targetText = $script:targetTime.ToString('HH:mm')
    Add-GuiLog (Get-TimeStopNotice -TargetText $targetText -MainCategory $script:mainCategory)
    Stop-AllRun "지정 시간($targetText) 도달"
  } else {
    if (($ExitCode -eq 11) -and (-not $timeAllows)) {
      # 지정 시각 직전에 워커가 이어 가기로 정하고 끝냈는데 GUI 가 판단하는 지금은 지정 시각이 지났음 - 그래도 이어받습니다 (조건 4).
      # 다음 워커는 이미 커밋된 판이면 끝까지 마치고, 아니면 참가하지 않고 멈춥니다 - 그래서 문구는 결과에 중립으로 씁니다.
      # 지정 시각 뒤에는 워커가 늘 '마지막'으로 판단해 11 이 다시 나오지 않으므로 한 실행에 많아야 1회입니다
      $targetText = $script:targetTime.ToString('HH:mm')
      Add-GuiLog "[안내] 지정 시간($targetText) 전에 워커가 다음 판으로 이어 가기로 정했습니다 - 다음 워커가 이어받아 마무리합니다."
    }
    Start-NextCycle
  }
}

function Move-WorkerLogToArchive {
  param(
    [string]$Path,
    [string]$Suffix = ''
  )

  if (-not (Test-Path -LiteralPath $Path)) { return [long]0 }
  try {
    $archiveStamp = (Get-Item -LiteralPath $Path -ErrorAction Stop).LastWriteTime.ToString('yyyyMMdd_\hHH\mmm\sss')
    $archivePath = Join-Path $honeyLogDir ("run_{0}{1}.log" -f $archiveStamp, $Suffix)
    Move-Item -LiteralPath $Path -Destination $archivePath -Force -ErrorAction Stop
    return [long]0
  } catch {
    # 외부 프로그램이 파일을 잠갔으면 과거 내용은 GUI에 다시 표시하지 않고, 워커가 기본 로그를
    # 열 수 없을 때 사용할 복구 로그를 별도로 감시합니다.
    try { return [long](Get-Item -LiteralPath $Path -ErrorAction Stop).Length }
    catch { return [long]0 }
  }
}

# ===== 기동의 완료 기록(handoff) 처리 - 설계 v11 R1 3.7·3.8 · v10 6.1 · 구현 명세 ① 2.5 =====
# Start-NextCycle 이 기동마다 어비스 완료 기록에서 넘길 항목을 고르고(Resolve-HandoffEnvForContext) handoff env·기동 종류를 정합니다
# (Set-HandoffLaunchEnv). 마무리 실행(finish-only) 기동의 커스텀 env 는 config 를 다시 읽지 않고 보류로 조립합니다(Get-FinishOnlyCustomEnv).
# 이 묶음의 함수는 예외를 밖으로 내지 않습니다 - 재입장 실행부가 기동을 try 밖 마지막 문장으로 부르고, 타이머의 다음 회차 판단
# (Invoke-NextCycleDecision)도 예외 없음이 계약입니다(예외가 타이머 catch 로 나가면 다음 워커 없이 실행 상태로 남음).

function Get-InsideHandoffStopReason {
  # 재입장(InsideHandoff) 뒤에 기동을 보류하고 멈출 때의 사유 꼬리 (설계 v11 R1 3.5). '다시 하기'로 다음 판에 들어간 직후라 캐릭터가
  # 입장 키 없이 던전 안에 서 있을 수 있음을 알립니다 - 재입장 실행부가 부른 기동·마무리 실행 기동의 실패, 표지가 있는 판별 오류에만 붙입니다
  param([string]$Reason)
  return ($Reason + " (캐릭터가 '다시 하기'로 들어간 던전 안일 수 있음 - 입장 키 미전송)")
}

function Get-AbyssJournalCorruptGuide {
  # 완료 기록 파일 손상으로 멈추거나 시작하지 않을 때 문구 끝에 붙이는 파일 위치 안내 (구현 명세 ① 5절 C11 · 설계 v10 6.1 '사용자가 옮긴
  # 뒤 시작'). 손상 파일은 증거로 보존하고 지우지 않으므로 사용자가 옮겨야 다시 시작할 수 있습니다 - 기동·종료 처리·시작 게이트가 같은 글자를 씁니다
  return '(%LOCALAPPDATA%\HoneyNogi\Log 의 abyss_handoff.json* 파일을 다른 폴더로 옮긴 뒤 다시 시작해 주세요)'
}

function Get-AbyssJournalLockedGuide {
  # 완료 기록 파일이 사용 중('locked')이라 멈추거나 시작하지 않을 때 문구 끝에 붙이는 안내 (단계 2.4~2.5a 구현 리뷰 조건 · 설계 v10 6.1
  # 'locked' 호출부 규칙). 잠금 파일 abyss_handoff.lock 은 쥔 프로세스가 끝나면 OS 가 지우지만, 정전처럼 핸들이 정리되지 않으면 남아 그 뒤
  # 기록이 전부 '사용 중' 이 될 수 있습니다(미실측 추론). 코드로 지우지 않고(규칙 8 - 관측 0) 사용자가 확인한 뒤 지우게 알립니다 - 다른
  # 프로세스가 쥔 잠금은 공유 없이 열려 있어 지워지지 않으므로, 안내대로 지워도 쓰는 중인 기록을 깨지 않습니다.
  # 기동·종료 처리·시작 게이트의 '사용 중' 정지 문구가 모두 이 글자를 씁니다(대기열 기록·반영 실패의 '사용 중' 은 Get-AbyssPendingStopReason 이 붙임)
  return '(다른 꿀비노기·powershell 프로세스가 없는데도 계속되면 %LOCALAPPDATA%\HoneyNogi\Log 의 abyss_handoff.lock 파일을 지운 뒤 다시 시작해 주세요)'
}

function Resolve-HandoffEnvForContext {
  # 이번 기동에 넘길 완료 기록 항목을 journal 에서 고르고, 고른 항목을 같은 저장(잠금 아래 한 mutation)에서 launched 로 적습니다
  # (설계 v10 6.1 'GUI 기동 시 handoff env 해석' · v11 R1 3.8 ②). 기동마다 다시 고릅니다 - 앞 기동이 넘긴 nonce 를 기억해 두면 그 사이
  # 워커가 닫은 항목(done)이나 새로 연 항목을 놓칩니다.
  #  -Context : 이번 기동의 owner - 커스텀 = 5필드 + generation(Get-CustomCanonicalOwner, 마무리 실행은 보류 Owner) / 비커스텀 = @{ runId }
  #  -Restart : 오류 뒤 같은 항목 재시작($script:customRestart)   -ResumeNonce : 재입장 재개(resume) 대상 nonce (빈 값 = 재개 아님)
  # 고르는 규칙(먼저 맞는 것):
  #  ① 재개 요청 → 그 nonce 의 항목이 재입장 요청 단계(retry-attempt·retry-clicked) · owner == 이번 owner · 미적용(applied 밖)이면 resume.
  #     맞지 않으면 후보 없음 - 워커의 재개 역할 술어와 같은 조건이라 GUI 가 넘겨도 워커가 이어받지 않습니다
  #  ② 재시작·커스텀 → 열린 자기 항목(own: owner == 이번 owner · stage entered · launchState ≠ done)을 먼저. 열린 entered 는 그 판이 이미
  #     입장해 키가 나갔을 수 있다는 더 최근의 사실이라 이어받아야 키를 다시 보내지 않습니다
  #  ③ next(nextOwner == 이번 owner · stage reentered · launchState ≠ done). 비커스텀 일반 시작은 이것만 봅니다 - runId 가 시작마다 새로
  #     나 열린 자기 항목이 이어질 수 없습니다. 같은 종류가 여럿이면 가장 최근(배열 뒤쪽 - 항목은 끝에만 덧붙습니다)
  #  ④ 없으면 후보 없음(워커는 이어받을 항목 없이 시작)
  # 고른 항목이 이미 launched 면(앞 기동이 넘긴 nonce 를 그 종료 처리가 재전달 예외로 남긴 경우) 쓰지 않습니다.
  # 반환 @{ Status; Nonce; Kind; Detail } - Status ∈ ok(고름) / none(후보 없음 - 이 호출의 쓰기 0) / locked / corrupt / error(그 밖의 저장소
  # 실패·예외), Kind ∈ next / own / resume / none, Detail = error 의 원인(예외 메시지 - 없으면 빈 값).
  param($Context, [bool]$Restart = $false, [string]$ResumeNonce = '')
  try {
    $wantOwner = $Context
    $wantGeneration = 0
    $generationField = Get-AbyssJournalField -Object $Context -Name 'generation'
    if ($generationField.Has) { $wantGeneration = [int]$generationField.Value }
    $ownFirst = ($Restart -or -not (Get-AbyssJournalField -Object $Context -Name 'runId').Has)
    $wantResumeNonce = [string]$ResumeNonce
    $pick = @{ Nonce = ''; Kind = 'none' }
    # mutator 는 클로저로 만듭니다 - 클로저가 아니면 저장 함수의 지역 변수가 같은 이름의 이 함수 변수를 가립니다(동적 스코프 - 실측).
    # 클로저 안에서는 $script: 를 읽지 않고(빈 값으로 읽힘) 위 지역 변수만 씁니다. 부르는 두 함수는 최상위 함수입니다(구현 명세 ① 2.0
    # 체크리스트 6 - 클로저는 최상위 함수만 부를 수 있음). 고른 결과는 $pick 해시테이블로 돌려받습니다
    $mutator = {
      param($journal, $change)
      $chosen = $null
      $chosenKind = 'none'
      if ($wantResumeNonce) {
        $appliedNonces = @(@($journal.applied) | ForEach-Object { [string]$_ })
        foreach ($entry in @($journal.entries)) {
          if ($null -eq $entry -or [string]$entry.nonce -ne $wantResumeNonce) { continue }
          $entryStage = [string]$entry.stage
          if (($entryStage -eq 'retry-attempt' -or $entryStage -eq 'retry-clicked') -and ($appliedNonces -notcontains $wantResumeNonce) -and
            (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $wantOwner -Generation $wantGeneration)) {
            $chosen = $entry
            $chosenKind = 'resume'
          }
        }
      } else {
        $ownEntry = $null
        $nextEntry = $null
        foreach ($entry in @($journal.entries)) {
          if ($null -eq $entry -or [string]$entry.launchState -eq 'done') { continue }
          $entryStage = [string]$entry.stage
          if ($entryStage -eq 'entered' -and (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $wantOwner -Generation $wantGeneration)) {
            $ownEntry = $entry
          } elseif ($entryStage -eq 'reentered' -and
            (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $wantOwner -Generation $wantGeneration -Field 'nextOwner')) {
            $nextEntry = $entry
          }
        }
        if ($ownFirst -and $null -ne $ownEntry) {
          $chosen = $ownEntry
          $chosenKind = 'own'
        } elseif ($null -ne $nextEntry) {
          $chosen = $nextEntry
          $chosenKind = 'next'
        }
      }
      if ($null -eq $chosen) { return }
      $pick.Nonce = [string]$chosen.nonce
      $pick.Kind = $chosenKind
      if ([string]$chosen.launchState -ne 'launched') {
        Set-AbyssJournalProperty -Object $chosen -Name 'launchState' -Value 'launched'
        $change.Changed = $true
      }
    }.GetNewClosure()
    $update = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
    # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
    foreach ($updateWarning in @($update.Warnings)) { Add-GuiLog ([string]$updateWarning) }
    $updateTag = [string]$update.Tag
    if ($updateTag -eq 'changed' -or $updateTag -eq 'unchanged') {
      if ($pick.Kind -eq 'none') { return @{ Status = 'none'; Nonce = ''; Kind = 'none'; Detail = '' } }
      return @{ Status = 'ok'; Nonce = [string]$pick.Nonce; Kind = [string]$pick.Kind; Detail = '' }
    }
    if ($updateTag -eq 'locked' -or $updateTag -eq 'corrupt') { return @{ Status = $updateTag; Nonce = ''; Kind = 'none'; Detail = '' } }
    return @{ Status = 'error'; Nonce = ''; Kind = 'none'; Detail = '' }
  } catch {
    return @{ Status = 'error'; Nonce = ''; Kind = 'none'; Detail = ('예외: {0}' -f $_.Exception.Message) }
  }
}

function Get-FinishOnlyCustomEnv {
  # 마무리 실행(finish-only) 커스텀 기동의 env 묶음 (설계 v11 R1 3.7 '조립 함수' · 구현 명세 ① 2.5 ⑥) → @{ Ok; Env; Reason }.
  # config 를 다시 읽지 않습니다(디스크 진행 미사용 - 진행 저장 실패 보류면 디스크는 끝난 판에 머물러 있고 이 판은 한 칸 앞입니다):
  #  - 보류 Owner(= 이 판)로 ITEM·OWNER·GENERATION, 보류 Position 으로 POSITION·REPEAT_INFO
  #  - 보류 Snapshot(판별 때의 진행 전 컨텍스트 - 재입장은 바퀴 경계를 넘지 않아 같은 바퀴의 실행 순서)으로 NEXT·LIST
  #  - RESTART·RECOVERY·NEXT_OWNER·NEXT_BOUNDARY 는 빈 값(마무리 실행 워커는 다음 판을 고르지 않음), LAST_RUN 은 '1'
  #  - MARKER 는 정리하지 않고 경로만(회차 준비와 같은 식 - 무시 중이면 빈 값). 완주 직후 GUI 가 다시 켜지면 그 마커로 마무리 복구합니다
  # 마무리 실행은 재입장 실행부만 띄우고 재입장은 어비스뿐이라 목록 표기는 어비스·던전 식(Get-CustomListCompact)입니다.
  # 실패 = 보류·Snapshot·Owner 없음 · Owner.index 가 Snapshot 범위 밖 · 조립 중 예외 - 예외를 밖으로 내지 않고 Ok 거짓으로 돌려줍니다
  # (호출부는 env 를 하나도 대입하지 않고 기동하지 않습니다 - 부분 대입 없음). Env 키는 환경 변수 이름 그대로입니다.
  param($Hold)
  try {
    if ($null -eq $Hold -or $null -eq $Hold.Snapshot -or $null -eq $Hold.Owner) {
      return @{ Ok = $false; Env = $null; Reason = '보류 진행 정보 없음' }
    }
    $snapshot = $Hold.Snapshot
    $holdOwner = $Hold.Owner
    $snapshotTotal = [int]$snapshot.Total
    $ownerIndex = [int]$holdOwner.index
    if ($ownerIndex -lt 0 -or $ownerIndex -ge $snapshotTotal) {
      return @{ Ok = $false; Env = $null; Reason = ('보류 위치 {0}번이 목록 범위({1}칸) 밖' -f ($ownerIndex + 1), $snapshotTotal) }
    }
    $nextIndex = ($ownerIndex + 1) % [Math]::Max(1, $snapshotTotal)
    $envValues = [ordered]@{
      HONEYNOGI_CUSTOM_ITEM          = [string]$holdOwner.item
      HONEYNOGI_CUSTOM_PREV          = [string]$script:customPrevItem
      HONEYNOGI_CUSTOM_NEXT          = (Format-CustomItemToken -Item (@($snapshot.ExecutionItems)[$nextIndex]))
      HONEYNOGI_CUSTOM_RESTART       = ''
      HONEYNOGI_CUSTOM_RECOVERY      = ''
      HONEYNOGI_CUSTOM_POSITION      = [string]$Hold.Position
      HONEYNOGI_CUSTOM_LIST          = (Get-CustomListCompact -Items $snapshot.ExecutionItems)
      HONEYNOGI_CUSTOM_OWNER         = (ConvertTo-CustomMarkerOwnerJson -Owner $holdOwner)
      HONEYNOGI_CUSTOM_GENERATION    = [string][int]$holdOwner.generation
      HONEYNOGI_CUSTOM_NEXT_OWNER    = ''
      HONEYNOGI_CUSTOM_NEXT_BOUNDARY = ''
      HONEYNOGI_REPEAT_INFO          = ('커스텀 반복 마무리 실행({0})' -f [string]$Hold.Position)
      HONEYNOGI_LAST_RUN             = '1'
      HONEYNOGI_CUSTOM_MARKER        = $(if ($script:customMarkerIgnore) { '' } else { [string]$customMarkerFile })
    }
    return @{ Ok = $true; Env = $envValues; Reason = '' }
  } catch {
    return @{ Ok = $false; Env = $null; Reason = ('환경 변수 조립 예외: {0}' -f $_.Exception.Message) }
  }
}

function Set-HandoffLaunchEnv {
  # 이번 기동의 handoff env 와 기동 종류를 정합니다 (설계 v11 R1 3.8 ①~⑤ · 구현 명세 ① 2.5 ⑧). Start-NextCycle 이 [완료] 사유 초기화
  # 뒤·워커 기동(try) 앞에서 한 줄로 부릅니다 - 그 앞 UNTIL 구간은 회귀(T4-h·§5)가 [대입, if] 그대로 잘라 실행합니다.
  #  ④ 먼저 비움: handoff env 무리(Clear-HandoffEnv)·기동 종류·nonce·마무리 실행 보류를 지웁니다 - 앞 기동의 값이 새지 않게
  #  ① 범위: 어비스 journal 실행(Test-AbyssHandoffRunActive)이 아니면 journal 을 열지 않고 이어받을 항목 없는 기동('none')으로 진행
  #  ② 후보: Resolve-HandoffEnvForContext - 컨텍스트 = 커스텀은 이 판의 owner(마무리 실행은 보류 Owner), 비커스텀은 이번 실행의 runId
  #  ⑤ 실패(locked·corrupt·error): 워커를 띄우지 않고 오류 정지 뒤 $false(호출부 return). 재입장 실행부가 부른 기동(-FromInsideHandoff)·
  #     마무리 실행 기동은 사유 끝에 '던전 안일 수 있음' 꼬리(설계 v11 R1 3.5)
  # 성공이면 고른 nonce 를 HONEYNOGI_HANDOFF_NONCE 로(재개면 HONEYNOGI_RESUME_REENTRY = '1'), 마무리 실행이면 HONEYNOGI_FINISH_ONLY = '1'.
  # 기동 종류(none / next / own / resume / finish-only)·nonce 는 종료 처리가 읽습니다(env 는 정지가 지우므로 종료 처리는 이 값을 봅니다).
  # 반환 $true = 기동 진행 / $false = 이 함수 안에서 이미 정지함
  param($FinishOnlyHold = $null, [string]$ResumeNonce = '', [switch]$FromInsideHandoff, $CustomContext = $null)
  Clear-HandoffEnv
  $script:lastLaunchKind = 'none'
  $script:lastLaunchNonce = ''
  $script:finishOnlyHold = $null
  if (-not (Test-AbyssHandoffRunActive)) { return $true }
  if (-not $script:customActive) {
    $resolveContext = @{ runId = [string]$script:runId }
  } elseif ($null -ne $FinishOnlyHold) {
    $resolveContext = $FinishOnlyHold.Owner
  } else {
    $resolveContext = Get-CustomCanonicalOwner -Context $CustomContext
  }
  # 오류 뒤 같은 항목 재시작 신호($script:customRestart)는 커스텀 기동에만 넘깁니다 (구현 명세 ② 2.7 G4 · 5절 A-2 R-5 (가)). 그 값은 커스텀 갈래에서만
  # 비워져 커스텀이 재시작 상태로 멈춘 뒤 같은 앱에서 시작한 비커스텀에도 남는데, 그대로 넘기면 Resolve 가 own 을 먼저 골라 같은 실행 앞 판이 남긴 열린
  # entered 를 이어받게 합니다 - 비커스텀은 own 이 없는 설계입니다(시작마다 새 실행 id · 설계 v10 6.1 dev:910 ③)
  $resolved = Resolve-HandoffEnvForContext -Context $resolveContext -Restart ([bool]($script:customActive -and $script:customRestart)) -ResumeNonce $ResumeNonce
  $resolveStatus = [string]$resolved.Status
  if ($resolveStatus -eq 'locked' -or $resolveStatus -eq 'corrupt' -or $resolveStatus -eq 'error') {
    # 사유는 정지 전에 만듭니다 - Stop-AllRun 이 기동 종류를 비웁니다
    if ($resolveStatus -eq 'locked') {
      $stopReason = '완료 기록 파일이 사용 중 - 기동을 보류하고 정지 (기록·마커 보존) ' + (Get-AbyssJournalLockedGuide)
    } elseif ($resolveStatus -eq 'corrupt') {
      $stopReason = '완료 기록 파일 손상 - 파일을 보존하고 정지 ' + (Get-AbyssJournalCorruptGuide)
    } else {
      $stopReason = '완료 기록 파일을 읽거나 쓰지 못해 기동을 보류하고 정지'
      if ([string]$resolved.Detail) { $stopReason += (' ({0})' -f [string]$resolved.Detail) }
    }
    if ($FromInsideHandoff -or ($null -ne $FinishOnlyHold)) { $stopReason = Get-InsideHandoffStopReason -Reason $stopReason }
    Stop-AllRun -IsError $stopReason
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
    return $false
  }
  if ($resolveStatus -eq 'ok') {
    $env:HONEYNOGI_HANDOFF_NONCE = [string]$resolved.Nonce
    if ([string]$resolved.Kind -eq 'resume') { $env:HONEYNOGI_RESUME_REENTRY = '1' }
    $script:lastLaunchKind = [string]$resolved.Kind
    $script:lastLaunchNonce = [string]$resolved.Nonce
  }
  if ($null -ne $FinishOnlyHold) {
    $env:HONEYNOGI_FINISH_ONLY = '1'
    $script:lastLaunchKind = 'finish-only'
    $script:finishOnlyHold = $FinishOnlyHold
  }
  return $true
}

function Start-NextCycle {
  # 회차 기동 - 로그 보관 → 커스텀·비커스텀 env → UNTIL → [완료] 사유 초기화 → handoff env(Set-HandoffLaunchEnv) → 워커 기동 → 상태줄·시작 줄.
  # 인자 (구현 명세 ① 2.5 ④ · 설계 v11 R1 3.7·3.8). 기존 호출(다음 회차 판단·커스텀 사슬·코드 1 재시작·첫 기동)은 인자 없이 부릅니다:
  #  -PreserveMarker    : 재입장 재개(resume) 기동 - 같은 항목을 잇는 기동이라 마커 정리와 무시 판단 초기화를 건너뜁니다(MARKER 경로는 그대로)
  #  -FromInsideHandoff : 재입장 실행부가 부른 다음 판(next-owner) 기동 - 기동 보류·워커 시작 실패 정지 사유 끝에 '던전 안일 수 있음' 꼬리
  #  -FinishOnlyHold    : 마무리 실행(finish-only) 기동의 보류 @{ Kind; Reason; IsError; Owner; Position; Snapshot } - 커스텀 env 는 config 를
  #                       다시 읽지 않고 보류로 조립하며(Get-FinishOnlyCustomEnv - 커스텀 블록·마커 정리 미경유), 마지막 판 신호는 '1'.
  #                       정지 사유 꼬리는 -FromInsideHandoff 와 같습니다(마무리 실행 기동도 늘 재입장 실행부가 부름 - 설계 v11 R1 3.7)
  #  -ResumeNonce       : 재개 대상 항목 nonce (Resolve-HandoffEnvForContext ①)
  # 보류는 타입 없이 받습니다 - 선택 인자에 형식을 붙이면 $null 기본값이 형식 변환에 걸리는 함정이 있습니다(규칙 3 · 명세 ① 2.0 체크리스트 3)
  param([switch]$PreserveMarker, [switch]$FromInsideHandoff, $FinishOnlyHold = $null, [string]$ResumeNonce = '')
  $cycleNumber = $script:completedCycles + 1
  # 지난 세션(또는 직전 회차)의 로그 파일이 남아 있으면, 워커가 새로 쓰기 전에
  # GUI 타이머가 그 내용을 '새 로그'로 착각해 화면에 다시 출력합니다.
  # 워커 시작 전에 파일을 치워 과거 로그가 다시 뜨지 않게 하되, 그냥 지우지 않고
  # run_시각.log 로 보관해 지난 회차 로그를 최근 10개까지 남깁니다 (오류 세트 보관 개수와 동일).
  # 시각은 읽기 쉽게 h/m/s 표기를 씁니다 (예: run_20260718_h21m49s09.log).
  $script:logOffset = Move-WorkerLogToArchive -Path $workerLog
  $script:recoveryLogOffset = Move-WorkerLogToArchive -Path $workerRecoveryLog -Suffix '_recovery'
  # 보관 개수(10개) 초과분은 오래된 것부터 삭제 (정리는 파일명이 아니라 수정 시각 기준이라
  # 옛 형식과 복구 로그가 섞여 있어도 함께 정리됩니다)
  $oldRunLogs = @(Get-ChildItem -Path $honeyLogDir -Filter 'run_*.log' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -Skip 10)
  foreach ($oldLog in $oldRunLogs) { Remove-Item -LiteralPath $oldLog.FullName -Force -ErrorAction SilentlyContinue }
  $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $workerScript + '"'))
  # 반복 모드와 앱 버전은 config에 없는 GUI 쪽 정보라 환경변수로 워커에 전달합니다.
  # 워커가 이 값을 로그 파일의 [설정] 스냅샷(화면 미표시)에 함께 기록합니다.
  $env:HONEYNOGI_APP_VERSION = $appVersion
  $customContext = $null
  $finishOnlyEnv = $null
  if ($script:customActive -and ($null -ne $FinishOnlyHold)) {
    # 마무리 실행(커스텀): 디스크 진행을 읽지 않고 보류 Owner·Snapshot 으로 env 를 먼저 다 만듭니다(설계 v11 R1 3.7 - 진행 저장 실패
    # 보류면 디스크는 끝난 판에 머물러 있어 아래 커스텀 블록을 타면 이미 끝난 판을 다시 띄웁니다). 실패면 env·기동 0 의 오류 정지
    $finishOnlyEnv = Get-FinishOnlyCustomEnv -Hold $FinishOnlyHold
    if (-not $finishOnlyEnv.Ok) {
      Stop-AllRun -IsError (Get-InsideHandoffStopReason -Reason ('마무리 실행 준비 실패({0}) - 기동을 보류하고 정지' -f $finishOnlyEnv.Reason))
      $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
      return
    }
  } elseif ($script:customActive) {
    $customContext = Get-CustomCurrentContext
    if (-not $customContext) {
      # 실행 중에는 리스트 편집이 비활성이라 정상 경로에선 없지만, config 읽기 실패 등 방어
      Add-GuiLog '[오류] 커스텀 반복 정보를 config 에서 읽지 못해 정지합니다.'
      Stop-AllRun -IsError '커스텀 반복 정보 읽기 실패'
      return
    }
  }
  if ($customContext) {
    # 커스텀 반복: 워커 실행 환경변수 세트 (HONEYNOGI_CUSTOM_ITEM 존재 = 워커 커스텀 모드)
    $env:HONEYNOGI_CUSTOM_ITEM = Format-CustomItemToken -Item $customContext.Item
    $env:HONEYNOGI_CUSTOM_PREV = $script:customPrevItem
    # 다음 항목(리스트 순환) - 워커가 결과 화면에서 '다시 하기'(다음도 같은 구역) vs
    # '나가기 → 선택 화면'(다른 구역)을 결정하는 데 씁니다. 다시 하기로 온 옵션 화면에는
    # 좌상단 '<' 가 없다는 실측(2026-07-20) 때문에 회차 마무리 시점에 갈림길을 정해야 합니다.
    # 1항목 리스트면 다음 = 자기 자신(같은 구역) → 기존처럼 다시 하기.
    # 랜덤 진행 주의: 바퀴 마지막 항목의 NEXT 는 '현재 순열의 첫 항목'입니다 (다음 바퀴의 새
    # 순열이 아님). 랜덤은 같은 층 전용 + 워커가 NEXT 를 마무리 갈림길에만 쓰는 불변식 덕에
    # 동작상 안전 - 혼합 랜덤을 허용하거나 워커가 NEXT 항목을 실제 소비하게 되면 다음 바퀴
    # 순열을 미리 계산하거나, 어비스처럼 그 판에서 NEXT 를 믿지 않는 경계 신호('mixed')를 넘겨야 합니다 (리뷰 계약, test_custom_random 가드). 어비스 '다시 하기' 의 보상 결정도 NEXT 를
    # 갈림길에만 쓰고, 바퀴 끝 판은 아래 바퀴 경계 신호('1')·빈 NEXT_OWNER 로 '다른 던전 가기' 입니다(구현 명세 ⑤b5 - 멈출 때와 다음 바퀴 첫 칸의 입장 방식이 다른 판은 '나가기', ⑤b6). 어비스 랜덤 진행에서
    # 입장 방식(혼자하기 · 함께하기 우연한 만남)이 섞인 리스트의 바퀴 끝 판은 경계 신호 'mixed' 로 워커가 '나가기' 로 필드에 나갑니다 - 다음 바퀴
    # 순열은 미리 계산하지 않습니다(2026-10-26 사용자 결정 '랜덤 + 섞인 리스트 바퀴 경계 = 필드', 구현 명세 ⑤b6)
    $customNextIndex = ($customContext.Index + 1) % [Math]::Max(1, [int]$customContext.Total)
    $env:HONEYNOGI_CUSTOM_NEXT = Format-CustomItemToken -Item (@($customContext.ExecutionItems)[$customNextIndex])
    $env:HONEYNOGI_CUSTOM_RESTART = $(if ($script:customRestart) { '1' } else { '' })
    $env:HONEYNOGI_CUSTOM_RECOVERY = $(if ($script:customRecoveryPending) { '1' } else { '' })
    $env:HONEYNOGI_CUSTOM_POSITION = $customContext.Position
    $env:HONEYNOGI_CUSTOM_LIST = $(if ($script:customConfigSection -eq 'lifeCustomRepeat') {
        # 생활은 펼친 실행 목록이 아니라 '등록 목록'을 기록합니다 (같은 항목이 count 개
        # 늘어선 줄이 아니라 사용자가 짠 리스트 그대로여야 제보 로그를 읽을 수 있음)
        Get-LifeCustomListCompact -Items $customContext.Items
      } elseif ($script:customConfigSection -eq 'deepCustomRepeat') {
        Get-DeepCustomListCompact -Items $customContext.ExecutionItems
      } else { Get-CustomListCompact -Items $customContext.ExecutionItems })
    $env:HONEYNOGI_CUSTOM_OWNER = New-CustomMarkerOwnerJson -Context $customContext
    # 진행 세대 - 위 OWNER(version 3)의 generation 과 같은 계산(같은 컨텍스트)에서 만듭니다(구현 명세 ① 5절 A3). 워커 [설정] 스냅샷 기록용
    $env:HONEYNOGI_CUSTOM_GENERATION = [string][int]$customContext.Generation
    # 다음 판 이어받기 env 둘(NEXT_OWNER · NEXT_BOUNDARY - Get-CustomNextHandoffEnv · 구현 명세 ⑤b5). 마무리 실행 기동은 Get-FinishOnlyCustomEnv 가 둘 다 빈 값
    $customNextHandoff = Get-CustomNextHandoffEnv -Context $customContext
    $env:HONEYNOGI_CUSTOM_NEXT_OWNER = $customNextHandoff.Owner
    $env:HONEYNOGI_CUSTOM_NEXT_BOUNDARY = $customNextHandoff.Boundary
    $repeatModeText = $(if ($customContext.ListRepeat -eq 'count') { "$($customContext.ListRepeatCount)바퀴" } else { '무한' })
    $env:HONEYNOGI_REPEAT_INFO = "커스텀 반복(항목 $($customContext.Total)개, $($customContext.Lap)바퀴째 $($customContext.Index + 1)번, $repeatModeText)"
    # 마지막 판 신호: N바퀴 모드의 마지막 바퀴 마지막 항목이면 워커가 결과 화면에서 '나가기'로 필드에 나가며 마칩니다(어비스 '다시 하기'
    # 경로 - 혼자하기·우연한 만남·파티장 - 도 보상 화면의 '나가기' 로 필드, 구현 명세 ⑤b6) (마무리 복구 회차도 같은 컨텍스트로 자연 판정)
    $env:HONEYNOGI_LAST_RUN = $(if (Test-CustomLastRun -ListRepeat ([string]$customContext.ListRepeat) `
        -ListRepeatCount ([int]$customContext.ListRepeatCount) -Lap ([int]$customContext.Lap) `
        -Index ([int]$customContext.Index) -Total ([int]$customContext.Total)) { '1' } else { '' })
    # 랜덤 진행: 리스트를 이번 바퀴 순서로 표시 (순열이 같으면 하이라이트만 이동)
    Set-CustomListRandomView -Context $customContext
    # 일반 회차는 이전 마커를 삭제하고 시작합니다. 마무리 복구 회차는 현재 항목이 이미 클리어됐다는
    # 근거이자 GUI 재시작 복구 정보이므로 같은 소유자의 마커를 보존합니다.
    # 일반 회차에서 삭제 실패(파일 잠금 등) 시에는 이번 회차 마커를 무시해 오계상을 막습니다.
    #
    # 마커와 묘비(.stale)를 **한 계약**(Clear-CustomMarkerFile)으로 정리합니다. 예전처럼
    # 마커만 직접 지우면 묘비가 남고, 이번 회차 워커가 같은 경로에 기록한 **정상** 마커를
    # 나중에 시작 게이트가 묘비만 보고 지워버립니다 → 복구했어야 할 판을 다시 돌아 재화
    # 이중 소모 (2026-08-09 리뷰 적발). Test-Path 로 감싸지 않는 이유도 같습니다 -
    # 마커가 이미 없어도 남은 묘비는 여기서 치워야 합니다.
    # 재입장 재개(-PreserveMarker)는 같은 항목을 잇는 기동이라 무시 판단 초기화까지 통째로 건너뜁니다(구현 명세 ① 2.5 ⑤ - 의도) - 마커
    # (owner = 그 항목)는 재개 판이 이어서 소비할 근거이고, 앞 기동이 정리에 실패해 정한 '무시' 를 여기서 풀면 남은 옛 파일·묘비를 믿게 됩니다
    if (-not $PreserveMarker) {
      $script:customMarkerIgnore = $false
      if (-not $script:customRecoveryPending) {
        if (-not (Clear-CustomMarkerFile -Path $customMarkerFile)) {
          Add-GuiLog '[경고] 이전 완료 마커 파일을 정리하지 못했습니다 - 이번 회차는 마커를 무시합니다 (완료 계상은 정상 종료 코드로만).'
          $script:customMarkerIgnore = $true
        }
      }
    }
    # 정리에 실패한 회차에는 워커에게 **마커 경로를 주지 않습니다**(빈 값 = 기록 안 함,
    # 워커 Write-CustomClearMarker 가 빈 경로면 즉시 return). 경로를 주면 묘비가 남은 채
    # 워커가 같은 경로에 '정상' 마커를 기록하고, 다음 시작 게이트가 묘비만 보고 그 정상
    # 마커를 지워 복구했어야 할 판을 다시 돌게 됩니다 (2026-08-09 재점검 적발).
    # 반드시 위 정리 결과가 확정된 **뒤에** 설정해야 합니다.
    $env:HONEYNOGI_CUSTOM_MARKER = $(if ($script:customMarkerIgnore) { '' } else { $customMarkerFile })
  } elseif ($null -ne $finishOnlyEnv) {
    # 마무리 실행(커스텀) env 를 한 번에 대입합니다 - 조립이 모두 끝난 뒤라 부분 대입이 없습니다. 커스텀 env 이름을 전부 덮으므로 앞 기동
    # 값이 남지 않습니다. 마커는 정리하지 않고 경로만 넘기며(완주 직후 GUI 가 다시 켜지면 그 마커로 마무리 복구 - 설계 v11 R1 3.7), 랜덤
    # 순서 표시는 생략합니다(표시 전용 - 명세 5절 B11). 빈 값 대입 = 그 변수 삭제($env: 대입과 같음)
    foreach ($finishOnlyPair in $finishOnlyEnv.Env.GetEnumerator()) {
      [Environment]::SetEnvironmentVariable([string]$finishOnlyPair.Key, [string]$finishOnlyPair.Value, 'Process')
    }
  } else {
    # 비커스텀 회차: GUI 프로세스에 잔존한 커스텀 환경변수를 정리합니다
    # (남으면 어비스/사냥터 워커가 커스텀 모드로 오동작 - Clear-CustomEnv 주석 참고)
    Clear-CustomEnv
    $env:HONEYNOGI_REPEAT_INFO = if ($null -ne $script:targetTime) {
      "시간 지정(~$($script:targetTime.ToString('MM-dd HH:mm')))"
    } elseif ($script:targetCycles -gt 0) {
      "횟수 지정(${cycleNumber}/$($script:targetCycles)회차)"
    } else { '무한 반복' }
    # 마지막 판 신호: 횟수 지정의 마지막 회차만. 시간 지정은 마지막 판을 미리 알 수 없어 이 신호를 쓰지 않고
    # 판 끝에서 정합니다 - 던전·심층·어비스 파티원·어비스 '다시 하기' 경로는 워커가 지정 시각을 보고(아래 UNTIL), 그 밖의 전투(사냥터·어비스 옛 나가기
    # 경로 - 받기만)는 GUI 가 회차 종료 때(Invoke-NextCycleDecision). 무한은 마지막이 없습니다. (Clear-CustomEnv 가 이전 값을 지웠으므로 명시 설정)
    $env:HONEYNOGI_LAST_RUN = $(if (($null -eq $script:targetTime) -and ($script:targetCycles -gt 0) -and
        ($cycleNumber -ge $script:targetCycles)) { '1' } else { '' })
    # 비커스텀 마무리 실행: 그 판까지만 하고 끝내도록 위 계산 뒤에 '1' 로 덮어씁니다 (설계 v11 R1 3.7 - 워커는 마지막 판 신호가 1순위)
    if ($null -ne $FinishOnlyHold) { $env:HONEYNOGI_LAST_RUN = '1' }
  }
  # [시작]으로 띄운 첫 판인지('1') 저절로 이어지는 판인지('0') 워커에 알립니다. 이어지는 판은 사용자가 쓰고 있는 창 위로 게임을 올리지 않습니다 (2026-12-27 '다른 창이 게임을 가릴 때 기다리기').
  # 값은 매번 다시 넣고, 표시는 정말 띄운 뒤에만 내립니다 - 띄우지 못하고 돌아가는 길에서 잃지 않게
  $env:HONEYNOGI_FIRST_RUN = $(if ($script:firstLaunchPending) { '1' } else { '0' })
  # 시간 지정의 목표 시각을 워커에 전달합니다 (HONEYNOGI_UNTIL_TIME). 매 회차 **먼저 지우고** 아래 조건일 때만 다시
  # 설정합니다 - GUI 프로세스에 남은 값이 다음 비시간 회차·다른 대분류 워커로 새는 것 방지 (커스텀 env 정리와 같은 이유).
  # 전체 타임스탬프인 이유는 자정 넘김(23:50 에 00:30 지정) 모호성 방지입니다.
  # 받는 워커는 전투 · 비커스텀의 던전·심층·어비스(Test-WorkerTimeJudgeActive - 설계 v11 R3 Q3)뿐입니다
  # (시간 지정 '그 판까지' 설계 2.5). 판 중간 정지용이 아니라 결과 화면·판 경계에서 '다음 판으로 이어 갈지'를 정하는 데 씁니다 -
  # 이어 가면 워커가 종료 코드 11 로 알리고 GUI 는 시각을 다시 보지 않고 이어받습니다 (판단 주체 하나 - 조건 4).
  # 어비스의 옛 나가기 경로(파티 찾기 등)는 받기만 하고 GUI 가 판단합니다. 생활·사냥터·기타에는 넘기지 않습니다 - 워커가 다음 회차를 확정하지 않으므로
  # GUI 가 회차가 끝난 뒤 판단합니다 (설계 5절. 생활은 2026-10-02 사용자 지시로 사이클 중 정지를 없앴습니다 - 생활 확장 설계 v3 1·2.4). 기타 워커도 받지 않습니다(반복 설정 숨김).
  # 문자열은 InvariantCulture 로 만듭니다 (설계 리뷰 1차 P2): 워커 Get-LifeUntilDeadline 은 InvariantCulture 고정 형식으로
  # 해석하는데, 현재 문화권으로 만들면 th-TH 에서는 불기 연도('2569-10-02 21:20')가 경고 없이 '정상' 해석돼 지정 시각이 수백 년
  # 뒤가 되고(워커는 늘 '이어 감' → 코드 11 → GUI 도 시각을 다시 안 봄 = 시간으로 영영 안 멈춤), fi-FI 는 시간 구분자가 '.' 라
  # 해석 실패(경고 뒤 시간 판단 없음)가 됩니다 (2026-10-02 PS 5.1 재현). ko-KR 출력은 바이트 단위로 같습니다.
  $env:HONEYNOGI_UNTIL_TIME = ''
  if (($null -ne $script:targetTime) -and (Test-WorkerTimeJudgeActive)) {
    $env:HONEYNOGI_UNTIL_TIME = $script:targetTime.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture)
  }
  # 이번 회차의 [완료] 사유 수집을 초기화합니다 (이전 회차 사유가 코드 4 상태줄에 오표시되는
  # 것 방지 - 리뷰 조건)
  $script:lastWorkerDoneReason = ''
  # handoff env·기동 종류 (설계 v11 R1 3.8 - 사유 초기화 뒤·기동 앞). 실패면 안에서 정지까지 했으니 기동하지 않습니다
  if (-not (Set-HandoffLaunchEnv -FinishOnlyHold $FinishOnlyHold -ResumeNonce $ResumeNonce -FromInsideHandoff:$FromInsideHandoff -CustomContext $customContext)) { return }
  # 프로세스 생성 실패 시 UI 잠금·절전 방지가 복원되지 않던 문제 방어 (2026-08-01 전수 점검:
  # 종료 타이머 조건이 running && worker 라 worker 가 null 이면 자동 복구 경로가 없었음)
  try {
    if ($script:hostedExePath) {
      # 임베디드 호스트: 워커도 같은 exe(--run)로 - 작업 관리자에 '꿀비노기'로 표시됩니다.
      # exe 는 /target:winexe(창 없는 GUI 서브시스템)라 -WindowStyle 이 필요 없습니다.
      $script:worker = Start-Process -FilePath $script:hostedExePath -ArgumentList @(
        '--run', ('"' + $workerScript + '"')) -PassThru
    } else {
      $script:worker = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList $arguments -PassThru
    }
  } catch {
    $script:worker = $null
  }
  if (-not $script:worker) {
    Add-GuiLog '[경고] 자동화 프로세스를 시작하지 못했습니다 - 실행 상태를 되돌립니다. 잠시 후 다시 시작해 주세요.'
    $workerStartFailReason = '워커 시작 실패'
    # 재입장 실행부가 부른 기동·마무리 실행 기동은 캐릭터가 입장 키 없이 던전 안에 있을 수 있어 꼬리를 붙입니다 - 일반 기동은 문구
    # 그대로(설계 v11 R1 3.5 · 3.8 ⑤ - 기동 보류 정지(Set-HandoffLaunchEnv)·조립 실패와 같은 규칙)
    if ($FromInsideHandoff -or ($null -ne $FinishOnlyHold)) { $workerStartFailReason = Get-InsideHandoffStopReason -Reason $workerStartFailReason }
    Stop-AllRun -IsError -Reason $workerStartFailReason
    return
  }
  $script:firstLaunchPending = $false
  if ($customContext) {
    $lblStatus.Text = "커스텀: $($customContext.Position) 실행 중"
  } else {
    # 시간 지정 꼬리는 대분류별 문구입니다 (전투 '지나면 그 판까지' · 생활 '지나면 그 사이클까지' · 기타 기존 문구) - 안전 중지 취소 상태줄과 같은 함수 (설계 2.7 · 생활 확장 v3 2.3)
    $statusSuffix = Get-TimeStatusSuffix -TargetTime $script:targetTime -MainCategory $script:mainCategory
    $lblStatus.Text = "${cycleNumber}회차 실행 중...$statusSuffix"
  }
  if ($null -ne $FinishOnlyHold) {
    # 마무리 실행 상태줄 (설계 v11 R1 3.7) - 위 회차 시작의 두 문장 사이가 아니라 여기 따로 덮어씁니다. 시간 꼬리는 붙이지 않습니다 -
    # 정지는 이미 정해졌고 이 판을 마치면 멈춥니다. 위치는 디스크가 아니라 보류 위치(이 판)
    if ($null -ne $finishOnlyEnv) { $lblStatus.Text = "커스텀: $([string]$FinishOnlyHold.Position) 마무리 실행 중 - 이 판을 마치면 멈춥니다" }
    else { $lblStatus.Text = "${cycleNumber}회차 마무리 실행 중 - 이 판을 마치면 멈춥니다" }
  }
  $lblStatus.ForeColor = [System.Drawing.Color]::ForestGreen
  if ($customContext) {
    Add-GuiLog "=== ${cycleNumber}회차 시작($($customContext.Index + 1)/$($customContext.Total)) ==="
    # 생활은 항목마다 반복 횟수가 있어 '리스트 몇 번째 / 그 항목의 몇 번째 사이클'을 함께
    # 보여 줍니다 (던전은 항목 1개 = 1판이라 위 줄만으로 충분)
    if ($script:customConfigSection -eq 'lifeCustomRepeat') {
      $lifeStartItem = $customContext.Item
      $lifeStartRep = 1; $lifeStartRepAll = 1
      try { $lifeStartRep = [int]$lifeStartItem.rep } catch { $lifeStartRep = 1 }
      try { $lifeStartRepAll = [int]$lifeStartItem.repTotal } catch { $lifeStartRepAll = 1 }
      Add-GuiLog ('[커스텀] {0}/{1} {2} - {3} ({4}/{5}회)' -f
        ([int]$customContext.RegisteredIndex + 1), [int]$customContext.RegisteredTotal,
        (Get-LifeSkillNameById -Id ([string]$lifeStartItem.skill)), [string]$lifeStartItem.target,
        $lifeStartRep, $lifeStartRepAll)
    }
  } elseif ($null -eq $FinishOnlyHold) {
    # 마무리 실행은 일반 시작 줄을 남기지 않습니다 - 재입장 실행부의 '[안내] 마무리 실행: …' 줄이 갈음합니다(명세 5절 B11)
    Add-GuiLog "=== ${cycleNumber}회차 시작 ==="
  }
}

function Get-StopLogReason {
  # '[중단]/[오류] 중지:' 로그 줄에 쓸 사유 (순수 - 2026-11-27 사용자 요청). 코드 4(조건 정지)는 상태줄 사유를 '조건 정지: <워커 [완료] 사유>' 로 만드는데,
  # 그 사유는 워커의 [완료] 줄로 창에 이미 보입니다. 로그 줄에 같은 글을 또 붙이면 두 줄이 겹쳐 보여서(11-27 16:09 실사례: '[완료] 옵션 화면에서 구역 2-1 카드를 …'
  # 바로 아래 '[중단] 중지: 조건 정지: 옵션 화면에서 구역 2-1 카드를 …') 로그 줄은 '조건 정지' 까지만 남깁니다. 정지 계획(Get-Code4StopPlan)이 사유 뒤에 붙인
  # '(마무리 실행 전 오류: …)' 꼬리는 다른 줄에 없는 말이라 그대로 둡니다. 상태줄은 이 함수를 거치지 않습니다 - 멈춘 까닭을 한눈에 보는 자리라 사유 그대로.
  # 아래일 때는 사유를 그대로 돌려줍니다(창에 사유 줄이 없으면 이 줄이 사유를 보여 주는 유일한 자리):
  #  - '조건 정지: ' 로 시작하지 않는 사유 (안전 중지 · 지정 횟수 · 오류 정지 · 코드 4 의 폴백 범용 문구 '조건 충족으로 정지 - …')
  #  - 워커 [완료] 사유를 모름(빈 값)
  #  - 그 [완료] 줄이 화면 변환(Convert-WorkerLogLineForGui)에서 숨겨지는 줄 - 커스텀 여부는 정지 전 값으로 받습니다(변환 규칙 일부가 커스텀에서만 숨김)
  param([string]$Reason, [string]$WorkerReason, [bool]$CustomActive)
  $conditionPrefix = '조건 정지: '
  if (-not $Reason.StartsWith($conditionPrefix, [System.StringComparison]::Ordinal)) { return $Reason }
  if (-not $WorkerReason) { return $Reason }
  if ($null -eq (Convert-WorkerLogLineForGui -Line ('[완료] ' + $WorkerReason) -CustomActive $CustomActive)) { return $Reason }
  $holdTail = ''
  if ($Reason -match '( \(마무리 실행 전 오류: .*\))$') { $holdTail = $Matches[1] }
  return ('조건 정지' + $holdTail)
}

function Stop-AllRun {
  # IsError: 이 정지가 **오류**인지(빨강 + 오류 배지) 정상/사용자 정지인지.
  # ★ 예전에는 사유를 태그 없이 `"중지: $Reason"` 으로만 남겼습니다. 그러면 심각도가
  #   '실패' 라는 낱말로 정해져, **정상 조건 정지(코드 4)의 사유에 '실패'가 들어가면
  #   빨강 오류로 뜨고** 반대로 진짜 오류 정지의 사유에 그 낱말이 없으면 회백색이 됐습니다.
  #   5~7차가 워커 로그에서 없앤 '정직하게 쓸수록 오류 배지가 부푸는' 구조가 GUI 자기
  #   메시지 쪽에 그대로 남아 있던 것입니다 (2026-08-10 8차 점검).
  #   → 호출부가 아는 사실(오류인가)로 태그를 정합니다. 기본은 정상 정지입니다.
  param([string]$Reason, [switch]$IsError)
  $wasCustom = $script:customActive
  $workerToDispose = $script:worker
  if ($workerToDispose) {
    # Kill 실패/미종료 시 재시도 + 잔존 경고 (2026-08-01 전수 점검 + 3차 리뷰: 첫 대기가
    # 무기한 WaitForExit() 라 종료 신호가 안 오면 GUI 전체가 멈추고 재시도에도 못 갔음 -
    # 타임아웃 대기로 바꾸고, 종료가 '확인된 경우에만' workerWasKilled 를 세움. 리뷰 조건)
    $workerWasKilled = $false
    $killTryFailed = $false
    try {
      if (-not $workerToDispose.HasExited) {
        $workerToDispose.Kill()
        if ($workerToDispose.WaitForExit(10000)) { $workerWasKilled = $true } else { $killTryFailed = $true }
      }
    } catch { $killTryFailed = $true }
    if ($killTryFailed) {
      try {
        if (-not $workerToDispose.HasExited) {
          $workerToDispose.Kill()
          if ($workerToDispose.WaitForExit(3000)) { $workerWasKilled = $true }
        } else { $workerWasKilled = $true }
      } catch { }
      $workerStillAlive = $false
      try { $workerStillAlive = (-not $workerToDispose.HasExited) } catch { }
      if ($workerStillAlive) {
        Add-GuiLog '[경고] 자동화 프로세스를 종료하지 못했습니다 - 게임 조작이 계속되면 작업 관리자에서 powershell 프로세스를 직접 종료해 주세요.'
      }
    }
    try { $workerToDispose.Dispose() } catch { }
    $script:worker = $null
    if ($workerWasKilled) {
      # Kill 시점이 키/마우스 '누름-뗌' 사이였을 수 있으므로 입력 상태를 정리합니다
      Release-StuckInput
    }
  }
  $script:worker = $null
  Set-UiRunning $false
  $script:stopRequested = $false
  $script:targetTime = $null
  # handoff env·기동 종류·마무리 실행 보류를 커스텀 여부와 무관하게 지웁니다 (설계 v11 R1 3.7·3.8 ④ - 다음 실행으로 새지 않게).
  # 종료 처리가 읽는 기동 종류를 여기서 비우므로 호출부는 사유·심각도를 이 함수를 부르기 전에 정합니다.
  # RUN_ID 는 지우지 않습니다 - 다음 시작이 늘 새 값으로 덮습니다(명세 5절 C12)
  Clear-HandoffEnv
  $script:finishOnlyHold = $null
  $script:lastLaunchKind = 'none'
  $script:lastLaunchNonce = ''
  $btnSafeStop.Text = ("안전 중지(F9)" + [Environment]::NewLine + "(회차 완료 후)")
  Remove-Item -LiteralPath $safeStopFlag -Force -ErrorAction SilentlyContinue
  # 화면 유지 신호 해제 (평소 절전 설정으로 복귀)
  [Win32.PowerState]::SetThreadExecutionState($script:esRelease) | Out-Null
  if ($wasCustom) {
    # 커스텀 정지 상태줄: '완료: N바퀴 M항목(통산 K판)'. progress 는 '다음에 실행할' 위치이므로
    # 완료량 = (lap-1)바퀴 + index 항목. 완주 정지로 progress 가 지워졌으면 'N바퀴 완료' 표기.
    # 여기서는 progress 를 읽기만 하고 절대 쓰지 않습니다 (즉시 중지/강제 종료 = 진행 무변경 원칙).
    $doneText = "통산 $($script:completedCycles)판"
    try {
      $cfgStop = Read-Config
      $nodeStop = $null
       if ($cfgStop -and $cfgStop.PSObject.Properties[$script:customConfigSection]) { $nodeStop = $cfgStop.$script:customConfigSection }
      $progressStop = $null
      if ($nodeStop -and $nodeStop.PSObject.Properties['progress'] -and $nodeStop.progress) { $progressStop = $nodeStop.progress }
      if ($progressStop) {
        $lapDone = [int]$progressStop.lap - 1
        $itemDone = [int]$progressStop.index
        $doneText = "완료: ${lapDone}바퀴 ${itemDone}항목(통산 $($script:completedCycles)판)"
      } elseif ($nodeStop -and [string]$nodeStop.listRepeat -eq 'count' -and $script:completedCycles -gt 0) {
        $lapTarget = 1
        try { $lapTarget = [int]$nodeStop.listRepeatCount } catch { }
        $doneText = "${lapTarget}바퀴 완료(통산 $($script:completedCycles)판)"
      } else {
        $doneText = "완료: 0바퀴 0항목(통산 $($script:completedCycles)판)"
      }
    } catch { }
    $lblStatus.Text = "중지됨 - $Reason ($doneText)"
    # 커스텀 실행 컨텍스트/환경변수 정리 (다음 비커스텀 실행이 커스텀으로 오동작하는 사고 방지)
    Clear-CustomEnv
    $script:customActive = $false
  } else {
    $lblStatus.Text = "중지됨 - $Reason (완료: $($script:completedCycles)회)"
  }
  $lblStatus.ForeColor = [System.Drawing.Color]::DimGray
  # 로그 줄의 사유만 순수부를 거칩니다 - 조건 정지(코드 4)에서 워커 [완료] 줄과 같은 사유를 또 찍지 않으려고 (2026-11-27). 상태줄은 위에서 사유 그대로 썼습니다
  Add-GuiLog "$(if ($IsError) { '[오류]' } else { '[중단]' }) 중지: $(Get-StopLogReason -Reason $Reason -WorkerReason ([string]$script:lastWorkerDoneReason) -CustomActive $wasCustom)"
}

# ===== 종료 처리의 완료 기록(handoff) 처리 - 설계 v11 R1 3.2~3.7·4 · R2 3.7 · 구현 명세 ① 2.6·2.7·2.8 =====
# 타이머 종료 처리가 코드 0·11(재입장 판별 → 오류 정지 / 재입장 실행부 / 마무리 실행 완주 / 일반 끝 처리)과 코드 10(갈래 첫 문장의 끝 처리
# → 마무리 실행 안전망), 코드 4(갈래 첫 문장의 계상 → 끝 정지 계획), 코드 1(마무리 실행 판별 뒤 라우팅 → 오류 정지 / 재입장 실행부 / 재개 /
# 예전 처리 - 정지 경로의 끝 처리)에서 부릅니다. 타이머 스크립트블록은 이름으로 추출할 수 없어 동작은 여기
# 함수에 두고(tests\test_abyss_handoff_gui.ps1 이 이름으로 돌림), 호출 자리는 tests\test_time_until_mode.ps1 T4-e 원문 패턴이 지킵니다.
# 이 묶음의 함수는 예외를 밖으로 내지 않습니다(명세 5절 A4) - 타이머 종료 처리는 $script:worker = $null 뒤라 예외가 나가면 다음 워커 없이
# 실행 상태로 남습니다. 정지하는 함수는 사유·심각도를 Stop-AllRun 앞에서 정합니다(Stop-AllRun 이 기동 종류·보류를 비움).
# 재입장 꼬리·reentered 는 어비스 '다시 하기'(혼자하기·우연한 만남·파티장)의 재입장 확인이 내므로 재입장 실행부·마무리 실행이 실제 게임에서 생깁니다(구현 명세 ⑤b4·⑤b5). 재개(resume) 기동은 코드 1 라우팅과 시작 게이트 S3 가 띄웁니다(구현 단계 ⑤c - 스위치 $script:abyssPartyRetryEnabled).

function Get-AbyssExitStopReason {
  # 종료 처리의 완료 기록 오류 정지 사유 꼬리 (설계 v11 R1 3.5 ⓑ) - 워커 [완료] 사유에 재입장 표지([terminal=InsideHandoff …])가 있으면
  # 캐릭터가 입장 키 없이 다음 판 던전 안에 있을 수 있어 '던전 안일 수 있음' 꼬리를 붙이고, 없으면 문구 그대로 돌려줍니다
  param([string]$Reason, [string]$WorkerReason)
  if ($WorkerReason.Contains('[terminal=InsideHandoff')) { return (Get-InsideHandoffStopReason -Reason $Reason) }
  return $Reason
}

function Get-WorkerDoneMarkers {
  # 워커 [완료] 사유의 표지 판별 (순수 - 구현 명세 ① 2.7 ① · 설계 v10 6.1 'GUI 계상 규칙' · v11 R1 3.2). 사유는 화면 변환 전 원문
  # ($script:lastWorkerDoneReason - 갈래 앞 공통 최종 수집까지 끝낸 값)이고, 코드 4 계상(Invoke-Code4Accounting)과 코드 0·11 재입장 판별
  # (Get-AbyssExitHandoffKind)이 이 판별 하나를 씁니다. 표지 = 워커가 [완료] 사유에 붙이는 영문 꼬리(앞 공백 + 괄호 + 그 낱말 + 닫는 괄호 - 창·상태줄에서는
  # Remove-WorkerDoneMarkerTails 가 지웁니다. 재입장 꼬리는 그 함수 밖):
  #  - Locked            ' (locked)'            : 워커가 완료 기록을 읽지 못해 넘겨받은 항목을 쓰지 못한 기동 - 그 nonce 를 done 으로 닫지 않음(재전달)
  #  - SelectionOverlay  ' (selection-overlay)' / MenuOverlay ' (menu-overlay)' : 선택 화면(상세 화면 포함)·ESC 메뉴에서 던전 안·밖을 몰라 조작 없이 멈춘
  #                      기동 - 같은 재전달, 커스텀 재개(resume) 기동이면 계상 자체를 보류
  #  - StartUnknown      ' (start-unknown)'     : 이어받기 시작 화면을 매칭 대기 한도 안에 확인하지 못해 조작 없이 멈춘 기동 - 같은 재전달·보류
  #                      (구현 명세 ② 2.7 G2 · 설계 v11 R4 3.3 - 안·밖 불명이면 판 소유권을 바꾸는 기록 없이 넘긴 기록을 보존)
  #  - Release           ' (release)'           : 놓아줌 - 워커가 그 항목의 판이 끝났다고 스스로 정한 정지(next 의 3버튼 보상 화면 시작(S 는 ⑤d 부터 마무리) · 이어받기 입장 대기 마감 ·
  #                      새 판 기록 실패). 재전달 집합에 넣지 않고 지금처럼 닫습니다 - Test-AbyssKeepLaunchOnStop 의 열어 둠도 이 표지로 끕니다(구현 명세 ② J22)
  #  - CycleDone         ' (cycle-done)'        : 사냥터 · 던전 · 심층의 결과 화면에서 재화가 모자라 멈춤, 또는 그 결과 화면을 본 뒤 게임이 꺼지거나 창이 사라짐 - 커스텀이 아니면 방금 끝난 판을 1회로 셈 (Invoke-Code4Accounting)
  #  - InsideHandoffNonce : 재입장 완료 줄 꼬리 '[terminal=InsideHandoff nonce=<guid>]' 의 nonce(없으면 빈 값)
  # 잠금 표지는 어비스 시작의 완료 기록 읽기(워커 Consume-Handoff)가, 선택 화면·ESC 메뉴·시작 화면 미확인·놓아줌 표지는 이어받기 기동(own·next - 선택 화면·ESC 메뉴 표지는 재개도)이 냅니다
  # (구현 명세 ② 2.1·2.5). 재입장 꼬리는 어비스 '다시 하기' 의 재입장 확인이 냅니다(구현 명세 ⑤b4·⑤b5).
  # own·next·마무리 실행 기동의 클리어 전 정지는 표지와 무관하게 넘긴 nonce 를 열어 둡니다(구현 명세 ② 5절 A-2 R-6 (나) · ⑤b5 G3 - 코드 4·코드 1 정지 끝 처리가 부르는
  # Test-AbyssKeepLaunchOnStop) - 그중 놓아줌 표지만 닫습니다
  param([string]$Reason)
  $markerText = [string]$Reason
  $handoffNonce = ''
  if ($markerText -match '\[terminal=InsideHandoff nonce=([0-9A-Fa-f-]+)\]') { $handoffNonce = $Matches[1] }
  return @{
    Locked             = $markerText.Contains(' (locked)')
    SelectionOverlay   = $markerText.Contains(' (selection-overlay)')
    MenuOverlay        = $markerText.Contains(' (menu-overlay)')
    StartUnknown       = $markerText.Contains(' (start-unknown)')
    Release            = $markerText.Contains(' (release)')
    CycleDone          = $markerText.Contains(' (cycle-done)')
    InsideHandoffNonce = $handoffNonce
  }
}

function Test-AbyssKeepLaunchOnStop {
  # 정지 끝 처리에서 이번 기동에 넘긴 nonce 를 열어 둘지 (순수 - 구현 명세 ② 2.7 G5 · 5절 A-2 R-6 (나) · J22). own·next 기동(이어받은 판)의 클리어 전
  # 정지면 참입니다 - 끝 처리가 그 nonce 를 done 으로 닫지 않아(Complete-AbyssExitJournal -KeepLaunched) 다음 시작이 같은 항목을 다시 받고, 이어받은 판의
  # 입장 직후 키를 다시 보내지 않습니다(닫으면 다음 던전 안 시작이 이어받을 항목 없이 새 기록을 만들어 같은 판에 입장 직후 키(음식 포함)를 한 번 더 보냄). 안·밖 불명이면
  # 판 소유권을 바꾸는 기록 없이 nonce 를 보존한다는 원칙(설계 v10 6.1 dev:530 v7 ② - 정지는 판정이 아니라 보류)과 같습니다.
  #  -LaunchKind : 이번 기동 종류($script:lastLaunchKind - none / next / own / resume / finish-only)
  #  -AfterClear : 클리어 근거 - 코드 4 = 이번 계상(완료 마커·완료 기록 경로) / 코드 1 정지 = 복구 대기·유효 마커·이 판의 미적용 클리어 기록
  #                (같은 항목 3회째 정지는 $markerExists, 그 밖 오류 정지는 라우팅의 'legacy-cleared') - 클리어한 판은 지금처럼 닫습니다
  #  -Release    : 놓아줌 표지 ' (release)'(Get-WorkerDoneMarkers) - 워커가 그 항목의 판이 끝났다고 스스로 정한 정지는 지금처럼 닫습니다(코드 4 만 넘김)
  # 마무리 실행(finish-only) 기동도 같습니다 - 그 워커는 같은 항목을 Role next 로 받은 기동이라 클리어 전 정지면 다음 수동 시작이 같은 항목을 이어받습니다(커스텀 - 비커스텀은 시작마다 실행 id 가 새로 나 이어받지 못하고 이어받기 없이 시작, 구현 명세 ⑤b5 5 A ③)
  # (구현 명세 ⑤b5 · 범위 ⑤-42 - 코드 1 은 마무리 실행 판별이 끝 처리 앞에서 정지해 이미 열어 둠). resume·none 은 늘 거짓입니다 - resume 은 열어 둘 까닭이 없습니다: 넘긴 항목이 미적용 재입장 요청이면 다음 시작 S3 와 후보 고르기 ① 이 launchState 를 보지 않고 다시 고르고 launched 로 되돌립니다(구현 단계 ⑤c G6).
  # 부르는 곳 = 코드 4 계상(Invoke-Code4Accounting)의 끝 처리와
  # 타이머 코드 1 갈래의 정지 두 곳(같은 항목 3회째 · 그 밖 오류). 인자 값만 보는 순수 판정이라 실패 경로가 없습니다
  param([string]$LaunchKind, [bool]$AfterClear, [bool]$Release = $false)
  return [bool]((@('own', 'next', 'finish-only') -contains $LaunchKind) -and -not $AfterClear -and -not $Release)
}

function Get-AbyssExitHandoffKind {
  # 코드 0·11 의 재입장(InsideHandoff) 판별 순수부 (설계 v11 R1 3.2 표 · 구현 명세 ① 2.6). 위 행이 이깁니다:
  #  1 커스텀인데 진행 위치를 못 읽음(-ReadStatus 'no-context' - 래퍼가 journal 을 열지 않음): 사유에 재입장 표지가 있으면 journal-error,
  #    없으면 none(지금처럼 커스텀 사슬이 받음)
  #  2 journal 읽기 실패 → journal-error. locked·corrupt 는 설계 v10 6.1 읽기 계약의 호출부 규칙이고, io-failed 는 그 표 뒤에 저장소에 생긴
  #    태그라 같은 줄에 둡니다 - 못 읽은 채 none 으로 흘리면 재입장한 판을 일반 회차처럼 넘겨 버립니다. 정지 문구의 '못 한 일' 은 실제 상태로
  #    적습니다(단계 2.6 구현 리뷰가 넘긴 정리 - 2.8): 커스텀은 진행 전진·기동을 막고 마커도 그대로 '(기록·마커 보존)', 비커스텀(owner = 실행 id)은
  #    계상이 이미 끝났고(공통 구간 +1) 진행 전진·완료 마커가 없어 못 한 일은 기동뿐 '(기록 보존)'
  #  3 이 판 owner 의 미적용 항목 중 stage reentered → inside-handoff(journal)
  #  4 3 이 없고 사유의 표지 nonce 가 같은 owner 의 미적용 retry-attempt·retry-clicked 항목 → inside-handoff(log) - reentered 기록이 실패해도
  #    워커는 이어 가므로(설계 v10 6.1 기록 시점 표) 종료 문구로 이어받고, 필수 기록이 stage 를 보정합니다
  #  5 표지가 있는데 4 에 맞는 항목이 없음(nonce 다름·이미 적용됨·다른 owner·단계 다름) → journal-error
  #  6 그 밖 none
  # '미적용' = nonce 가 applied 에 없음. owner 대조는 저장소의 Test-AbyssJournalOwnerMatch(커스텀 5필드 + 세대 / 비커스텀 runId). 같은 조건이
  # 여럿이면 가장 최근(배열 뒤쪽 - 기동 후보 고르기와 같은 규칙). 정지 사유 꼬리는 Get-AbyssExitStopReason(사유에 표지가 있을 때만).
  # 반환 @{ Kind(none / inside-handoff / journal-error); Nonce; Source(journal / log / ''); Reason(journal-error 의 정지 사유) }
  param([string]$ReadStatus, $Journal = $null, $Owner = $null, $Generation = 0, [string]$Reason = '')
  $markerSeen = $Reason.Contains('[terminal=InsideHandoff')
  if ($ReadStatus -eq 'no-context') {
    if (-not $markerSeen) { return @{ Kind = 'none'; Nonce = ''; Source = ''; Reason = '' } }
    return @{ Kind = 'journal-error'; Nonce = ''; Source = ''
      Reason = (Get-AbyssExitStopReason -Reason '커스텀 진행 위치를 읽지 못해 완료 기록을 대조하지 못함' -WorkerReason $Reason) }
  }
  if ($ReadStatus -ne 'ok') {
    $plainRun = [bool](Get-AbyssJournalField -Object $Owner -Name 'runId').Has
    $heldWhat = $(if ($plainRun) { '기동을 보류하고 정지 (기록 보존)' } else { '진행 전진·기동을 보류하고 정지 (기록·마커 보존)' })
    if ($ReadStatus -eq 'locked') {
      $failText = ('완료 기록 파일이 사용 중 - {0} {1}' -f $heldWhat, (Get-AbyssJournalLockedGuide))
    } elseif ($ReadStatus -eq 'corrupt') {
      $failText = '완료 기록 파일 손상 - 파일을 보존하고 정지 ' + (Get-AbyssJournalCorruptGuide)
    } else {
      $failText = ('완료 기록 파일을 읽지 못해 {0}' -f $heldWhat)
    }
    return @{ Kind = 'journal-error'; Nonce = ''; Source = ''; Reason = (Get-AbyssExitStopReason -Reason $failText -WorkerReason $Reason) }
  }
  $appliedNonces = @(@($Journal.applied) | ForEach-Object { [string]$_ })
  $reenteredNonce = ''
  foreach ($entry in @($Journal.entries)) {
    if ($null -eq $entry -or [string]$entry.stage -ne 'reentered' -or $appliedNonces -contains [string]$entry.nonce) { continue }
    if (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $Owner -Generation $Generation) { $reenteredNonce = [string]$entry.nonce }
  }
  if ($reenteredNonce) { return @{ Kind = 'inside-handoff'; Nonce = $reenteredNonce; Source = 'journal'; Reason = '' } }
  if (-not $markerSeen) { return @{ Kind = 'none'; Nonce = ''; Source = ''; Reason = '' } }
  # 표지 nonce 는 코드 4 계상과 같은 표지 판별에서 읽습니다(구현 명세 ① 2.7 ① - 표지 글자를 한 곳에)
  $markerNonce = [string](Get-WorkerDoneMarkers -Reason $Reason).InsideHandoffNonce
  $loggedNonce = ''
  foreach ($entry in @($Journal.entries)) {
    if ($null -eq $entry -or -not $markerNonce -or [string]$entry.nonce -ne $markerNonce) { continue }
    $entryStage = [string]$entry.stage
    if ($entryStage -ne 'retry-attempt' -and $entryStage -ne 'retry-clicked') { continue }
    if ($appliedNonces -contains [string]$entry.nonce) { continue }
    if (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $Owner -Generation $Generation) { $loggedNonce = [string]$entry.nonce }
  }
  if ($loggedNonce) { return @{ Kind = 'inside-handoff'; Nonce = $loggedNonce; Source = 'log'; Reason = '' } }
  return @{ Kind = 'journal-error'; Nonce = ''; Source = ''
    Reason = (Get-AbyssExitStopReason -Reason '재입장 완료 문구와 맞는 완료 기록이 없음 - 기동을 보류하고 정지' -WorkerReason $Reason) }
}

function Read-AbyssExitHandoff {
  # 코드 0·11 재입장 판별 래퍼 (설계 v11 R1 3.2 · 구현 명세 ① 2.6) - journal 잠금 읽기 1회 → 순수부 Get-AbyssExitHandoffKind. 타이머가 계상
  # +1·완료 줄 뒤, 커스텀 진행 전진 앞에서 부릅니다 - owner 는 진행 전의 이 판(커스텀 = 공통 구간이 읽은 컨텍스트 -Context, 비커스텀 = 이번
  # 실행 id)이라 config 를 새로 읽지 않습니다. 코드 0·11 이 아니거나 어비스 완료 기록 실행이 아니면(Test-AbyssHandoffRunActive) journal 을
  # 열지 않고 none, 커스텀인데 -Context 가 $null(설정 읽기 실패)이면 열지 않고 표 1행으로 정합니다. 저장소가 돌려준 복구 경고는 GUI 로그로
  # 남깁니다(로그는 호출부 몫). 이 읽기가 설계 v10 의 코드 0 처리가 하는 '재입장 표지 먼저 읽기' 그 1회입니다.
  # 예외는 읽지 못한 것과 같은 journal-error·같은 글자(순수부 2행 - 비커스텀 '기동 … (기록 보존)' / 커스텀 '진행 전진·기동 … (기록·마커 보존)')로
  # 돌려줍니다(밖으로 내지 않음 - 명세 5절 A4)
  param([int]$ExitCode, $Context = $null)
  $workerReason = [string]$script:lastWorkerDoneReason
  try {
    if ((($ExitCode -ne 0) -and ($ExitCode -ne 11)) -or -not (Test-AbyssHandoffRunActive)) {
      return @{ Kind = 'none'; Nonce = ''; Source = ''; Reason = '' }
    }
    if ($script:customActive) {
      if ($null -eq $Context) { return (Get-AbyssExitHandoffKind -ReadStatus 'no-context' -Reason $workerReason) }
      $owner = Get-CustomCanonicalOwner -Context $Context
      $generation = [int]$Context.Generation
    } else {
      $owner = @{ runId = [string]$script:runId }
      $generation = 0
    }
    $read = Read-AbyssJournal -Path $abyssJournalPath
    foreach ($readWarning in @($read.Warnings)) { Add-GuiLog ([string]$readWarning) }
    return (Get-AbyssExitHandoffKind -ReadStatus ([string]$read.Status) -Journal $read.Journal -Owner $owner -Generation $generation -Reason $workerReason)
  } catch {
    $heldWhat = $(if ($script:customActive) { '진행 전진·기동을 보류하고 정지 (기록·마커 보존)' } else { '기동을 보류하고 정지 (기록 보존)' })
    return @{ Kind = 'journal-error'; Nonce = ''; Source = ''
      Reason = (Get-AbyssExitStopReason -Reason ('완료 기록 파일을 읽지 못해 {0} (예외: {1})' -f $heldWhat, $_.Exception.Message) -WorkerReason $workerReason) }
  }
}

function Complete-AbyssExitJournal {
  # 종료 처리의 완료 기록 끝 처리 (설계 v10 6.1 'GUI 계상 규칙' 끝 문단 · v11 R1 3.3 · R2 3.7 · 구현 명세 ① 2.6) - 저장 1회(잠금 아래 한 mutation):
  #  ① 소비: 지금 owner 의 '클리어 이상'·미적용 항목 nonce 를 applied 에(그 판의 계상이 끝났다는 표시 - 다음 시작이 다시 세지 않음)
  #  ② 이번 기동에 넘긴 nonce($script:lastLaunchNonce) 항목을 launchState done 으로 - 이미 done 이면 그 항목을 건드리지 않습니다(워커가 남긴
  #     reason·screen 보존). -KeepLaunched 면 하지 않습니다(재전달 예외 - 다음 시작이 같은 nonce 를 다시 받음). own·next·마무리 실행 기동의 클리어 전 정지도 열어
  #     둡니다 - 코드 4 계상의 끝 처리와 코드 1 정지 두 곳이 Test-AbyssKeepLaunchOnStop 으로 이 인자를 정합니다(구현 명세 ② 2.7 G5 · 5절 A-2 R-6 (나) -
  #     놓아줌 표지 ' (release)' 만 지금처럼 닫음)
  # 소비하는 종료·안 하는 종료:
  #  - 커스텀 코드 0·11 은 -ConsumeOnly 가 아니면 소비하지 않고 ② 만 합니다 - 소비는 커스텀 사슬의 진행 전진(Step-CustomProgress) 성공 바로 뒤
  #    -ConsumeOnly 호출이 합니다. 전진 저장이 실패하면 미적용 cleared 가 남아 다음 시작이 그 판의 마무리 복구를 예약합니다(완료 마커를 못
  #    쓴 판도 같은 판을 다시 돌지 않게 - 명세 리뷰 3 P1). -ConsumeOnly 는 ① 만 합니다(nonce 는 건드리지 않음)
  #  - 소비는 코드 0·11·4·10 만 - 오류 종료(코드 1 과 그 밖 코드)는 소비하지 않습니다(다음 시작의 복구 근거 - 명세 5절 A6ⓐ)
  #  - 코드 10 이라도 마무리 복구 기동($script:customRecoveryPending)이면 소비하지 않습니다 - 복귀 중 안전 중지의 코드 10 은 복구 미완료라
  #    마커를 지우지 않는 것과 같게 둡니다(명세 5절 A6ⓑ (가))
  # -Context: 커스텀 소비의 owner - 진행 컨텍스트(Get-CustomCurrentContext 반환) 또는 owner(5필드 + generation - 마무리 실행의 보류 Owner).
  #   넘기지 않았으면(코드 10 - 진행 전진이 없음) 지금 컨텍스트를 읽고, 넘겼는데 $null 이면(설정 읽기 실패) 다시 읽지 않고 소비를 건너뜁니다
  #   (② 는 함). 비커스텀은 이번 실행 id 가 owner 라 이 인자를 쓰지 않습니다.
  # 할 일이 없으면(어비스 완료 기록 실행이 아님 · 소비도 넘긴 nonce 도 없음) journal 을 열지 않고 $true.
  # 반환 $true = 이어서 진행 / $false = 이 함수 안에서 오류 정지까지 함(호출부는 return). 코드 0·11 이 성공하면 비커스텀 재입장 오류 연속
  # ($script:abyssErrorStreak)을 0 으로 되돌립니다 - 타이머 문장 순서(T4-e 2d)를 그대로 두려고 여기서 합니다(명세 5절 B4).
  # 예외를 밖으로 내지 않습니다(명세 5절 A4) - 잡아서 기록 실패와 같은 오류 정지
  param([int]$ExitCode, $Context = $null, [switch]$KeepLaunched, [switch]$ConsumeOnly)
  $workerReason = [string]$script:lastWorkerDoneReason
  $successCode = (@(0, 11) -contains $ExitCode)
  # 실패 문구의 '무엇을 못 하고 멈추나' 는 부른 자리의 실제 단계로 고릅니다 - 이미 끝난 일을 '보류' 라고 적거나 지운 마커를 '보존' 이라고
  # 적지 않게(단계 2.6 구현 검증 - 명세 대조 P3-2):
  #  - 마무리 실행 기동의 끝(기동 종류 finish-only - 완주 처리의 두 호출·비커스텀 완주·코드 10 첫 문장): 기동할 다음 판이 없고 정지는 띄울 때
  #    정했으므로 '완료 표시를 남기지 못하고 정지'. 커스텀 0·11 은 대기열 반영(진행 전진·마커 정리)이 이미 끝나 '(진행은 반영됨)', 그 밖 '(기록 보존)'
  #  - 코드 4(조건 정지 - 다음 기동이 없음): 계상(마커 경로·기록 규칙)은 이 끝 처리 앞의 Invoke-Code4Accounting 이 이미 했고 못 한 일은
  #    완료 표시(소비·done)뿐 - '완료 표시를 남기지 못하고 정지 (기록 보존)'(구현 명세 ① 2.7 - 설계 v10 6.1 의 '계상·기동을 보류' 는 읽기
  #    실패로 계상 앞에서 멈출 때의 문구라 계상이 끝난 이 자리와 맞지 않음). 오류 종료(코드 1 과 그 밖 코드 - 2.8)도 같은 글자입니다: 타이머가
  #    정지하기로 정한 경로(같은 항목 3회째 · 그 밖 오류)에서만 부르고 계상·소비가 없어 못 한 일은 이번 기동 nonce 의 done 표시뿐입니다
  #  - 비커스텀 0·11(일반 끝 처리)·일반 코드 10: 계상(0·11 은 타이머가 이미 +1, 10 은 계상 없음)·진행 전진·완료 마커와 무관하게 못 한 일은
  #    기동뿐 - 사용 중도 저장 실패와 같은 '기동을 보류하고 정지 (기록 보존)'(단계 2.6 구현 리뷰 P3 · 코드 10 은 같은 리뷰가 2.7 로 넘김 -
  #    코드 10 은 계상하지 않고 마커도 건드리지 않음)
  #  - 그 밖(커스텀 0·11): 사용 중 = 진행 전진 앞(첫 호출) '진행 전진·기동' / 전진 뒤 소비(-ConsumeOnly) '기동' 을 보류 (기록·마커 보존).
  #    저장 실패·예외 = '기동을 보류하고 정지 (기록 보존)'(명세 2.6 제안 문구)
  # 손상 문구('파일을 보존하고 정지')는 어디서나 같은 글자입니다(진행 전진·마커 표현 없음).
  # 예외 갈래(catch)도 같은 글자를 쓰도록 try 앞에서 정합니다 - 문자열만 고르는 식이라 예외가 나지 않습니다
  if ([string]$script:lastLaunchKind -eq 'finish-only') {
    $keptText = $(if ($script:customActive -and $successCode) { '진행은 반영됨' } else { '기록 보존' })
    $lockedWhat = ('마무리 실행 완료 표시를 남기지 못하고 정지 ({0})' -f $keptText)
    $saveWhat = $lockedWhat
  } elseif (@(0, 11, 10) -notcontains $ExitCode) {
    $lockedWhat = '완료 표시를 남기지 못하고 정지 (기록 보존)'
    $saveWhat = $lockedWhat
  } elseif (($successCode -and -not $script:customActive) -or ($ExitCode -eq 10)) {
    $lockedWhat = '기동을 보류하고 정지 (기록 보존)'
    $saveWhat = $lockedWhat
  } else {
    $heldWhat = $(if ($ConsumeOnly) { '기동' } else { '진행 전진·기동' })
    $lockedWhat = ('{0}을 보류하고 정지 (기록·마커 보존)' -f $heldWhat)
    $saveWhat = '기동을 보류하고 정지 (기록 보존)'
  }
  try {
    if (-not (Test-AbyssHandoffRunActive)) { return $true }
    $doConsume = ($ConsumeOnly -or -not ($script:customActive -and $successCode))
    if (@(0, 11, 4, 10) -notcontains $ExitCode) { $doConsume = $false }
    if (($ExitCode -eq 10) -and $script:customRecoveryPending) { $doConsume = $false }
    $doneNonce = ''
    if (-not $ConsumeOnly -and -not $KeepLaunched) { $doneNonce = [string]$script:lastLaunchNonce }
    $consumeOwner = $null
    $consumeGeneration = 0
    if ($doConsume -and -not $script:customActive) {
      $consumeOwner = @{ runId = [string]$script:runId }
    } elseif ($doConsume) {
      $ownerSource = $Context
      if (-not $PSBoundParameters.ContainsKey('Context')) { $ownerSource = Get-CustomCurrentContext }
      if ($null -eq $ownerSource) {
        $doConsume = $false
      } elseif ((Get-AbyssJournalField -Object $ownerSource -Name 'fingerprint').Has) {
        $consumeOwner = $ownerSource
        $consumeGeneration = [int](Get-AbyssJournalField -Object $ownerSource -Name 'generation').Value
      } else {
        $consumeOwner = Get-CustomCanonicalOwner -Context $ownerSource
        $consumeGeneration = [int]$ownerSource.Generation
      }
    }
    if ($doConsume -or $doneNonce) {
      # mutator 는 클로저로 만듭니다 - 클로저가 아니면 저장 함수의 지역 변수가 같은 이름의 이 함수 변수를 가립니다(동적 스코프 - 실측). 클로저
      # 안에서는 $script: 를 읽지 않고 위 지역 변수만 쓰며, 부르는 함수는 최상위 함수뿐입니다(명세 ① 2.0 체크리스트 5·6)
      $mutator = {
        param($journal, $change)
        if ($doConsume) {
          $appliedNonces = @(@($journal.applied) | ForEach-Object { [string]$_ })
          $consumedNonces = @()
          foreach ($entry in @($journal.entries)) {
            if ($null -eq $entry) { continue }
            $entryNonce = [string]$entry.nonce
            if (-not $entryNonce -or $appliedNonces -contains $entryNonce -or $consumedNonces -contains $entryNonce) { continue }
            if ((Get-AbyssJournalStageRank -Stage ([string]$entry.stage)) -lt 1) { continue }
            if (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $consumeOwner -Generation $consumeGeneration) { $consumedNonces += $entryNonce }
          }
          if ($consumedNonces.Count -gt 0) {
            $journal.applied = @(@($journal.applied) + $consumedNonces)
            $change.Changed = $true
          }
        }
        if ($doneNonce) {
          foreach ($entry in @($journal.entries)) {
            if ($null -eq $entry -or [string]$entry.nonce -ne $doneNonce -or [string]$entry.launchState -eq 'done') { continue }
            Set-AbyssJournalProperty -Object $entry -Name 'launchState' -Value 'done'
            $change.Changed = $true
          }
        }
      }.GetNewClosure()
      $update = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
      # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
      foreach ($updateWarning in @($update.Warnings)) { Add-GuiLog ([string]$updateWarning) }
      $updateTag = [string]$update.Tag
      if ($updateTag -ne 'changed' -and $updateTag -ne 'unchanged') {
        # 사용 중·저장 실패 문구의 뒷부분은 함수 머리에서 부른 자리의 단계로 골랐습니다($lockedWhat·$saveWhat). 손상은 어디서나 같은 글자
        if ($updateTag -eq 'locked') {
          $failText = ('완료 기록 파일이 사용 중 - {0} {1}' -f $lockedWhat, (Get-AbyssJournalLockedGuide))
        } elseif ($updateTag -eq 'corrupt') {
          $failText = '완료 기록 파일 손상 - 파일을 보존하고 정지 ' + (Get-AbyssJournalCorruptGuide)
        } else {
          $failText = ('완료 기록 저장 실패 - {0}' -f $saveWhat)
        }
        Stop-AllRun -IsError (Get-AbyssExitStopReason -Reason $failText -WorkerReason $workerReason)
        $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        return $false
      }
    }
    if ($successCode) { $script:abyssErrorStreak = 0 }
    return $true
  } catch {
    Stop-AllRun -IsError (Get-AbyssExitStopReason -Reason ('완료 기록 저장 실패 - {0} (예외: {1})' -f $saveWhat, $_.Exception.Message) -WorkerReason $workerReason)
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
    return $false
  }
}

function Invoke-InsideHandoffExit {
  # 재입장(InsideHandoff) 실행부 (설계 v11 R1 3.4·4 · 구현 명세 ① 2.6·2.8). 판별이 inside-handoff 인 코드 0·11 종료(타이머)와 reentered 뒤의
  # 코드 1 종료(Invoke-Code1JournalRouting - -ExitCode 1)를 받아, '다시 하기'로 들어간 다음 판 던전 안에 입장 키 없이 서 있는 캐릭터를 반드시 다음
  # 워커로 이어 줍니다 - 정지 조건이어도 곧바로 멈추지 않고 마무리 실행(finish-only)으로 그 판을 끝까지 한 뒤 멈춥니다(설계 R1 3.5 - Stop-AllRun
  # 으로 끝내면 캐릭터가 던전 안에 방치됨). 계상 +1·완료 줄은 부른 쪽이 이미 했습니다.
  #  1 (커스텀) 타이머 커스텀 사슬과 같은 단계·순서 - 오류 연속 0 · 재시작 해제 · PREV = 끝난 판 · 진행 전진 · 복구 대기 해제 · 마커 정리 ·
  #    바퀴 완주 판정. 진행 저장이 실패하면 즉시 멈추지 않고 대기열에 원소(owner = 끝난 판 · 단계는 부른 자리 - 코드 0·11 = inside-handoff,
  #    코드 1 = code1-routed, 명세 5절 B7)를 남긴 뒤 보류 step-failed 로 마무리 실행합니다(마무리 실행 완주 처리나 다음 시작이 대기열을 반영) -
  #    대기열을 못 남기면 오류 정지('사용 중' 이면 잠금 파일 안내)
  #  2 필수 기록 1건(잠금 아래 한 mutation - 일반 끝 처리를 겸함): 이 항목과 같은 owner 의 미적용 '클리어 이상' 항목 applied · nextOwner 확정
  #    (비커스텀 = 이번 실행 id, 커스텀 = 전진에 성공했으면 전진 뒤 위치 - 기록과 다르면 GUI 값으로 고치고 [경고], 실패했으면 기록 값 그대로)
  #    · stage 가 retry-attempt·retry-clicked 면 reentered 로 보정 · launchState launched · 이번 기동에 넘긴 nonce 가 이 항목과 다를 때만 그
  #    항목 done(같으면 재개 기동의 재입장 - 같은 항목을 다음 기동에 다시 넘기므로 열어 둠). 실패하면 기동하지 않고 오류 정지
  #  3 판단 - 비커스텀: 다음 회차 판단 순수부(Get-NextCycleAction, 준비 실행 연속 0) / 커스텀: 진행 저장 실패 > 안전 중지 > 바퀴 완주 > 없음
  #  4 기동 계획 - 다음 판(next-owner) 또는 마무리 실행 + 보류 @{ Kind; Reason; IsError; Owner; Position; Snapshot }:
  #     Owner = 필수 기록이 확정한 nextOwner 의 5필드 + 그 항목의 generation(형제 필드)을 generation 키로(커스텀 - 마무리 실행 기동이 ITEM·OWNER·
  #     GENERATION·NEXT 와 기동 후보 대조를 이 값으로 만듭니다. nextOwner 를 그대로 넣으면 세대가 0 이 되어 세대 1 이상인 판의 OWNER·마커가
  #     무효가 되고 후보도 못 고릅니다) / 비커스텀 @{ runId }. Snapshot = 진행 전 컨텍스트(-FinishedContext - 마무리 실행이 config 를 다시 읽지
  #     않고 목록을 만듦), 비커스텀 $null
  # 1~4 는 try 안에서 계획만 정하고, 실패 경로는 오류 정지 뒤 return 입니다. catch 도 오류 정지 뒤 return - PS 5.1 은 catch 가 끝나면 try 다음
  # 문장으로 이어 가므로 return 이 없으면 정지 뒤 기동합니다(설계 R1 3.4 실행 확인). 기동은 try 밖 마지막 문장 한 번 - 기동 뒤 예외가 방금
  # 띄운 워커를 정지로 죽이지 않게 하고, 기동 함수는 스스로 예외를 내지 않습니다(설계 R1 3.8). 정지 사유 끝에는 늘 '던전 안일 수 있음' 꼬리
  # (설계 R1 3.5 ⓐ). -Handoff = 판별 결과 @{ Kind; Nonce; Source; Reason }
  param([int]$ExitCode, $Handoff, $FinishedContext = $null)
  $launchPlan = $null
  try {
    $handoffNonce = [string]$Handoff.Nonce
    $isCustom = [bool]$script:customActive
    $launchNonce = [string]$script:lastLaunchNonce
    $stepFailed = $false
    $lapComplete = $false
    $afterContext = $null
    $ownerNow = @{ runId = [string]$script:runId }
    $generationNow = 0
    if ($isCustom) {
      $ownerNow = $null
      if ($null -ne $FinishedContext) {
        $ownerNow = Get-CustomCanonicalOwner -Context $FinishedContext
        $generationNow = [int]$FinishedContext.Generation
      }
      $wasRecovery = $script:customRecoveryPending
      $script:customErrorStreak = 0
      $script:customRestart = $false
      if ($FinishedContext) { $script:customPrevItem = Format-CustomItemToken -Item $FinishedContext.Item }
      $advanced = Step-CustomProgress
      if (-not $advanced) {
        $stepFailed = $true
        $queueStage = $(if ($ExitCode -eq 1) { 'code1-routed' } else { 'inside-handoff' })
        if (-not (Add-AbyssPendingEntry -Stage $queueStage -Owner $ownerNow -Generation $generationNow -Nonce $handoffNonce)) {
          # 대기열이 '사용 중' 으로 실패했으면 잠금 파일 안내를 붙이고(대기열 함수가 남긴 태그 - 단계 2.6 구현 리뷰), 재입장 꼬리는 그 뒤 맨 끝
          Stop-AllRun -IsError (Get-InsideHandoffStopReason -Reason (Get-AbyssPendingStopReason -Reason '커스텀 진행 기록·대기열 저장 실패 - 중복 실행 방지를 위해 정지'))
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return
        }
      } else {
        $script:customRecoveryPending = $false
        if (-not (Clear-CustomMarkerFile -Path $customMarkerFile)) {
          Add-GuiLog '[경고] 완료 마커 파일을 정리하지 못했습니다 - 다음 회차 시작 때 다시 정리합니다.'
        }
        if ($wasRecovery) { Add-GuiLog '[커스텀] 마무리 복구 완료 - 다음 항목으로 진행합니다.' }
        if ($FinishedContext) {
          $lapComplete = Test-CustomLapComplete -ListRepeat $FinishedContext.ListRepeat `
            -ListRepeatCount $FinishedContext.ListRepeatCount -Lap ([int]$advanced.lap)
        }
        $afterContext = Get-CustomCurrentContext
      }
    }
    # 2 필수 기록 - 확정할 nextOwner(전진 뒤 위치의 5필드 · 비커스텀은 실행 id). 전진에 실패했거나 전진 뒤 위치를 못 읽으면 기록 값 그대로
    $guiNextOwner = $null
    if (-not $isCustom) {
      $guiNextOwner = [pscustomobject]@{ runId = [string]$script:runId }
    } elseif ($null -ne $afterContext) {
      $afterOwner = Get-CustomCanonicalOwner -Context $afterContext
      $guiNextOwner = [pscustomobject]@{ fingerprint = [string]$afterOwner.fingerprint; orderKey = [string]$afterOwner.orderKey
        lap = [int]$afterOwner.lap; index = [int]$afterOwner.index; item = [string]$afterOwner.item }
    }
    # 클로저(-Expect·-Mutator)는 $script: 를 읽지 않고 위 지역 변수만 쓰며, 결과는 $record 해시테이블로 돌려받습니다(명세 ① 2.0 체크리스트 5·6)
    $record = @{ NextOwner = $null; Generation = 0; Replaced = $false }
    $expect = {
      param($journal)
      return [bool](@(@($journal.entries) | Where-Object { ($null -ne $_) -and ([string]$_.nonce -eq $handoffNonce) }).Count -gt 0)
    }.GetNewClosure()
    $mutator = {
      param($journal, $change)
      $appliedNonces = @(@($journal.applied) | ForEach-Object { [string]$_ })
      $newApplied = @()
      $target = $null
      foreach ($entry in @($journal.entries)) {
        if ($null -eq $entry) { continue }
        $entryNonce = [string]$entry.nonce
        if ($entryNonce -eq $handoffNonce) { $target = $entry }
        if (-not $entryNonce -or $appliedNonces -contains $entryNonce -or $newApplied -contains $entryNonce) { continue }
        if (($entryNonce -eq $handoffNonce) -or (((Get-AbyssJournalStageRank -Stage ([string]$entry.stage)) -ge 1) -and
            (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $ownerNow -Generation $generationNow))) { $newApplied += $entryNonce }
      }
      if ($newApplied.Count -gt 0) {
        $journal.applied = @(@($journal.applied) + $newApplied)
        $change.Changed = $true
      }
      $targetGeneration = [int](Get-AbyssJournalField -Object $target -Name 'generation').Value
      if (($null -ne $guiNextOwner) -and -not (Test-AbyssJournalOwnerMatch -Entry $target -Owner $guiNextOwner -Generation $targetGeneration -Field 'nextOwner')) {
        Set-AbyssJournalProperty -Object $target -Name 'nextOwner' -Value $guiNextOwner
        $record.Replaced = $true
        $change.Changed = $true
      }
      $targetStage = [string]$target.stage
      if (($targetStage -eq 'retry-attempt') -or ($targetStage -eq 'retry-clicked')) {
        Set-AbyssJournalProperty -Object $target -Name 'stage' -Value 'reentered'
        $change.Changed = $true
      }
      if ([string]$target.launchState -ne 'launched') {
        Set-AbyssJournalProperty -Object $target -Name 'launchState' -Value 'launched'
        $change.Changed = $true
      }
      if ($launchNonce -and ($launchNonce -ne $handoffNonce)) {
        foreach ($entry in @($journal.entries)) {
          if ($null -eq $entry -or [string]$entry.nonce -ne $launchNonce -or [string]$entry.launchState -eq 'done') { continue }
          Set-AbyssJournalProperty -Object $entry -Name 'launchState' -Value 'done'
          $change.Changed = $true
        }
      }
      $record.NextOwner = (Get-AbyssJournalField -Object $target -Name 'nextOwner').Value
      $record.Generation = $targetGeneration
    }.GetNewClosure()
    $recordResult = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator -Expect $expect
    foreach ($recordWarning in @($recordResult.Warnings)) { Add-GuiLog ([string]$recordWarning) }
    $recordTag = [string]$recordResult.Tag
    if ($recordTag -ne 'changed' -and $recordTag -ne 'unchanged') {
      # 사용 중·손상은 설계 v10 6.1 호출부 규칙 문구(설계 R1 3.5 '그 문구가 있으면 그것'), 그 밖(기록 실패·판별한 항목이 사라짐)은 설계 R1 3.5 ②.
      # 사용 중 문구의 괄호는 실제 상태로 고릅니다 - 커스텀 전진에 성공했으면 마커를 위 1 에서 이미 정리해 '(기록 보존)', 그 밖(비커스텀 · 진행
      # 저장 실패 - 마커 정리 전)은 '(기록·마커 보존)' (단계 2.6 구현 검증 - 명세 대조 P3-2)
      if ($recordTag -eq 'locked') {
        $keptText = $(if ($isCustom -and -not $stepFailed) { '기록 보존' } else { '기록·마커 보존' })
        $recordFail = ('완료 기록 파일이 사용 중 - 기동을 보류하고 정지 ({0}) {1}' -f $keptText, (Get-AbyssJournalLockedGuide))
      } elseif ($recordTag -eq 'corrupt') {
        $recordFail = '완료 기록 파일 손상 - 파일을 보존하고 정지 ' + (Get-AbyssJournalCorruptGuide)
      } else {
        $recordFail = '재입장 완료 기록 실패 - 기동을 보류하고 정지 (기록 보존)'
      }
      Stop-AllRun -IsError (Get-InsideHandoffStopReason -Reason $recordFail)
      $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
      return
    }
    if ($isCustom -and $record.Replaced) { Add-GuiLog '[경고] 재입장 완료 기록의 다음 판 위치가 진행 기록과 달라 진행 기록 값으로 고쳤습니다' }
    if ([string]$Handoff.Source -eq 'log') { Add-GuiLog '[경고] 재입장 완료 기록이 없어 종료 문구로 이어받기를 확인했습니다 - 완료 기록을 보정하고 이어 갑니다' }
    if (@(0, 11) -contains $ExitCode) { $script:abyssErrorStreak = 0 }
    # 3 판단 → 4 계획. 보류 사유 = 정지할 때의 사유 글자 그대로(정지 리터럴을 여기 따로 쓰지 않음 - 완주 처리가 이 값으로 정지)
    $holdKind = ''
    $holdReason = ''
    $holdIsError = $false
    if ($isCustom) {
      if ($stepFailed) { $holdKind = 'step-failed'; $holdReason = '커스텀 진행 기록 저장 실패'; $holdIsError = $true }
      elseif ($script:stopRequested) { $holdKind = 'safe-stop'; $holdReason = '안전 중지' }
      elseif ($lapComplete) { $holdKind = 'lap-complete'; $holdReason = '지정 바퀴 완료' }
    } else {
      # 다음 회차 판단 순수부를 그대로 씁니다 - 지정 횟수·지정 시각 계산은 Invoke-NextCycleDecision 과 같은 식(설계 R1 3.6 (가))
      $reachedTarget = ($script:targetCycles -gt 0 -and $script:completedCycles -ge $script:targetCycles)
      $timeAllows = Test-TimeAllowsNextCycle
      $nextAction = Get-NextCycleAction -ExitCode $ExitCode -StopRequested $script:stopRequested -ReachedTarget $reachedTarget -PreparedStreak 0 -TimeAllows $timeAllows
      if ($nextAction -eq 'safe-stop') { $holdKind = 'safe-stop'; $holdReason = '안전 중지' }
      elseif ($nextAction -eq 'count') { $holdKind = 'count'; $holdReason = '지정 횟수 완료' }
      elseif ($nextAction -eq 'time') { $holdKind = 'time'; $holdReason = ('지정 시간({0}) 도달' -f $script:targetTime.ToString('HH:mm')) }
      elseif (($ExitCode -eq 11) -and (-not $timeAllows)) {
        # 다음 회차 판단의 코드 11 안내와 같은 1줄 - 워커가 지정 시각 전에 이어 가기로 정했으니 이어받습니다
        Add-GuiLog ('[안내] 지정 시간({0}) 전에 워커가 다음 판으로 이어 가기로 정했습니다 - 다음 워커가 이어받아 마무리합니다.' -f $script:targetTime.ToString('HH:mm'))
      }
    }
    if (-not $holdKind) {
      $launchPlan = @{ Kind = 'next-owner' }
    } else {
      if ($isCustom) {
        $holdOwner = $null
        if ($null -ne $record.NextOwner) {
          $holdOwner = @{
            fingerprint = [string]$record.NextOwner.fingerprint
            orderKey    = [string](Get-AbyssJournalField -Object $record.NextOwner -Name 'orderKey').Value
            lap         = [int]$record.NextOwner.lap
            index       = [int]$record.NextOwner.index
            item        = [string]$record.NextOwner.item
            generation  = [int]$record.Generation
          }
        }
        # 위치 문구 = 진행 컨텍스트와 같은 식(전진 뒤 위치를 읽었으면 그 문구, 아니면 보류 Owner 의 칸을 진행 전 목록 기준으로)
        $holdPosition = ''
        if ($null -ne $afterContext) {
          $holdPosition = [string]$afterContext.Position
        } elseif (($null -ne $holdOwner) -and ($null -ne $FinishedContext)) {
          $holdPosition = Get-CustomPositionText -Lap $holdOwner.lap -Index $holdOwner.index -Total ([int]$FinishedContext.Total)
          if ($FinishedContext.RandomOrder) { $holdPosition += ' (랜덤)' }
        }
        $hold = @{ Kind = $holdKind; Reason = $holdReason; IsError = $holdIsError; Owner = $holdOwner; Position = $holdPosition; Snapshot = $FinishedContext }
      } else {
        $hold = @{ Kind = $holdKind; Reason = $holdReason; IsError = $holdIsError; Owner = @{ runId = [string]$script:runId }; Position = ''; Snapshot = $null }
      }
      $launchPlan = @{ Kind = 'finish-only'; Hold = $hold }
      $noticeTag = $(if ($holdIsError) { '[경고]' } else { '[안내]' })
      # 끝 화면(구현 명세 ⑤b6): 마무리 실행 워커는 보상 결정 ①(exit)로 '나가기' 를 눌러 던전 밖에서 끝납니다 - 보류 사유가 안전 중지면 필드(예약 파일이
      # 남아 있어 복귀 루프가 필드 확정에서 소비), 그 밖은 필드에서 연 어비스 선택 화면
      Add-GuiLog ("{0} 마무리 실행: {1} - '다시 하기'로 이미 들어간 판을 끝까지 하고 '나가기'로 던전 밖에 나와 멈춥니다" -f $noticeTag, $holdReason)
    }
  } catch {
    Stop-AllRun -IsError (Get-InsideHandoffStopReason -Reason ('재입장 처리 중 예외 - 기동을 보류하고 정지 ({0})' -f $_.Exception.Message))
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
    return
  }
  if ($launchPlan.Kind -eq 'finish-only') { Start-NextCycle -FinishOnlyHold $launchPlan.Hold }
  elseif ($launchPlan.Kind -eq 'next-owner') { Start-NextCycle -FromInsideHandoff }
}

function Complete-FinishOnlyCycle {
  # 마무리 실행(finish-only) 기동이 끝났을 때 (설계 v11 R1 3.7 표 · 구현 명세 ① 2.6). 정지는 마무리 실행을 띄울 때 이미 정했으므로 다음 회차
  # 판단(Invoke-NextCycleDecision)·커스텀 사슬을 거치지 않고 보류 사유로 멈춥니다 - 진행 저장 실패 보류는 디스크 진행이 늦어 일반 사슬이 다음
  # 항목을 잘못 고를 수 있습니다. 계상 +1·완료 줄(위치 = 보류 위치)은 타이머 공통 구간이 이미 했습니다.
  #  - 코드 0·11 커스텀: 대기열에 finish-only-complete(owner = 보류 Owner - 디스크 위치가 아님) → 대기열 순서 반영(Invoke-AbyssPendingAdvance
  #    -Caller finish - 대기열을 비우면 완료 마커 정리까지. 기록·반영 실패면 대기열·마커 보존 + 오류 정지('사용 중' 이면 잠금 파일 안내),
  #    마커 정리 실패는 그 함수의 [경고]) →
  #    끝 처리 두 호출: ⓐ 이번 기동 nonce done(커스텀 0·11 이라 소비 없음) ⓑ -ConsumeOnly 로 보류 Owner 의 미적용 cleared 소비(명세 리뷰 3
  #    확인 라운드 P1 - 한 호출로는 둘 중 하나가 빠짐) → 바퀴 완주 보류면 진행 초기화 뒤 '지정 바퀴 완료', 그 밖은 보류 사유로 정지
  #  - 코드 0·11 비커스텀: 끝 처리(이번 실행의 미적용 cleared 소비 · nonce done) → 보류 사유로 정지
  #  - 코드 10(안전망 - 정상 경로에는 없음): 이 함수는 기록을 바꾸지 않고 보류 사유로 정지합니다. 끝 처리(소비·nonce done)는 코드 10 갈래
  #    첫 문장이 이미 했습니다(설계 R2 3.7 · R1 H31) - nonce 를 launched 로 두면 다음 수동 시작이 같은 nonce 를 다시 받아 선택 화면 시작에서
  #    (selection-overlay) 정지가 반복됩니다
  # 끝 처리가 $false 면 그 함수 안에서 이미 오류 정지했으므로 그대로 끝냅니다. 예외를 밖으로 내지 않습니다(명세 5절 A4)
  param([int]$ExitCode)
  try {
    $hold = $script:finishOnlyHold
    $holdReason = [string]$hold.Reason
    $holdIsError = [bool]$hold.IsError
    if (@(0, 11) -contains $ExitCode) {
      if ($script:customActive) {
        # 대기열 기록·반영이 '사용 중' 으로 실패했으면 정지 문구 끝에 잠금 파일 안내(대기열 함수가 남긴 태그 - 단계 2.6 구현 리뷰)
        if (-not (Add-AbyssPendingEntry -Stage 'finish-only-complete' -Owner $hold.Owner -Generation $hold.Owner.generation -Nonce ([string]$script:lastLaunchNonce))) {
          Stop-AllRun -IsError (Get-AbyssPendingStopReason -Reason '마무리 실행 완료 기록 저장 실패 - 대기열·마커를 보존하고 정지')
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return
        }
        if (-not (Invoke-AbyssPendingAdvance -Caller 'finish')) {
          Stop-AllRun -IsError (Get-AbyssPendingStopReason -Reason '마무리 실행 진행 반영 실패 - 대기열·마커를 보존하고 정지')
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return
        }
        if (-not (Complete-AbyssExitJournal -ExitCode $ExitCode -Context $hold.Owner)) { return }
        if (-not (Complete-AbyssExitJournal -ExitCode $ExitCode -Context $hold.Owner -ConsumeOnly)) { return }
        if ([string]$hold.Kind -eq 'lap-complete') {
          # 완주 정지 = 진행 기록 자동 삭제(타이머 커스텀 사슬의 바퀴 완주와 같은 성공·실패 문구)
          if (Reset-CustomProgress) {
            Stop-AllRun '지정 바퀴 완료'
          } else {
            Stop-AllRun -IsError '지정 바퀴 완료 후 진행 초기화 저장 실패'
            $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          }
          return
        }
      } elseif (-not (Complete-AbyssExitJournal -ExitCode $ExitCode)) {
        return
      }
    }
    if ($holdIsError) {
      Stop-AllRun -IsError $holdReason
      $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
    } else {
      Stop-AllRun $holdReason
    }
  } catch {
    Stop-AllRun -IsError ('마무리 실행 완주 처리 중 예외 - 정지 ({0})' -f $_.Exception.Message)
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
  }
}

function Get-Code4JournalPlan {
  # 코드 4(조건 정지)의 완료 기록 계상 결정 (순수 - 구현 명세 ① 2.7 ③ · 설계 v10 6.1 'GUI 계상 규칙(코드 4)' ①~⑤). 실행은 Invoke-Code4Accounting.
  #  ① 커스텀 + 지금 항목의 유효한 완료 마커(-MarkerValid) → 'marker' - 예전 마커 경로로 1회(그 판의 클리어 기록은 끝 처리가 소비만)
  #  기록 규칙(②③)은 어비스 완료 기록 실행(-InRange)에서만 보고, 잠금 읽기(-ReadStatus)가 'ok' 가 아니면 'held'(기록 규칙 보류 - 부른 쪽이 오류 정지)
  #  ②③ 지금 owner(-Owner: 커스텀 = 진입 컨텍스트의 5필드 + 세대 / 비커스텀 = 이번 실행 id)의 유효한 클리어 기록 → 'journal'. 유효 = 단계가
  #     '클리어 이상' ∧ owner 일치(커스텀 5필드 + 세대 · 비커스텀 runId) ∧ nonce 가 applied 밖. 여럿이면 가장 최근(배열 뒤쪽)의 nonce.
  #     커스텀인데 진입 컨텍스트를 못 읽었으면(-Owner $null) 대조하지 않습니다 - 기록을 그대로 남겨 다음 시작이 이어받게(명세 5절 B13)
  #  ④ 는 두지 않습니다 - 설계의 '사유 표지로 1회 계상' 은 워커가 그 표지를 내지 않아 뺐습니다(설계 R6 4절)
  #  ⑤ 그 밖 → 'none'(계상 0)
  # 반환 @{ Rule; Nonce } - Nonce = 'journal' 이 고른 클리어 기록의 nonce(그 밖 빈 값)
  param([bool]$MarkerValid, [bool]$InRange, [string]$ReadStatus = '', $Journal = $null, $Owner = $null, $Generation = 0)
  if ($MarkerValid) { return @{ Rule = 'marker'; Nonce = '' } }
  if (-not $InRange) { return @{ Rule = 'none'; Nonce = '' } }
  if ($ReadStatus -ne 'ok') { return @{ Rule = 'held'; Nonce = '' } }
  $clearedNonce = ''
  if ($null -ne $Owner) {
    $appliedNonces = @(@($Journal.applied) | ForEach-Object { [string]$_ })
    foreach ($entry in @($Journal.entries)) {
      if ($null -eq $entry) { continue }
      $entryNonce = [string]$entry.nonce
      if (-not $entryNonce -or $appliedNonces -contains $entryNonce) { continue }
      if ((Get-AbyssJournalStageRank -Stage ([string]$entry.stage)) -lt 1) { continue }
      if (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $Owner -Generation $Generation) { $clearedNonce = $entryNonce }
    }
  }
  if ($clearedNonce) { return @{ Rule = 'journal'; Nonce = $clearedNonce } }
  return @{ Rule = 'none'; Nonce = '' }
}

function Invoke-Code4Accounting {
  # 코드 4(조건 정지)의 계상 - 완료 마커와 어비스 완료 기록(handoff journal)으로 끝난 판을 셀지 정하고 실행합니다 (구현 명세 ① 2.7 · 설계
  # v10 6.1 'GUI 계상 규칙(코드 4)' · 명세 5절 A5 ③·B1·B3·B13). 타이머 코드 4 갈래의 첫 문장이 부르고, 사유 계산·끝 정지는 타이머가 합니다.
  # 예전 갈래의 마커 경로 본문(조건식·완료 줄 원문 그대로)도 여기로 옮겼습니다 - 타이머 스크립트블록은 이름으로 추출할 수 없어 회귀
  # (tests\test_abyss_handoff_gui.ps1)가 마커 경로까지 이 함수 이름으로 실행합니다.
  #  0 보류: 커스텀 재개(resume) 기동이 재전달 표지(사용 중·선택 화면·ESC 메뉴·시작 화면 미확인)로 끝났으면 아무것도 하지 않습니다 - 계상·전진·마커 정리·
  #    applied·done 0. 마커 owner 와 재입장 요청 기록이 그대로 남아 다음 수동 시작의 재개가 그 판을 확정합니다(설계 v10 6.1 '보류' · 명세
  #    5절 B1 - 사용 중 표지도 포함: 마커 경로로 소비·전진하면 재입장 요청 기록이 owner 불일치 고아로 남음). 시작 화면 미확인은 구현 명세 ② 2.7 G2 에서
  #    더했습니다 - 재개 기동은 그 표지를 내지 않아 행동 차이는 없고, 넷이 같은 원칙(안·밖 불명이면 넘긴 기록 보존 - 설계 v11 R4 3.3)이라 한 집합으로 둡니다.
  #    놓아줌 표지 ' (release)' 는 이 집합에 넣지 않습니다(구현 명세 ② J22 - 그 기록을 닫는 표지)
  #  1 진입 컨텍스트 i: 커스텀이면 지금 진행 위치를 한 번 읽습니다(전진 전 값). 마커 경로의 완료 줄·PREV, 기록 대조 owner, 소비 owner 가 이 값입니다
  #    - 전진 뒤 위치로 소비하면 끝난 판(i)의 클리어 기록이 남습니다. 못 읽었으면 이 처리 안에서 다시 읽지 않습니다(명세 5절 B13 - 범위 안이고
  #    마커 경로가 세지 않았으면 대조를 건너뛴다는 [경고] 1줄, 아래 4 의 읽기 실패로 멈출 때도 그 정지 앞에)
  #  2 어비스 완료 기록 실행(Test-AbyssHandoffRunActive)이면 잠금 읽기 1번 → 결정 Get-Code4JournalPlan
  #    (커스텀 · 어비스가 아니면 워커가 줄 끝에 붙인 ' (cycle-done)' 꼬리로 1회 - 결과 화면에서 재화가 모자라 멈췄거나 결과 화면을 본 뒤 게임이 꺼지거나 창이 사라진 사냥터 · 던전 · 심층의 판)
  #  3 실행 - 'marker': 예전 마커 경로 그대로(+1 · 완료 줄 · PREV · 전진 · 마커 정리) / 'journal': +1 · 완료 줄 · (커스텀) 전진 - 전진 저장이
  #    실패하면 기록을 건드리지 않고 오류 정지(다음 시작이 그 기록으로 마무리를 복구) / 'none': 0
  #  4 읽기 실패(사용 중·손상·읽기 실패·예외)면 기록 규칙은 보류하고(마커 경로는 마커로 셈 - 설계 v10 6.1 'locked' 호출부 규칙) 오류 정지 - 코드 4
  #    사유는 워커 [완료] 줄로 창에 이미 있습니다(명세 5절 B3). 문구는 넷 다 실제 상태(계상 보류 · 마커 경로가 셌으면 진행은 반영됨)와 보존 범위를 적습니다
  #  5 끝 처리 Complete-AbyssExitJournal -ExitCode 4 -Context i: 지금 owner 의 미적용 클리어 기록 소비 + 이번 기동 nonce done. 재전달 표지가
  #    있거나 own·next·마무리 실행(finish-only - 구현 명세 ⑤b5 G3) 기동의 클리어 전 정지(이번 계상 'none')면 nonce 를 열어 둡니다(-KeepLaunched - 다음 시작이 같은 항목을 다시 받음 · own·next 는 구현
  #    명세 ② 2.7 G5 · 5절 A-2 R-6 (나) - 이어받은 판의 입장 직후 키를 다시 보내지 않게). 계상한 판(마커·기록)과 놓아줌 표지 ' (release)' 는
  #    지금처럼 닫습니다. 소비(applied)는 열어 두어도 그대로 합니다. i 를 못 읽었으면 $null 을 그대로 넘겨 소비를 건너뜁니다
  # 반환 $true = 이어서 타이머가 사유대로 정지 / $false = 이 함수 안에서 오류 정지까지 함(타이머는 return - 정지 두 번 금지).
  # 예외를 밖으로 내지 않습니다(명세 5절 A4) - 타이머 종료 처리는 $script:worker = $null 뒤라 예외가 나가면 정지도 기동도 없이 남습니다
  try {
    $doneMarkers = Get-WorkerDoneMarkers -Reason ([string]$script:lastWorkerDoneReason)
    $relayMarker = [bool]($doneMarkers.Locked -or $doneMarkers.SelectionOverlay -or $doneMarkers.MenuOverlay -or $doneMarkers.StartUnknown)
    if ($script:customActive -and ([string]$script:lastLaunchKind -eq 'resume') -and $relayMarker) { return $true }
    $finishedContext = $null
    if ($script:customActive) { $finishedContext = Get-CustomCurrentContext }
    # 마커 경로 조건 = 예전 코드 4 갈래의 조건식 그대로 - 파일 존재가 아니라 **지금 항목의 유효한 소유자 마커**인지로 판단합니다
    # (무효화된 '{}' 잔존 파일을 완료로 오계상하던 구멍 - 2026-08-09 6차 점검)
    # 진행 저장 실패 보류(step-failed)의 마무리 실행은 이 마커를 이번 판의 클리어 근거로 쓰지 않습니다(구현 명세 ⑤b5 명세 리뷰 2 RV-11): 재입장 실행부가 진행
    # 저장에 실패해 디스크 진행이 앞 판(i)에 머물러 있으므로 '지금 항목의 유효 마커' 는 늘 앞 판 i 의 마커입니다 - 그 판은 재입장 실행부 틱(코드 0·11)이 이미 셌고,
    # 이 기동이 받은 판(i+1)의 마커는 owner 가 i+1 이라 디스크 i 와 맞지 않습니다. 그 마커로 세면 앞 판을 한 번 더 세고 전진·넘긴 nonce 닫기까지 해 다음 시작이 그 판을
    # 이어받지 못합니다(입장 직후 키 재전송). 그래서 클리어 전 코드 4 는 계상 0 · 전진 0 · 넘긴 nonce launched(아래 열어 둠 - ⑤b5 G3)로 두고, 다음 시작이 대기열을
    # 1회 반영(i → i+1)한 뒤 같은 nonce 로 그 판을 이어받습니다. 그 판을 클리어한 뒤의 코드 4 는 워커의 클리어 기록이 넘긴 nonce 를 이미 닫았고 계상은 다음 시작의
    # 마무리 복구 몫입니다(PC5 - 그 판의 마커는 owner i+1 이라 여기서도 원래 무효)
    $stepFailedFinishOnly = [bool](([string]$script:lastLaunchKind -eq 'finish-only') -and ([string]$script:finishOnlyHold.Kind -eq 'step-failed'))
    $markerValid = [bool]((-not $stepFailedFinishOnly) -and $script:customActive -and -not $script:customMarkerIgnore -and (Test-CustomMarkerValidForCurrent))
    $inRange = [bool](Test-AbyssHandoffRunActive)
    $readStatus = ''
    $readDetail = ''
    $journal = $null
    if ($inRange) {
      $readWarnings = @()
      try {
        $journalRead = Read-AbyssJournal -Path $abyssJournalPath
        $readStatus = [string]$journalRead.Status
        $journal = $journalRead.Journal
        $readWarnings = @($journalRead.Warnings)
      } catch {
        # 읽기 예외도 읽지 못한 것과 같게 - 기록 규칙 보류 + 오류 정지(아래 4)
        $readStatus = 'error'
        $readDetail = $_.Exception.Message
      }
      # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
      foreach ($readWarning in $readWarnings) { Add-GuiLog ([string]$readWarning) }
    }
    $journalOwner = $null
    $journalGeneration = 0
    if (-not $script:customActive) {
      $journalOwner = @{ runId = [string]$script:runId }
    } elseif ($null -ne $finishedContext) {
      $journalOwner = Get-CustomCanonicalOwner -Context $finishedContext
      $journalGeneration = [int]$finishedContext.Generation
    }
    $plan = Get-Code4JournalPlan -MarkerValid $markerValid -InRange $inRange -ReadStatus $readStatus -Journal $journal -Owner $journalOwner `
      -Generation $journalGeneration
    $markerCounted = $false
    if ($plan.Rule -eq 'marker') {
      # 커스텀 + 완료 마커: 클리어 확정(결과 화면 도달) 후 마무리 단계에서 조건 정지된 판이므로
      # 완료로 계상하고 전진한 '뒤' 정지합니다 (전진 없이 정지하면 다음 시작 때 같은 은동전 판을
      # 한 번 더 돌아 이중 소모 - 요청사항 확정 스펙)
      $script:completedCycles++
      if ($finishedContext) { Add-GuiLog "[커스텀] $($finishedContext.Position) 항목 완료" }
      else { Add-GuiLog "=== $($script:completedCycles)회차 완료 ===" }
      if ($finishedContext) { $script:customPrevItem = Format-CustomItemToken -Item $finishedContext.Item }
      $stoppedProgress = Step-CustomProgress
      if (-not $stoppedProgress) {
        Stop-AllRun -IsError '조건 정지 판의 커스텀 진행 기록 저장 실패 - 완료 마커를 보존하고 정지'
        $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        return $false
      }
      # 전진에 성공했으면 이 마커는 소임을 다했습니다. 남겨 두면 나중에 진행 기록이
      # 초기화될 때(업데이트 이전·진행 초기화 버튼) 마커가 progress 보다 앞선 상태가
      # 되어 '마무리 복구'가 잘못 발동합니다 (2026-08-09 감사 - 근본 원인 제거).
      # 삭제 확인 + '{}' 무효화 폴백은 코드 0 경로와 같은 계약입니다 (파일이 잠겨 삭제가
      # 실패해도 다음 시작에서 유효 마커로 부활하지 않게 함 - 리뷰 조건).
      if (-not (Clear-CustomMarkerFile -Path $customMarkerFile)) {
        Add-GuiLog '[경고] 완료 마커 파일을 정리하지 못했습니다 - 다음 시작 때 다시 정리합니다.'
      }
      $markerCounted = $true
    } elseif ($plan.Rule -eq 'journal') {
      # 완료 마커 없이(못 썼거나 이번 실행이 무시 중) 이 판의 클리어 기록으로 1회 계상(설계 v10 6.1 ②③). 커스텀은 전진까지 - 저장이 실패하면
      # 기록을 건드리지 않고 멈춥니다(소비는 아래 끝 처리가 전진 성공 뒤에만 - 다음 수동 시작이 남은 기록으로 그 판의 마무리를 복구)
      $script:completedCycles++
      if ($script:customActive) {
        Add-GuiLog "[커스텀] $($finishedContext.Position) 항목 완료"
        if (-not (Step-CustomProgress)) {
          Stop-AllRun -IsError '조건 정지 판의 커스텀 진행 기록 저장 실패 - 완료 기록을 보존하고 정지'
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return $false
        }
      } else {
        Add-GuiLog "=== $($script:completedCycles)회차 완료 ==="
      }
    } elseif ($doneMarkers.CycleDone -and (-not $script:customActive) -and (-not $inRange)) {
      # 사냥터 · 던전 · 심층: 결과 화면에서 다음 판 재화가 모자라 멈췄거나, 결과 화면을 본 뒤 게임이 꺼지거나 창이 사라진 판입니다. 그 판은 끝났으므로 1회로 셉니다 (2026-12-25)
      $script:completedCycles++
      Add-GuiLog "=== $($script:completedCycles)회차 완료 ==="
    }
    # 진입 컨텍스트를 못 읽어 기록 대조를 건너뛴 사실(명세 5절 B13)은 아래 읽기 실패 정지보다 먼저 남깁니다 - 읽기도 실패해 멈추는 판에서도 대조를
    # 건너뛴 이유가 창에 남게(단계 2.7·2.8 구현 리뷰 P3). 조건은 그대로: 범위 안 ∧ 마커 경로가 세지 않음(셌으면 '다음 시작에서 이어받음' 이 틀린 안내)
    if ($script:customActive -and $inRange -and ($null -eq $finishedContext) -and -not $markerCounted) {
      Add-GuiLog '[경고] 커스텀 진행 위치를 읽지 못해 완료 기록 대조를 건너뜁니다 - 다음 시작에서 이어받습니다'
    }
    if ($inRange -and ($readStatus -ne 'ok')) {
      # 기록 규칙은 보류했습니다. 정지 문구의 뒷부분은 실제 상태로 고릅니다 - 마커 경로가 셌으면 진행은 반영됐고 완료 표시(소비·done)만 못
      # 남김, 아니면 계상 보류(커스텀은 마커도 그대로). 코드 4 는 다음 기동이 없어 '기동' 을 적지 않습니다(단계 2.6 구현 리뷰의 '실제 상태' 기준).
      # 손상도 사용 중처럼 이 상태·보존 범위를 적고 파일 위치 안내를 뒤에 붙입니다(단계 2.7·2.8 구현 리뷰 P3 - '파일을 보존하고 정지' 만으로는 계상을
      # 보류했는지 마커 경로가 셌는지 알 수 없었음)
      if ($markerCounted) { $heldWhat = '완료 표시를 남기지 못하고 정지 (진행은 반영됨)' }
      elseif ($script:customActive) { $heldWhat = '계상을 보류하고 정지 (기록·마커 보존)' }
      else { $heldWhat = '계상을 보류하고 정지 (기록 보존)' }
      if ($readStatus -eq 'locked') {
        $readFailText = ('완료 기록 파일이 사용 중 - {0} {1}' -f $heldWhat, (Get-AbyssJournalLockedGuide))
      } elseif ($readStatus -eq 'corrupt') {
        $readFailText = ('완료 기록 파일 손상 - {0} {1}' -f $heldWhat, (Get-AbyssJournalCorruptGuide))
      } else {
        $readFailText = ('완료 기록 파일을 읽지 못해 {0}' -f $heldWhat)
        if ($readDetail) { $readFailText += (' (예외: {0})' -f $readDetail) }
      }
      Stop-AllRun -IsError $readFailText
      $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
      return $false
    }
    # 이번 기동 nonce 를 열어 둘지(위 5): 재전달 표지 넷($relayMarker) 또는 own·next·마무리 실행 기동의 클리어 전 정지(구현 명세 ② 2.7 G5 · 5절 A-2 R-6 (나) · ⑤b5 G3 -
    # Test-AbyssKeepLaunchOnStop). 클리어 근거 = 이번 코드 4 가 계상한 판(규칙 marker·journal - 계상한 판은 지금처럼 닫음)이고, 놓아줌 표지
    # ' (release)'(워커가 그 항목의 판이 끝났다고 정한 정지)도 지금처럼 닫습니다. 위 0 의 재개 보류는 $relayMarker 그대로입니다
    $keepLaunched = [bool]($relayMarker -or (Test-AbyssKeepLaunchOnStop -LaunchKind ([string]$script:lastLaunchKind) -AfterClear ([string]$plan.Rule -ne 'none') -Release ([bool]$doneMarkers.Release)))
    if (-not (Complete-AbyssExitJournal -ExitCode 4 -Context $finishedContext -KeepLaunched:$keepLaunched)) { return $false }
    return $true
  } catch {
    Stop-AllRun -IsError ('조건 정지 판의 완료 기록 처리 중 예외 - 정지 ({0})' -f $_.Exception.Message)
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
    return $false
  }
}

function Get-Code4StopPlan {
  # 코드 4 끝 정지의 사유·심각도 (순수 - 설계 v11 R1 3.7 표 4행 · 구현 명세 ① 2.7 ⑥) → @{ Reason; IsError }.
  # 마무리 실행(finish-only) 기동을 오류 보류(진행 저장 실패 - 보류 IsError)로 띄운 판이 코드 4 로 끝나면, 이미 알려진 오류를 정상 정지로 덮지
  # 않게 코드 4 사유 끝에 보류 사유를 붙여 오류 정지로 합니다(설계 리뷰 1차 P2-4 - Stop-AllRun 은 호출부가 아는 오류 여부로 -IsError 를 정하는
  # 계약). 그 밖(일반 기동·비오류 보류)은 지금처럼 코드 4 사유 그대로 정상 정지. 완료 기록 실패는 입력이 아닙니다 - Invoke-Code4Accounting 이
  # 먼저 정지하고 타이머가 return 합니다(명세 5절 B3)
  param([string]$Code4Reason, [string]$LaunchKind = '', $Hold = $null)
  if (($LaunchKind -eq 'finish-only') -and ($null -ne $Hold) -and [bool]$Hold.IsError) {
    return @{ Reason = ('{0} (마무리 실행 전 오류: {1})' -f $Code4Reason, [string]$Hold.Reason); IsError = $true }
  }
  return @{ Reason = $Code4Reason; IsError = $false }
}

function Close-AbyssLaunchNonceOnStop {
  # 코드 1 라우팅이 정지하기로 정한 경로의 끝 처리 - 이번 기동에 넘긴 nonce($script:lastLaunchNonce) 항목을 launchState done 으로 닫습니다 (설계 v10 6.1
  # 'GUI 계상 규칙' 끝 문단 - 같은 처리 끝에 이번 기동의 nonce 를 done 으로, 같은 nonce 를 다시 넘기는 재기동이면 유지 · 구현 명세 ① 2.8 ③ · 단계 2.7·2.8
  # 구현 리뷰 P2). 부르는 자리 = 라우팅 안의 정지 넷(비커스텀 재입장 오류 상한 · 재개 1회 뒤 또 오류 · 재개 기능 꺼짐 · 안전 중지)과 타이머 예전 처리
  # recover 갈래의 안전 중지 한 곳(라우팅 항목 없음 -RoutedNonce '' - 단계 2.7·2.8 구현 리뷰 확인 라운드)의 Stop-AllRun 바로 앞 - 정지가 기동 종류·
  # nonce 를 비우므로 그 앞이어야 합니다. 예전 처리 retry 갈래의 안전 중지는 부르지 않습니다(열어 둠 - 그 자리 주석 · 구현 리뷰 확인). 예전 처리의
  # 오류 정지 두 곳(같은 항목 3회째 · 그 밖 오류)은 끝 처리 함수(Complete-AbyssExitJournal)가 하고, 그 두 곳은 own·next 기동의 클리어 전 정지(클리어 근거
  # 없음)면 nonce 를 열어 둡니다(구현 명세 ② 2.7 G5 · 5절 A-2 R-6 (나) - 위 두 안전 중지와 같은 기준). 이 함수를 부르는 정지들은 그대로 닫습니다.
  #  - 넘긴 nonce 가 없으면 journal 을 열지 않습니다
  #  - 넘긴 nonce 가 라우팅한 항목(-RoutedNonce)이면 닫지 않습니다(journal 접근 0) - 그 항목은 다음 수동 시작의 몫입니다(커스텀 - 비커스텀은 새 실행 id 라 이어받지 않음. 재입장은 시작 게이트 S0 반영 뒤
  #    첫 기동의 후보 고르기 next - done 이면 후보에서 빠짐, 재입장 요청은 S3 의 수동 재개). 재입장 실행부 필수 기록의 '같은 nonce 면 열어 둠' 과 같은 기준
  #  - 이미 done 이면 그 항목을 건드리지 않습니다(워커가 남긴 reason·screen 보존 - 끝 처리 ② 와 같은 mutation 모양)
  #  - 소비(applied)는 하지 않습니다 - 오류 종료는 클리어 기록을 다음 시작의 복구 근거로 남깁니다(명세 5절 A6ⓐ)
  # 실패(사용 중·손상·저장 실패·예외)는 [경고] 한 줄로 끝냅니다 - 부른 쪽이 이미 정지하기로 정한 경로라 정지 사유를 바꾸지 않고 정지를 두 번 하지 않습니다
  # (닫지 못한 nonce 는 launched 로 남음). 반환값 없음(라우팅의 반환 문자열에 섞이지 않게). 예외를 밖으로 내지 않습니다(명세 5절 A4)
  param([string]$RoutedNonce = '')
  try {
    $launchNonce = [string]$script:lastLaunchNonce
    if ((-not $launchNonce) -or ($launchNonce -eq $RoutedNonce)) { return }
    # mutator 는 클로저로 만듭니다 - 클로저가 아니면 저장 함수의 지역 변수가 같은 이름의 이 함수 변수를 가립니다(동적 스코프 - 실측). 클로저 안에서는
    # $script: 를 읽지 않고 위 지역 변수만 쓰며, 부르는 함수는 최상위 함수뿐입니다(명세 ① 2.0 체크리스트 5·6)
    $mutator = {
      param($journal, $change)
      foreach ($entry in @($journal.entries)) {
        if ($null -eq $entry -or [string]$entry.nonce -ne $launchNonce -or [string]$entry.launchState -eq 'done') { continue }
        Set-AbyssJournalProperty -Object $entry -Name 'launchState' -Value 'done'
        $change.Changed = $true
      }
    }.GetNewClosure()
    $update = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
    # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
    foreach ($updateWarning in @($update.Warnings)) { Add-GuiLog ([string]$updateWarning) }
    $updateTag = [string]$update.Tag
    if (($updateTag -ne 'changed') -and ($updateTag -ne 'unchanged')) {
      Add-GuiLog ('[경고] 이번 기동의 완료 표시를 남기지 못했습니다({0}) - 정지는 그대로 합니다' -f (Get-AbyssJournalTagText -Tag $updateTag))
    }
  } catch {
    Add-GuiLog ('[경고] 이번 기동의 완료 표시를 남기지 못했습니다(예외: {0}) - 정지는 그대로 합니다' -f $_.Exception.Message)
  }
}

function Invoke-Code1JournalRouting {
  # 코드 1(오류 종료)의 어비스 완료 기록 라우팅 (구현 명세 ① 2.8 · 설계 v10 6.1 'GUI 코드 1 라우팅' · v11 R1 4 · 명세 5절 A5·A6·A10·B4).
  # 타이머 코드 1 갈래가 마무리 실행 판별 바로 뒤에서 한 줄로 부르고, 반환으로 그 뒤를 정합니다:
  #  'handled'        - 이 함수 안에서 끝냄(오류 정지 · 재입장 실행부 · 재개 기동) → 타이머는 return
  #  'legacy'         - 예전 처리 그대로(커스텀 오류 대응 recover/retry/3회째 정지 · 비커스텀 오류 정지)
  #  'legacy-cleared' - 예전 처리 + 이 판의 미적용 클리어 기록을 완료 마커처럼 마무리 복구 근거로 씀(명세 5절 A10 - 다음 시작 S3 의 '마커 등가'
  #                     와 같은 근거: 완료 마커를 못 쓴 판이 같은 항목을 처음부터 다시 돌지 않게)
  # 코드 1 이 아니거나(그 밖 크래시 코드 - 명세 5절 B4 · 자동 재개 없음: 사용자 결정 U-⑤c-1, 미적용 retry-* 는 커스텀의 다음 시작 S3 가 재개로 받음) 어비스 완료 기록 실행(Test-AbyssHandoffRunActive)이 아니면 journal 을 열지 않고 'legacy'.
  #  1 지금 owner - 커스텀은 지금 진행 위치(코드 1 은 진행 전진 전이라 끝난 판 i)의 5필드 + 세대, 비커스텀은 이번 실행 id. 진행 위치를 못
  #    읽으면 시작 게이트의 마커 대조와 같은 재시도(200ms × 3 - 설정 파일 일시 공유 위반이 대부분)
  #  2 잠금 읽기 1번 - 사용 중·손상·읽기 실패·예외면 계상·기동(재입장 이어받기·자동 재시작·재개)을 보류하고 오류 정지(설계 v10 6.1 읽기 계약의
  #    호출부 규칙 - 파일 보존). 못 한 일은 실제 상태로 - 계상·기동 전이고 커스텀은 마커도 그대로(단계 2.6 구현 리뷰 기준 - 손상도 사용 중처럼 이 상태·
  #    보존 범위를 적고 파일 위치 안내는 뒤에, 단계 2.7·2.8 구현 리뷰 P3)
  #  3 커스텀인데 재시도 뒤에도 진행 위치가 없으면: 어비스 커스텀의 미적용 '클리어 이상' 기록이 있으면 주인을 가릴 수 없어 지우지 않고 오류 정지,
  #    없으면 'legacy'(명세 리뷰 3 P2 - 시작 게이트의 '판단 불가면 지우지 않고 멈춤' 과 같은 계약. 그냥 흘리면 예전 처리가 같은 항목을 재시작)
  #  4 지금 owner 의 미적용 '클리어 이상' 기록을 단계로 가름(여럿이면 앞선 단계 - reentered > 재입장 요청 > 클리어, 같은 단계는 가장 최근):
  #    reentered    - '다시 하기'로 다음 판에 들어간 뒤 죽음: (비커스텀) 재입장 오류 연속 +1 - 3회째면 실행부 앞에서 오류 정지(설계 R1 H48 - 죽음이
  #                   되풀이되는 환경에서 기동을 이어 가지 않음) → +1·완료 줄 → 재입장 실행부(커스텀 전진·필수 기록·다음 판 기동, 진행 저장
  #                   실패면 대기열 code1-routed)
  #    retry-attempt·retry-clicked - 재입장 요청 뒤 죽음(던전 안일 수 있음): 자동 재개는 한 번뿐(resumeAttempts ≥ 1 이면 정지). 스위치를 끈 빌드는
  #                   기록을 보존하고 정지. 그 밖: 안전 중지면 재개 없이 정지(안내 끝말은 커스텀 · 비커스텀이 다름 - 사용자 결정 U-⑤c-2) / resumeAttempts +1
  #                   기록 → 재개(resume) 기동 1회(마커는 정리하지 않고 넘김 -PreserveMarker - 설계 v10 6.1)
  #    클리어(cleared) → 'legacy-cleared' / 없음 → 'legacy'
  # 소비(applied)는 하지 않습니다 - 미적용 기록이 다음 시작의 마무리 복구 근거로 남습니다(명세 5절 A6ⓐ). 기동(실행부·재개)은 try 밖 마지막 한 번 -
  # 기동 뒤 예외가 방금 띄운 워커를 정지로 죽이지 않게(설계 R1 3.4 와 같은 이유). 예외를 밖으로 내지 않습니다(명세 5절 A4 - 잡아서 오류 정지)
  # 정지 경로의 끝 처리(단계 2.7·2.8 구현 리뷰 P2): 4 의 정지 넷(재입장 오류 상한 · 재개 1회 뒤 · 재개 기능 꺼짐 · 안전 중지)은 정지 바로 앞에서 이번 기동
  # nonce 를 done 으로 닫습니다(Close-AbyssLaunchNonceOnStop - 라우팅한 항목과 같은 nonce 면 닫지 않음 · 닫기 실패는 [경고] 뒤 그대로 정지). 쓰지 않는
  # 정지 = 2 의 읽기 실패(기록 불가) · 3 의 주인 확인 불가(어느 항목이 이어받을 몫인지 몰라 파일 무변경) · 재개 횟수 기록 실패(방금 저장이 실패함) · 예외
  param([int]$ExitCode)
  $routePlan = $null
  try {
    if (($ExitCode -ne 1) -or -not (Test-AbyssHandoffRunActive)) { return 'legacy' }
    $isCustom = [bool]$script:customActive
    $keptText = $(if ($isCustom) { '기록·마커 보존' } else { '기록 보존' })
    $finishedContext = $null
    $routeOwner = @{ runId = [string]$script:runId }
    $routeGeneration = 0
    if ($isCustom) {
      $finishedContext = Get-CustomCurrentContext
      for ($contextTry = 1; $contextTry -le 3 -and -not $finishedContext; $contextTry++) {
        Start-Sleep -Milliseconds 200
        $finishedContext = Get-CustomCurrentContext
      }
      $routeOwner = $null
      if ($null -ne $finishedContext) {
        $routeOwner = Get-CustomCanonicalOwner -Context $finishedContext
        $routeGeneration = [int]$finishedContext.Generation
      }
    }
    $readStatus = ''
    $readDetail = ''
    $journal = $null
    $readWarnings = @()
    try {
      $journalRead = Read-AbyssJournal -Path $abyssJournalPath
      $readStatus = [string]$journalRead.Status
      $journal = $journalRead.Journal
      $readWarnings = @($journalRead.Warnings)
    } catch {
      # 읽기 예외도 읽지 못한 것과 같게 - 아래 오류 정지
      $readStatus = 'error'
      $readDetail = $_.Exception.Message
    }
    # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
    foreach ($readWarning in $readWarnings) { Add-GuiLog ([string]$readWarning) }
    if ($readStatus -ne 'ok') {
      $heldWhat = ('계상·기동을 보류하고 정지 ({0})' -f $keptText)
      if ($readStatus -eq 'locked') {
        $readFailText = ('완료 기록 파일이 사용 중 - {0} {1}' -f $heldWhat, (Get-AbyssJournalLockedGuide))
      } elseif ($readStatus -eq 'corrupt') {
        $readFailText = ('완료 기록 파일 손상 - {0} {1}' -f $heldWhat, (Get-AbyssJournalCorruptGuide))
      } else {
        $readFailText = ('완료 기록 파일을 읽지 못해 {0}' -f $heldWhat)
        if ($readDetail) { $readFailText += (' (예외: {0})' -f $readDetail) }
      }
      Stop-AllRun -IsError (Get-AbyssExitStopReason -Reason $readFailText -WorkerReason ([string]$script:lastWorkerDoneReason))
      $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
      return 'handled'
    }
    $appliedNonces = @(@($journal.applied) | ForEach-Object { [string]$_ })
    if ($isCustom -and ($null -eq $routeOwner)) {
      $ownerlessCount = 0
      foreach ($entry in @($journal.entries)) {
        if ($null -eq $entry -or [string]$entry.section -ne 'abyssCustomRepeat') { continue }
        $entryNonce = [string]$entry.nonce
        if (-not $entryNonce -or $appliedNonces -contains $entryNonce) { continue }
        if ((Get-AbyssJournalStageRank -Stage ([string]$entry.stage)) -ge 1) { $ownerlessCount++ }
      }
      if ($ownerlessCount -eq 0) { return 'legacy' }
      Stop-AllRun -IsError '설정 파일을 읽지 못해 완료 기록의 주인을 확인할 수 없습니다 - 기록을 지우지 않고 정지 (자동 재시작 없음)'
      $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
      return 'handled'
    }
    $reenteredEntry = $null
    $retryEntry = $null
    $clearedSeen = $false
    foreach ($entry in @($journal.entries)) {
      if ($null -eq $entry) { continue }
      $entryNonce = [string]$entry.nonce
      if (-not $entryNonce -or $appliedNonces -contains $entryNonce) { continue }
      if ((Get-AbyssJournalStageRank -Stage ([string]$entry.stage)) -lt 1) { continue }
      if (-not (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $routeOwner -Generation $routeGeneration)) { continue }
      $entryStage = [string]$entry.stage
      if ($entryStage -eq 'reentered') { $reenteredEntry = $entry }
      elseif (($entryStage -eq 'retry-attempt') -or ($entryStage -eq 'retry-clicked')) { $retryEntry = $entry }
      else { $clearedSeen = $true }
    }
    if ($null -ne $reenteredEntry) {
      if (-not $isCustom) {
        # 비커스텀 재입장 오류 연속 상한(설계 v10 6.1 '상한 2 → 3회째 정지' · 명세 5절 B4) - 0 으로 되돌리는 곳은 코드 0·11 의 끝 처리·실행부
        $script:abyssErrorStreak++
        if ($script:abyssErrorStreak -ge 3) {
          Close-AbyssLaunchNonceOnStop -RoutedNonce ([string]$reenteredEntry.nonce)
          Stop-AllRun -IsError (Get-InsideHandoffStopReason -Reason '오류 종료(코드 1) - 재입장한 판에서 3회 연속 오류라 이어 가지 않고 정지 (로그 확인)')
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return 'handled'
        }
      }
      # 끝난 판(i)의 계상 1회·완료 줄 - 코드 0·11 공통 구간과 같은 모양(마무리 복구 회차는 이 줄 대신 실행부의 '마무리 복구 완료' 줄)
      $script:completedCycles++
      if (-not $isCustom) {
        Add-GuiLog "=== $($script:completedCycles)회차 완료 ==="
      } elseif (-not $script:customRecoveryPending) {
        Add-GuiLog "[커스텀] $($finishedContext.Position) 항목 완료"
      }
      $routePlan = @{ Kind = 'inside-handoff'; Context = $finishedContext
        Handoff = @{ Kind = 'inside-handoff'; Nonce = [string]$reenteredEntry.nonce; Source = 'journal'; Reason = '' } }
    } elseif ($null -ne $retryEntry) {
      $retryNonce = [string]$retryEntry.nonce
      if ([int](Get-AbyssJournalField -Object $retryEntry -Name 'resumeAttempts').Value -ge 1) {
        # 재개한 판도 죽었으면 자동으로 더 하지 않습니다(설계 v10 6.1 - 커스텀은 다음 수동 시작이 한 번 더 허용, 비커스텀은 새 실행 id 라 이어받지 않음)
        Close-AbyssLaunchNonceOnStop -RoutedNonce $retryNonce
        Stop-AllRun -IsError '재입장 요청 뒤 재개한 판도 오류 종료 - 자동 재개는 한 번뿐이라 완료 기록을 보존하고 정지 (캐릭터가 던전 안일 수 있습니다)'
        $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        return 'handled'
      }
      if (-not $script:abyssPartyRetryEnabled) {
        Close-AbyssLaunchNonceOnStop -RoutedNonce $retryNonce
        Stop-AllRun -IsError '재입장 요청 뒤 오류 종료 - 재개 기능이 꺼져 있어 완료 기록을 보존하고 정지 (캐릭터가 던전 안일 수 있습니다)'
        $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        return 'handled'
      }
      if ($script:stopRequested) {
        # 안내 끝말은 다음 시작이 이 기록을 이어받는지로 가릅니다 (사용자 결정 U-⑤c-2): 커스텀은 시작 게이트 S3 가 재개를 한 번 예약하고, 비커스텀은 다음 시작이 새 실행 id 라
        # 이 기록을 지난 기록으로 봅니다(Get-AbyssStartJournalAction 은 어비스 커스텀 시작만 봄)
        if ($isCustom) {
          Add-GuiLog '[안내] 재입장 요청 뒤 오류 종료 - 안전 중지라 재개하지 않고 정지합니다 (캐릭터가 던전 안일 수 있습니다 - 다음 시작에서 재개)'
        } else {
          Add-GuiLog '[안내] 재입장 요청 뒤 오류 종료 - 안전 중지라 재개하지 않고 정지합니다 (캐릭터가 던전 안일 수 있습니다 - 화면을 확인하고 다시 시작해 주세요)'
        }
        Close-AbyssLaunchNonceOnStop -RoutedNonce $retryNonce
        Stop-AllRun '안전 중지'
        return 'handled'
      }
      # 재개 횟수 +1 을 먼저 남깁니다(잠금 아래 한 mutation - 재개도 죽으면 위 '한 번뿐' 이 막음). 클로저(-Expect·-Mutator)는 $script: 를 읽지 않고
      # 위 지역 변수만 쓰며 부르는 함수는 최상위 함수뿐입니다(명세 ① 2.0 체크리스트 5·6)
      $expect = {
        param($journal)
        return [bool](@(@($journal.entries) | Where-Object { ($null -ne $_) -and ([string]$_.nonce -eq $retryNonce) -and
              (([string]$_.stage -eq 'retry-attempt') -or ([string]$_.stage -eq 'retry-clicked')) }).Count -gt 0)
      }.GetNewClosure()
      $mutator = {
        param($journal, $change)
        foreach ($entry in @($journal.entries)) {
          if ($null -eq $entry -or [string]$entry.nonce -ne $retryNonce) { continue }
          Set-AbyssJournalProperty -Object $entry -Name 'resumeAttempts' -Value (([int](Get-AbyssJournalField -Object $entry -Name 'resumeAttempts').Value) + 1)
          $change.Changed = $true
        }
      }.GetNewClosure()
      $attemptRecord = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator -Expect $expect
      foreach ($recordWarning in @($attemptRecord.Warnings)) { Add-GuiLog ([string]$recordWarning) }
      $recordTag = [string]$attemptRecord.Tag
      if ($recordTag -ne 'changed') {
        # 실패 문구의 뒷부분은 실제 상태 - 재개(기동)를 보류했고 기록(커스텀은 마커도)은 그대로입니다. 손상도 사용 중처럼 이 상태·보존 범위를 적고
        # 파일 위치 안내를 뒤에 붙입니다(위 2 의 읽기 손상 문구와 같은 규칙 - 단계 2.7·2.8 구현 리뷰 확인 라운드)
        if ($recordTag -eq 'locked') {
          $recordFail = ('완료 기록 파일이 사용 중 - 재개를 보류하고 정지 ({0}) {1}' -f $keptText, (Get-AbyssJournalLockedGuide))
        } elseif ($recordTag -eq 'corrupt') {
          $recordFail = ('완료 기록 파일 손상 - 재개를 보류하고 정지 ({0}) {1}' -f $keptText, (Get-AbyssJournalCorruptGuide))
        } else {
          $recordFail = ('재개 기록 저장 실패 - 재개를 보류하고 정지 ({0})' -f $keptText)
        }
        Stop-AllRun -IsError $recordFail
        $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        return 'handled'
      }
      if ($isCustom) {
        # 같은 항목 3회째 정지 규칙이 이어지게 오류 연속을 셉니다. 재개는 재시작·마무리 복구가 아닙니다(RESTART·RECOVERY 빈 값 - 설계 v10 6.1)
        $script:customErrorStreak++
        $script:customRestart = $false
        $script:customRecoveryPending = $false
      }
      Add-GuiLog '[경고] 오류 종료(코드 1) - 재입장 요청 뒤라 그 판을 이어받는 재개를 한 번 시작합니다'
      $routePlan = @{ Kind = 'resume'; Nonce = $retryNonce }
    } elseif ($clearedSeen) {
      return 'legacy-cleared'
    } else {
      return 'legacy'
    }
  } catch {
    Stop-AllRun -IsError ('오류 종료 판의 완료 기록 처리 중 예외 - 자동 재시작하지 않고 정지 ({0})' -f $_.Exception.Message)
    $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
    return 'handled'
  }
  if ($routePlan.Kind -eq 'inside-handoff') {
    $null = Invoke-InsideHandoffExit -ExitCode $ExitCode -Handoff $routePlan.Handoff -FinishedContext $routePlan.Context
  } elseif ($routePlan.Kind -eq 'resume') {
    $null = Start-NextCycle -PreserveMarker -ResumeNonce $routePlan.Nonce
  }
  return 'handled'
}

# --- 타이머: 워커 상태 + 로그 tail ---
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 600
$timer.Add_Tick({
    try {
    # 워커 로그 tail
    if ($script:running) {
      # @() 는 필수입니다. 함수의 배열 반환은 PS 5.1 파이프라인에서 풀리므로, 새 줄이
      # **딱 1줄**인 틱에서는 $lines 가 문자열이 됩니다. 그러면 $lines.Count 는 1(스칼라)
      # 이고 $lines[0] 은 그 줄의 **첫 글자**('1' 같은 시각 첫 자리)라, 그 줄이 통째로
      # 사라지고 [완료] 사유 수집도 함께 실패했습니다 (2026-08-09 감사 적발).
      # 인덱스 대신 foreach 로 돌면 같은 계열이 재발해도 문자열 순회로 드러납니다.
      $lines = @(Read-NewLogLines -Path $workerLog -Offset ([ref]$script:logOffset))
      foreach ($logLine in $lines) {
        # 읽기 실패는 $null 반환이고 @($null) 은 원소 1개짜리 배열이라 여기서 걸러냅니다
        if ($null -eq $logLine) { continue }
        # 코드 4 상태줄용 실제 사유 수집 (범용 '공물 소진 등' 문구가 실제 이유와 달라
        # 사용자가 오해한 실사례 - 2026-08-02, 리뷰 승인)
        if ($logLine -match '\[완료\]\s*(.+)') { $script:lastWorkerDoneReason = $Matches[1].Trim() }
        $displayLine = Convert-WorkerLogLineForGui -Line $logLine -CustomActive $script:customActive
        if ($null -eq $displayLine) { continue }
        Add-ColoredLogLine ('  ' + $displayLine)
      }
      # 기본 로그가 이미 잠긴 상태에서 시작했거나 쓰기 스트림에 장애가 생긴 경우 워커는
      # 복구 로그로 전환합니다. 기본 로그의 마지막 오프셋 이후 내용을 이어서 화면에 표시합니다.
      $recoveryLines = @(Read-NewLogLines -Path $workerRecoveryLog -Offset ([ref]$script:recoveryLogOffset))
      foreach ($recoveryLine in $recoveryLines) {
        if ($null -eq $recoveryLine) { continue }
        if ($recoveryLine -match '\[완료\]\s*(.+)') { $script:lastWorkerDoneReason = $Matches[1].Trim() }
        $displayLine = Convert-WorkerLogLineForGui -Line $recoveryLine -CustomActive $script:customActive
        if ($null -eq $displayLine) { continue }
        Add-ColoredLogLine ('  ' + $displayLine)
      }
      if ($txtLog.TextLength -gt 200000) {
        $txtLog.Text = $txtLog.Text.Substring($txtLog.TextLength - 100000)
        $txtLog.SelectionStart = $txtLog.TextLength
        # Text 교체 후 확대 배율이 초기화될 수 있어 다시 적용합니다
        $txtLog.ZoomFactor = [float]([int]$numFontSize.Value / 9.0)
      }
    }

    # 워커 종료 처리
    if ($script:running -and $script:worker -and $script:worker.HasExited) {
      $finishedWorker = $script:worker
      $exitCode = 1
      try { $exitCode = $finishedWorker.ExitCode }
      catch { Add-GuiLog "[오류] 워커 종료 코드를 읽지 못했습니다: $($_.Exception.Message)" }
      finally {
        try { $finishedWorker.Dispose() } catch { }
        $script:worker = $null
      }
      # '연속 준비 실행' 카운터는 코드 10 이 아닌 모든 종료에서 초기화합니다 (2026-08-01 전수
      # 점검: 기존에는 코드 0 에서만 초기화해 10→1(재시작)→10→1→10 교차도 '3회 연속'으로 오판)
      if ($exitCode -ne 10) { $script:preparedStreak = 0 }
      # 공통 최종 수집 - 모든 종료 코드에 한 번, 코드별 갈래 앞 (구현 명세 ① 2.4 · 설계 v10 6.1 종료 처리 순서). 아래 갈래가 읽는 [완료]
      # 사유(코드 10 거점 퇴장 판별·코드 4 상태줄)는 이 수집까지 끝낸 값이고, 코드 0·11·1·2·3 도 워커의 마지막 줄이 창에 뜹니다
      Invoke-ExitLogFinalCollect
      if (($exitCode -eq 0) -or ($exitCode -eq 11)) {
        # 코드 11 = 이어 감 인계 (시간 지정 '그 판까지' 설계 1.3): 시간 지정에서 워커가 지정 시각 전에 다음 판으로 이어 가기로
        # 정하고 끝냈다는 뜻입니다. 계상·커스텀 처리는 코드 0 과 같고, 다음 회차 판단에서 지정 시각만 보지 않습니다.
        # 커스텀은 시작 때 지정 시각이 해제돼(워커에 UNTIL 도 안 넘김) 11 이 나오지 않습니다 - 나와도 '판 완료 + 이어 감' 이라
        # 코드 0 과 같게 계상·전진합니다 (오류 정지로 보내면 끝난 판의 계상·전진을 잃음 - 설계 검토 반영)
        $script:completedCycles++
        $finishedContext = $null
        if ($script:customActive) {
          $finishedContext = Get-CustomCurrentContext
          # 복구 회차는 아래의 전용 성공 문구만 표시합니다. 정상 회차는 바퀴/항목 위치로 완료를 표시합니다.
          # 마무리 실행 기동이면 위치는 보류 위치(끝난 그 판)입니다 - 진행 저장 실패 보류면 디스크는 앞 판에 머물러 있습니다(설계 v11 R1 3.7)
          if (-not $script:customRecoveryPending) {
            if ($script:lastLaunchKind -eq 'finish-only') { Add-GuiLog "[커스텀] $([string]$script:finishOnlyHold.Position) 항목 완료" }
            elseif ($finishedContext) { Add-GuiLog "[커스텀] $($finishedContext.Position) 항목 완료" }
            else { Add-GuiLog "=== $($script:completedCycles)회차 완료 ===" }
          }
        } else {
          # 코드 11 이면 완료 줄에 '(다음 판으로 이어 감)' 을 붙입니다 - 실기에서 워커 11 → 호스트 → GUI 수신을 이 줄로 확인합니다
          # (설계 9.1·9.2). 비시간 모드에서는 11 이 나오지 않아 완료 줄이 지금 글자 그대로입니다.
          # 꼬리를 변수에 먼저 담는 이유: 큰따옴표 안 $( ) 에 괄호 든 따옴표 문자열을 넣으면 PS 5.1 파서가 하위식 끝을 못 찾습니다
          $cycleDoneSuffix = $(if ($exitCode -eq 11) { ' (다음 판으로 이어 감)' } else { '' })
          Add-GuiLog "=== $($script:completedCycles)회차 완료$cycleDoneSuffix ==="
        }
        # 완료 기록(handoff) - 계상 +1·완료 줄 뒤, 아래 사슬 앞 (설계 v11 R1 3.3 · 구현 명세 ① 2.6): 재입장 판별 → 기록 오류면 진행 전진·기동
        # 보류 정지 / 재입장이면 실행부 / 마무리 실행 기동이 끝났으면 완주 처리 - 셋 다 return 으로 아래 사슬을 건너뜁니다 → 일반 끝 처리 한 줄
        $handoffExit = Read-AbyssExitHandoff -ExitCode $exitCode -Context $finishedContext
        if ($handoffExit.Kind -eq 'journal-error') {
          Stop-AllRun -IsError $handoffExit.Reason
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return
        }
        if ($handoffExit.Kind -eq 'inside-handoff') {
          Invoke-InsideHandoffExit -ExitCode $exitCode -Handoff $handoffExit -FinishedContext $finishedContext
          return
        }
        if ($script:lastLaunchKind -eq 'finish-only') {
          Complete-FinishOnlyCycle -ExitCode $exitCode
          return
        }
        if (-not (Complete-AbyssExitJournal -ExitCode $exitCode -Context $finishedContext)) { return }
        if ($script:customActive) {
          # 커스텀 반복: 정상 판 또는 완료 후 마무리 복구가 코드 0에 도달한 시점에만 한 번 계상합니다.
          # 마커를 먼저 소비해 완주 정지/GUI 재시작에서도 같은 판을 다시 복구하지 않게 합니다.
          $wasRecovery = $script:customRecoveryPending
          $script:customErrorStreak = 0
          $script:customRestart = $false
          if ($finishedContext) { $script:customPrevItem = Format-CustomItemToken -Item $finishedContext.Item }
          $advanced = Step-CustomProgress
          if (-not $advanced) {
            # 완료 마커는 소비하지 않습니다. 다음 수동 시작에서 같은 소유 항목의 완료 사실을
            # 복구해 은동전 판을 다시 돌지 않게 합니다.
            $script:customRecoveryPending = $true
            $script:customRestart = $true
            Stop-AllRun -IsError '커스텀 진행 기록 저장 실패 - 중복 실행 방지를 위해 정지'
            $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
            return
          }
          $script:customRecoveryPending = $false
          # 진행 전진에 성공한 뒤에만 끝난 판(전진 전 컨텍스트)의 완료 기록 cleared 를 소비합니다 - 전진 저장이 실패하면 위 갈래에서 멈춰 그 기록이
          # 남고, 다음 시작이 그것으로 마무리를 복구합니다(명세 리뷰 3 P1). 실패면 함수 안에서 오류 정지(마커는 아직 정리 전 - 진행과 맞지 않아 폐기됨)
          if (-not (Complete-AbyssExitJournal -ExitCode $exitCode -Context $finishedContext -ConsumeOnly)) { return }
          # 삭제 실패 파일이 다음 수동 시작에서 유효 마커로 복구되지 않도록 소유자 형식을 무효화합니다.
          # 실패하면 묘비가 남고, 다음 회차 준비(Clear-CustomMarkerFile)가 다시 정리합니다.
          if (-not (Clear-CustomMarkerFile -Path $customMarkerFile)) {
            Add-GuiLog '[경고] 완료 마커 파일을 정리하지 못했습니다 - 다음 회차 시작 때 다시 정리합니다.'
          }
          if ($wasRecovery) {
            Add-GuiLog '[커스텀] 마무리 복구 완료 - 다음 항목으로 진행합니다.'
          }
          $lapComplete = $false
          if ($advanced -and $finishedContext) {
            # 완주 판정(GUI 담당): 전진 '후' lap 이 목표를 넘는 순간 (lap 은 1 시작 - N=1 이면 전진 후 lap 2)
            $lapComplete = Test-CustomLapComplete -ListRepeat $finishedContext.ListRepeat `
              -ListRepeatCount $finishedContext.ListRepeatCount -Lap ([int]$advanced.lap)
          }
          if ($script:stopRequested) {
            # 안전 중지도 판 완료(코드 0)이므로 전진을 먼저 마친 뒤 정지합니다
            Stop-AllRun '안전 중지'
          } elseif ($lapComplete) {
            # 완주 정지 시점에 진행 기록 자동 삭제 - 다음 시작은 새 1바퀴부터 (요청사항 확정 스펙)
            if (Reset-CustomProgress) {
              Stop-AllRun '지정 바퀴 완료'
            } else {
              # 전진된 lap>N 진행은 디스크에 남아 다음 시작 게이트가 다시 초기화를 시도합니다.
              Stop-AllRun -IsError '지정 바퀴 완료 후 진행 초기화 저장 실패'
              $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
            }
          } else {
            Start-NextCycle
          }
        } else {
          # 비커스텀: 안전 중지 > 지정 횟수 > 지정 시간(코드 11 이면 건너뜀) > 다음 회차 - 판단·실행은 Invoke-NextCycleDecision (설계 2.2)
          Invoke-NextCycleDecision -ExitCode $exitCode
        }
      } elseif ($exitCode -eq 10) {
        if (-not (Complete-AbyssExitJournal -ExitCode $exitCode)) { return }
        if ($script:lastLaunchKind -eq 'finish-only') { Complete-FinishOnlyCycle -ExitCode $exitCode; return }
        # 위 두 줄(설계 v11 R2 3.7 · R1 3.7): 완료 기록 끝 처리는 다음 기동(아래 Invoke-NextCycleDecision 안) 앞 - 이번 기동에 넘긴 nonce 를 열어
        # 두면 다음 기동이 같은 항목을 다시 넘깁니다. 마무리 실행 기동의 코드 10 은 그 판으로 끝내고 보류 사유로 멈춥니다(재입장·연속 수 미경유)
        # 준비 실행(화면 복귀만 수행, 던전 미실행): 회차로 세지 않고 곧바로 본 회차를 시작합니다.
        # 이렇게 해야 횟수 지정 모드에서 실제 던전 실행 횟수가 요청보다 적어지지 않습니다.
        # 거점 부활 상한 퇴장(2026-09-25 사용자 확정 "계속 돌리는 게 맞아")도 같은 코드 10 이지만 화면 오판이 아니라 실제로 입장·전투한
        # 판이라 '준비 실행 3회 연속' 상한을 소모하지 않고 몇 판이든 새 파티로 재입장합니다. 판별은 워커의 [완료] 사유 - 갈래 앞의 공통
        # 최종 수집(Invoke-ExitLogFinalCollect)이 두 로그의 마지막 줄까지 읽은 값입니다(이 갈래의 잔여 수집 사본은 그리로 합침 - 2026-10-09).
        if (Test-CheckpointLeaveReason -Reason $script:lastWorkerDoneReason) {
          $script:preparedStreak = 0
          Add-GuiLog '[안내] 사망 화면에서 던전을 나왔습니다(거점 부활 상한 또는 부활 불가 대기 초과) - 회차로 세지 않고 새 파티로 재입장합니다'
        } else {
          $script:preparedStreak++
          Add-GuiLog '[안내] 화면 복귀(준비 실행)만 수행 - 회차로 세지 않고 이어서 시작합니다'
        }
        if ($script:customActive) {
          # 커스텀: 전진 없음(미계상) - 같은 항목을 다시 실행합니다. 준비 실행이 화면을 옵션/선택
          # 화면까지 정리했으므로 PREV 를 비워 다음 회차가 '다시 하기' 경로 대신 선택 화면 절차를 밟게 함
          $script:customPrevItem = ''
          $script:customRestart = $false
        }
        # 안전 중지 > 준비 실행 3회 연속 > 지정 시간 > 다음 회차 (미계상이라 지정 횟수는 보지 않음) - 코드 0·11 과 같은 실행 함수 (설계 2.2)
        Invoke-NextCycleDecision -ExitCode $exitCode
      } elseif ($exitCode -eq 2) {
        # 다른 인스턴스가 이미 실행 중(뮤텍스 충돌): 이중 조작을 피하기 위해 이 GUI는 멈춥니다
        Stop-AllRun -IsError '다른 자동화 인스턴스가 이미 실행 중 (중복 실행 방지) - 작업 관리자에서 powershell.exe(또는 꿀비노기)를 종료한 뒤 다시 시작해 주세요'
        $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
      } elseif ($exitCode -eq 3) {
        # 미개발 구간 도달: 구현된 데까지 완료하고 정상 정지 (오류 아님, 상세는 로그 참고)
        Stop-AllRun '구현된 구간까지 완료 - 정지 (자세한 내용은 로그 참고)'
        $lblStatus.ForeColor = [System.Drawing.Color]::SteelBlue
      } elseif ($exitCode -eq 4) {
        # 조건 충족에 의한 정상 정지 (예: 은동전 소진 + '소진 시 계속' 옵션 꺼짐)
        # 계상(커스텀 완료 마커 경로 · 어비스 완료 기록 규칙)은 Invoke-Code4Accounting 이 합니다 - 예전 이 자리의 마커 경로 본문을 조건식·완료 줄
        # 원문 그대로 그 함수로 옮겼습니다(구현 명세 ① 2.7 - 회귀가 이름으로 실행). 거짓이면 함수 안에서 오류 정지까지 했으므로 여기서 멈춥니다
        if (-not (Invoke-Code4Accounting)) { return }
        # 상태줄에 실제 정지 사유 표시 - 범용 문구('공물 소진 등')가 실제 이유와 달라 오해를
        # 만든 실사례(2026-08-02) 반영. 사유를 못 잡은 경우에만 기존 범용 문구 폴백. 종료 직전에 쓰인 [완료] 줄은 갈래 앞의 공통 최종
        # 수집이 이미 읽었습니다(타이머 tail 과 종료 사이 경쟁 방지 - 이 자리의 잔여 수집 사본은 그리로 합침, 2026-10-09)
        $code4Reason = ''
        if ($script:lastWorkerDoneReason) {
          # 판별 표지 꼬리(' (selection-overlay)' 등 - Remove-WorkerDoneMarkerTails)는 상태줄·'[중단] 중지:' 줄에서 지웁니다 (구현 명세 ② 2.7 G3 · J11). 가공은
          # 이 지역 사본에서만 하고 전역 사유는 원문 그대로 둡니다 - 재전달·보류(Invoke-Code4Accounting)·코드 10 거점 퇴장 판별이 원문을 읽습니다.
          # 순서 = 꼬리 제거 → 공백 정규화 → 80자 자르기 (자른 뒤에 지우면 80자에 걸려 잘린 꼬리가 남음)
          $code4Reason = ((Remove-WorkerDoneMarkerTails -Text $script:lastWorkerDoneReason) -replace '\s+', ' ').Trim()
          if ($code4Reason.Length -gt 80) { $code4Reason = $code4Reason.Substring(0, 80) + '…' }
          $code4Reason = "조건 정지: $code4Reason"
        } elseif ($script:mainCategory -eq 'etc') {
          $code4Reason = '조건 충족으로 정지 - 목표 냥코인 도달/화면 확인 등 (자세한 내용은 로그 참고)'
        } elseif ($script:mainCategory -eq 'life') {
          # 생활 폴백 - 숨겨진 전투 라디오(rbCatDeep 등)를 참조하면 엉뚱한 재화 문구 표시 (리뷰)
          $code4Reason = '조건 충족으로 정지 - 채집 시간 초과/미지원 항목 등 (자세한 내용은 로그 참고)'
        } elseif ($rbCatDeep.Checked) {
          $code4Reason = '조건 충족으로 정지 - 마족공물 소진 등 (자세한 내용은 로그 참고)'
        } else {
          $code4Reason = '조건 충족으로 정지 - 은동전 소진 등 (자세한 내용은 로그 참고)'
        }
        # 끝 정지의 사유·심각도 - 마무리 실행 기동이 오류 보류(진행 저장 실패)로 띄운 판이면 그 오류를 정상 정지로 덮지 않습니다(설계 v11 R1 3.7 표 4행)
        $code4Plan = Get-Code4StopPlan -Code4Reason $code4Reason -LaunchKind $script:lastLaunchKind -Hold $script:finishOnlyHold
        if ($code4Plan.IsError) {
          Stop-AllRun -IsError $code4Plan.Reason
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        } else {
          Stop-AllRun $code4Plan.Reason
          $lblStatus.ForeColor = [System.Drawing.Color]::SteelBlue
        }
      } else {
        # 마무리 실행(finish-only) 기동의 오류 종료(코드 1 과 그 밖 코드)는 자동 재시작하지 않고 멈춥니다(설계 v11 R1 3.7 표 마지막 행 · dev:892) -
        # 아래 recover/retry 재기동은 마무리 실행 env 없는 워커를 디스크 진행 위치로 띄워 끝난 판에 붙입니다. 끝 처리를 지나지 않아 이번 기동
        # nonce 는 launched 로 남고 대기열·마커도 그대로입니다(다음 수동 시작이 그 판을 이어받음)
        if ($script:lastLaunchKind -eq 'finish-only') {
          Stop-AllRun -IsError "마무리 실행 중 오류 종료(코드 $exitCode) - 자동 재시작하지 않고 정지 (진행 기록 보존, 캐릭터가 던전 안일 수 있습니다)"
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          return
        }
        # 어비스 완료 기록 라우팅(구현 명세 ① 2.8 - 판단은 Invoke-Code1JournalRouting): 함수 안에서 끝냈으면(오류 정지·재입장 실행부·재개) 여기서
        # 멈추고, 아니면 아래 예전 처리. 'legacy-cleared' = 이 판의 미적용 클리어 기록을 완료 마커처럼 마무리 복구 근거로 씀(명세 5절 A10)
        $code1Route = Invoke-Code1JournalRouting -ExitCode $exitCode
        if ($code1Route -eq 'handled') { return }
        if ($script:customActive -and $exitCode -eq 1) {
          # 커스텀 오류(코드 1): 완료 마커가 있으면 진행도를 먼저 넘기지 않고 같은 항목의 마무리만
          # 복구합니다. 복구 워커가 코드 0으로 끝난 뒤 위 정상 분기에서 딱 한 번 전진합니다.
          # 마커가 없으면 같은 항목 전체를 2회까지 자동 재시작합니다.
          $markerExists = ($script:customRecoveryPending -or
            ((-not $script:customMarkerIgnore) -and (Test-CustomMarkerValidForCurrent)) -or ($code1Route -eq 'legacy-cleared'))
          $errorAction = Get-CustomErrorAction -MarkerExists $markerExists -ErrorStreak $script:customErrorStreak
          if ($errorAction -eq 'recover') {
            $script:customErrorStreak++
            $finishedContext = Get-CustomCurrentContext
            if ($finishedContext) { $script:customPrevItem = Format-CustomItemToken -Item $finishedContext.Item }
            $script:customRecoveryPending = $true
            $script:customRestart = $true
            if ($script:stopRequested) {
              # 안전 중지는 재기동 대신 멈추는 정지 경로라 이번 기동 nonce 를 done 으로 닫습니다(설계 v10 6.1 dev:883 '같은 처리 끝에 이번 기동 nonce
              # done' · 구현 명세 ① 2.8 ③ - 단계 2.7·2.8 구현 리뷰 확인 라운드). 예전 처리는 이 owner 에 재입장·재입장 요청 항목이 없을 때만 오므로 열어
              # 둘 라우팅 항목이 없어 -RoutedNonce 를 비웁니다 - 다음 시작의 복구 근거는 완료 마커·미적용 클리어 기록입니다(코드 1 은 소비하지 않음).
              # 넘긴 nonce 가 없으면 journal 을 열지 않고, 닫기 실패는 [경고] 한 줄 뒤 이 정지를 그대로 한 번 합니다
              Close-AbyssLaunchNonceOnStop -RoutedNonce ''
              Stop-AllRun '안전 중지'
            } else {
              Add-GuiLog '[커스텀] 이전 완료 항목의 마무리를 복구합니다.'
              Start-NextCycle
            }
          } elseif ($errorAction -eq 'retry') {
            $script:customErrorStreak++
            $script:customRecoveryPending = $false
            $script:customRestart = $true
            $script:customPrevItem = ''
            if ($script:stopRequested) {
              # 안전 중지여도 이번 기동 nonce 는 닫지 않고 열어 둡니다(위 recover 갈래와 다름 - 단계 2.7·2.8 구현 리뷰 확인): 이 갈래는 이 owner 에 완료 마커도
              # 미적용 클리어 기록도 없는 판(판 도중 오류)이라 열린 nonce(예: next 로 넘긴 재입장 항목)가 다음 수동 시작의 유일한 이어받기 근거입니다. 닫으면
              # 후보 고르기에서 빠져(none) 던전 안 정리 뒤 같은 항목을 처음부터 다시 합니다(유료 판 한 번 더). 아래 재시작도 같은 nonce 를 다시 고릅니다(dev:891)
              Stop-AllRun '안전 중지'
            } else {
              # ★ 태그는 [안내]가 아니라 [경고]입니다. 6차에서 '태그 우선'으로 바꾼 뒤로는
              #   태그가 정본이라, [안내]로 두면 '오류 종료'라는 낱말이 있어도 심각도가 0이 되어
              #   **로그 탭을 접어 둔 무인 운용에서 오류 배지가 0인 채로 워커가 계속 죽었다
              #   살아납니다.** 실제로 워커가 코드 1로 죽은 사실이므로 경고가 맞습니다
              #   (2026-08-10 8차 점검).
              Add-GuiLog "[경고] 오류 종료(코드 1) - 같은 항목을 자동 재시작합니다 (재시도 $($script:customErrorStreak)/2)"
              Start-NextCycle
            }
          } else {
            # 정지 경로의 끝 처리 - 이번 기동 nonce 를 done 으로(위 두 경로의 재기동은 같은 항목을 다시 넘기므로 그대로 - 설계 v10 6.1, 그 안의 안전
            # 중지는 recover 만 정지 앞에서 닫고 retry 는 열어 둠). 단 own·next 기동의 클리어 전 정지는 열어 둡니다(구현 명세 ② 2.7 G5 · 5절 A-2 R-6 (나) -
            # Test-AbyssKeepLaunchOnStop): 클리어 근거 = 위 $markerExists(복구 대기 · 유효 마커 · 이 판의 미적용 클리어 기록)라 위 두 안전 중지와 같은 기준입니다
            # (근거 있음 = 닫음, 없음 = 다음 시작이 같은 항목을 이어받게 열어 둠). 오류 종료는 클리어 기록을 소비하지 않습니다(다음 시작의 복구 근거 - 명세 5절 A6ⓐ).
            # 거짓이면 함수 안에서 오류 정지까지 했습니다
            if (-not (Complete-AbyssExitJournal -ExitCode $exitCode -KeepLaunched:(Test-AbyssKeepLaunchOnStop -LaunchKind ([string]$script:lastLaunchKind) -AfterClear $markerExists))) { return }
            Stop-AllRun -IsError '오류 종료(코드 1) - 같은 항목 3회 연속 실패 (로그 확인)'
            $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
          }
        } else {
          # 정지 경로의 끝 처리 - 위와 같이 own·next 기동의 클리어 전 정지면 이번 기동 nonce 를 열어 둡니다(구현 명세 ② 2.7 G5 · R-6 (나)). 클리어 근거 = 라우팅의
          # 'legacy-cleared'(이 판의 미적용 클리어 기록)입니다 - 1 외 크래시 코드는 라우팅이 journal 을 읽지 않아 늘 거짓이라 own·next 면 열어 둡니다(불명이면
          # 보존 - 클리어 뒤 판이었다면 다음 시작의 마무리 복구 기동이 같은 nonce 를 다시 넘기고 그 코드 0 끝 처리가 닫음)
          if (-not (Complete-AbyssExitJournal -ExitCode $exitCode -KeepLaunched:(Test-AbyssKeepLaunchOnStop -LaunchKind ([string]$script:lastLaunchKind) -AfterClear ($code1Route -eq 'legacy-cleared')))) { return }
          Stop-AllRun -IsError "오류 종료(코드 $exitCode) - 로그 확인"
          $lblStatus.ForeColor = [System.Drawing.Color]::Firebrick
        }
      }
    }
    } catch {
      # 타이머 핸들러의 예외는 반드시 여기서 멈춰야 합니다 - 밖으로 나가면 PS 5.1 WinForms 가
      # 모달 오류 창을 띄워 메시지 루프가 정지하고, 무인 운용에서는 아무도 그 창을 못 닫습니다
      # (2026-08-10 10차 점검 - 실행으로 확인). 사유는 로그로 남기고 다음 틱에서 이어갑니다.
      try { Add-GuiLog "[오류] 내부 타이머(워커 감시) 처리 중 예외 - 자동화는 계속 시도합니다: $($_.Exception.Message)" } catch { }
    }
  })

# --- 시작 게이트의 어비스 완료 기록 (구현 명세 ① 2.9 · 설계 v10 6.3 dev:941~948) ---
# 어비스 커스텀 시작은 앞 세션이 남긴 완료 기록(journal)을 두 자리에서 이어받습니다 - S0(진행을 읽은 직후·지문 검사 앞: 대기열·계상 전 재입장을 진행에
# 반영)와 S3(묘비 소비 뒤·마커 게이트 앞: 지금 진행의 미적용 클리어·재입장 요청 기록으로 마무리 복구·재개를 예약). 앱 기동 때는 이어받을 수 없는
# 지난 기록을 정리합니다(Invoke-AbyssJournalStaleCleanup). 이 묶음의 함수는 예외를 밖으로 내지 않습니다 - 시작 버튼 처리기에는 try 가 없어 예외가
# 나가면 모달 오류 창이 뜹니다(명세 5절 A4). 시작 거부는 파일을 바꾸지 않고, 사유는 [오류] 한 줄입니다.

function Set-CustomRecoveryReservation {
  # 시작 게이트의 마무리 복구 예약 - 마커 게이트(완료 마커 소유자 = 지금 진행)와 S3(지금 진행의 미적용 클리어 기록 = 마커와 같은 근거, dev:947 '마커 등가')가
  # 같은 문장을 쓰도록 한 곳에 둡니다(명세 ① 2.9 S3 - 복구 시작 안내는 GUI 전체 두 곳 그대로: 여기와 코드 1 의 마무리 복구). 첫 기동이 RECOVERY·RESTART
  # 를 켜 그 항목에 다시 입장하지 않고 마무리만 하며, 그 워커의 코드 0 이 정상 사슬에서 한 번 전진합니다. PREV = 그 항목(같은 항목을 이어 감)
  param($Context)
  $script:customRecoveryPending = $true
  $script:customRestart = $true
  $script:customPrevItem = Format-CustomItemToken -Item $Context.Item
  Add-GuiLog '[커스텀] 이전 완료 항목의 마무리를 복구합니다.'
}

function Get-AbyssStartJournalRefusal {
  # 시작 게이트 S0·S3 의 시작 거부 [오류] 줄 (명세 ① 2.9 · 5절 A11·B10·C11) - 두 자리가 같은 글자를 쓰도록 여기 한 곳에 둡니다. 사용 중 문구 끝에는
  # 다른 '사용 중' 정지와 같은 잠금 파일 안내(Get-AbyssJournalLockedGuide - 단계 2.4~2.5a 구현 리뷰 조건)를 붙입니다(설계 제안의 괄호 '계속되면 다른
  # 프로세스 확인' 은 그 안내와 겹쳐 안내로 바꿈 - 명세 2.9 '.lock 안내' 문단의 권고). 손상은 파일 위치 안내(사용자가 옮긴 뒤 시작 - 명세 5절 C11).
  #  -Status corrupt · locked · no-owner(진행 위치를 끝내 못 읽었는데 어비스 커스텀의 미적용 '클리어 이상' 기록이 있음 - 마커 게이트의 '판단 불가면 지우지
  #          않음' 과 같은 글자, 명세 5절 A11) · retry-off(재입장 요청 뒤 끝난 판의 기록인데 재개 기능이 꺼진 빌드 - 남아 있는 한 매번 거부되므로 해제
  #          방법을 적음, 명세 5절 B10) · 그 밖(io-failed·읽기 예외) = 읽기 실패(-Detail 이 있으면 끝에 '(예외: …)')
  param([string]$Status, [string]$Detail = '')
  if ($Status -eq 'corrupt') { return ('[오류] 완료 기록 파일 손상 - 파일을 보존하고 시작하지 않습니다 ' + (Get-AbyssJournalCorruptGuide)) }
  if ($Status -eq 'locked') { return ('[오류] 완료 기록 파일이 사용 중입니다 - 잠시 뒤 다시 시작해 주세요 ' + (Get-AbyssJournalLockedGuide)) }
  if ($Status -eq 'no-owner') {
    return '[오류] 설정 파일을 읽지 못해 이전 완료 기록의 주인을 확인할 수 없습니다 - 완료 기록을 지우지 않고 시작을 멈춥니다. 잠시 뒤 다시 시작해 주세요 (계속 반복되면 config.json 을 확인해 주세요).'
  }
  if ($Status -eq 'retry-off') {
    return '[오류] 재입장 요청 뒤 끝난 판의 기록이 남아 있지만 이 버전은 그 판을 재개할 수 없어 시작하지 않습니다 - 캐릭터가 던전 안이면 그 판을 직접 마친 뒤 어비스 커스텀 [진행 초기화](진행은 처음부터)로 기록을 지우고 시작해 주세요'
  }
  $readFailText = '[오류] 완료 기록 파일을 읽지 못해 시작하지 않습니다 - 잠시 뒤 다시 시작해 주세요'
  if ($Detail) { $readFailText += (' (예외: {0})' -f $Detail) }
  return $readFailText
}

function Read-AbyssStartJournal {
  # 시작 게이트 S0·S3 의 완료 기록 잠금 읽기 1번 → @{ Status; Journal; Detail }. Status = 저장소 읽기 결과(ok/locked/corrupt/io-failed), 읽기 예외는
  # 'error' + Detail(메시지) - 읽지 못한 것과 같은 시작 거부입니다. 저장소가 잠금 아래 직전본·임시본으로 복구했으면 그 경고를 GUI 로그로 남깁니다(로그는
  # 호출부 몫 - 저장소 계약)
  try {
    $journalRead = Read-AbyssJournal -Path $abyssJournalPath
  } catch {
    return @{ Status = 'error'; Journal = $null; Detail = $_.Exception.Message }
  }
  foreach ($readWarning in @($journalRead.Warnings)) { Add-GuiLog ([string]$readWarning) }
  return @{ Status = [string]$journalRead.Status; Journal = $journalRead.Journal; Detail = '' }
}

function Invoke-AbyssStartJournalAdvance {
  # 시작 게이트 S0 (설계 v10 6.3 dev:944 · 명세 ① 2.9 · 0.5 J6) - 어비스 커스텀 시작에서 진행 기록을 읽은 직후·지문 검사(S1) 앞에 부릅니다. S1·S2 가 이
  # 함수가 바꾼 진행으로 판정해야 마지막 바퀴 마지막 판의 완주 기록이 남아 있어도 추가 회차 없이 완주가 성립합니다(dev:945). 어비스 커스텀 시작이 아니면
  # journal 을 열지 않습니다.
  #  1 잠금 읽기 - 손상·사용 중·읽기 실패면 시작하지 않습니다(파일 무변경 - 설계 v10 6.1 읽기 계약 'S0 locked → 시작 금지', 손상은 보존·위치 안내)
  #  2 대기열 반영(Invoke-AbyssPendingAdvance -Caller start - 원소마다 [경고] 한 줄, 마커는 지우지 않음). 실패면 시작하지 않습니다(대기열·마커 보존,
  #    '사용 중' 이면 잠금 파일 안내 - Get-AbyssPendingStopReason)
  #  3 지금 진행(디스크)의 owner 의 미적용 reentered - '다시 하기'로 다음 판에 들어간 뒤 GUI 가 그 판을 계상·전진하기 전에 끝난 경우 - 를 대기열 원소처럼
  #    진행 전진 → applied 로 반영합니다(launchState 는 그대로 - 첫 기동의 후보 고르기가 이 항목을 next 로 넘겨 다음 판 던전 안의 캐릭터를 이어받음).
  #    첫 읽기에 미적용 reentered 가 없으면 진행 위치를 읽지 않습니다. 진행 위치는 마커 게이트와 같은 재시도(200ms × 3 - 설정 파일 일시 공유 위반)로 읽고,
  #    끝내 못 읽었는데 미적용 reentered 가 있으면 주인을 가릴 수 없어 시작하지 않습니다(명세 5절 A11 과 같은 계약 - 그냥 넘기면 S3 가 진행 i 에서 그
  #    기록을 알아보지 못해 이미 들어간 다음 판 대신 같은 항목을 다시 돕니다)
  # 파일 순서 = config(전진) → journal(applied). 사이에서 끊겨도 다음 시작에서는 진행이 이미 다음 칸이라 owner 가 달라 다시 전진하지 않습니다. '계상' 은
  # 진행 전진·applied 뿐입니다(세션 회차 수는 실행 시작이 0 으로 - 명세 5절 C13).
  # 반환 @{ Ok; ConfigChanged } - Ok 거짓 = 시작하지 않음(사유 [오류] 줄은 이 함수가 남김) / ConfigChanged = 진행을 바꿨을 수 있음(부른 쪽이 진행을 다시 읽음)
  $startSection = 'abyssCustomRepeat'
  $configChanged = $false
  try {
    if (-not ($script:customActive -and ($script:customConfigSection -eq $startSection))) { return @{ Ok = $true; ConfigChanged = $false } }
    $firstRead = Read-AbyssStartJournal
    if ($firstRead.Status -ne 'ok') {
      Add-GuiLog (Get-AbyssStartJournalRefusal -Status $firstRead.Status -Detail $firstRead.Detail)
      return @{ Ok = $false; ConfigChanged = $false }
    }
    # 대기열 원소가 있었으면 그 반영이 진행을 바꿨을 수 있습니다(건너뛴 원소만이어도 다시 읽게 둠 - 다시 읽기는 싸고 판정이 단순)
    if (@($firstRead.Journal.pending).Count -gt 0) { $configChanged = $true }
    if (-not (Invoke-AbyssPendingAdvance -Caller 'start')) {
      Add-GuiLog ('[오류] ' + (Get-AbyssPendingStopReason -Reason '이전 세션의 완료 기록 대기열을 반영하지 못해 시작하지 않습니다 - 대기열·마커를 보존합니다'))
      return @{ Ok = $false; ConfigChanged = $configChanged }
    }
    $firstApplied = @(@($firstRead.Journal.applied) | ForEach-Object { [string]$_ })
    $firstReentered = @(@($firstRead.Journal.entries) | Where-Object { ($null -ne $_) -and ([string]$_.section -eq $startSection) -and
        ([string]$_.stage -eq 'reentered') -and ($firstApplied -notcontains [string]$_.nonce) })
    if ($firstReentered.Count -eq 0) { return @{ Ok = $true; ConfigChanged = $configChanged } }
    # 대기열 반영이 같은 nonce 를 적용했을 수 있어(재입장 실행부의 진행 저장 실패 원소) 다시 읽고 고릅니다
    $secondRead = Read-AbyssStartJournal
    if ($secondRead.Status -ne 'ok') {
      Add-GuiLog (Get-AbyssStartJournalRefusal -Status $secondRead.Status -Detail $secondRead.Detail)
      return @{ Ok = $false; ConfigChanged = $configChanged }
    }
    $secondApplied = @(@($secondRead.Journal.applied) | ForEach-Object { [string]$_ })
    $reenteredEntries = @(@($secondRead.Journal.entries) | Where-Object { ($null -ne $_) -and ([string]$_.section -eq $startSection) -and
        ([string]$_.stage -eq 'reentered') -and ($secondApplied -notcontains [string]$_.nonce) })
    if ($reenteredEntries.Count -eq 0) { return @{ Ok = $true; ConfigChanged = $configChanged } }
    $startContext = Get-CustomCurrentContext -SectionName $startSection
    for ($contextTry = 1; $contextTry -le 3 -and -not $startContext; $contextTry++) {
      Start-Sleep -Milliseconds 200
      $startContext = Get-CustomCurrentContext -SectionName $startSection
    }
    if ($null -eq $startContext) {
      Add-GuiLog (Get-AbyssStartJournalRefusal -Status 'no-owner')
      return @{ Ok = $false; ConfigChanged = $configChanged }
    }
    $startOwner = Get-CustomCanonicalOwner -Context $startContext
    $startGeneration = [int]$startContext.Generation
    $targetEntry = $null
    foreach ($entry in $reenteredEntries) {
      if (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $startOwner -Generation $startGeneration) { $targetEntry = $entry }
    }
    # 지금 진행과 맞지 않는 지난 재입장 기록은 건너뜁니다 - 다음 판 기동의 후보 고르기(nextOwner)와 앱 기동 때 정리가 다룹니다
    if ($null -eq $targetEntry) { return @{ Ok = $true; ConfigChanged = $configChanged } }
    $configChanged = $true
    # Step-CustomProgress 는 실패 사유를 스스로 [오류]/[경고] 로 남깁니다
    if ($null -eq (Step-CustomProgress -SectionName $startSection)) {
      Add-GuiLog '[오류] 이전 세션의 재입장 완료 기록을 진행에 반영하지 못해 시작하지 않습니다 - 완료 기록을 보존합니다'
      return @{ Ok = $false; ConfigChanged = $configChanged }
    }
    Add-GuiLog ('[경고] 이전 세션의 미반영 완료 기록으로 진행을 전진({0})' -f [string]$startContext.Position)
    # applied 표시 - 같은 nonce 가 이미 있으면 그대로(쓰기 0). mutator 는 클로저로 만들고 $script: 를 읽지 않습니다(명세 ① 2.0 체크리스트 5·6)
    $targetNonce = [string]$targetEntry.nonce
    $mutator = {
      param($journal, $change)
      if ((@(@($journal.applied) | ForEach-Object { [string]$_ })) -notcontains $targetNonce) {
        $journal.applied = @(@($journal.applied) + $targetNonce)
        $change.Changed = $true
      }
    }.GetNewClosure()
    $mark = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
    foreach ($markWarning in @($mark.Warnings)) { Add-GuiLog ([string]$markWarning) }
    $markTag = [string]$mark.Tag
    if ($markTag -ne 'changed' -and $markTag -ne 'unchanged') {
      # 진행은 이미 다음 칸이라 다음 시작이 이 기록으로 다시 전진하지 않고(owner 다름), 첫 기동의 후보 고르기가 이 항목을 next 로 이어받습니다
      $markFail = ('[오류] 이전 세션의 재입장 완료 기록에 반영 표시를 남기지 못해 시작하지 않습니다({0}) - 진행은 반영됐습니다' -f (Get-AbyssJournalTagText -Tag $markTag))
      if ($markTag -eq 'locked') { $markFail += (' ' + (Get-AbyssJournalLockedGuide)) }
      Add-GuiLog $markFail
      return @{ Ok = $false; ConfigChanged = $configChanged }
    }
    return @{ Ok = $true; ConfigChanged = $configChanged }
  } catch {
    Add-GuiLog ('[오류] 완료 기록 확인 중 예외 - 시작하지 않습니다 ({0})' -f $_.Exception.Message)
    return @{ Ok = $false; ConfigChanged = $configChanged }
  }
}

function Get-AbyssStartJournalAction {
  # 시작 게이트 S3 판정 (설계 v10 6.3 dev:947 · 명세 ① 2.9 · 5절 A11·B10) - 묘비 소비 뒤·마커 게이트 앞에서 부릅니다. 어비스 커스텀 시작이 아니면
  # journal 을 열지 않고 none.
  #  1 잠금 읽기를 다시 합니다 - S0 뒤의 지문 검사·완주 초기화(S1)·새 순열(S2)이 진행을 처음부터로 되돌리며 기록을 지웠을 수 있습니다. 손상·사용 중·
  #    읽기 실패면 refuse(S0 와 같은 글자 - 파일 무변경, 설계 v10 6.1 'S0·S3 locked → 시작 금지')
  #  2 지금 진행 위치를 마커 게이트와 같은 재시도(200ms × 3)로 읽습니다. 끝내 못 읽으면 어비스 커스텀의 미적용 '클리어 이상' 기록이 하나라도 있을 때
  #    refuse(주인을 가릴 수 없어 지우지 않고 멈춤 - 명세 5절 A11: 그냥 흘리면 마커 없는 클리어 판은 마커 게이트도 건너뛰어 같은 항목을 다시 돕니다),
  #    없으면 none(마커 게이트가 자기 재시도로 판단)
  #  3 지금 owner(5필드 + 진행 세대)의 미적용 기록: 재입장 요청(retry-attempt·retry-clicked) → resume(수동 1회 - 재개 횟수는 보지 않음. 스위치를 끈 빌드는
  #    refuse - 명세 5절 B10) / 클리어(cleared - 재입장 요청 전) → recover(완료 마커가 없어도 마커와 같은
  #    근거 - dev:947 '마커 등가') / 없음 → none. 같은 단계가 여럿이면 가장 최근(배열 뒤쪽). reentered 는 S0 몫이라 보지 않습니다(S0 가 반영했거나
  #    그 실패로 시작이 이미 멈춤)
  # 반환 @{ Action(none / recover / resume / refuse); Nonce; Reason; Context } - Reason = refuse 의 [오류] 줄, Context = 읽은 진행 컨텍스트(복구 예약의 PREV)
  $startSection = 'abyssCustomRepeat'
  try {
    if (-not ($script:customActive -and ($script:customConfigSection -eq $startSection))) { return @{ Action = 'none'; Nonce = ''; Reason = ''; Context = $null } }
    $gateRead = Read-AbyssStartJournal
    if ($gateRead.Status -ne 'ok') {
      return @{ Action = 'refuse'; Nonce = ''; Reason = (Get-AbyssStartJournalRefusal -Status $gateRead.Status -Detail $gateRead.Detail); Context = $null }
    }
    $gateContext = Get-CustomCurrentContext -SectionName $startSection
    for ($contextTry = 1; $contextTry -le 3 -and -not $gateContext; $contextTry++) {
      Start-Sleep -Milliseconds 200
      $gateContext = Get-CustomCurrentContext -SectionName $startSection
    }
    $appliedNonces = @(@($gateRead.Journal.applied) | ForEach-Object { [string]$_ })
    if ($null -eq $gateContext) {
      $ownerlessCount = 0
      foreach ($entry in @($gateRead.Journal.entries)) {
        if ($null -eq $entry -or [string]$entry.section -ne $startSection) { continue }
        $entryNonce = [string]$entry.nonce
        if (-not $entryNonce -or $appliedNonces -contains $entryNonce) { continue }
        if ((Get-AbyssJournalStageRank -Stage ([string]$entry.stage)) -ge 1) { $ownerlessCount++ }
      }
      if ($ownerlessCount -gt 0) { return @{ Action = 'refuse'; Nonce = ''; Reason = (Get-AbyssStartJournalRefusal -Status 'no-owner'); Context = $null } }
      return @{ Action = 'none'; Nonce = ''; Reason = ''; Context = $null }
    }
    $gateOwner = Get-CustomCanonicalOwner -Context $gateContext
    $gateGeneration = [int]$gateContext.Generation
    $retryEntry = $null
    $clearedEntry = $null
    foreach ($entry in @($gateRead.Journal.entries)) {
      if ($null -eq $entry) { continue }
      $entryNonce = [string]$entry.nonce
      if (-not $entryNonce -or $appliedNonces -contains $entryNonce) { continue }
      $entryStage = [string]$entry.stage
      if (((Get-AbyssJournalStageRank -Stage $entryStage) -lt 1) -or ($entryStage -eq 'reentered')) { continue }
      if (-not (Test-AbyssJournalOwnerMatch -Entry $entry -Owner $gateOwner -Generation $gateGeneration)) { continue }
      if (($entryStage -eq 'retry-attempt') -or ($entryStage -eq 'retry-clicked')) { $retryEntry = $entry } else { $clearedEntry = $entry }
    }
    if ($null -ne $retryEntry) {
      if (-not $script:abyssPartyRetryEnabled) { return @{ Action = 'refuse'; Nonce = ''; Reason = (Get-AbyssStartJournalRefusal -Status 'retry-off'); Context = $null } }
      return @{ Action = 'resume'; Nonce = [string]$retryEntry.nonce; Reason = ''; Context = $gateContext }
    }
    if ($null -ne $clearedEntry) { return @{ Action = 'recover'; Nonce = [string]$clearedEntry.nonce; Reason = ''; Context = $gateContext } }
    return @{ Action = 'none'; Nonce = ''; Reason = ''; Context = $gateContext }
  } catch {
    return @{ Action = 'refuse'; Nonce = ''; Reason = ('[오류] 완료 기록 확인 중 예외 - 시작하지 않습니다 ({0})' -f $_.Exception.Message); Context = $null }
  }
}

function Invoke-AbyssStartJournalAction {
  # 시작 게이트 S3 판정(Get-AbyssStartJournalAction)을 적용합니다 (명세 ① 2.9 · 5절 B10) → $true = 시작을 이어 감 / $false = 시작하지 않음(사유 [오류] 줄을
  # 이 함수가 남김 - 부른 쪽은 커스텀 실행을 끄고 return).
  #  refuse  - 사유 한 줄
  #  recover - 마무리 복구 예약(Set-CustomRecoveryReservation - 마커 게이트와 같은 문장)
  #  resume  - 재입장 재개 수동 1회 예약(스위치를 끈 빌드에서는 판정이 refuse 라 여기 오지 않음). 수동 재개도 그 기록의 재개 횟수를 +1 합니다 -
  #            재개한 판이 또 오류로 끝나면 자동 재개 없이 멈추게(명세 5절 B10 · 코드 1 라우팅의 '한 번뿐' 과 같은 기록). 예약은 첫 기동이 쓰고 비웁니다
  #  none    - 아무것도 하지 않음(마커 게이트가 판단)
  # 예외를 밖으로 내지 않습니다(명세 5절 A4)
  param($Plan)
  try {
    $planAction = [string]$Plan.Action
    if ($planAction -eq 'refuse') {
      Add-GuiLog ([string]$Plan.Reason)
      return $false
    }
    if ($planAction -eq 'recover') {
      Set-CustomRecoveryReservation -Context $Plan.Context
      return $true
    }
    if ($planAction -ne 'resume') { return $true }
    # 재개 횟수 +1 - 클로저(-Expect·-Mutator)는 $script: 를 읽지 않고 위 지역 변수만 씁니다(명세 ① 2.0 체크리스트 5·6 · 코드 1 라우팅과 같은 모양)
    $resumeNonce = [string]$Plan.Nonce
    $expect = {
      param($journal)
      return [bool](@(@($journal.entries) | Where-Object { ($null -ne $_) -and ([string]$_.nonce -eq $resumeNonce) -and
            (([string]$_.stage -eq 'retry-attempt') -or ([string]$_.stage -eq 'retry-clicked')) }).Count -gt 0)
    }.GetNewClosure()
    $mutator = {
      param($journal, $change)
      foreach ($entry in @($journal.entries)) {
        if ($null -eq $entry -or [string]$entry.nonce -ne $resumeNonce) { continue }
        Set-AbyssJournalProperty -Object $entry -Name 'resumeAttempts' -Value (([int](Get-AbyssJournalField -Object $entry -Name 'resumeAttempts').Value) + 1)
        $change.Changed = $true
      }
    }.GetNewClosure()
    $attemptRecord = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator -Expect $expect
    foreach ($recordWarning in @($attemptRecord.Warnings)) { Add-GuiLog ([string]$recordWarning) }
    $attemptTag = [string]$attemptRecord.Tag
    if ($attemptTag -ne 'changed') {
      if (($attemptTag -eq 'locked') -or ($attemptTag -eq 'corrupt')) { Add-GuiLog (Get-AbyssStartJournalRefusal -Status $attemptTag) }
      else { Add-GuiLog '[오류] 재개 기록 저장 실패 - 시작하지 않습니다 (기록 보존)' }
      return $false
    }
    $script:customResumePending = $true
    $script:customResumeNonce = $resumeNonce
    Add-GuiLog '[경고] 이전 세션에서 재입장 요청 뒤 끝난 판을 이어받는 재개를 한 번 시작합니다'
    return $true
  } catch {
    Add-GuiLog ('[오류] 완료 기록 확인 중 예외 - 시작하지 않습니다 ({0})' -f $_.Exception.Message)
    return $false
  }
}

function Invoke-AbyssJournalStaleCleanup {
  # 어비스 완료 기록 stale 정리 - 앱 기동 때 설정 이전 뒤 한 번 (명세 ① 2.9 · 5절 A7 · 설계 v10 6.1 'GUI 시작 시 정리'). 저장 1회(잠금 아래 한 mutation):
  #  ① 비커스텀 항목(섹션이 어비스 커스텀이 아닌 것) 전부 - 비커스텀 owner 는 시작 버튼마다 새로 나는 실행 id 라 앱 기동에는 이어받을 실행이 없습니다
  #  ② 어비스 커스텀 항목·대기열 원소 중 진행 세대가 지금 설정의 어비스 섹션 세대(progressGeneration - 키 없음·해석 실패 = 0, 진행 컨텍스트와 같은 규칙)와
  #     다른 것 - 진행 초기화 전의 기록은 처음부터 다시 시작한 진행과 다시 맞지 않습니다. 설정을 못 읽으면(읽기 실패·어비스 섹션 없음) 세대를 알 수
  #     없어 이 기준을 건너뜁니다(커스텀 기록을 지우지 않음 - 명세 5절 A7 ⑤)
  #  ③ 그래도 항목이 20건을 넘으면 지워도 되는 항목(applied 에 있음 ∧ launchState 가 launched 아님 ∧ 대기열이 그 nonce 를 가리키지 않음 ∧ 재입장
  #     (reentered)이면 done - 다음 기동의 이어받기 후보는 남김)을 오래된 것(배열 앞 - 항목은 끝에만 덧붙음)부터 20건이 될 때까지
  #  ④ applied 는 남은 항목의 nonce 와의 교집합 - 항목을 남긴 채 applied 에서 nonce 만 빼면 그 클리어 기록이 미적용으로 되살아나 두 번 계상됩니다
  # 지울 것이 없으면 바꾸지 않습니다(이 호출의 논리 변경 쓰기 0 · 파일이 없으면 생성 0). 실패(사용 중·손상·기록 실패·예외)는 [경고] 한 줄로 끝내고 앱
  # 기동을 계속합니다 - 이 시점에는 실행 중인 것이 없고, 손상·사용 중은 어비스 자동화를 시작할 때 시작 게이트·기동이 다시 막습니다. 예외를 밖으로 내지
  # 않습니다(명세 5절 A4 - 앱 기동 문장이라 예외가 나가면 창이 뜨기 전에 멈춤)
  try {
    $staleSection = 'abyssCustomRepeat'
    $staleLimit = 20
    $knowGeneration = $false
    $wantGeneration = 0
    $staleConfig = Read-Config
    if ($staleConfig -and $staleConfig.PSObject.Properties[$staleSection] -and $staleConfig.$staleSection) {
      $knowGeneration = $true
      $staleNode = $staleConfig.$staleSection
      if ($staleNode.PSObject.Properties['progressGeneration']) { try { $wantGeneration = [int]$staleNode.progressGeneration } catch { $wantGeneration = 0 } }
    }
    # mutator 는 클로저로 만듭니다 - 클로저가 아니면 저장 함수의 지역 변수가 같은 이름의 이 함수 변수를 가립니다(동적 스코프 - 실측). 클로저 안에서는
    # $script: 를 읽지 않고 위 지역 변수만 쓰며 함수를 부르지 않습니다(명세 ① 2.0 체크리스트 5·6)
    $mutator = {
      param($journal, $change)
      $cleanupChanged = $false
      $keptPending = @()
      foreach ($element in @($journal.pending)) {
        $elementGeneration = -1
        try { $elementGeneration = [int]$element.generation } catch { $elementGeneration = -1 }
        if ($knowGeneration -and ($elementGeneration -ne $wantGeneration)) { $cleanupChanged = $true; continue }
        $keptPending += $element
      }
      $pendingNonces = @($keptPending | ForEach-Object { [string]$_.nonce })
      $keptEntries = @()
      foreach ($entry in @($journal.entries)) {
        if ([string]$entry.section -ne $staleSection) { $cleanupChanged = $true; continue }
        $entryGeneration = -1
        try { $entryGeneration = [int]$entry.generation } catch { $entryGeneration = -1 }
        if ($knowGeneration -and ($entryGeneration -ne $wantGeneration)) { $cleanupChanged = $true; continue }
        $keptEntries += $entry
      }
      if ($keptEntries.Count -gt $staleLimit) {
        $appliedNow = @(@($journal.applied) | ForEach-Object { [string]$_ })
        $overflow = $keptEntries.Count - $staleLimit
        $cappedEntries = @()
        foreach ($entry in $keptEntries) {
          $entryNonce = [string]$entry.nonce
          # 재입장 항목은 done 이 될 때까지 다음 기동이 이어받을 후보입니다(Resolve-HandoffEnvForContext 의 next - applied 를 보지 않음). 시작 게이트 S0 는
          # 계상 전에 끝난 재입장을 진행에 반영하며 applied 만 남기고 launchState 는 그대로 두므로(dev:944), 첫 기동 전에 앱이 다시 켜지면 그 항목이 아래
          # 조건을 다 만족합니다 - 지우면 다음 시작이 이어받을 기록 없이 다음 판 던전 안에서 시작해 그 항목을 다시 돕니다(dev:906 · 단계 2.7~2.9 구현 검증)
          if (([string]$entry.stage -eq 'reentered') -and ([string]$entry.launchState -ne 'done')) { $cappedEntries += $entry; continue }
          if (($overflow -gt 0) -and ($appliedNow -contains $entryNonce) -and ([string]$entry.launchState -ne 'launched') -and ($pendingNonces -notcontains $entryNonce)) {
            $overflow--
            $cleanupChanged = $true
            continue
          }
          $cappedEntries += $entry
        }
        $keptEntries = $cappedEntries
      }
      $keptNonces = @($keptEntries | ForEach-Object { [string]$_.nonce })
      $keptApplied = @()
      foreach ($appliedNonce in @($journal.applied)) {
        if ($keptNonces -contains [string]$appliedNonce) { $keptApplied += $appliedNonce } else { $cleanupChanged = $true }
      }
      if (-not $cleanupChanged) { return }
      # 남길 항목·원소는 읽은 객체 그대로 담습니다 - 고정 필드로 다시 만들면 모르는 필드가 사라집니다(저장소 계약)
      $journal.entries = $keptEntries
      $journal.pending = $keptPending
      $journal.applied = $keptApplied
      $change.Changed = $true
    }.GetNewClosure()
    $cleanup = Update-AbyssJournal -Path $abyssJournalPath -Mutator $mutator
    # 잠금 아래 재판독이 직전본·임시본으로 복구했으면 저장소가 그 경고를 돌려줍니다 - 로그는 호출부 몫(저장소 계약)
    foreach ($cleanupWarning in @($cleanup.Warnings)) { Add-GuiLog ([string]$cleanupWarning) }
    $cleanupTag = [string]$cleanup.Tag
    if ($cleanupTag -ne 'changed' -and $cleanupTag -ne 'unchanged') {
      Add-GuiLog ('[경고] 지난 완료 기록 정리 실패({0}) - 기록을 그대로 두고 계속합니다' -f (Get-AbyssJournalTagText -Tag $cleanupTag))
    }
  } catch {
    Add-GuiLog ('[경고] 지난 완료 기록 정리 실패(예외: {0}) - 기록을 그대로 두고 계속합니다' -f $_.Exception.Message)
  }
}

# --- 버튼 이벤트 ---
function Invoke-StartAutomation {
  # [시작]의 실제 본문. 승인 게이트(아래 btnStart 핸들러)를 통과한 뒤에만 호출됩니다.
  # 함수로 분리한 이유: '새 자동화 시작 시 승인 검사' 스펙 - 클릭 시 비동기 조회를 먼저
  # 돌리고, 조회 완료 콜백(Complete-ApprovalCheck)이 승인 확인 후 이 함수를 호출합니다.
    # 생활 대분류 재검사 (리뷰 조건 D): 승인 조회가 비동기라 '전투에서 시작 → 조회 중
    # 생활로 전환 → 콜백이 여기 직접 호출'로 버튼 게이트가 우회될 수 있음 - 서두에서 차단
    if (Test-LifeStartBlocked) { return }
    if (Test-HuntingStartBlocked) { return }   # 조회 중 사냥터로 바꾸거나 '은동전 사용'을 끈 경우 (같은 이유)
    # 생활 대분류 시작: 전투 하위 라디오(던전/커스텀 체크 등)는 복귀 대비로 Checked 가
    # 보존돼 있어, 게이트 없이는 던전 안내·커스텀 시작 경로가 그대로 실행됩니다
    # (2026-08-06 00:06 실기 제보: 생활 시작인데 혼합 리스트 안내가 표시됨)
    $isLifeStart = ($script:mainCategory -eq 'life')
    # 기타(2026-08-15): 커스텀 미지원 - 보존된 커스텀 라디오 Checked 가 전투 커스텀 시작
    # 경로를 타지 않게 가드합니다 (생활과 같은 이유)
    $isEtcStart = ($script:mainCategory -eq 'etc')
    # 생활 커스텀 (2026-08-08): 채집일 때만. 가공은 아직 리스트 자체가 없습니다
    # ('$isLifeStart -and 채집'이 아니라 채집 라디오를 직접 봐야 - 가공 화면에서는 커스텀
    #  라디오가 비활성이지만 Checked 는 보존될 수 있음)
    $isLifeCustomStart = ($isLifeStart -and $rbCustomRepeat.Checked -and $rbLifeGather.Checked)
    $isCustomStart = ($isLifeCustomStart -or
      ($rbCustomRepeat.Checked -and -not $rbCatHunting.Checked -and -not $isLifeStart -and -not $isEtcStart))
    $script:customConfigSection = $(if ($isLifeCustomStart) { 'lifeCustomRepeat' }
      elseif ($rbCatAbyss.Checked) { 'abyssCustomRepeat' }
      elseif ($rbCatDeep.Checked) { 'deepCustomRepeat' } else { 'customRepeat' })
    # 생활은 완료 마커를 쓰지 않습니다 (사이클 완료 = 종료 코드 0 하나로 확정 - 던전처럼
    # '클리어 후 마무리 중 종료'라는 중간 상태가 없음). 존재하지 않을 전용 경로를 줘서
    # 마커 검사들이 항상 '없음'으로 통과하게 합니다
    # 섹션 → 마커 매핑은 한 곳(Get-CustomMarkerFileForSection)에만 둡니다. 여기와 진행
    # 초기화·랜덤 토글이 각자 분기하다 갈라진 것이 08-09 감사에서 나온 마커 오삭제입니다.
    $script:customMarkerFile = Get-CustomMarkerFileForSection -SectionName $script:customConfigSection
    if ($isLifeStart) {
      Add-GuiLog '[안내] 채집 자동화: 캐릭터가 필드에 있으면 어디서든 시작할 수 있습니다 (사이클마다 메뉴부터 다시 진행).'
      if ($isLifeCustomStart) {
        Add-GuiLog '[안내] 생활 커스텀 반복: 리스트 순서대로 항목을 실행하며, 한 항목의 지정 횟수를 모두 끝낸 뒤 다음 항목으로 넘어갑니다.'
      }
    }
    if ($isEtcStart) {
      Add-GuiLog "[안내] 고양이 상인: '고양이 상인 뽑기' 화면을 열어 둔 상태로 시작하세요. 카드 구매에 골드가 실제로 소모됩니다."
      Add-GuiLog '[안내] 목표 냥코인에 도달하면 스스로 멈춥니다.'
    }
    if ($rbCatDungeon.Checked -and -not $isLifeStart -and -not $isEtcStart) {
      if ($isCustomStart) {
        # 커스텀 반복 시작 안내 (한 번만 표시: 열어 둔 던전 하나 / 우연한 만남 강제)
        Add-GuiLog '[안내] 커스텀 반복: 시작 시 열어 둔 던전 하나에서 리스트 순서대로 동작합니다.'
        Add-GuiLog "[안내] '커스텀 반복'은 설정과 무관하게 '우연한 만남'으로 진행합니다."
      } else {
        # 시작 화면 요구사항 안내: 던전은 구역 선택 화면(또는 진입 옵션/결과 화면)에서 시작해야 합니다
        Add-GuiLog '[안내] 던전 자동화: 원하는 던전의 구역 선택 화면(또는 진입 옵션 화면)을 열어 두고 시작하세요. 은동전 옵션을 켰다면 실제로 은동전이 소모됩니다.'
      }
    }
    if ($rbCatAbyss.Checked -and $isCustomStart) {
      Add-GuiLog '[안내] 어비스 커스텀 반복: 리스트 순서대로 항목을 한 판씩 실행합니다.'
    }
    if ($rbCatDeep.Checked -and -not $isLifeStart -and -not $isEtcStart) {
      if ($isCustomStart) {
        Add-GuiLog '[안내] 심층 커스텀 반복: 시작 시 열어 둔 심층던전 하나에서 리스트 순서대로 동작합니다 (난이도는 어려움 고정).'
        Add-GuiLog "[안내] '커스텀 반복'은 설정과 무관하게 '우연한 만남'으로 진행합니다."
      } else {
        Add-GuiLog '[안내] 심층던전 자동화: 원하는 심층던전의 구역 선택 화면(또는 진입 옵션 화면)을 열어 두고 시작하세요. 마족공물 옵션을 켰다면 실제로 공물이 소모됩니다.'
        if ($rbDdWeeklyVeryHard.Checked) {
          Add-GuiLog "[안내] '매우 어려움'은 주간 던전입니다 - 이번 주 매우 어려움 심층던전의 화면을 열어 두면 그 구역을 자동 채택해 반복합니다 (구역 설정 무시)."
        }
      }
    }
    if (-not (Test-Path -LiteralPath $workerScript)) {
      [System.Windows.Forms.MessageBox]::Show('mabinogi_run_once.ps1 을 찾지 못했습니다.', '오류') | Out-Null
      return
    }
    if (-not (Save-SettingsFromUi)) { return }
    # ----- 커스텀 반복 시작 게이트: 빈 리스트 거부 / 이어가기 지문 검사 / 완주 취급 / 컨텍스트 초기화 -----
    $script:customActive = $isCustomStart
    if ($script:customActive) {
      $crCfg = Read-Config
      $crNode = $null
      if ($crCfg -and $crCfg.PSObject.Properties[$script:customConfigSection]) { $crNode = $crCfg.$script:customConfigSection }
      $crItems = @()
      if ($crNode -and $crNode.PSObject.Properties['items']) { $crItems = @($crNode.items) }
      if ($crItems.Count -eq 0) {
        # 빈 리스트는 시작하지 않고 로그로만 안내 (GUI 팝업 금지 규칙)
        Add-GuiLog '[안내] 커스텀 반복 리스트가 비어 있습니다 - [추가] 버튼으로 항목을 추가한 뒤 시작해 주세요.'
        $script:customActive = $false
        return
      }
      # 전환 규칙 게이트: 게임에서 불가능한 층 전환(2층→1층, 1-3 아닌 1층→2층)이 리스트에
      # 있으면 시작을 거부합니다 (워커 v4 전환 설계가 같은 층/1-3→2층만 처리 가능 - 실측 근거는
      # Get-CustomTransitionIssues 주석). Save-SettingsFromUi 직후라 config 값 = UI 값입니다.
      $crGateRepeat = 'infinite'; $crGateLaps = 1
      try { if ($crNode.PSObject.Properties['listRepeat']) { $crGateRepeat = [string]$crNode.listRepeat } } catch { }
      try { if ($crNode.PSObject.Properties['listRepeatCount']) { $crGateLaps = [int]$crNode.listRepeatCount } } catch { }
      $crGateIssues = @()
      if ($script:customConfigSection -eq 'customRepeat' -or $script:customConfigSection -eq 'deepCustomRepeat') {
        # 심층도 같은 1층/2층 구역 지도 구조라 던전과 동일한 층 전환 규칙을 적용합니다
        $crGateIssues = @(Get-CustomTransitionIssues -Items $crItems -ListRepeat $crGateRepeat -ListRepeatCount $crGateLaps)
      }
      # 어비스 방식·매칭 게이트: 파티 찾기·파티장 항목이 든 리스트는 전체가 같은 방식·매칭이어야 합니다(혼자하기·우연한 만남끼리는
      # 섞기 허용 - 2026-10-26 사용자 결정). 칸 편집은 막지 않으므로(2026-10-28 - 로그 경고 한 줄) 어긋난 리스트는 GUI 칸 편집과 config 직접
      # 편집으로 들어옵니다 - 시작을 거부하고 어떤 항목이 다른지 로그 줄과 팝업으로 알립니다 (커스텀 던전 게이트와 같은 방식 - 아래 팝업 주석).
      # 생활 미지원 스킬 게이트: [추가] 시점에서 이미 막지만 config 를 직접 편집하면 낚시가
      # 들어올 수 있습니다. 그 항목 차례에 반드시 멈추므로 시작 전에 거부합니다 (팝업 없이 로그만)
      if ($script:customConfigSection -eq 'lifeCustomRepeat') {
        $lcrGateBad = @()
        $lcrGateSeq = 0
        foreach ($lcrGateItem in @($crItems)) {
          $lcrGateSeq++
          if ($null -eq $lcrGateItem) { continue }
          if ($script:lifeSupportedSkillIds -notcontains [string]$lcrGateItem.skill) {
            $lcrGateBad += ('{0}번: {1}' -f $lcrGateSeq, (Get-LifeCustomItemLabel -Item $lcrGateItem))
          }
        }
        if ($lcrGateBad.Count -gt 0) {
          Add-GuiLog '[경고] 생활 커스텀 반복: 아직 지원하지 않는 채집 스킬이 리스트에 있어 시작할 수 없습니다 - 해당 항목을 삭제해 주세요.'
          foreach ($lcrGateLine in $lcrGateBad) { Add-GuiLog ('[경고] ' + $lcrGateLine) }
          $script:customActive = $false
          return
        }
      }
      if ($script:customConfigSection -eq 'abyssCustomRepeat') {
        $acrGateIssues = @(Get-AbyssMatchingIssues -Items $crItems)
        if ($acrGateIssues.Count -gt 0) {
          Add-GuiLog "[경고] 어비스 커스텀 반복: '파티 찾기'·'파티장' 항목이 있는 리스트는 전체가 같은 방식·매칭이어야 해서 시작할 수 없습니다 (혼자하기·우연한 만남끼리는 섞어도 됩니다)."
          # [혼자하기, 우연한 만남, 파티 찾기] 같은 리스트(칸 편집 · config 직접 편집으로 생김)는 머리 문구의 '섞어도 됩니다' 바로 아래에 우연한 만남
          # 항목이 위반으로 찍혀 헷갈릴 수 있어, 리스트를 고정으로 만든 항목 번호와 '첫 항목 기준' 임을 한 줄로 알립니다 (구현 명세 ⑤b6 C-11 · B-14 둘째 안)
          $acrGateFixedNumbers = @(Get-AbyssFixedItemNumbers -Items $crItems)
          Add-GuiLog ("[경고] 이 리스트에는 '파티 찾기'·'파티장' 항목({0}번)이 있어 모든 항목이 같은 방식·매칭이어야 합니다 (첫 항목 기준으로 다른 항목을 표시합니다)." -f ($acrGateFixedNumbers -join ', '))
          foreach ($acrGateIssue in $acrGateIssues) {
            Add-GuiLog ('[경고] {0}번({1} 매칭 ''{2}''): {3}' -f $acrGateIssue.Index, $acrGateIssue.Mode, $acrGateIssue.Matching, $acrGateIssue.Reason)
          }
          # 위반 항목은 첫 항목 기준이라, 위 항목을 첫 항목과 같은 방식·매칭으로 바꾸거나(칸 편집 - 막지 않음, 2026-10-28) 지우면 남는 항목이 모두
          # 첫 항목과 같아 늘 시작할 수 있습니다 (칸 하나로 전체를 바꾸는 길은 2026-10-27 에 없앰)
          Add-GuiLog '[안내] 위 항목의 방식·매칭 칸을 첫 항목과 같게 바꾸거나, 위 항목을 지운 뒤 다시 시작해 주세요.'
          # 팝업 안내 (2026-10-28 사용자 결정 '던전하고 동일하게'): 아래 커스텀 던전 게이트와 같은 시작 버튼 클릭 즉답 팝업 - 팝업 금지 규칙의
          # 명시적 예외 (실행 중엔 시작 버튼이 숨겨져 있어 무인 운용을 막지 않음. CLAUDE.md 참고). 위반이 많으면 앞 5건까지만 담고 나머지는 로그로 봅니다.
          # 위반 줄은 위 로그 위반 줄과 같은 꼴입니다 - 방식이 다른 위반의 이유에는 매칭이 없어, 괄호의 방식·매칭이 항목(예: 우연한 만남 · 파티 찾기)을 가릅니다.
          $acrGateLines = @($acrGateIssues | Select-Object -First 5 | ForEach-Object { '- {0}번({1} 매칭 ''{2}''): {3}' -f $_.Index, $_.Mode, $_.Matching, $_.Reason })
          $acrGateText = ("시작할 수 없습니다 - '파티 찾기'·'파티장' 항목({0}번)이 있는 리스트는 모든 항목이 같은 방식·매칭이어야 합니다.`n`n" -f ($acrGateFixedNumbers -join ', ')) +
            ($acrGateLines -join "`n")
          if ($acrGateIssues.Count -gt 5) { $acrGateText += "`n... 외 $($acrGateIssues.Count - 5)건 (로그 참고)" }
          $acrGateText += "`n`n첫 항목 기준으로 다른 항목을 표시했습니다.`n위 항목의 방식·매칭 칸을 첫 항목과 같게 바꾸거나, 위 항목을 지운 뒤 다시 시작해 주세요."
          [System.Windows.Forms.MessageBox]::Show($acrGateText, '커스텀 반복 - 시작 불가',
            [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
          $script:customActive = $false
          return
        }
      }
      if ($crGateIssues.Count -gt 0) {
        Add-GuiLog '[경고] 커스텀 반복: 게임에서 불가능한 층 전환이 리스트에 있어 시작할 수 없습니다 - 아래 항목의 순서를 조정해 주세요.'
        # 팝업 안내 (2026-07-20 사용자 확정): 시작 버튼 클릭 즉답 팝업 - 팝업 금지 규칙의
        # 명시적 예외 (실행 중엔 시작 버튼이 숨겨져 있어 무인 운용을 막지 않음. CLAUDE.md 참고).
        # 위반이 많으면 앞 5건까지만 팝업에 담고 나머지는 로그로 확인하게 합니다.
        $crGateLines = @()
        $crGateWrapSeen = $false
        foreach ($crGateIssue in $crGateIssues) {
          $crGateWrapTag = $(if ([bool]$crGateIssue.Wrap) { ' [바퀴 순환: 마지막 → 첫 항목]' } else { '' })
          Add-GuiLog ('[경고] {0} → {1}{2}: {3}' -f $crGateIssue.From, $crGateIssue.To, $crGateWrapTag, $crGateIssue.Reason)
          if ([bool]$crGateIssue.Wrap) {
            $crGateWrapSeen = $true
            Add-GuiLog "[경고] 층이 섞인 혼합 리스트는 1바퀴 전용입니다 - 리스트 반복을 '횟수 1바퀴'로 바꿔 주세요."
          }
          if ($crGateLines.Count -lt 5) {
            $crGateLines += ('- {0} → {1}{2}' -f $crGateIssue.From, $crGateIssue.To, $crGateWrapTag)
            $crGateLines += ('  {0}' -f [string]$crGateIssue.Reason)
          }
        }
        $crGateText = "시작할 수 없습니다 - 게임에서 불가능한 층 전환이 리스트에 있습니다.`n`n" +
          ($crGateLines -join "`n")
        if ($crGateIssues.Count -gt 5) { $crGateText += "`n... 외 $($crGateIssues.Count - 5)건 (로그 참고)" }
        if ($crGateWrapSeen) {
          $crGateText += "`n`n층이 섞인 혼합 리스트는 1바퀴 전용입니다.`n리스트 반복을 '횟수 1바퀴'로 바꿔 주세요."
        } else {
          $crGateText += "`n`n항목의 순서를 조정한 뒤 다시 시작해 주세요."
        }
        [System.Windows.Forms.MessageBox]::Show($crGateText, '커스텀 반복 - 시작 불가',
          [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        $script:customActive = $false
        return
      }
      $crProgress = $null
      if ($crNode.PSObject.Properties['progress'] -and $crNode.progress) { $crProgress = $crNode.progress }
      # 시작 게이트 S0(어비스 커스텀 - 구현 명세 ① 2.9): 앞 세션이 남긴 완료 기록(대기열·계상 전 재입장)을 진행에 먼저 반영합니다. 진행이 바뀌었을 수
      # 있으면 아래 지문 검사·완주 판정(S1)이 바뀐 진행으로 판정하도록 다시 읽습니다 - 마지막 판의 완주 기록이 남아 있어도 추가 회차 없이 완주(dev:945)
      $startAdvance = Invoke-AbyssStartJournalAdvance
      if (-not $startAdvance.Ok) {
        $script:customActive = $false
        return
      }
      if ($startAdvance.ConfigChanged) {
        $crCfg = Read-Config
        $crNode = $null
        if ($crCfg -and $crCfg.PSObject.Properties[$script:customConfigSection]) { $crNode = $crCfg.$script:customConfigSection }
        if (-not $crNode) {
          # 방금 읽은 설정을 다시 못 읽는 일시 실패(2026-08-10 8차 점검이 본 설정 파일 공유 위반) - 바뀐 진행을 모른 채 지문·완주 검사를 건너뛰지 않게 멈춥니다
          Add-GuiLog '[오류] 설정 파일을 다시 읽지 못해 시작하지 않습니다 - 잠시 뒤 다시 시작해 주세요'
          $script:customActive = $false
          return
        }
        $crProgress = $null
        if ($crNode.PSObject.Properties['progress'] -and $crNode.progress) { $crProgress = $crNode.progress }
      }
      if ($crProgress) {
        # 이어가기 안전장치: 리스트가 하나라도 바뀌었으면(지문 불일치) 무조건 처음부터 (요청사항 확정)
        $savedFingerprint = ''
        try { $savedFingerprint = [string]$crProgress.fingerprint } catch { }
        if ($savedFingerprint -ne (Get-CustomFingerprint -Items $crItems)) {
          if (-not (Reset-CustomProgress -LogMessage '[안내] 커스텀 반복: 리스트 변경 - 처음부터 시작합니다.')) {
            Add-GuiLog '[오류] 변경된 리스트의 진행 기록을 초기화하지 못해 시작하지 않습니다.'
            $script:customActive = $false
            return
          }
          $crProgress = $null
        }
      }
      if ($crProgress) {
        # 무한으로 돌다 N바퀴로 줄인 경우 등: 저장된 lap 이 이미 목표를 넘었으면 완주 취급 후 새 1바퀴
        $crListRepeat = 'infinite'; $crLapTarget = 1; $crLapNow = 1; $crIndexNow = 0
        try { if ($crNode.PSObject.Properties['listRepeat']) { $crListRepeat = [string]$crNode.listRepeat } } catch { }
        try { if ($crNode.PSObject.Properties['listRepeatCount']) { $crLapTarget = [int]$crNode.listRepeatCount } } catch { }
        try { $crLapNow = [int]$crProgress.lap } catch { }
        try { $crIndexNow = [int]$crProgress.index } catch { }
        if (Test-CustomLapComplete -ListRepeat $crListRepeat -ListRepeatCount $crLapTarget -Lap $crLapNow) {
          if (-not (Reset-CustomProgress -LogMessage '[안내] 커스텀 반복: 저장된 진행이 지정 바퀴를 이미 완주한 상태 - 새 1바퀴부터 시작합니다.')) {
            Add-GuiLog '[오류] 완주된 진행 기록을 초기화하지 못해 시작하지 않습니다.'
            $script:customActive = $false
            return
          }
        } else {
          # 생활은 '항목 x 횟수'를 펼친 개수가 총 칸 수라 표기도 그 기준이어야 합니다
          $crResumeTotal = $(if ($script:customConfigSection -eq 'lifeCustomRepeat') {
              @(Expand-LifeCustomItems -Items $crItems).Count } else { $crItems.Count })
          Add-GuiLog "[안내] 커스텀 반복: 저장된 진행을 이어갑니다 - $(Get-CustomPositionText -Lap $crLapNow -Index $crIndexNow -Total $crResumeTotal)부터 시작합니다."
        }
      }
      # 랜덤 진행: 이번 바퀴 순열을 시작 전에 확보합니다 (아래 마커 복구 검사의 resumeContext 가
      # 확정된 순열로 항목을 해석해야 하므로 반드시 이 지점 - 리뷰 삽입 지점 합의)
      if (-not (Confirm-CustomShuffleReady)) {
        Add-GuiLog '[오류] 랜덤 진행 순서를 준비하지 못해 시작하지 않습니다.'
        $script:customActive = $false
        return
      }
      $script:customErrorStreak = 0
      $script:customPrevItem = ''
      $script:customRestart = $false
      $script:customRecoveryPending = $false
      # 재입장 재개 수동 1회 예약은 이 아래 시작 게이트(S3)만 정합니다 - 앞 실행의 예약이 남지 않게 여기서 비웁니다(명세 ① 2.5 ③)
      $script:customResumePending = $false
      $script:customResumeNonce = ''
    }
    $cleanup = Stop-ExistingAutomation
    if ($cleanup.Killed -gt 0) {
      Add-GuiLog "기존 자동화 프로세스 $($cleanup.Killed)개를 종료했습니다."
      # 강제 종료된 워커가 키/마우스 '누름-뗌' 사이였을 수 있으므로 입력 상태를 정리합니다
      Release-StuckInput
    }
    if ($cleanup.Failed -gt 0) { Add-GuiLog "[경고] 기존 자동화 프로세스 $($cleanup.Failed)개를 종료하지 못했습니다 - 새 회차가 '중복 실행'으로 멈추면 작업 관리자에서 powershell.exe(또는 꿀비노기)를 직접 종료해 주세요." }
    # 진행 기록을 초기화할 때 무효화하지 **못한** 마커가 있으면 여기서 반드시 소비합니다.
    # 실패를 메모리 플래그로만 들고 있으면 프로그램을 껐다 켜는 순간 사라지고, 그 사이 파일
    # 잠금이 풀리면 옛 마커가 멀쩡한 유효 마커로 되살아납니다. 특히 옛 진행이 1바퀴 0번이면
    # 초기화된 위치와 소유자가 **정확히 일치**해 잘못된 마무리 복구가 그대로 발동합니다
    # (2026-08-09 리뷰 적발). 그래서 실패 사실은 디스크(.stale)에 남기고 여기서 재시도합니다.
    $markerStaleBlocked = $false
    if ($script:customActive -and (Test-CustomMarkerStale -Path $customMarkerFile)) {
      if (Clear-CustomMarkerFile -Path $customMarkerFile) {
        Add-GuiLog '[안내] 지우지 못했던 이전 완료 기록을 정리했습니다 (진행은 초기화된 위치부터 시작합니다).'
      } else {
        $markerStaleBlocked = $true
        Add-GuiLog '[경고] 이전 완료 기록 파일이 잠겨 있어 이번 시작에서는 무시합니다 - 완료 계상은 정상 종료 코드로만 이뤄집니다.'
      }
    }
    # 시작 게이트 S3(명세 ① 2.9) - 복구·재개를 예약하면 마커 게이트를 건너뜀
    $startJournal = Get-AbyssStartJournalAction
    if (-not (Invoke-AbyssStartJournalAction -Plan $startJournal)) { $script:customActive = $false; return }
    if ($startJournal.Action -eq 'none') {
      if ($script:customActive -and -not $markerStaleBlocked -and (Test-Path -LiteralPath $customMarkerFile)) {
        # GUI/워커가 클리어 뒤 마무리 중 종료됐어도 구조화 마커의 소유자가 현재 progress 와
        # 정확히 같으면 그 항목을 다시 입장하지 않고 마무리 복구부터 이어갑니다.
        # ★ '컨텍스트를 못 읽음'은 **'마커가 틀렸다'가 아니라 '판단 불가'** 입니다.
        #   Get-CustomCurrentContext 는 부를 때마다 Read-Config 로 디스크를 다시 읽습니다.
        #   그 읽기가 한 번 실패하면 $null 인데, 여기서 $null 을 '불일치'로 처리하면 아래
        #   else 가 **정당한 완료 마커를 디스크에서 지웁니다.** 그러면 이미 클리어가 확정된 판의
        #   마무리 복구가 영영 불가능해져 그 항목을 처음부터 다시 돌립니다 = 재화 이중 소모.
        #   종료 코드 경로(2026-08-09 7차)는 계상만 건너뛰고 마커는 보존하는데, 이쪽은
        #   **되돌릴 수 없어 더 파괴적**입니다 (2026-08-10 8차 점검 - 7차가 만든 계약 비대칭).
        #   → 먼저 짧게 재시도하고(일시 공유 위반이 대부분), 그래도 못 읽으면 **아무것도 지우지
        #     않고 시작 자체를 멈춥니다.** 여기서 그냥 진행하면 바로 뒤 Start-NextCycle 의
        #     마커 정리가 같은 파일을 지워 버리므로 '보존 후 무시'는 성립하지 않습니다.
        # 바깥 if: 위 S3 가 어비스 완료 기록으로 마무리 복구·재개를 예약했으면 이 마커 대조를 건너뜁니다(구현 명세 ① 2.9 - 이 조건식 원문은 그대로).
        $resumeContext = Get-CustomCurrentContext
        for ($ctxTry = 1; $ctxTry -le 3 -and -not $resumeContext; $ctxTry++) {
          Start-Sleep -Milliseconds 200
          $resumeContext = Get-CustomCurrentContext
        }
        $markerOwner = Read-CustomMarkerOwner
        if ($markerOwner -and -not $resumeContext) {
          Add-GuiLog '[오류] 설정 파일을 읽지 못해 이전 완료 기록의 주인을 확인할 수 없습니다 - 완료 기록을 지우지 않고 시작을 멈춥니다. 잠시 뒤 다시 시작해 주세요 (계속 반복되면 config.json 을 확인해 주세요).'
          $script:customActive = $false
          return
        }
        if (Test-CustomMarkerOwnerMatchesContext -Owner $markerOwner -Context $resumeContext) {
          # 예약 문장은 S3 의 '마커 등가' 복구와 같은 함수 하나(명세 ① 2.9 - 복구 시작 안내 개수 그대로)
          Set-CustomRecoveryReservation -Context $resumeContext
        } else {
          # 구버전 타임스탬프/부분 파일/다른 리스트·위치의 마커는 오계상 방지를 위해 폐기합니다.
          # 스키마 11 부터는 version 2 이하 마커(읽기 $null)와 진행 세대가 다른 마커(진행 초기화 전에 남은 것)도 여기로 옵니다.
          # 무효화는 단일 계약을 거칩니다 - 맨 Remove-Item 은 실패 시 묘비를 남기지 않아
          # 그 시점의 실패가 디스크에 기록되지 않습니다 (2026-08-09 재점검).
          if (Clear-CustomMarkerFile -Path $customMarkerFile) {
            Add-GuiLog '[안내] 현재 진행 위치와 맞지 않는 이전 완료 마커를 정리했습니다.'
          } else {
            Add-GuiLog '[경고] 현재 진행 위치와 맞지 않는 완료 마커를 삭제하지 못했습니다 - 이번 회차는 마커를 무시합니다.'
            $script:customMarkerIgnore = $true
          }
        }
      }
    }
    # 지난 세션의 안전 중지 신호가 남아 있으면 제거 (남아 있으면 첫 회차가 조기 종료됨)
    Remove-Item -LiteralPath $safeStopFlag -Force -ErrorAction SilentlyContinue
    $btnSafeStop.Text = ("안전 중지(F9)" + [Environment]::NewLine + "(회차 완료 후)")
    # RDP 자동 전환은 config 의 rdp.autoConsoleRedirect 값을 따릅니다 (false = 예약 작업 제거)
    $rdpEnable = $true
    $cfgNow = Read-Config
    if ($cfgNow -and $cfgNow.PSObject.Properties['rdp'] -and $cfgNow.rdp.PSObject.Properties['autoConsoleRedirect']) {
      $rdpEnable = ConvertTo-StrictBoolean $cfgNow.rdp.autoConsoleRedirect $true
    }
    $rdpResult = Sync-RdpRedirectTask -Enable $rdpEnable
    if ($rdpResult -eq 'installed') { Add-GuiLog 'RDP 자동 전환이 설치됐습니다. RDP 창을 닫아도 계속 돕니다.' }
    elseif ($rdpResult -eq 'removed') { Add-GuiLog 'RDP 자동 전환 예약 작업을 제거했습니다 (config 의 rdp.autoConsoleRedirect = false). RDP 창을 닫으면 캡처가 멈출 수 있습니다.' }
    elseif ($rdpResult -like 'error*') { Add-GuiLog "RDP 자동 전환 설정 실패: $rdpResult" }

    $script:completedCycles = 0
    $script:stopRequested = $false
    $script:preparedStreak = 0
    $script:targetTime = $null
    # 이 뒤에 처음 띄우는 워커가 [시작]으로 띄운 첫 판입니다 (앞 판을 이어받는 재개여도). 첫 판에서만 게임 창을 바로 앞으로 올립니다 - 사용자가 방금 스스로 시작했기 때문입니다
    $script:firstLaunchPending = $true
    # 시작 버튼마다 새 실행 id (설계 v10 6.1 env 목록 - 비커스텀 어비스 완료 기록의 owner). 워커가 HONEYNOGI_RUN_ID 로 받아 기록하고,
    # 앞 실행의 비커스텀 기록은 id 가 달라 이어받지 않습니다. 정지에서 지우지 않습니다 - 이 자리가 늘 덮어씁니다(명세 5절 C12)
    $script:runId = [guid]::NewGuid().ToString('D')
    $env:HONEYNOGI_RUN_ID = $script:runId
    # 기동 종류·마무리 실행 보류·비커스텀 어비스 재입장 오류 연속은 실행마다 처음부터 (명세 ① 2.5 ③)
    $script:lastLaunchKind = 'none'
    $script:lastLaunchNonce = ''
    $script:finishOnlyHold = $null
    $script:abyssErrorStreak = 0
    if ($rbCount.Checked) { $script:targetCycles = [int]$numCount.Value } else { $script:targetCycles = 0 }
    if ($rbTime.Checked) {
      # 목표 시각 계산: 오늘 그 시각, 이미 지났으면 내일 그 시각.
      # DateTimePicker 는 화면에 HH:mm 만 보여도 생성 시점의 초가 값에 숨어 남습니다 -
      # UI 약속은 분 단위이므로 초를 잘라 정규화합니다 (2026-08-11 교차 리뷰. 안 자르면
      # 워커에 넘기는 문자열(yyyy-MM-dd HH:mm)과 GUI 내부 비교 시각이 최대 59초 어긋남)
      $untilTod = $dtpUntil.Value.TimeOfDay
      $candidate = (Get-Date).Date.AddHours($untilTod.Hours).AddMinutes($untilTod.Minutes)
      if ($candidate -le (Get-Date)) { $candidate = $candidate.AddDays(1) }
      $script:targetTime = $candidate
      # 시작 거부는 기타에만 남습니다 (기타는 해당 없음 - 기존 그대로, 거부 문구 출력도 글자 그대로). 전투·생활은 지정 시각이 미래면
      # 시작합니다 (위 계산이 목표를 늘 '계산 시각보다 뒤'로 잡음 - 시간 지정 '그 판까지' 설계 2.4 · 생활 확장 설계 v3 2.2).
      # 전투·생활이 이 게이트를 아예 타지 않는 이유: 지정 시각 정각 직전에 [시작]하면 두 번의 Get-Date 사이에 분이 바뀌어
      # '지금 < 목표' 가 거짓이 될 수 있는데, 그때 옛 거부 문구가 다시 찍히지 않게 하려는 것입니다
      # (그 경우 첫 워커는 지정 시각 정각에 시작해 그 판·사이클을 마치고 멈춥니다 - 넘침 한 회차)
      if (($script:mainCategory -eq 'etc') -and (-not (Test-TimeAllowsNextCycle))) {
        Add-GuiLog "[안내] 지정 시간($($script:targetTime.ToString('HH:mm')))까지 남은 시간이 클리어 대기($(Get-CycleWaitSecondsForEstimate)초)보다 짧아 시작할 수 없습니다."
        $script:targetTime = $null
        return
      }
      # 시작 로그 1줄 - 대분류별 문구 (전투 '판' / 생활 '사이클' / 기타 기존 문구 - Get-TimeStartNotice)
      Add-GuiLog (Get-TimeStartNotice -TargetTime $script:targetTime -MainCategory $script:mainCategory)
    }
    # 커스텀 반복은 상단 횟수/시간과 택일 관계 - 라디오가 비활성이라 실질 방어용 강제 해제
    if ($script:customActive) { $script:targetCycles = 0; $script:targetTime = $null }
    # 파티원(⑥e) 시작 안내 1줄 (사용자 결정 09-30 D4). 문구는 D1 에 맞춥니다 - 입장 요청마다(클리어 뒤 포함)
    # '준비 완료'를 누르고 이어 가며, 정지 사유에서만 '나가기'로 필드에 나온 뒤 멈춥니다. 팝업이 아니라 로그라
    # 무인 운용과 무관합니다 (규칙 6). 이 자리(반복 설정 뒤)인 이유: 판정이 이번 실행의 customActive(위에서 확정)를
    # 보기 때문입니다. (시간 지정 시작 게이트는 이제 기타만 막으므로 전투 전용인 이 안내와 겹치지 않습니다 -
    # 시간 지정 '그 판까지' 설계 2.4 · 생활 확장 설계 v3 2.2)
    # 대기 한도 N초 = 워커의 클리어 대기 설정(timeoutsSeconds.dungeonClear) - 이 함수 앞부분의 Save-SettingsFromUi 가 이 값을 저장했습니다.
    if (Test-AbyssMemberRunActive) { Add-GuiLog "[안내] 파티원: 파티장의 입장 요청마다 '준비 완료'를 누르고 따라 들어갑니다(클리어 뒤 다음 요청도 같음). 마지막 회차·안전 중지·지정 시간·대기 한도(클리어 대기 $([int]$numClearWait.Value)초) 초과 때는 '나가기'로 필드에 나온 뒤 멈춥니다 - 파티장 PC 도 함께 정지해 주세요" }
    # 실행 중에는 화면 꺼짐/절전을 막습니다 (감지가 화면 렌더링에 의존)
    [Win32.PowerState]::SetThreadExecutionState($script:esKeepAwake) | Out-Null
    Set-UiRunning $true
    # 첫 기동 - 시작 게이트 S3 가 재입장 재개(수동 1회)를 예약했으면 그 항목을 잇는 재개 기동(마커는 정리하지 않고 넘김)으로 띄우고 예약을 비웁니다
    # (구현 명세 ① 2.9 · 5절 B10 - 예약은 이 기동 하나에만. 스위치를 끈 빌드에서는 S3 가 시작을 거부해 예약이 생기지 않습니다)
    if ($script:customResumePending) {
      Start-NextCycle -PreserveMarker -ResumeNonce $script:customResumeNonce
      $script:customResumePending = $false
      $script:customResumeNonce = ''
    } else {
      Start-NextCycle
    }
}

$btnStart.Add_Click({
    # 생활 대분류 지원 범위 게이트 (가공/미지원 스킬 차단. F9 도 PerformClick 경유라 함께 검사)
    if (Test-LifeStartBlocked) { return }
    if (Test-HuntingStartBlocked) { return }   # 사냥터는 '은동전 사용'을 켜야 시작 (F9 포함)
    # 창 크기 변경 진행 중 시작 금지 (2026-08-13 교차 리뷰): 비동기 리사이즈 헬퍼의
    # MoveWindow 가 워커 시작 직후 좌표 계산을 흔들 수 있음. pending 은 결과 타이머가
    # 결과 확인/타임아웃(최대 4초)에 반드시 해제하므로 잠깐만 막힙니다.
    if ($script:resizePending) {
      Add-GuiLog '[안내] 창 크기 변경이 끝난 뒤 시작해 주세요 (몇 초 안에 완료됩니다)'
      return
    }
    # 사용 승인 게이트 (새 자동화 시작 시 검사 - 스펙): 미승인 상태는 즉시 거부하고,
    # 승인 상태여도 명단을 한 번 더 비동기 조회한 뒤 시작합니다.
  # 상한은 GUI 쪽 $approvalFetchTimeoutSeconds(25초)입니다 - 러닝스페이스 안의 -TimeoutSec 10 은
  # 응답 헤더까지만 덮으므로 그것만으로는 시작 버튼이 영영 안 풀릴 수 있었습니다(8차 점검).
  # ('최대 10초'라고 적혀 있던 옛 문구를 11차에서 실제 상한으로 정정)
    # 조회 실패 시에는 7일 유예 캐시가 판정을 대신합니다 (무인 운용 보호).
    if (-not (Test-ApprovalAllowsStart)) {
      Add-GuiLog '[안내] 사용 승인이 확인되지 않아 시작할 수 없습니다 - 화면의 기기 코드를 개발자에게 보내 승인을 받아 주세요.'
      Update-ApprovalUi
      return
    }
    $btnStart.Enabled = $false
    Set-StartButtonPending -Pending $true
    $lblStatus.Text = '사용 승인 확인 중…'
    Start-ApprovalCheck -ForStart
  })

$btnSafeStop.Add_Click({
    # 토글 동작: 이미 예약된 상태에서 다시 누르면 예약을 취소하고 반복을 계속합니다.
    if ($script:stopRequested) {
      $script:stopRequested = $false
      Remove-Item -LiteralPath $safeStopFlag -Force -ErrorAction SilentlyContinue
      $btnSafeStop.Text = ("안전 중지(F9)" + [Environment]::NewLine + "(회차 완료 후)")
      if ($script:customActive) {
        # 커스텀 반복은 회차 번호 대신 진행 위치로 표기합니다
        $positionNow = ''
        try {
          $contextNow = Get-CustomCurrentContext
          if ($contextNow) { $positionNow = $contextNow.Position }
        } catch { }
        $lblStatus.Text = "커스텀: $positionNow 실행 중 (안전 중지 취소됨)"
      } else {
        # 시간 지정 꼬리는 회차 시작 상태줄과 같은 함수로 만듭니다 (대분류별 문구 - 설계 2.7)
        $statusSuffix = Get-TimeStatusSuffix -TargetTime $script:targetTime -MainCategory $script:mainCategory
        $lblStatus.Text = "$($script:completedCycles + 1)회차 실행 중...$statusSuffix (안전 중지 취소됨)"
      }
      $lblStatus.ForeColor = [System.Drawing.Color]::ForestGreen
      # 마무리 실행 중이면 취소해도 그 판을 마치고 멈춥니다 - 마무리 실행은 띄울 때 정지가 정해졌고 워커의 마지막 판 신호도 그대로입니다
      # (명세 5절 B12 · 설계 v11 R1 9절 미결 3 (가)). 그때는 '반복을 계속합니다' 대신 그 사실을 알립니다
      if ($script:lastLaunchKind -eq 'finish-only') { Add-GuiLog '안전 중지 취소: 마무리 중인 판은 끝까지 하고 멈춥니다 (취소는 다음 시작부터)' }
      else { Add-GuiLog '안전 중지 취소: 반복을 계속합니다.' }
      return
    }
    $script:stopRequested = $true
    # 워커에게 신호 파일을 남깁니다: 던전에서 나와 밖(HUD)이 확인되면 어비스 선택 화면까지
    # 복귀하지 않고 그 시점에서 회차를 마칩니다.
    try {
      Set-Content -LiteralPath $safeStopFlag -Value 'stop' -Encoding ASCII
    } catch {
      # 신호 파일 생성 실패: 워커의 조기 종료 지점은 동작하지 않지만, GUI의 stopRequested 로
      # 이번 회차가 끝나는 시점에는 멈추므로 그 사실을 정확히 알립니다.
      Add-GuiLog "[경고] 안전 중지 신호 파일을 만들지 못했습니다($($_.Exception.Message)) - 진행 중인 회차가 완전히 끝나는 시점에 멈춥니다."
    }
    $btnSafeStop.Text = '안전 중지 취소(F9)'
    # 문구는 대분류마다 다릅니다 (2026-08-08 사용자 지적: 생활인데 '던전에서 나오면'이라고 안내).
    # 전투는 워커가 결과 화면에서 '나가기'를 눌러 밖이 확인되는 시점에 회차를 마치지만,
    # 생활은 **진행 중인 채집을 끝까지 마친 뒤** GUI 가 다음 사이클을 시작하지 않는 방식으로
    # 멈춥니다(채집을 중간에 버리면 퀘스트만 날아감). 단 그 채집이 도중에 끊기면 워커가 이 신호를
    # 보고 다시 캐지 않고 코드 4 로 멈춥니다 (2026-12-25).
    if ($script:mainCategory -eq 'life') {
      $lblStatus.Text = '안전 중지 예약됨 - 이번 채집을 마치면 멈춥니다 (다시 누르면 취소)'
      Add-GuiLog '안전 중지 예약: 진행 중인 채집을 끝까지 마친 뒤 다음 사이클을 시작하지 않습니다 (채집이 끝날 때까지 몇 분 걸릴 수 있습니다). 버튼을 다시 누르면 취소.'
    } elseif ($script:mainCategory -eq 'etc') {
      # 냥코인 뽑기는 판(가격표 소진) 단위가 안전 경계 - 워커가 다시 뽑기 클릭 직전에 신호를
      # 소비하고 정지합니다 (2026-08-15 실기 결함 수정: 배선 부재 + '던전에서 나오는 대로' 오안내)
      $lblStatus.Text = '안전 중지 예약됨 - 이번 판을 마치면 멈춥니다 (다시 누르면 취소)'
      Add-GuiLog '안전 중지 예약: 지금 판의 남은 카드를 모두 구매한 뒤 다시 뽑기 전에 멈춥니다. (버튼을 다시 누르면 취소)'
    } else {
      $lblStatus.Text = '안전 중지 예약됨 - 던전에서 나오는 대로 멈춥니다 (다시 누르면 취소)'
      Add-GuiLog '안전 중지 예약: 던전에서 나와 밖이 확인되면 멈춥니다. (버튼을 다시 누르면 취소)'
    }
    $lblStatus.ForeColor = [System.Drawing.Color]::DarkOrange
  })

$btnKill.Add_Click({ Stop-AllRun '즉시 중지' })

$btnSave.Add_Click({
    if (Save-SettingsFromUi) {
      # RDP 자동 전환은 config 의 rdp.autoConsoleRedirect 값을 따릅니다 (false = 예약 작업 제거)
      $rdpEnable = $true
      $cfgNow = Read-Config
      if ($cfgNow -and $cfgNow.PSObject.Properties['rdp'] -and $cfgNow.rdp.PSObject.Properties['autoConsoleRedirect']) {
        $rdpEnable = ConvertTo-StrictBoolean $cfgNow.rdp.autoConsoleRedirect $true
      }
      $rdpResult = Sync-RdpRedirectTask -Enable $rdpEnable
      $lblSaveInfo.Text = "저장됨 ($(Get-Date -Format 'HH:mm:ss'))"
      Add-GuiLog '설정이 저장됐습니다. 다음 회차부터 적용됩니다.'
      if ($rdpResult -eq 'installed') { Add-GuiLog 'RDP 자동 전환이 설치됐습니다.' }
      elseif ($rdpResult -eq 'removed') { Add-GuiLog 'RDP 자동 전환 예약 작업을 제거했습니다 (config 의 rdp.autoConsoleRedirect = false).' }
    }
  })

$btnOpenLog.Add_Click({
    if (Test-Path -LiteralPath $honeyLogDir) { Start-Process explorer.exe $honeyLogDir }
  })

$btnRecommendedWindow.Add_Click({
    # 즉시 적용 대신 크기 선택 메뉴를 버튼 바로 아래에 엽니다 (2026-08-13 시안 확정).
    # 실행 중에는 메뉴 자체를 열지 않습니다 (항목 클릭 쪽에도 같은 가드 - 이중 방어)
    if (Test-ResizeBlockedByRunning) { return }
    $menuRecommendedWindow.Show($btnRecommendedWindow, (New-Object System.Drawing.Point(0, $btnRecommendedWindow.Height)))
  })

$form.Add_FormClosing({
    param($formSender, $closeArgs)
    if ($script:running) {
      # 종료 확인 팝업은 사용자가 직접 닫을 때만 (2026-08-01 전수 점검: Windows 종료/로그오프
      # 등 비사용자 종료에도 팝업이 떠 시스템 종료를 막을 수 있었음 - 그 경우 확인 없이 정리)
      if ($closeArgs.CloseReason -eq [System.Windows.Forms.CloseReason]::UserClosing) {
        $answer = [System.Windows.Forms.MessageBox]::Show(
          '자동화가 실행 중입니다. 종료하면 현재 회차도 함께 중단됩니다. 종료할까요?',
          '종료 확인', [System.Windows.Forms.MessageBoxButtons]::YesNo)
        if ($answer -eq [System.Windows.Forms.DialogResult]::No) {
          $closeArgs.Cancel = $true
          return
        }
      }
      $closingWorker = $script:worker
      if ($closingWorker) {
        # Stop-AllRun 과 같은 방어 (2026-08-01 3차 리뷰: 무기한 WaitForExit() 는 종료 신호가
        # 안 오면 폼 종료 전체가 멈추고 재시도에도 못 감 - 타임아웃 대기 + 확인된 경우에만
        # workerWasKilled. 리뷰 조건)
        $closingWorkerWasKilled = $false
        $closingKillFailed = $false
        try {
          if (-not $closingWorker.HasExited) {
            $closingWorker.Kill()
            if ($closingWorker.WaitForExit(10000)) { $closingWorkerWasKilled = $true } else { $closingKillFailed = $true }
          }
        } catch { $closingKillFailed = $true }
        if ($closingKillFailed) {
          try {
            if (-not $closingWorker.HasExited) {
              $closingWorker.Kill()
              if ($closingWorker.WaitForExit(3000)) { $closingWorkerWasKilled = $true }
            } else { $closingWorkerWasKilled = $true }
          } catch { }
          $closingWorkerAlive = $false
          try { $closingWorkerAlive = (-not $closingWorker.HasExited) } catch { }
          if ($closingWorkerAlive -and $closeArgs.CloseReason -eq [System.Windows.Forms.CloseReason]::UserClosing) {
            # 사용자가 직접 닫는 문맥의 즉답 안내 (무인 운용 아님 - 팝업 예외 범주.
            # Windows 종료/로그오프 등 비사용자 종료에서는 모달로 시스템 종료를 막지 않음)
            [System.Windows.Forms.MessageBox]::Show(
              '자동화 프로세스를 종료하지 못했습니다. 게임 조작이 계속되면 작업 관리자에서 powershell 프로세스를 직접 종료해 주세요.',
              '꿀비노기', [System.Windows.Forms.MessageBoxButtons]::OK,
              [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
          }
        }
        try { $closingWorker.Dispose() } catch { }
        $script:worker = $null
        if ($closingWorkerWasKilled) { Release-StuckInput }
      }
      # 종료 전에 안전 중지 신호 파일을 정리합니다. 남겨 두면 컨트롤러 등 다른 실행 경로의
      # 다음 워커가 시작하자마자 조기 종료를 반복할 수 있습니다.
      Remove-Item -LiteralPath $safeStopFlag -Force -ErrorAction SilentlyContinue
    }
  })

function Update-EtcNyanCardStyle {
  # 냥코인 카드의 선택 모양 (생활 스킬 카드와 동일 - 테마 일괄 적용이 일반 버튼 모양으로 덮으므로 표시 시점마다 다시 칠함).
  # 패널 갱신(기타가 보일 때)과 화면 색 전환(바꾸기 전 의미가 'Selected' 일 때만 - Restore-ThemeState)이 같은 모양을 쓰도록 한 곳에 둡니다
  # (2026-11-12 다크 모드 - 색은 팔레트 값이라 지금 테마의 고른 카드 색이 됩니다)
  $btnEtcNyanCard.FlatStyle = 'Flat'
  $btnEtcNyanCard.BackColor = $script:lifeCardSelectedBack
  $btnEtcNyanCard.Font = $script:lifeCardFontBold
  $btnEtcNyanCard.FlatAppearance.BorderColor = $script:themeHoney
  $btnEtcNyanCard.FlatAppearance.BorderSize = 2
}

# ----- 카테고리 전환: 상세 설정 패널 교체 + 그룹 높이/아래 요소 위치 재계산 -----
$updateCategoryPanels = {
  # 대분류(전투/생활) 게이트 (v2.0.0): 생활에서는 전투 카테고리 플래그를 전부 끕니다.
  # 전투 라디오의 Checked 는 건드리지 않아 전투 복귀 시 상태가 그대로 보존됩니다 (리뷰 조건 B).
  $isLife = ($script:mainCategory -eq 'life')
  $isEtc = ($script:mainCategory -eq 'etc')   # 2026-08-15 신설 - 고양이 상인
  $isBattle = (-not $isLife) -and (-not $isEtc)
  $isLifeGather = $isLife -and $rbLifeGather.Checked
  $isLifeProcess = $isLife -and (-not $rbLifeGather.Checked)
  $isDungeon = $isBattle -and $rbCatDungeon.Checked
  $isDeep = $isBattle -and $rbCatDeep.Checked
  $isHunting = $isBattle -and $rbCatHunting.Checked
  $isAbyss = $isBattle -and (-not $isDungeon -and -not $isDeep -and -not $isHunting)
  # 설명서 버튼 글자를 선택한 콘텐츠에 맞게 전환
  $btnManual.Text = $(if ($isEtc) { '기타 설명서' } elseif ($isLife) { '생활 설명서' } elseif ($isDungeon) { '던전 설명서' } elseif ($isDeep) { '심층 설명서' }
    elseif ($isHunting) { '사냥터 설명서' } else { '어비스 설명서' })
  # ----- 기타 대분류 (2026-08-15): 반복 그룹을 숨기고(목표 냥코인이 반복을 대신 - Codex
  # 합의: 비활성으로 남기면 동작에 영향 주는 것처럼 보임) 아래 블록을 60px 위로 당깁니다.
  # 전투/생활 복귀 시 원위치 - 상수는 컨트롤 생성부의 값과 짝 (144/190/250)
  $grpRepeat.Visible = -not $isEtc
  $etcShiftTop = $(if ($isEtc) { -60 } else { 0 })
  $btnStart.Top = 144 + $etcShiftTop
  $btnSafeStop.Top = 144 + $etcShiftTop
  $btnKill.Top = 144 + $etcShiftTop
  $btnManual.Top = 144 + $etcShiftTop
  $grpContent.Top = 190 + $etcShiftTop
  $grpContentDetail.Top = 250 + $etcShiftTop
  # 커스텀 반복 라디오는 던전/어비스/심층 + 생활 채집에서 활성화합니다. 사냥터와 생활 가공은
  # 리스트 개념이 없어 전환할 수 없고, 선택 의도는 config 에 보존합니다.
  # (생활 채집 커스텀은 2026-08-08 신설 - 그전까지 생활 전체가 미지원이었습니다)
  # crSwitching 가드: 이 프로그램적 전환이 라디오 CheckedChanged 의 enabled 저장을 오염시키지 않게 함
  $supportsCustom = (-not $isEtc) -and (-not $isHunting) -and ((-not $isLife) -or $isLifeGather)
  $rbCustomRepeat.Enabled = $supportsCustom
  if (-not $supportsCustom) {
    if ($rbCustomRepeat.Checked) {
      $script:crSwitching = $true
      try { $rbInfinite.Checked = $true } finally { $script:crSwitching = $false }
    }
  } elseif ($script:customEnabledWish -and -not $rbCustomRepeat.Checked) {
    $script:crSwitching = $true
    try { $rbCustomRepeat.Checked = $true } finally { $script:crSwitching = $false }
  }
  $isCustom = $supportsCustom -and $rbCustomRepeat.Checked
  $isDungeonCustom = $isDungeon -and $isCustom
  $isAbyssCustom = $isAbyss -and $isCustom
  $isDeepCustom = $isDeep -and $isCustom
  $isLifeCustom = $isLifeGather -and $isCustom
  # 커스텀에서는 슬라이더가 '담기용'이라 리스트 자리를 만들려고 카드를 글자만 남긴 26px 로
  # 줄입니다 (아이콘 9종은 일반 생활 모드에서 그대로 - 시안 확정. 두 줄에서 60px 확보)
  $lifeCardHeight = $(if ($isLifeCustom) { 26 } else { 56 })
  $lifeSkillRowTop = 38
  $lifeSkillDotsTop = $lifeSkillRowTop + $lifeCardHeight + 2
  $lifeTargetCaptionTop = $lifeSkillDotsTop + 18
  $lifeTargetRowTop = $lifeTargetCaptionTop + 18
  $lifeTargetDotsTop = $lifeTargetRowTop + $lifeCardHeight + 2
  $grpContentDetail.Text = '콘텐츠 상세 설정'
  # 커스텀 반복 중에는 사냥터 카테고리로 전환하지 못하게 합니다.
  # 커스텀 반복을 해제하거나 다른 카테고리로 폴백하면 문구와 활성 상태가 즉시 원래대로 돌아옵니다.
  $rbCatHunting.Text = $(if ($isCustom) { '사냥터(미지원)' } else { '사냥터' })
  $rbCatHunting.Enabled = -not $isCustom
  # ----- 생활 대분류 (v2.0.0): 콘텐츠 선택 줄 교대 + 생활 상세/설정 표시 전환 -----
  # 채집/가공·대분류 전환 시 진행 중 슬라이드를 즉시 정리 (오버레이 잔존 방지 - 리뷰 조건.
  # UI 갱신은 아래 흐름이 이어서 하므로 SkipUiRefresh)
  if ($script:lifeSlideActive) { Stop-LifeSlideNow -SkipUiRefresh }
  $pnlCategory.Visible = $isBattle
  $pnlLifeCategory.Visible = $isLife
  $pnlEtcCategory.Visible = $isEtc
  # 기타 상세 컨트롤 (냥코인 뽑기)
  $lblEtcFeature.Visible = $isEtc
  $btnEtcNyanCard.Visible = $isEtc
  $lblEtcTarget.Visible = $isEtc
  $numEtcTarget.Visible = $isEtc
  $lblEtcTargetSuffix.Visible = $isEtc
  $chkEtcGoldLimit.Visible = $isEtc
  $numEtcGoldLimit.Visible = $isEtc
  $lblEtcGoldSuffix.Visible = $isEtc
  $lblEtcHint.Visible = $isEtc
  if ($isEtc) {
    # 카드 선택 스타일 (생활 스킬 카드와 동일 - Apply-HoneyTheme 가 일반 버튼 스타일로
    # 덮으므로 표시 시점마다 재지정)
    Update-EtcNyanCardStyle
  }
  $lblLifeSkillCaption.Visible = $isLifeGather
  $btnLifeSkillPrev.Visible = $isLifeGather
  $btnLifeSkillNext.Visible = $isLifeGather
  foreach ($lifeCardCtl in @($script:lifeSkillCards)) { $lifeCardCtl.Visible = $isLifeGather }
  $lblLifeSkillDots.Visible = $isLifeGather
  $lblLifeTargetCaption.Visible = $isLifeGather
  $btnLifeTargetPrev.Visible = $isLifeGather
  $btnLifeTargetNext.Visible = $isLifeGather
  foreach ($lifeCardCtl in @($script:lifeTargetCards)) { $lifeCardCtl.Visible = $isLifeGather }
  $lblLifeTargetDots.Visible = $isLifeGather
  $lblLifeProcessInfo.Visible = $isLifeProcess
  # 생활 슬라이더 두 줄의 세로 배치 - 커스텀이면 카드가 낮아져 아래 줄이 전부 올라옵니다
  $btnLifeSkillPrev.Top = $lifeSkillRowTop
  $btnLifeSkillPrev.Height = $lifeCardHeight
  $btnLifeSkillNext.Top = $lifeSkillRowTop
  $btnLifeSkillNext.Height = $lifeCardHeight
  foreach ($lifeCardCtl in @($script:lifeSkillCards)) {
    $lifeCardCtl.Top = $lifeSkillRowTop
    $lifeCardCtl.Height = $lifeCardHeight
  }
  $lblLifeSkillDots.Top = $lifeSkillDotsTop
  $lblLifeTargetCaption.Top = $lifeTargetCaptionTop
  $btnLifeTargetPrev.Top = $lifeTargetRowTop
  $btnLifeTargetPrev.Height = $lifeCardHeight
  $btnLifeTargetNext.Top = $lifeTargetRowTop
  $btnLifeTargetNext.Height = $lifeCardHeight
  foreach ($lifeCardCtl in @($script:lifeTargetCards)) {
    $lifeCardCtl.Top = $lifeTargetRowTop
    $lifeCardCtl.Height = $lifeCardHeight
  }
  $lblLifeTargetDots.Top = $lifeTargetDotsTop
  # 생활 커스텀 리스트 화면 (반복 횟수 줄 → 리스트+버튼 열 → 리스트 반복 줄)
  $pnlLcrInput.Visible = $isLifeCustom
  $lvLcrList.Visible = $isLifeCustom
  $btnLcrAdd.Visible = $isLifeCustom
  $btnLcrDelete.Visible = $isLifeCustom
  $btnLcrUp.Visible = $isLifeCustom
  $btnLcrDown.Visible = $isLifeCustom
  $chkLcrRandom.Visible = $isLifeCustom
  $pnlLcrRepeat.Visible = $isLifeCustom
  if ($isLifeCustom) {
    $lcrInputTop = $lifeTargetDotsTop + 20
    $lcrListTop = $lcrInputTop + 30
    $pnlLcrInput.Top = $lcrInputTop
    $lvLcrList.Top = $lcrListTop
    $btnLcrAdd.Top = $lcrListTop
    $btnLcrDelete.Top = $lcrListTop + 36
    $btnLcrUp.Top = $lcrListTop + 72
    $btnLcrDown.Top = $lcrListTop + 108
    $chkLcrRandom.Top = $lcrListTop + 144
    $pnlLcrRepeat.Top = $lcrListTop + 186
  }
  if ($isLifeGather) { Update-LifeSliders }
  # 설정 그룹 내용 교대: 전투(체크 4개 + 클리어 대기 줄) ↔ 생활(진행 없음 줄).
  # 공용 버튼(권장 창 모드/적용된 설정/설정 저장)과 저장 안내 라벨은 양쪽 유지 (시안 확정)
  $chkSpace.Visible = $isBattle
  $chkFood.Visible = $isBattle
  $chkRevive.Visible = $isBattle
  # 거점 부활 상한 3종은 어비스 콘텐츠에서만 표시 (2026-09-26 사용자 요청 - 워커가 어비스에만 적용(-LeaveOnLimit)하므로 던전·심층·사냥터에선 숨김)
  $lblCheckpointLimit.Visible = $isAbyss
  $numCheckpointLimit.Visible = $isAbyss
  $lblCheckpointHint.Visible = $isAbyss
  $chkAssist.Visible = $isBattle
  $btnClearHelp.Visible = $isBattle
  $lblClearWait.Visible = $isBattle
  $numClearWait.Visible = $isBattle
  $lblClearHuman.Visible = $isBattle
  $lblGatherWait.Visible = $isLife
  $numGatherWait.Visible = $isLife
  $lblGatherHuman.Visible = $isLife
  # 공용 버튼 3개(권장 창 모드/적용된 설정/설정 저장)는 양 대분류 모두 **아래 가로 1줄**
  # (폭 158×28, x 15/183/351)로 통일됐습니다 (2026-08-13 시안 확정 - 전투는 체크 4개를
  # 가로 2줄로 압축하고 클리어 대기 줄을 자동부활 오른쪽으로 옮김).
  # 대분류별로 갈리는 것은 버튼 줄의 y(전투 138 / 생활 84 / 기타 72)와 저장 안내 위치·그룹 높이,
  # 그리고 버튼 줄 바로 위의 '다른 창에 가려지면, 손을 뗀 지 …' 줄(버튼 줄보다 28 위 - 숫자 칸은 31 위)의 y뿐.
  if ($isEtc) {
    # 기타: 진행 없음 줄도 없어 '다른 창에 가려지면' 줄과 버튼 3개 줄만 (저장 안내는 그 위 오른쪽)
    $btnRecommendedWindow.Location = New-Object System.Drawing.Point(15, 72)
    $btnAlwaysOn.Location = New-Object System.Drawing.Point(183, 72)
    $btnSave.Location = New-Object System.Drawing.Point(351, 72)
    $lblRaiseIdle.Location = New-Object System.Drawing.Point(15, 44)
    $numRaiseIdle.Location = New-Object System.Drawing.Point(203, 41)
    $lblRaiseIdleTail.Location = New-Object System.Drawing.Point(265, 44)
    $lblSaveInfo.Location = New-Object System.Drawing.Point(350, 20)
    $lblSaveInfo.Size = New-Object System.Drawing.Size(159, 20)
    $grpSettings.Height = 110
  }
  elseif ($isLife) {
    $btnRecommendedWindow.Location = New-Object System.Drawing.Point(15, 84)
    $btnAlwaysOn.Location = New-Object System.Drawing.Point(183, 84)
    $btnSave.Location = New-Object System.Drawing.Point(351, 84)
    $lblRaiseIdle.Location = New-Object System.Drawing.Point(15, 56)
    $numRaiseIdle.Location = New-Object System.Drawing.Point(203, 53)
    $lblRaiseIdleTail.Location = New-Object System.Drawing.Point(265, 56)
    # 저장 안내는 진행 없음 줄 오른쪽 빈 자리로 (버튼 줄과 겹치지 않게)
    $lblSaveInfo.Location = New-Object System.Drawing.Point(350, 28)
    $lblSaveInfo.Size = New-Object System.Drawing.Size(159, 20)
    $grpSettings.Height = 122
  }
  else {
    $btnRecommendedWindow.Location = New-Object System.Drawing.Point(15, 138)
    $btnAlwaysOn.Location = New-Object System.Drawing.Point(183, 138)
    $btnSave.Location = New-Object System.Drawing.Point(351, 138)
    $lblRaiseIdle.Location = New-Object System.Drawing.Point(15, 110)
    $numRaiseIdle.Location = New-Object System.Drawing.Point(203, 107)
    $lblRaiseIdleTail.Location = New-Object System.Drawing.Point(265, 110)
    $lblSaveInfo.Location = New-Object System.Drawing.Point(353, 88)
    $lblSaveInfo.Size = New-Object System.Drawing.Size(156, 20)
    $grpSettings.Height = 178
  }
  # 어비스용 패널 (던전·난이도는 한 줄에 나란히. 함께하기일 때만 그 아래에 매칭 줄이 나타남)
  # 매칭 '파티'면 매칭 줄 바로 아래에 역할 줄이 붙습니다. 역할 '파티원'은 던전/난이도
  # 선택이 의미가 없어(파티장이 결정) 그 줄을 숨기고 매칭·역할 줄을 그 자리부터 올립니다.
  # 역할 라디오는 줄을 숨겨도 Checked 가 남으므로 파티원 판정에 매칭 '파티' 항이 꼭 있어야 합니다 - 빠지면
  # 우연한 만남 + 숨은 파티원 라디오가 난이도·던전 줄을 숨깁니다 (2026-12-10 ⑥b)
  $abyssSingleOn = $isAbyss -and -not $isAbyssCustom
  $abyssPartyOn = $abyssSingleOn -and $rbModeParty.Checked
  $abyssPartyMatchOn = $abyssPartyOn -and $rbAbyssParty.Checked
  $abyssMemberOn = $abyssPartyMatchOn -and $rbAbyssRoleMember.Checked
  $pnlMode.Visible = $abyssSingleOn
  $pnlDifficulty.Visible = $abyssSingleOn -and -not $abyssMemberOn
  $pnlAbyssMatching.Visible = $abyssPartyOn
  $pnlAbyssMatching.Top = $(if ($abyssMemberOn) { 52 } else { 84 })
  $pnlAbyssPartyRole.Visible = $abyssPartyMatchOn
  $pnlAbyssPartyRole.Top = $(if ($abyssMemberOn) { 78 } else { 110 })
  $pnlDungeon.Visible = $abyssSingleOn -and -not $abyssMemberOn
  # 던전용 패널 (더블 루팅은 은동전 사용 체크박스 옆, 2단계 소진 대응은 해당 조건에서만 표시.
  # 커스텀 반복 선택 시 단일 모드 줄들은 전부 숨기고 리스트 빌더로 전환합니다)
  $ndSingleOn = $isDungeon -and -not $isDungeonCustom
  $coinRowOn = $ndSingleOn -and $chkNdCoin.Checked
  $ndNoDoubleRowOn = $coinRowOn -and $chkNdDoubleLoot.Checked
  $pnlNdDifficulty.Visible = $ndSingleOn
  $pnlNdStage.Visible = $ndSingleOn
  $pnlNdCoin.Visible = $ndSingleOn
  $pnlNdExhaust.Visible = $coinRowOn
  $pnlNdNoDouble.Visible = $ndNoDoubleRowOn
  $pnlNdParty.Visible = $ndSingleOn
  # 심층던전용 패널 (던전과 같은 줄 구성 - 더블 루팅 없음. 공물 소진 대응은 마족공물 체크 시에만.
  # 커스텀 반복 선택 시 단일 모드 줄들은 전부 숨기고 심층 리스트 빌더로 전환합니다)
  $ddSingleOn = $isDeep -and -not $isDeepCustom
  $ddExhaustRowOn = $ddSingleOn -and $chkDdTribute.Checked
  $pnlDdDifficulty.Visible = $ddSingleOn
  $pnlDdStage.Visible = $ddSingleOn
  $pnlDdTribute.Visible = $ddSingleOn
  $pnlDdExhaust.Visible = $ddExhaustRowOn
  $pnlDdMatching.Visible = $ddSingleOn
  # 커스텀 반복 리스트 빌더 패널 (던전 + 커스텀 반복 선택 시에만 표시.
  # 소진/더블 불가 라디오 줄은 입력 줄의 은동전/더블 루팅 체크 상태를 따라갑니다)
  $crExhaustRowOn = $isDungeonCustom -and $chkCrCoin.Checked
  $crNoDoubleRowOn = $crExhaustRowOn -and $chkCrDouble.Checked
  $pnlCrInput.Visible = $isDungeonCustom
  $pnlCrExhaust.Visible = $crExhaustRowOn
  $pnlCrNoDouble.Visible = $crNoDoubleRowOn
  $lvCrList.Visible = $isDungeonCustom
  $btnCrAdd.Visible = $isDungeonCustom
  $btnCrDelete.Visible = $isDungeonCustom
  $btnCrUp.Visible = $isDungeonCustom
  $btnCrDown.Visible = $isDungeonCustom
  $chkCrRandom.Visible = $isDungeonCustom
  $pnlCrRepeat.Visible = $isDungeonCustom
  # 어비스 커스텀: 함께하기일 때만 입력 줄 바로 아래에 매칭 줄을 추가합니다.
  $acrPartyOn = $isAbyssCustom -and $rbAcrParty.Checked
  $pnlAcrInput.Visible = $isAbyssCustom
  $pnlAcrMatching.Visible = $acrPartyOn
  $lvAcrList.Visible = $isAbyssCustom
  $btnAcrAdd.Visible = $isAbyssCustom
  $btnAcrDelete.Visible = $isAbyssCustom
  $btnAcrUp.Visible = $isAbyssCustom
  $btnAcrDown.Visible = $isAbyssCustom
  $chkAcrRandom.Visible = $isAbyssCustom
  $pnlAcrRepeat.Visible = $isAbyssCustom
  # 심층 커스텀 리스트 빌더 (심층던전 + 커스텀 반복 선택 시에만 표시.
  # 소진 라디오 줄은 입력 줄의 마족공물 체크 상태를 따라갑니다)
  $dcrExhaustRowOn = $isDeepCustom -and $chkDcrTribute.Checked
  $pnlDcrInput.Visible = $isDeepCustom
  $pnlDcrExhaust.Visible = $dcrExhaustRowOn
  $lvDcrList.Visible = $isDeepCustom
  $btnDcrAdd.Visible = $isDeepCustom
  $btnDcrDelete.Visible = $isDeepCustom
  $btnDcrUp.Visible = $isDeepCustom
  $btnDcrDown.Visible = $isDeepCustom
  $chkDcrRandom.Visible = $isDeepCustom
  $pnlDcrRepeat.Visible = $isDeepCustom
  # 사냥터용 패널 (소진 대응 옵션 없음 - 은동전이 부족하면 나가고 자동화 종료)
  $pnlHtDifficulty.Visible = $isHunting
  $pnlHtCoin.Visible = $isHunting
  $pnlHtParty.Visible = $isHunting
  # 줄 수에 맞춰 배치/그룹 높이를 조절하고 아래 요소들을 내리거나 올립니다
  # (어비스 혼자하기 2줄 = 90 / 어비스 함께하기(우연한 만남·파티 찾기) 3줄 = 118 / 어비스 매칭 '파티' · 파티장 4줄(역할 줄 포함) = 144 /
  #  파티 · 파티원 3줄(입장 방식·매칭·역할) = 116 (2026-12-10 ⑥b · 던전과 난이도를 한 줄로 2026-12-23) / 사냥터 3줄 = 122 / 던전 4줄 = 150 /
  #  던전 + 소진 대응 5줄 = 182 / 더블 불가 대응까지 6줄 = 208 /
  #  던전 커스텀 반복 = 입력 줄 + 라디오 줄 0~2개 + 리스트 + 리스트 반복 줄: 라디오 줄 수에
  #  따라 리스트/버튼 열/하단 줄을 내리고 그룹 높이를 244~296 으로 재계산)
  if ($isEtc) {
    # 기타(냥코인 뽑기): 기능 카드 + 목표/상한 줄 + 안내 3줄 고정
    $grpContentDetail.Height = 184
  } elseif ($isLife) {
    if ($isLifeCustom) {
      # 생활 커스텀: 슬라이더 두 줄(글자 카드 26)이 위로 접히고 그 아래 리스트 화면이 붙습니다.
      # 위치는 위쪽 표시 블록이 이미 계산해 뒀으므로 여기서는 높이만 맞춥니다
      $grpContentDetail.Height = $pnlLcrRepeat.Top + 36
    } else {
      # 생활 상세: 채집(슬라이더 2줄 + 소진 2줄)·가공(안내) 모두 268 고정
      # (채집↔가공 전환 시 탭/폼 흔들림 방지 - 리뷰 조건. 탭 이하 배치는 아래 공통 계산이 처리)
      $grpContentDetail.Height = 268
    }
  } elseif ($isDungeon) {
    if ($isDungeonCustom) {
      $crRowTop = 50
      if ($crExhaustRowOn) { $pnlCrExhaust.Top = $crRowTop; $crRowTop += 26 }
      if ($crNoDoubleRowOn) { $pnlCrNoDouble.Top = $crRowTop; $crRowTop += 26 }
      $crListTop = $crRowTop + 2
      $lvCrList.Top = $crListTop
      $btnCrAdd.Top = $crListTop
      $btnCrDelete.Top = $crListTop + 36
      $btnCrUp.Top = $crListTop + 72
      $btnCrDown.Top = $crListTop + 108
      $chkCrRandom.Top = $crListTop + 144
      $pnlCrRepeat.Top = $crListTop + 186
      $grpContentDetail.Height = $pnlCrRepeat.Top + 36
    } elseif ($ndNoDoubleRowOn) {
      $pnlNdParty.Top = 174
      $grpContentDetail.Height = 208
    } elseif ($coinRowOn) {
      $pnlNdParty.Top = 148
      $grpContentDetail.Height = 182
    } else {
      $pnlNdParty.Top = 116
      $grpContentDetail.Height = 150
    }
  } elseif ($isDeep) {
    # 심층: 단일 모드는 난이도/구역/공물 3줄 + (공물 체크 시) 소진 대응 + 매칭.
    # 커스텀은 던전 커스텀과 같은 배치 규칙 (입력 줄 + 소진 라디오 0~1줄 + 리스트 + 하단 줄)
    if ($isDeepCustom) {
      $dcrListTop = $(if ($dcrExhaustRowOn) { 78 } else { 52 })
      $lvDcrList.Top = $dcrListTop
      $btnDcrAdd.Top = $dcrListTop
      $btnDcrDelete.Top = $dcrListTop + 36
      $btnDcrUp.Top = $dcrListTop + 72
      $btnDcrDown.Top = $dcrListTop + 108
      $chkDcrRandom.Top = $dcrListTop + 144
      $pnlDcrRepeat.Top = $dcrListTop + 186
      $grpContentDetail.Height = $pnlDcrRepeat.Top + 36
    } elseif ($ddExhaustRowOn) {
      $pnlDdMatching.Top = 148
      $grpContentDetail.Height = 182
    } else {
      $pnlDdMatching.Top = 116
      $grpContentDetail.Height = 150
    }
  } elseif ($isAbyssCustom) {
    $acrListTop = $(if ($acrPartyOn) { 78 } else { 52 })
    $lvAcrList.Top = $acrListTop
    $btnAcrAdd.Top = $acrListTop
    $btnAcrDelete.Top = $acrListTop + 36
    $btnAcrUp.Top = $acrListTop + 72
    $btnAcrDown.Top = $acrListTop + 108
    $chkAcrRandom.Top = $acrListTop + 144
    $pnlAcrRepeat.Top = $acrListTop + 186
    $grpContentDetail.Height = $pnlAcrRepeat.Top + 36
  } elseif ($abyssPartyOn) {
    # 우연한 만남 · 파티 찾기는 3줄 = 118. 매칭 '파티' · 파티장은 역할 줄이 더해져 4줄 = 144, 파티원은 던전·난이도 줄 없이
    # 입장 방식 + 매칭 + 역할 3줄 = 116 입니다
    $grpContentDetail.Height = $(if ($abyssMemberOn) { 116 } elseif ($abyssPartyMatchOn) { 144 } else { 118 })
  } else {
    # 어비스 혼자하기 2줄 · 사냥터 3줄
    $grpContentDetail.Height = $(if ($isAbyss) { 90 } else { 122 })
  }
  # ----- 탭 토글 줄 이하 배치 (2026-08-04 시안 확정: 순수 계산 Get-TabToggleLayout + 여기서 적용) -----
  # 직전 레이아웃이 '로그 열림'이었을 때만 현재 로그 높이를 뷰포트 기억값으로 흡수합니다
  # (사용자 세로 리사이즈 보존 + open→closed 전환의 기억 갱신을 한 줄로. 닫힘 상태의 낡은
  # 높이를 흡수하지 않는 것이 핵심 - 리뷰 3상태 전이 계약)
  if ($script:logLayoutOpen -eq $true) { $script:logViewHeight = [Math]::Max(100, [int]$txtLog.Height) }
  $tabLayout = Get-TabToggleLayout -DetailBottom ([int]$grpContentDetail.Bottom) `
    -SettingsOpen ([bool]$chkTabSettings.Checked) -LogOpen ([bool]$chkTabLog.Checked) `
    -LogViewHeight $script:logViewHeight -SettingsHeight ([int]$grpSettings.Height) `
    -FooterGap $script:footerGap -NonClientHeight ([int]($form.Height - $form.ClientSize.Height)) `
    -WorkAreaHeight ([int][System.Windows.Forms.Screen]::FromControl($form).WorkingArea.Height)
  # 접힘으로 높이를 잠글 때 최대화 상태면 먼저 정상 창으로 (Min=Max 잠금과 충돌 방지 - 리뷰 조건)
  if ($tabLayout.LockHeight -and $form.WindowState -ne 'Normal') { $form.WindowState = 'Normal' }
  $form.SuspendLayout()
  # 크기 제약은 Max → Min 순서로 전부 해제한 뒤 새 크기를 적용 (이전 잠금이 방해하지 않게 - 리뷰 조건)
  $form.MaximumSize = [System.Drawing.Size]::Empty
  $form.MinimumSize = [System.Drawing.Size]::Empty
  $chkTabSettings.Location = New-Object System.Drawing.Point(15, $tabLayout.TabRowTop)
  $chkTabLog.Location = New-Object System.Drawing.Point(120, $tabLayout.TabRowTop)
  $lblLogPreview.Location = New-Object System.Drawing.Point(230, ($tabLayout.TabRowTop + 6))
  if ($tabLayout.SettingsTop -ge 0) {
    $grpSettings.Top = $tabLayout.SettingsTop
    $grpSettings.Visible = $true
  } else {
    $grpSettings.Visible = $false
  }
  # 로그는 프로그램적 폼 크기 변경 동안 앵커 간섭이 없도록 Top 계열로 내려 두고 마지막에 복원
  $txtLog.Visible = $false
  $txtLog.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
  $form.ClientSize = New-Object System.Drawing.Size($form.ClientSize.Width, $tabLayout.ClientHeight)
  if ($tabLayout.LogTop -ge 0) {
    $txtLog.Top = $tabLayout.LogTop
    $txtLog.Height = $tabLayout.LogHeight
    $txtLog.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $txtLog.Visible = $true
  }
  # 로그 전용 하단 컨트롤(글자 크기·지우기)은 로그가 열려 있을 때만 표시 (2026-08-04 추가 요청.
  # 'Log 폴더 열기'/버전 표시는 로그와 무관해 항상 유지. 숨김 중에도 numFontSize.Value 는
  # 배율 재적용/저장 로직이 정상 참조)
  $lblFontSize.Visible = ($tabLayout.LogTop -ge 0)
  $numFontSize.Visible = ($tabLayout.LogTop -ge 0)
  $btnClearLog.Visible = ($tabLayout.LogTop -ge 0)
  $form.ResumeLayout($true)
  # 새 크기 확정 후 제약 재설정: 접힘 = 높이만 잠금(가로는 계속 조절 가능), 열림 = 동적 최소
  # (로그 100 + 하단 줄이 겹치지 않는 하한 - 고정 700 최소는 커스텀 상세에서 겹침 유발. 리뷰 조건)
  if ($tabLayout.LockHeight) {
    $form.MinimumSize = New-Object System.Drawing.Size(560, $form.Height)
    # 가로 최대는 큰 값으로 - 최상위 Form 의 MaximumSize 는 '0 = 무제한' 규칙이 적용되지
    # 않고 문자 그대로 0 이 되어 창이 최소 크롬 폭(136px)으로 짜부라짐 (2026-08-04 실사고,
    # 배포 전 사용자 실기에서 발견 - 컨트롤의 0 규칙과 다름)
    $form.MaximumSize = New-Object System.Drawing.Size(65535, $form.Height)
    $form.MaximizeBox = $false
  } else {
    $form.MinimumSize = New-Object System.Drawing.Size(560, $tabLayout.MinOuterHeight)
    $form.MaximumSize = [System.Drawing.Size]::Empty
    $form.MaximizeBox = $true
  }
  # 펼침으로 화면 아래를 넘으면 창을 위로 보정 (현재 모니터의 작업 영역 기준 - 리뷰 조건)
  $tabWorkArea = [System.Windows.Forms.Screen]::FromControl($form).WorkingArea
  if ($form.Bottom -gt $tabWorkArea.Bottom) {
    $form.Top = [Math]::Max($tabWorkArea.Top, $tabWorkArea.Bottom - $form.Height)
  }
  $script:logLayoutOpen = [bool]$chkTabLog.Checked
  # 어비스 커스텀 방식·매칭 입력 잠금 재적용 (여기서 라디오가 바뀌면 CheckedChanged 로 이 블록이
  # 한 번 더 돌아 배치가 다시 맞춰집니다 - 잠금 함수 쪽 재진입 가드로 무한 재귀는 없습니다)
  Update-AbyssInputLock
}
$rbCatAbyss.Add_CheckedChanged($updateCategoryPanels)
$rbCatDungeon.Add_CheckedChanged($updateCategoryPanels)
$rbCatDeep.Add_CheckedChanged($updateCategoryPanels)
$rbCatHunting.Add_CheckedChanged($updateCategoryPanels)
# 심층 마족공물 체크 = 소진 대응 줄 표시/숨김 (던전 chkNdCoin 과 동일한 재배치 트리거)
$chkDdTribute.Add_CheckedChanged({ if ($null -ne $updateCategoryPanels) { & $updateCategoryPanels } })
# 매칭 '파티' 선택/해제 시 역할 줄이 나타나거나 숨고, 역할 파티장 ↔ 파티원 전환 시 난이도·던전 줄 표시가 바뀝니다.
# 라디오 전환은 꺼지는 버튼과 켜지는 버튼 모두 CheckedChanged 를 내므로 '파티' 버튼 하나가 '파티'로 들고 나는 전환을,
# 파티원 버튼 하나가 역할 전환을 모두 잡습니다 (매칭 · 역할 라디오는 패널이 달라 따로 묶임. 우연한 만남 ↔ 파티 찾기는
# 배치가 같아 걸 일이 없음 - 2026-12-10 ⑥b)
$rbAbyssParty.Add_CheckedChanged($updateCategoryPanels)
$rbAbyssRoleMember.Add_CheckedChanged($updateCategoryPanels)

# ----- 시작 -----
# exe 업데이트로 좌표/구조가 바뀐 경우 사용자 설정만 옮겨 담아 config 를 자동 이전합니다
$script:configMigrated = Update-ConfigToLatest
# 어비스 완료 기록 stale 정리 - 설정 이전 뒤(이전이 올린 진행 세대까지 반영된 설정으로 고름 - 구현 명세 ① 2.9 · 5절 A7). 실패는 [경고] 한 줄뿐
Invoke-AbyssJournalStaleCleanup
Load-SettingsToUi
& $updateClearHuman
& $updateCategoryPanels
# --- 전역 단축키: F9 = 시작/안전 중지(토글), F10 = 즉시 중지 ---
# 게임 창에 포커스가 있어도 동작하도록 키 상태를 0.1초마다 확인합니다.
# '눌리는 순간'(이전에는 안 눌림 → 지금 눌림)만 반응해, 키를 누르고 있어도 한 번만 실행됩니다.
$hotkeyTimer = New-Object System.Windows.Forms.Timer
$hotkeyTimer.Interval = 100
$script:f9WasDown = $false
$script:f10WasDown = $false
$hotkeyTimer.Add_Tick({
    try {
    $f9Down = ([Win32.HotkeyPoll]::GetAsyncKeyState(0x78) -band 0x8000) -ne 0   # F9
    $f10Down = ([Win32.HotkeyPoll]::GetAsyncKeyState(0x79) -band 0x8000) -ne 0  # F10
    # 에지 판정을 먼저 래치하고 나서 동작 실행 (v2.0.0 리뷰 지적: PerformClick 이 모달
    # 팝업(생활 시작 차단 등)을 띄우면 그 메시지 루프에서 이 Tick 이 재진입하는데,
    # 래치가 동작 뒤에 있으면 f9WasDown 이 아직 false 라 팝업이 여러 겹 뜸)
    $f9Pressed = $f9Down -and -not $script:f9WasDown
    $f10Pressed = $f10Down -and -not $script:f10WasDown
    $script:f9WasDown = $f9Down
    $script:f10WasDown = $f10Down
    if ($f9Pressed) {
      if ($script:running) {
        # 실행 중 F9 = 안전 중지 버튼과 동일 (예약 상태에서 다시 누르면 예약 취소 - 버튼 토글 그대로)
        Add-GuiLog '[단축키] F9 - 안전 중지'
        $btnSafeStop.PerformClick()
      } else {
        Add-GuiLog '[단축키] F9 - 시작'
        $btnStart.PerformClick()
      }
    }
    if ($f10Pressed) {
      if ($script:running) {
        Add-GuiLog '[단축키] F10 - 즉시 중지'
        $btnKill.PerformClick()
      }
    }
    } catch {
      # 타이머 핸들러의 예외는 반드시 여기서 멈춰야 합니다 - 밖으로 나가면 PS 5.1 WinForms 가
      # 모달 오류 창을 띄워 메시지 루프가 정지하고, 무인 운용에서는 아무도 그 창을 못 닫습니다
      # (2026-08-10 10차 점검 - 실행으로 확인). 사유는 로그로 남기고 다음 틱에서 이어갑니다.
      try { Add-GuiLog "[오류] 내부 타이머(단축키 감시) 처리 중 예외 - 자동화는 계속 시도합니다: $($_.Exception.Message)" } catch { }
    }
  })

$script:uiReady = $true
Add-GuiLog '컨트롤 패널이 준비됐습니다. [시작]을 누르면 반복을 시작합니다.'
# 임베디드 호스트 모드 안내는 제거했습니다 (2026-09-09 사용자 지시 - v2.1.4 시험 기간용이었고
# 기본 경로가 된 지금은 매 실행 소음). 실행 모드는 워커 로그의 [설정] 줄('v2.1.7(임베디드)')로 남습니다.
# 폼 생성 전(구버전 정리)에 모아 둔 안내를 로그로 출력합니다
foreach ($cleanupLine in @($script:cleanupLogLines)) { Add-GuiLog $cleanupLine }
# 생활 스킬 아이콘 디코드 실패 경고 (실패해도 글자 카드로 동작 - 리뷰 조건: 조용한 생략 금지)
if (@($script:lifeSkillIconLoadFailures).Count -gt 0) {
  Add-GuiLog "[경고] 생활 스킬 아이콘 $((@($script:lifeSkillIconLoadFailures) -join ', ')) 을 불러오지 못했습니다 - 글자 카드로 표시합니다."
}
$script:cleanupLogLines = @()

# --- 사용 승인 확인 (시작 시 1회) ---
# 캐시로 잠정 판정해 승인된 지인의 오프라인 시작을 막지 않고(유예 7일), 곧바로 명단을
# 비동기 조회해 실제 판정으로 갱신합니다. 폴링 타이머는 업데이트 확인과 같은 패턴입니다.
$script:approvalTimer = New-Object System.Windows.Forms.Timer
$script:approvalTimer.Interval = 500
$script:approvalTimer.Add_Tick({
    try {
    if (-not $script:approvalAsync) { return }
    if (-not $script:approvalAsync.IsCompleted) {
      # ★ GUI 쪽 상한. 러닝스페이스 안의 -TimeoutSec 10 은 Invoke-WebRequest 에만 걸리고,
      #   그 밖의 이유로 조회가 끝나지 않으면 여기가 영원히 돕니다. 그동안 btnStart 는
      #   비활성이고 F9 는 PerformClick 이 무동작이라 컨트롤 패널을 껐다 켜는 것 말고는
      #   회복 경로가 없습니다. 상한을 넘기면 조회 실패로 확정해 기존 실패 경로로 보냅니다
      #   (캐시 유예 판정이 그대로 적용되므로 승인된 사용자는 그대로 시작됩니다).
      if ($script:approvalStartedAt -and
          ((Get-Date) - $script:approvalStartedAt).TotalSeconds -ge $approvalFetchTimeoutSeconds) {
        $script:approvalTimer.Stop()
        # ★★ 여기서 Stop()/Dispose() 를 **동기로 부르면 안 됩니다.** 둘 다 실행 중 파이프라인이
        #   끝날 때까지 UI 스레드를 잡습니다 (PS 5.1 실측: 12초 슬립에 Stop 11.5초 /
        #   10초 슬립에 Dispose 9.5초 블로킹). 그런데 이 상한이 발동하는 전제 자체가
        #   '조회가 끝나지 않는 상태'이고, Invoke-WebRequest 의 -TimeoutSec 10 은 응답 헤더까지만
        #   덮어 본문 읽기는 ReadWriteTimeout(기본 300초)이 지배합니다. 즉 동기 정지는
        #   **상한이 구하려던 바로 그 상황에서 컨트롤 패널을 통째로 얼립니다** - 창 이동·닫기도
        #   안 되고 F9/F10 핫키와 워커 감시 타이머까지 함께 멈춰, 원래 있던 '껐다 켜기' 회복
        #   경로마저 사라집니다. 8차에서 넣은 이 수정이 오히려 상황을 악화시켰습니다
        #   (2026-08-10 9차 점검, 실측으로 확인).
        #   → 참조만 끊고 정지 요청은 **비동기(BeginStop)** 로 던집니다. Dispose 는 하지
        #     않습니다(그것도 블로킹). 러닝스페이스는 웹 요청이 끝나면 스스로 정리되고,
        #     최악이라도 조회 1건 분량이 남을 뿐입니다 - UI 를 얼리는 것보다 훨씬 낫습니다.
        $abandonedPs = $script:approvalPs
        $script:approvalPs = $null
        $script:approvalAsync = $null
        $script:approvalStartedAt = $null
        if ($abandonedPs) { try { [void]$abandonedPs.BeginStop($null, $null) } catch { } }
        Add-GuiLog "[경고] 사용 승인 명단 조회가 ${approvalFetchTimeoutSeconds}초 안에 끝나지 않아 조회를 중단했습니다 (저장된 승인 기록으로 판정합니다)."
        Complete-ApprovalCheck -ResponseText ''
      }
      return
    }
    $script:approvalTimer.Stop()
    $script:approvalStartedAt = $null
    $responseText = ''
    try {
      $fetchResult = $script:approvalPs.EndInvoke($script:approvalAsync)
      if ($fetchResult -and $fetchResult.Count -gt 0) { $responseText = [string]$fetchResult[0] }
    } catch { }
    try { $script:approvalPs.Dispose() } catch { }
    $script:approvalPs = $null
    $script:approvalAsync = $null
    Complete-ApprovalCheck -ResponseText $responseText
    } catch {
      # 타이머 핸들러의 예외는 반드시 여기서 멈춰야 합니다 - 밖으로 나가면 PS 5.1 WinForms 가
      # 모달 오류 창을 띄워 메시지 루프가 정지하고, 무인 운용에서는 아무도 그 창을 못 닫습니다
      # (2026-08-10 10차 점검 - 실행으로 확인). 사유는 로그로 남기고 다음 틱에서 이어갑니다.
      try { Add-GuiLog "[오류] 내부 타이머(승인 조회) 처리 중 예외 - 자동화는 계속 시도합니다: $($_.Exception.Message)" } catch { }
    }
  })
$initialCache = Get-ConfigApprovalCache
$script:approvalState = Get-ApprovalDecision -FetchOk:$false -Codes @() -DeviceCode $script:deviceCode `
  -CacheApprovedAtUtc $initialCache.At -CacheDeviceCode $initialCache.Code -NowUtc ([DateTime]::UtcNow) -GraceDays $approvalGraceDays
Update-ApprovalUi
Start-ApprovalCheck
if ($script:configMigrated) {
  Add-GuiLog '[안내] 업데이트 감지: 설정을 새 버전 형식으로 이전했습니다 (사용자 설정은 유지, 화면 좌표는 최신으로 갱신)'
  if ($script:customProgressReset) {
    Add-GuiLog '[안내] 업데이트로 커스텀 반복 진행 기록을 초기화했습니다 (리스트는 유지 - 다음 시작은 처음부터)'
    if ($script:customMarkerClearFailed) {
      # 마커 무효화 실패를 조용히 넘기면 '처음부터'인데 완료 복구가 뜨는 모순을 사용자가
      # 이해할 수 없습니다 (2026-08-09 리뷰 - 실패를 성공으로 처리하지 않기).
      # 실패 사실 자체는 묘비 파일로 디스크에 남아, 시작 버튼을 누를 때 다시 처리됩니다.
      Add-GuiLog '[경고] 이전 완료 기록 파일을 지우지 못했습니다 (다른 프로그램이 사용 중일 수 있음) - 시작할 때 다시 정리하며, 그때도 안 되면 그 기록은 무시합니다.'
    }
  }
  # 10→11 구버전 완료 마커 무효화 결과 - 진행 기록이 없던(1바퀴 0번) 사용자가 주 대상이라 진행 초기화 안내 밖에 둡니다 (설계 v10 1.3)
  if ($script:legacyMarkerClearedCount -ge 1) {
    Add-GuiLog "[안내] 구버전 커스텀 완료 기록 $($script:legacyMarkerClearedCount)건을 무효화했습니다 (새 형식 세대 검사 도입 - 해당 항목은 처음부터 다시 진행합니다)"
  }
  if ($script:legacyMarkerClearFailed) {
    Add-GuiLog '[경고] 구버전 커스텀 완료 기록 파일을 지우지 못했습니다 (다른 프로그램이 사용 중일 수 있음) - 그 모드를 시작할 때 다시 정리하며, 그때도 안 되면 그 기록은 무시합니다.'
  }
  if ($script:gatherWaitReset -gt 0) {
    Add-GuiLog "[안내] '진행 없음' 설정의 의미가 바뀌어(사이클 총 시간 → 진행이 멈춘 시간) 기존 값 $($script:gatherWaitReset)초를 기본값 600초로 되돌렸습니다. 이제 채집 수량이 늘어나는 동안은 오래 걸려도 멈추지 않습니다."
  }
  if ($script:raiseIdleRaised) {
    Add-GuiLog "[안내] 다른 창에 가려졌을 때 게임을 올리는 때가 '손을 뗀 지 15초'에서 '60초'로 바뀌었습니다. 설정 상자에서 바꿀 수 있습니다"
  }
}
if ($script:configMigrationError) {
  Add-GuiLog "[경고] 설정 자동 이전 실패: $($script:configMigrationError) (기존 설정으로 계속합니다)"
}
$timer.Start()
$hotkeyTimer.Start()
# ===== 꿀비노기 허니 테마 (라이트 = 밝은 크림 + 꿀색 / 다크 = 검정·회색 + 꿀색) =====
# 모든 컨트롤 생성이 끝난 뒤 한 번에 입힙니다 (컨트롤 생성/로직 코드는 손대지 않음).
# 색 철학: 라이트는 따뜻한 크림 배경 + 꿀색 강조 + 갈색 글자, 다크(2026-11-12)는 검정·회색 배경 + 같은 꿀색 강조 + 밝은 글자.
# 로그는 두 테마 모두 콘솔풍으로 어둡게. 실행 중 색을 바꾸는 곳은 상태 라벨뿐이며(초록/빨강/파랑/주황) 밝은 배경에서는 그대로
# 잘 보이고, 다크 바탕에서는 상태줄 층(Invoke-StatusColorChanged)이 밝은 짝으로 칠합니다(대입문 글자는 그대로).
# ($script:theme* 색 변수는 폼 생성 앞의 Set-HoneyPalette 가 정합니다 - 탭 토글 생성/초기 배지가 팔레트를
#  먼저 쓰기 때문. 2026-08-04 리뷰 지적)

function Apply-HoneyTheme {
  param([System.Windows.Forms.Control]$Root)
  foreach ($ctl in @($Root.Controls)) {
    switch ($ctl.GetType().Name) {
      'Button' {
        $ctl.FlatStyle = 'Flat'
        $ctl.FlatAppearance.BorderColor = $script:themeBorder
        $ctl.FlatAppearance.BorderSize = 1
        $ctl.BackColor = $script:themeControl
        $ctl.ForeColor = $script:themeText
      }
      'GroupBox'    { $ctl.ForeColor = $script:themeTitle; $ctl.BackColor = $script:themeBack }
      'Label'       { $ctl.ForeColor = $script:themeText }
      'CheckBox'    { $ctl.ForeColor = $script:themeText }
      'RadioButton' { $ctl.ForeColor = $script:themeText }
      'Panel'       { $ctl.BackColor = $script:themeBack }
      'NumericUpDown' { $ctl.BackColor = $script:themeInput; $ctl.ForeColor = $script:themeText }
      'ComboBox'    { $ctl.BackColor = $script:themeInput; $ctl.ForeColor = $script:themeText }
      'RichTextBox' { $ctl.BackColor = $script:themeLogBack; $ctl.BorderStyle = 'None' }
    }
    if ($ctl.Controls.Count -gt 0) { Apply-HoneyTheme -Root $ctl }
  }
}

# ----- 상태줄 색 층 (2026-11-12 다크 모드 - 설계 v3 2.4 · 사용자 결정 ⑤ '나') -----
# 상태줄('대기 중' · 정지 사유 줄)의 색 대입문(런타임 38줄 + 생성 1 + 시작 1)은 글자를 그대로 두고, ForeColorChanged 처리기 하나가
# ① 대입된 색을 '의미'로 기록하고(전환 때 되살리는 근거 - 테마 일괄 적용이 Label 을 기본 글자색으로 덮어도 의미는 남음) ② 다크일 때만
# 어두운 바탕에서 읽히는 밝은 짝으로 다시 칠합니다. 라이트는 기록만 해서 화소가 지금과 같습니다(계약 L).
# 상태줄 색을 읽는 코드는 0건이라(대입뿐) 층이 판정을 바꾸지 않고, 대입문 원문 단언 · 이름 비교 · 스텁 테스트도 그대로입니다
$script:statusColorMeaning = 'Title'   # 층이 기록한 의미 - 'Title'(섹션 제목색 = '대기 중') 또는 대입된 색 그대로
$script:statusLayerBusy = $false       # 재진입 가드 - 다크에서 처리기가 다시 칠하면 같은 이벤트가 한 번 더 옵니다
$script:statusLayerError = $null       # 처리기 예외 원인 - 상태 색 대입마다 불려 매번 쓰면 로그가 넘치므로 첫 1회만 [경고]

function Get-StatusDisplayColor {
  # 상태줄 의미 색 → 칠할 색 (순수 - 진리표 대상). 라이트는 그대로(항등), 다크는 어두운 바탕에서 안 읽히는 이름 색 4개만 밝은 짝으로:
  # Firebrick(오류 정지) → 로그 [오류] 줄 색 255,110,110 · ForestGreen(실행 중 · 안전 중지 취소) → LightGreen · SteelBlue(정상 정지) → SkyBlue ·
  # DimGray(정지 공통) → 다크 흐린 글자색. DarkOrange(안전 중지 예약) · 섹션 제목색('대기 중') · 그 밖의 색은 그대로 (사용자 결정 ⑤ - 시안_8)
  param([System.Drawing.Color]$Color, [string]$Theme)
  if (($Theme -ne 'dark') -or (-not $Color.IsNamedColor)) { return $Color }
  if ($Color.Name -eq 'Firebrick') { return [System.Drawing.Color]::FromArgb(255, 110, 110) }
  if ($Color.Name -eq 'ForestGreen') { return [System.Drawing.Color]::LightGreen }
  if ($Color.Name -eq 'SteelBlue') { return [System.Drawing.Color]::SkyBlue }
  if ($Color.Name -eq 'DimGray') { return $script:themeMuted }
  return $Color
}

function Invoke-StatusColorChanged {
  # 상태줄 ForeColorChanged 처리기 (등록은 시작 갱신 직전 최상위 1곳). 들어온 색을 의미로 기록하고 다크일 때만 밝은 짝을 다시 칠합니다.
  # 기록 규칙: 이름 색 5개(Firebrick · ForestGreen · SteelBlue · DimGray · DarkOrange) → 그 색(이름 유지), 지금 섹션 제목색과 같은 값 → 'Title',
  # 그 밖(일괄 적용의 기본 글자색 등) → 그 색. 다시 칠하면 같은 이벤트가 또 오므로 재진입 가드부터 둡니다(try/finally 로 반드시 풂).
  # 예외는 여기서 멈춥니다 - 처리기 밖으로 새면 모달 오류 창이 떠 메시지 루프가 멈춥니다(타이머 처리기 관측과 같은 경로).
  # 첫 1회만 [경고] 를 남기고(로그 호출도 감쌈) 원인은 statusLayerError 에 둡니다 - 빈 catch 는 유일한 신호를 숨깁니다
  try {
    if ($script:statusLayerBusy) { return }
    $script:statusLayerBusy = $true
    try {
      $incomingColor = $lblStatus.ForeColor
      if ($incomingColor.IsNamedColor -and (@('Firebrick', 'ForestGreen', 'SteelBlue', 'DimGray', 'DarkOrange') -contains $incomingColor.Name)) {
        $script:statusColorMeaning = $incomingColor
      } elseif ($incomingColor.ToArgb() -eq $script:themeTitle.ToArgb()) {
        $script:statusColorMeaning = 'Title'
      } else {
        $script:statusColorMeaning = $incomingColor
      }
      if ($script:uiTheme -eq 'dark') {
        $displayColor = Get-StatusDisplayColor -Color $incomingColor -Theme 'dark'
        if ($displayColor.ToArgb() -ne $incomingColor.ToArgb()) { $lblStatus.ForeColor = $displayColor }
      }
    } finally { $script:statusLayerBusy = $false }
  } catch {
    $isFirstLayerError = ($null -eq $script:statusLayerError)
    $script:statusLayerError = $_.Exception.Message
    if ($isFirstLayerError) {
      try { Add-GuiLog "[경고] 상태줄 색 표시 층 처리 중 예외 (이후 예외는 기록하지 않음): $($script:statusLayerError)" } catch { }
    }
  }
}

function Get-StatusColorMeaning {
  # 상태줄의 지금 의미('Title' 또는 색) - 층 처리기가 기록한 값 그대로입니다. 전환 트랜잭션이 바꾸기 전에 한 번만 읽습니다
  return $script:statusColorMeaning
}

function Restore-StatusColorMeaning {
  # 잡아 둔 의미를 지금 팔레트로 되살립니다: 'Title' → 지금 섹션 제목색, 색 → 그 색 그대로(이름 색이면 이름 유지).
  # 대입이 층 처리기를 지나므로 다크면 처리기가 밝은 짝으로 칠하고 의미도 다시 기록합니다
  param($Meaning)
  if (($Meaning -is [string]) -and ($Meaning -eq 'Title')) {
    $lblStatus.ForeColor = $script:themeTitle
    return
  }
  $lblStatus.ForeColor = $Meaning
}

function Get-ToggleColorMeaning {
  # 토글 글자색 → 의미 (지금 팔레트 기준 값 비교): 기본 글자 'Text' · 눌린 토글 글자 'TabOnText' · 꿀색 위 글자 'HoneyInk'(경고 배지),
  # 그 밖(오류 배지 흰색 등 팔레트 밖 색)은 그 색 그대로. 시작 때 테마 일괄 적용이 눌린 토글 글자를 기본 글자색으로 덮은 잔상('Text')과
  # 누른 뒤의 눌린 글자('TabOnText')를 구분해 두어야 왕복한 라이트 화면이 전환 전과 같게 돌아옵니다
  param([System.Drawing.Color]$Color)
  $toggleArgb = $Color.ToArgb()
  if ($toggleArgb -eq $script:themeText.ToArgb()) { return 'Text' }
  if ($toggleArgb -eq $script:themeTabOnText.ToArgb()) { return 'TabOnText' }
  if ($toggleArgb -eq $script:themeHoneyInk.ToArgb()) { return 'HoneyInk' }
  return $Color
}

function Resolve-ToggleColorMeaning {
  # 토글 의미 → 지금 팔레트의 색 (Get-ToggleColorMeaning 의 짝). 색이면 그 색 그대로
  param($Meaning)
  if ($Meaning -is [string]) {
    if ($Meaning -eq 'TabOnText') { return $script:themeTabOnText }
    if ($Meaning -eq 'HoneyInk') { return $script:themeHoneyInk }
    return $script:themeText
  }
  return $Meaning
}

function Get-ThemeRestoreState {
  # 전환 직전(지금 팔레트 기준)의 의미를 hashtable 1개로 잡습니다 - 배열이면 파이프라인에서 풀려 받는 모양이 달라집니다(규칙 3).
  # 상태줄(층 기록) · 토글 6개 글자 · 냥코인 카드 모양 · 배지 시작 잔상 표시. 테마 일괄 적용이 이 넷을 덮고, 지금은 시작 때만 다시
  # 칠해 안 드러날 뿐이라 전환하면 왕복해도 원래대로 안 돌아옵니다. 잡는 곳은 Invoke-ThemeSwitch (1) 한 곳뿐입니다 - 갱신 도중에 다시 잡으면
  # 일괄 적용이 덮은 부분 도색을 의미로 오인합니다
  return @{
    Status          = (Get-StatusColorMeaning)
    Toggles         = @{
      chkTabSettings = (Get-ToggleColorMeaning -Color $chkTabSettings.ForeColor)
      chkTabLog      = (Get-ToggleColorMeaning -Color $chkTabLog.ForeColor)
      chkCrRandom    = (Get-ToggleColorMeaning -Color $chkCrRandom.ForeColor)
      chkAcrRandom   = (Get-ToggleColorMeaning -Color $chkAcrRandom.ForeColor)
      chkDcrRandom   = (Get-ToggleColorMeaning -Color $chkDcrRandom.ForeColor)
      chkLcrRandom   = (Get-ToggleColorMeaning -Color $chkLcrRandom.ForeColor)
    }
    NyanCard        = $(if ($btnEtcNyanCard.FlatAppearance.BorderSize -eq 2) { 'Selected' } else { 'General' })
    BadgeAfterimage = [bool]$script:logBadgeStartAfterimage
  }
}

function Restore-ThemeState {
  # 잡아 둔 의미를 새 팔레트로 되살립니다 (갱신 10번 - 토글 스타일 · 리스트 · '시작 중…' 재칠 뒤). 순서 = 상태줄 → 토글 6 → 냥코인 카드 →
  # 배지 잔상: 토글 · 카드는 7번이 칠한 값을 의미대로 덮어야 하고, 배지 잔상은 토글 되살리기가 칠한 로그 토글 글자를 다시 덮어야 합니다.
  # 카드는 'Selected' 일 때만 선택 모양을 칠합니다('General' 은 일괄 적용의 일반 모양 + 굵은 글꼴 그대로 - 시작 잔상과 같은 모양).
  # 잔상이면 다크 = 배지 글자색(오류 흰색 / 경고 꿀색 위 글자), 라이트 = 기본 글자색(시작 화면 그대로)
  param($State)
  Restore-StatusColorMeaning -Meaning $State.Status
  $chkTabSettings.ForeColor = Resolve-ToggleColorMeaning -Meaning $State.Toggles['chkTabSettings']
  $chkTabLog.ForeColor = Resolve-ToggleColorMeaning -Meaning $State.Toggles['chkTabLog']
  $chkCrRandom.ForeColor = Resolve-ToggleColorMeaning -Meaning $State.Toggles['chkCrRandom']
  $chkAcrRandom.ForeColor = Resolve-ToggleColorMeaning -Meaning $State.Toggles['chkAcrRandom']
  $chkDcrRandom.ForeColor = Resolve-ToggleColorMeaning -Meaning $State.Toggles['chkDcrRandom']
  $chkLcrRandom.ForeColor = Resolve-ToggleColorMeaning -Meaning $State.Toggles['chkLcrRandom']
  if ($State.NyanCard -eq 'Selected') { Update-EtcNyanCardStyle }
  $script:logBadgeStartAfterimage = [bool]$State.BadgeAfterimage
  if ($script:logBadgeStartAfterimage) {
    $chkTabLog.ForeColor = $(if ($script:uiTheme -eq 'dark') { Get-LogBadgeTextColor } else { $script:themeText })
  }
}

function Invoke-DwmTitleBarAttribute {
  # 제목줄 어두운 모드 속성(DWM 속성 20) 대입 - 운영체제 함수를 부르는 유일한 곳입니다(회귀 테스트가 이 함수를 바꿔 끼워 반환값을 넣음).
  # 값 1 = 어둡게, 0 = 기본(밝게). 반환은 HRESULT(0 = 성공)
  param([IntPtr]$Handle, [int]$Value)
  $attributeValue = $Value
  return [Win32.WindowProbe]::DwmSetWindowAttribute($Handle, 20, [ref]$attributeValue, 4)
}

function Set-TitleBarTheme {
  # 제목줄 색을 지금 모드에 맞춥니다 (갱신 11번 - 다크 시작 · 전환 · 되돌림. 라이트 시작은 부르지 않음: 기본값 0 이 지금 화면).
  # 반환값 0 이 아니면(HRESULT 실패) 예외가 아니므로 전환은 성공으로 치고 되돌리지 않습니다 - 나머지 화면은 이미 바뀌었고, 감싼 [경고] 1줄이
  # 신호입니다. 떠 있는 창의 제목줄이 바로 다시 그려지는지는 실기 판정 대상입니다(D13 - 출시 조건)
  param([bool]$Dark)
  $titleBarResult = Invoke-DwmTitleBarAttribute -Handle $form.Handle -Value ([int]$Dark)
  if ($titleBarResult -ne 0) { try { Add-GuiLog ('[경고] 제목줄 색을 바꾸지 못했습니다 (0x{0:X8})' -f $titleBarResult) } catch { } }
}

# ----- 다크 입력 칸 통일 (2026-11-14 다크 모드 - 사용자 요청 '숫자 · 시간 · 목록 칸을 같은 색으로, 잠겨도 같은 색' · 설계 v3 7.13) -----
# 다크에서 숫자 칸은 어두운데 시간 칸(시간 지정)과 목록 칸(난이도처럼 고르는 칸)은 흰색으로 남고, 잠긴 숫자 칸의 글자는 어두운 회색이었습니다
# (2026-11-14 다크 패널 그림 - 바탕 23,23,26 위 109 회색 3.4:1). 색 속성으로는 못 바꿉니다:
#   ① 시간 칸(DateTimePicker)은 색 속성을 받지 않는 윈도우 공용 컨트롤이고 테마 일괄 적용의 대상도 아닙니다
#   ② 목록 칸(DropDownList)은 닫힌 칸을 윈도우 테마가 그려, 바탕색이 펼친 목록에만 먹습니다
#   ③ 잠긴 글자 칸의 글자는 윈도우가 회색(GrayText)으로 그립니다 - 바탕만 먹고 글자색 지정은 무시됩니다
# 방법: 그 칸의 창에 장치(HoneyInputRecolor)를 하나 얹어, 컨트롤이 스스로 그린 그림을 받아 색만 바꿔 다시 그립니다(윈도우 종이색 → 입력 바탕 ·
# 잉크색 → 기본 글자. 시간 · 목록 칸은 그 위에 숫자 칸과 같은 색의 테두리 1px). 입력 · 포커스 · 배치 · Enabled 는 건드리지 않습니다.
# 장치는 처음 다크로 갈 때 만들고 라이트에서는 꺼 둡니다 - 꺼진 장치는 모든 메시지를 그대로 넘겨 화소가 그대로입니다(계약 L).
# 라이트만 쓰는 실행은 장치를 만들지도 형식을 컴파일하지도 않습니다(부르는 곳이 전체 갱신의 8a 한 곳 - 시작 갱신은 부르지 않음).
# 적용에 실패해도 다크 전환은 계속합니다 - 그 칸들만 윈도우 기본 모양으로 남고 [경고] 1줄이 신호입니다(제목줄과 같은 급의 기능 저하).
# 그대로 두는 것: 위아래 단추(▲▼) · 리스트 머리글 · 스크롤바 · 안내 창 · 승인 코드 칸 · 펼친 목록(이미 어두움) · 라이트 모드 전부(잠긴 칸 글자의 윈도우 회색 포함).
# 목록 칸은 한 창 전체를 다시 칠해 그 안의 ▼ 도 함께 바뀝니다(사용자가 고른 시험 창 그림의 모양)
$script:inputRecolorPainters = $null         # 처음 다크로 갈 때 만든 장치 목록(@{ Kind; Painter }) - 스크립트 범위에 잡아 두어 수거되지 않게. $null = 만든 적 없음
$script:inputRecolorError = $null            # 첫 실패 원인 - [경고] 는 첫 1회만
$script:inputRecolorPendingWarning = $null   # 갱신 도중 생긴 경고 글자 - 갱신 맨 끝(12)에서 기록 (8a 에서 바로 쓰면 10번이 배지를 덮음)

function Get-InputRecolorTypeSource {
  # 장치의 C# 원문 (작은따옴표 here-string - 글자 그대로). 형식을 올리는 곳(Initialize-InputRecolor)과 회귀 테스트가 같은 원문을 씁니다 -
  # 테스트는 이 글자를 그대로 컴파일하고, 그리는 자리에 예외를 넣은 사본도 이 글자에서 만듭니다.
  # Add-Type 의 컴파일러(C# 5) 문법까지만 씁니다 - ?. · 문자열 보간 · 식 본문 멤버 · out var 는 컴파일되지 않습니다
  return @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

// 컨트롤이 스스로 그린 그림을 받아 색만 바꿔 다시 그리는 장치 (다크 입력 칸 통일 - 설계 v3 7.13).
// 붙는 컨트롤의 창 핸들에 창 프로시저를 하나 더 얹어 WM_PAINT · WM_PRINTCLIENT 만 가로챕니다. 원래 프로시저에는 WM_PRINTCLIENT 를 보내
// 메모리 비트맵에 그리게 하고, 그 비트맵을 채널별 1차식(ColorMatrix)으로 색을 바꿔 그립니다. 입력 · 포커스 · 배치 · Enabled 는 건드리지 않습니다.
// 꺼져 있거나(Active 거짓) 지금 상태의 색 대응이 없으면 모든 메시지를 그대로 넘깁니다 - 라이트 화면은 화소가 그대로입니다(계약 L).
// 넘길 때는 붙기 직전의 창 프로시저로 직접 넘깁니다(Pass) - 사이에 얹힌 서브클래스(숫자 칸 글자 자리의 말풍선 중계 등)를 건너뛰지 않게(설계 v3 7.14).
// 예외는 어느 경로에서도 밖으로 내지 않습니다(창 프로시저 · 핸들 생성 처리기 · 알림 예약 · 알림 본문). 핸들 생성 처리기 · 알림 본문에서 새면 그 컨트롤의
// 창 프로시저가 받아 모달 오류 창을 띄워 무인 운용이 멈추고, 이 장치의 창 프로시저에서 새면 조용히 삼켜져(NativeWindow 의 기본 처리는 비어 있음) 그 칸이
// 못 그려진 채 남습니다. 고장은 Fault 한 곳으로 모읍니다: 첫 오류를 적고 장치를 끄고 알림을 한 번만 예약합니다
public sealed class HoneyInputRecolor : NativeWindow {
    [StructLayout(LayoutKind.Sequential)]
    struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    struct PAINTSTRUCT {
        public IntPtr hdc; public int fErase; public RECT rcPaint; public int fRestore; public int fIncUpdate;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst = 32)] public byte[] rgbReserved;
    }
    [DllImport("user32.dll")] static extern IntPtr BeginPaint(IntPtr hwnd, out PAINTSTRUCT ps);
    [DllImport("user32.dll")] static extern bool EndPaint(IntPtr hwnd, ref PAINTSTRUCT ps);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr hwnd, uint command);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] static extern int MapWindowPoints(IntPtr from, IntPtr to, ref RECT rect, int count);
    [DllImport("user32.dll")] static extern bool InvalidateRect(IntPtr hwnd, IntPtr rect, bool erase);
    [DllImport("gdi32.dll")] static extern int ExcludeClipRect(IntPtr hdc, int left, int top, int right, int bottom);
    // 창 프로시저 읽기 · 바꾸기 · 부르기 - 64비트 이름만 씁니다(exe 는 AnyCPU 라 64비트 윈도우에서 64비트로 돕니다. 32비트로 돌면 붙이기 전의 읽기가
    // 실패해 그 칸만 윈도우 기본 모양으로 남습니다 - 관측 없는 분기는 넣지 않음)
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW", SetLastError = true)] static extern IntPtr GetWindowLongPtr(IntPtr hwnd, int index);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW", SetLastError = true)] static extern IntPtr SetWindowLongPtr(IntPtr hwnd, int index, IntPtr value);
    [DllImport("user32.dll", EntryPoint = "CallWindowProcW")] static extern IntPtr CallWindowProc(IntPtr proc, IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr hwnd);

    const int WM_PAINT = 0x000F, WM_PRINTCLIENT = 0x0318, PRF_CLIENT = 4, PRF_ERASEBKGND = 8;
    const uint GW_CHILD = 5, GW_HWNDNEXT = 2;
    const int GWLP_WNDPROC = -4;

    // 떼지 못하고 꺼진 채 붙어 남은 장치(Detach 가 거짓) - 수거되면 창 프로시저에 걸린 대리자가 사라지므로 붙잡아 둡니다. 목록에서 빼는 곳은 없습니다 -
    // 창이 없어진 뒤에도 프로세스가 끝날 때까지 남고, 그 장치의 주인 · 붙는 컨트롤도 함께 붙잡힙니다(그 컨트롤들은 어차피 패널 수명 동안 살아 있음)
    static readonly List<HoneyInputRecolor> retained = new List<HoneyInputRecolor>();

    readonly Control owner;    // Enabled 를 읽는 컨트롤 (숫자 칸은 NumericUpDown 자신)
    readonly Control target;   // 창 핸들을 가로채는 컨트롤 (시간 · 목록 칸은 자신, 숫자 칸은 안쪽 글자 칸)
    bool busy;                 // 그리는 동안(Render) 참 - 그사이 이 창에 다시 들어오는 그리기 메시지(컨트롤이 자기 창에 다시 보내는 것 - 창 프로시저 사슬의
                               // 맨 위로 들어옴)는 맡지 않고 넘깁니다. 우리가 보내는 그림 받기는 넘기기(Pass)로 붙기 직전의 창 프로시저에 바로 가 이 장치를 지나지 않습니다
    bool faultNotified;
    IntPtr chainProc;          // 이 장치가 붙기 직전의 창 프로시저 - 맡지 않는 메시지와 그림 받기는 모두 이리로 넘깁니다(Pass)
    IntPtr selfProc;           // 이 장치의 창 프로시저(붙은 직후 읽음) - 떼기 전에 이 장치가 맨 위인지 볼 때 씁니다

    public bool Active;                      // 다크일 때만 참
    public ColorMatrix EnabledMatrix;        // 안 잠긴 동안의 색 대응 (null = 그대로 통과)
    public ColorMatrix DisabledMatrix;       // 잠긴 동안의 색 대응 (null = 그대로 통과)
    public Color BorderColor = Color.Empty;  // 비어 있지 않으면 결과 위에 1px 테두리를 덧그립니다
    public int PaintCount;                   // 화면 그리기(WM_PAINT)를 다시 칠한 횟수
    public int PrintCount;                   // 그림 받기(WM_PRINTCLIENT)를 다시 칠한 횟수
    public string LastError = "";            // 첫 오류 (형식 이름: 메시지)
    public Action FaultCallback;             // 첫 고장 때 주인 컨트롤의 메시지 루프에서 한 번 부를 알림

    public HoneyInputRecolor(Control owner, Control target) {
        this.owner = owner;
        this.target = target;
        // 핸들을 억지로 만들지 않습니다 - 아직 안 보인 화면의 컨트롤은 핸들이 생길 때 붙습니다. 다시 만들어질 때도 같은 처리기가 다시 붙입니다
        target.HandleCreated += OnTargetHandleCreated;
        if (target.IsHandleCreated) { Attach(); }
    }

    public Control Owner { get { return owner; } }
    public Control Target { get { return target; } }
    public bool IsAttached { get { return Handle != IntPtr.Zero; } }
    public IntPtr ChainProc { get { return chainProc; } }   // 테스트 · 진단용
    public IntPtr SelfProc { get { return selfProc; } }     // 테스트 · 진단용

    void OnTargetHandleCreated(object sender, EventArgs e) { Attach(); }

    void Attach() {
        try {
            // 앞 핸들에 아직 붙어 있으면 먼저 풉니다(ReleaseIfTop): 그 창이 없어졌으면(WM_NCDESTROY 를 못 받은 경우) 맨 위 확인 없이 표에서만 빼고,
            // 아직 살아 있는 창에서 이 장치가 맨 위가 아니면 건드리지 않고 이번 붙이기를 그만둡니다(고장 처리)
            if (!ReleaseIfTop()) { throw new InvalidOperationException("앞 창에서 떼지 못해 새 창에 붙지 않았습니다(그 창의 맨 위가 아님)"); }
            // 붙기 직전의 창 프로시저를 먼저 읽습니다 - AssignHandle 뒤에 읽으면 이 장치 자신이라 넘기기가 끝없이 자신을 부릅니다. 못 읽으면 붙지 않습니다
            IntPtr handle = target.Handle;
            IntPtr below = GetWindowLongPtr(handle, GWLP_WNDPROC);
            if (below == IntPtr.Zero) { throw new InvalidOperationException("창 프로시저를 읽지 못했습니다 (오류 " + Marshal.GetLastWin32Error() + ")"); }
            chainProc = below;
            AssignHandle(handle);
            selfProc = GetWindowLongPtr(handle, GWLP_WNDPROC);
        } catch (Exception ex) { Fault(ex); }
    }

    // 맡지 않는 메시지를 넘깁니다 - 붙기 직전의 창 프로시저로 직접. NativeWindow 의 기본 넘기기(base.WndProc → DefWndProc)는 같은 핸들에 먼저 붙은
    // 관리 창(컨트롤 자신)이 있으면 그 창을 바로 불러 그 사이에 얹힌 서브클래스를 건너뜁니다 - 숫자 칸에 건 말풍선은 안쪽 글자 칸을 서브클래스해
    // 마우스를 중계받으므로, 핸들이 있는 칸에 나중에 붙으면 그 칸의 말풍선이 끊겼습니다(2026-11-14 헤드리스 탐침 - 설계 v3 7.14)
    void Pass(ref Message m) {
        if (chainProc == IntPtr.Zero) { base.WndProc(ref m); return; }
        m.Result = CallWindowProc(chainProc, m.HWnd, m.Msg, m.WParam, m.LParam);
    }

    // 이 장치가 맨 위일 때만 창 프로시저에서 빠지고 붙기 전 창 프로시저로 다시 잇습니다. NativeWindow 의 되돌림(ReleaseHandle)은 맨 위일 때 컨트롤
    // 자신의 프로시저로 돌려 사이의 서브클래스(말풍선 중계)를 잘라 내고, 맨 위가 아닐 때는 창 프로시저를 DefWindowProc 로 끊습니다 - 그래서 맨 위가 아니면
    // 건드리지 않습니다. 창이 이미 없어진 핸들은 되돌릴 것이 없어 표에서만 뺍니다. 반환: 붙어 있지 않게 됐으면 참, 맨 위가 아니라 그대로 두었으면 거짓
    bool ReleaseIfTop() {
        IntPtr handle = Handle;
        if (handle == IntPtr.Zero) { return true; }
        bool alive = IsWindow(handle);
        if (alive && GetWindowLongPtr(handle, GWLP_WNDPROC) != selfProc) { return false; }
        IntPtr below = chainProc;
        ReleaseHandle();
        chainProc = IntPtr.Zero;
        selfProc = IntPtr.Zero;
        if (alive && below != IntPtr.Zero && GetWindowLongPtr(handle, GWLP_WNDPROC) != below) {
            SetWindowLongPtr(handle, GWLP_WNDPROC, below);
            if (GetWindowLongPtr(handle, GWLP_WNDPROC) != below) { throw new InvalidOperationException("붙기 전 창 프로시저로 되돌리지 못했습니다 (오류 " + Marshal.GetLastWin32Error() + ")"); }
        }
        return true;
    }

    // 장치를 뗍니다 (만들다 만 장치의 뒷정리용 - 제품에서 부르는 곳은 Initialize-InputRecolor 의 실패 정리 한 곳). 핸들 생성 구독을 끊고, 맨 위일 때만
    // 창 프로시저에서 빠집니다(ReleaseIfTop). 맨 위가 아니면 꺼진 채 붙어 남고(넘기기는 Pass 라 사이의 서브클래스를 건너뛰지 않음), 이 객체를 정적 목록
    // (retained)에 넣어 프로세스가 끝날 때까지 붙잡아 둡니다(빼는 곳 없음). 반환: 떼었으면 참, 붙은 채 남았으면 거짓. 예외를 내지 않습니다
    public bool Detach() {
        Active = false;
        try { target.HandleCreated -= OnTargetHandleCreated; } catch (Exception) { }
        try {
            if (ReleaseIfTop()) { return true; }
        } catch (Exception ex) {
            if (LastError.Length == 0) { LastError = ex.GetType().Name + ": " + ex.Message; }
            if (Handle == IntPtr.Zero) { return true; }
        }
        lock (retained) { if (!retained.Contains(this)) { retained.Add(this); } }
        return false;
    }

    // 고장 처리(한 곳): 첫 오류를 적고 이 장치를 끕니다(이후 모든 메시지를 그대로 넘김). 알림은 그리는 도중에 부르지 않고 주인 컨트롤의
    // 메시지 루프에 한 번만 예약합니다 - 예약이 실패해도(핸들 없음 등) 예외를 내지 않고, 오류 글자는 LastError 에 남습니다
    void Fault(Exception ex) {
        if (LastError.Length == 0) { LastError = ex.GetType().Name + ": " + ex.Message; }
        Active = false;
        if (faultNotified || FaultCallback == null) { return; }
        faultNotified = true;
        try {
            if (owner.IsHandleCreated) { owner.BeginInvoke(new Action(NotifyFault)); }
        } catch (Exception) { }
    }

    // 예약된 알림 본문 - 알림 대리자 안의 예외도 여기서 멈춥니다
    void NotifyFault() {
        try {
            Action callback = FaultCallback;
            if (callback != null) { callback(); }
        } catch (Exception) { }
    }

    // 두 점 대응: 원본 A → 목표 A, 원본 B → 목표 B 가 되는 채널별 1차식. 두 원본의 채널 값이 같으면 그 채널은 평행 이동만 합니다
    public static ColorMatrix TwoPoint(Color sourceA, Color targetA, Color sourceB, Color targetB) {
        int[] sa = { sourceA.R, sourceA.G, sourceA.B }, ta = { targetA.R, targetA.G, targetA.B };
        int[] sb = { sourceB.R, sourceB.G, sourceB.B }, tb = { targetB.R, targetB.G, targetB.B };
        float[] scale = new float[3];
        float[] offset = new float[3];
        for (int i = 0; i < 3; i++) {
            scale[i] = (sb[i] == sa[i]) ? 1f : (float)(tb[i] - ta[i]) / (float)(sb[i] - sa[i]);
            offset[i] = (ta[i] - scale[i] * sa[i]) / 255f;
        }
        ColorMatrix matrix = new ColorMatrix();
        matrix.Matrix00 = scale[0]; matrix.Matrix11 = scale[1]; matrix.Matrix22 = scale[2];
        matrix.Matrix40 = offset[0]; matrix.Matrix41 = offset[1]; matrix.Matrix42 = offset[2];
        return matrix;
    }

    protected override void WndProc(ref Message m) {
        // WM_PAINT 는 그릴 대상(DC)을 인자로 받지 않은 보통의 것만 맡습니다 - DC 를 받아 오는 호출은 그 DC 에 그려야 하므로 그대로 넘깁니다
        bool screenPaint = (m.Msg == WM_PAINT && m.WParam == IntPtr.Zero);
        bool printPaint = (m.Msg == WM_PRINTCLIENT);
        if (Active && !busy && (screenPaint || printPaint)) {
            ColorMatrix matrix = null;
            try { matrix = owner.Enabled ? EnabledMatrix : DisabledMatrix; } catch (Exception ex) { Fault(ex); }
            if (matrix != null) {
                if (screenPaint) {
                    // 화면 그리기: BeginPaint 가 갱신 영역을 소비하므로, 실패하면 원래 프로시저에 넘겨도 그릴 영역이 남지 않습니다.
                    // 그래서 장치를 끄고 이 메시지는 여기서 끝낸 뒤 다시 그리기를 요청합니다 - 다음 WM_PAINT 는 (꺼졌으므로) 원래 프로시저가 그립니다
                    bool painted = false;
                    busy = true;
                    try {
                        PAINTSTRUCT ps;
                        IntPtr hdc = BeginPaint(Handle, out ps);
                        try { Render(hdc, matrix, true); painted = true; }
                        finally { EndPaint(Handle, ref ps); }
                    } catch (Exception ex) {
                        Fault(ex);
                    } finally { busy = false; }
                    if (painted) { PaintCount++; }
                    else { try { InvalidateRect(Handle, IntPtr.Zero, true); } catch (Exception) { } }
                    m.Result = IntPtr.Zero;
                    return;
                }
                // 그림 받기: 실패하면 받은 DC 그대로 원래 프로시저에 넘깁니다
                bool printed = false;
                busy = true;
                try { Render(m.WParam, matrix, false); printed = true; }
                catch (Exception ex) { Fault(ex); }
                finally { busy = false; }
                if (printed) {
                    PrintCount++;
                    m.Result = IntPtr.Zero;
                    return;
                }
            }
        }
        Pass(ref m);
    }

    void Render(IntPtr targetDc, ColorMatrix matrix, bool excludeChildren) {
        RECT client;
        GetClientRect(Handle, out client);
        int width = client.Right - client.Left, height = client.Bottom - client.Top;
        if (width <= 0 || height <= 0) { return; }
        using (Bitmap bitmap = new Bitmap(width, height, PixelFormat.Format32bppRgb)) {
            using (Graphics graphics = Graphics.FromImage(bitmap)) {
                IntPtr memoryDc = graphics.GetHdc();
                try {
                    // 컨트롤이 제 모양을 메모리 비트맵에 그립니다 (붙기 직전의 창 프로시저로 - 이 장치를 거치지 않으므로 다시 가로채지 않음)
                    Message print = Message.Create(Handle, WM_PRINTCLIENT, memoryDc, (IntPtr)(PRF_CLIENT | PRF_ERASEBKGND));
                    Pass(ref print);
                } finally { graphics.ReleaseHdc(memoryDc); }
            }
            if (excludeChildren) {
                // 자식 창(시간 칸의 위아래 단추)은 제 그림 그대로 둡니다 - 그 자리는 우리가 덮지 않습니다
                IntPtr child = GetWindow(Handle, GW_CHILD);
                while (child != IntPtr.Zero) {
                    if (IsWindowVisible(child)) {
                        RECT childRect;
                        GetWindowRect(child, out childRect);
                        MapWindowPoints(IntPtr.Zero, Handle, ref childRect, 2);
                        ExcludeClipRect(targetDc, childRect.Left, childRect.Top, childRect.Right, childRect.Bottom);
                    }
                    child = GetWindow(child, GW_HWNDNEXT);
                }
            }
            using (Graphics canvas = Graphics.FromHdc(targetDc))
            using (ImageAttributes attributes = new ImageAttributes()) {
                attributes.SetColorMatrix(matrix);
                canvas.DrawImage(bitmap, new Rectangle(0, 0, width, height), 0, 0, width, height, GraphicsUnit.Pixel, attributes);
                if (!BorderColor.IsEmpty) {
                    using (Pen pen = new Pen(BorderColor)) { canvas.DrawRectangle(pen, 0, 0, width - 1, height - 1); }
                }
            }
        }
    }
}
'@
}

function Get-InputRecolorTargets {
  # 다시 칠할 칸 찾기 - 컨트롤 나무를 읽기만 해서 대상 목록을 냅니다 (열거용 반환 - 호출부가 @() 로 받음 · 규칙 3). 대상 1개 = @{ Kind; Owner; Target }:
  # 시간 칸(DateTimePicker) · 닫힌 채 고르는 목록 칸(ComboBox 가운데 DropDownList 만) = 자신이 주인이자 대상. 숫자 칸(NumericUpDown) = 주인은 자신
  # (Enabled 를 읽는 곳), 대상은 안쪽 글자 칸(잠긴 글자를 그리는 창 - 위아래 단추는 대상이 아니고, 숫자 칸 안으로 더 내려가지 않음).
  # 그 밖의 컨트롤은 자식이 있으면 내려갑니다. 핸들을 만들지 않습니다(Handle 을 읽지 않음) - 다크 시작은 창을 띄우기 전에 이 함수를 타고,
  # 아직 안 보인 화면의 컨트롤은 핸들이 생길 때 장치가 스스로 붙습니다
  param([System.Windows.Forms.Control]$Root)
  $recolorTargets = New-Object System.Collections.ArrayList
  foreach ($recolorControl in @($Root.Controls)) {
    if ($recolorControl -is [System.Windows.Forms.DateTimePicker]) {
      [void]$recolorTargets.Add(@{ Kind = 'picker'; Owner = $recolorControl; Target = $recolorControl })
    } elseif ($recolorControl -is [System.Windows.Forms.ComboBox]) {
      if ($recolorControl.DropDownStyle -eq [System.Windows.Forms.ComboBoxStyle]::DropDownList) {
        [void]$recolorTargets.Add(@{ Kind = 'combo'; Owner = $recolorControl; Target = $recolorControl })
      }
    } elseif ($recolorControl -is [System.Windows.Forms.NumericUpDown]) {
      foreach ($recolorInner in @($recolorControl.Controls)) {
        if ($recolorInner -is [System.Windows.Forms.TextBox]) {
          [void]$recolorTargets.Add(@{ Kind = 'numeric'; Owner = $recolorControl; Target = $recolorInner })
          break
        }
      }
    } elseif ($recolorControl.Controls.Count -gt 0) {
      foreach ($nestedTarget in @(Get-InputRecolorTargets -Root $recolorControl)) { [void]$recolorTargets.Add($nestedTarget) }
    }
  }
  return $recolorTargets.ToArray()
}

function Get-InputRecolorBorderColor {
  # 시간 · 목록 칸에 덧그릴 테두리색 = 윈도우 테마가 글자 칸 테두리에 쓰는 색 (이 PC 171,173,179 - 숫자 칸 테두리 실측과 같음 · 2026-11-14 시험 창).
  # 숫자 칸은 윈도우가 그린 테두리를 그대로 두므로, 같은 값을 읽어 와야 세 칸의 테두리가 같아집니다
  return [System.Windows.Forms.VisualStyles.VisualStyleInformation]::TextControlBorder
}

function Get-InputRecolorPlan {
  # 칸 종류 → 지금 팔레트의 색 대응 (hashtable 1개: 안 잠긴 동안의 대응 · 잠긴 동안의 대응 · 덧그릴 테두리색 - 설계 v3 7.13 의 표).
  # 대응은 장치의 두 점 대응(TwoPoint)입니다: 윈도우가 그 칸에 쓰는 종이색 → 입력 바탕 · 잉크색 → 기본 글자. 잠긴 칸은 잉크가 윈도우 회색(GrayText)이라
  # 그 색을 기본 글자로 보내 안 잠긴 칸과 같은 색이 됩니다(사용자 결정 '잠겨도 같은 색').
  # 종이색 254(잠긴 시간 칸) · 253(목록 칸) · 250(잠긴 목록 칸)은 윈도우 11 테마 실측입니다(2026-11-14 시험 창 - 흰색 255 · 253 기준으로 잠긴 칸을 대응하면
  # 바탕이 24,24,27 · 27,27,30 으로 어긋났음). 다른 테마에서는 바탕이 몇 단계 어긋날 수 있습니다 - 관측이 없어 방어는 넣지 않았습니다(규칙 8).
  # 시간 칸의 종이색은 지금 잠금이 아니라 그 칸의 핸들이 만들어질 때의 잠금을 따릅니다(2026-11-14 헤드리스 그림 - 안 잠긴 채 만들어진 칸은 뒤에 잠겨도 255,
  # 잠긴 채 만들어진 칸은 뒤에 풀려도 254 이고 글자만 지금 잠금을 따름. 2026-11-13 실기의 '시작 화면에 따라 255 또는 254 · 잠금과 무관' 관측과 같은 현상).
  # 장치는 그릴 때의 잠금으로 대응을 고르므로, 만들어진 뒤에 잠금이 바뀐 시간 칸(실행 중 잠금 · 커스텀 반복 선택)은 바탕이 한 단계 어긋납니다
  # (22,22,25 또는 24,24,27 - 글자는 정확히 기본 글자). 눈으로 구분되지 않는 차이라 그대로 둡니다(규칙 8). 목록 칸의 종이색은 지금 잠금을 따릅니다.
  # 숫자 칸은 안 잠긴 동안 대응이 없습니다($null = 장치가 그대로 통과 - 테마 일괄 적용이 이미 입력 바탕 · 기본 글자로 칠함). 잠기면 바탕은 제자리, 글자만 바꿉니다.
  # 테두리는 시간 · 목록 칸만 덧그립니다(숫자 칸은 빈 색 = 안 그림 - 윈도우가 그린 테두리 그대로).
  # 형식은 이름으로 찾습니다 - 형식 리터럴로 적으면 형식을 올리지 않는 실행(라이트만 쓰는 실행 · 스크립트의 형식 풀이 검사)에서 풀리지 않는 이름이 됩니다
  param([ValidateSet('picker', 'combo', 'numeric')][string]$Kind)
  $recolorType = 'HoneyInputRecolor' -as [type]
  $inkColor = [System.Drawing.SystemColors]::WindowText
  $lockedInkColor = [System.Drawing.SystemColors]::GrayText
  if ($Kind -eq 'picker') {
    return @{
      EnabledMatrix  = $recolorType::TwoPoint([System.Drawing.SystemColors]::Window, $script:themeInput, $inkColor, $script:themeText)
      DisabledMatrix = $recolorType::TwoPoint([System.Drawing.Color]::FromArgb(254, 254, 254), $script:themeInput, $lockedInkColor, $script:themeText)
      BorderColor    = (Get-InputRecolorBorderColor)
    }
  }
  if ($Kind -eq 'combo') {
    return @{
      EnabledMatrix  = $recolorType::TwoPoint([System.Drawing.Color]::FromArgb(253, 253, 253), $script:themeInput, $inkColor, $script:themeText)
      DisabledMatrix = $recolorType::TwoPoint([System.Drawing.Color]::FromArgb(250, 250, 250), $script:themeInput, $lockedInkColor, $script:themeText)
      BorderColor    = (Get-InputRecolorBorderColor)
    }
  }
  return @{
    EnabledMatrix  = $null
    DisabledMatrix = $recolorType::TwoPoint($script:themeInput, $script:themeInput, $lockedInkColor, $script:themeText)
    BorderColor    = [System.Drawing.Color]::Empty
  }
}

function Initialize-InputRecolor {
  # 장치 만들기 - 처음 다크로 갈 때 한 번입니다(Update-InputRecolor 가 목록이 없을 때만 부름). 형식 올리기(없을 때만 - 컴파일 약 130ms · 2026-11-14 시험 창)
  # → 대상 찾기 → 대상마다 장치를 만들고 고장 알림을 잇습니다. 셀 편집 콤보는 편집하는 동안만 표 안에 붙어 폼 아래에서 안 잡히므로 따로 더합니다
  # (편집 중이라 이미 잡혔으면 더하지 않음 - 같은 컨트롤에 장치가 둘 붙지 않게).
  # 목록은 전부 만든 뒤 한 번에 대입합니다. 도중에 실패하면 그때까지 만든 장치를 모두 뗀 뒤 다시 던집니다 - 목록이 $null 그대로라 다음 다크 전환이
  # 처음부터 다시 만들고, 떼어 두었으므로 같은 컨트롤에 두 번 붙지 않습니다. 떼기는 그 장치가 창 프로시저의 맨 위일 때만 됩니다 - 만든 직후라 늘 맨 위여서
  # 지금은 타지 않는 길이지만, 맨 위가 아니라 떼지 못하면(거짓) 그 장치는 꺼진 채 붙어 남아 넘기기만 하고 다음 다크 전환이 그 위에 장치를 하나 더 붙입니다.
  # 핸들을 억지로 만들지 않습니다 - 핸들이 아직 없는 컨트롤은 핸들이 생길 때 장치가 붙습니다(다크 시작은 창을 띄우기 전이라 전부 이 길).
  # 알려 둘 것: 핸들이 이미 있는 칸(아이콘으로 처음 다크로 갈 때)은 장치가 생성자 안에서 바로 붙습니다. 그때 붙이기가 실패하면 알림 대리자를 달기 전이라
  # [경고] 없이 그 칸만 윈도우 기본 모양으로 남습니다(오류 글자는 그 장치의 LastError 에 남음). 붙이기 실패는 관측된 적이 없어 따로 받지 않았습니다(규칙 8)
  if (-not ('HoneyInputRecolor' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition (Get-InputRecolorTypeSource)
  }
  $recolorTargets = @(Get-InputRecolorTargets -Root $form)
  $cellComboFound = $false
  foreach ($recolorTarget in $recolorTargets) {
    if ([object]::ReferenceEquals($recolorTarget.Target, $script:cellEditCombo)) { $cellComboFound = $true }
  }
  if (-not $cellComboFound) { $recolorTargets += @{ Kind = 'combo'; Owner = $script:cellEditCombo; Target = $script:cellEditCombo } }
  $createdPainters = New-Object System.Collections.ArrayList
  try {
    foreach ($recolorTarget in $recolorTargets) {
      $recolorPainter = New-Object HoneyInputRecolor($recolorTarget.Owner, $recolorTarget.Target)
      [void]$createdPainters.Add(@{ Kind = $recolorTarget.Kind; Painter = $recolorPainter })
      $recolorPainter.FaultCallback = [Action] { Invoke-InputRecolorFaultNotice }
    }
  } catch {
    # Detach 는 참/거짓을 돌려줍니다(맨 위가 아니라 붙은 채 남으면 거짓 - 그 장치는 장치 형식이 프로세스가 끝날 때까지 붙잡아 둠). 값이 출력으로 새지 않게 [void]
    foreach ($createdPainter in $createdPainters) { [void]$createdPainter.Painter.Detach() }
    throw
  }
  $script:inputRecolorPainters = $createdPainters.ToArray()
}

function Invoke-InputRecolorFaultNotice {
  # 장치가 그리다 고장 났을 때의 알림 - 장치가 주인 컨트롤의 메시지 루프에 예약해 부릅니다(그리는 도중에는 부르지 않음 · 장치마다 한 번).
  # 고장 난 장치는 스스로 꺼져 그 칸은 윈도우 기본 모양으로 그려집니다. 여기서는 첫 고장 장치의 원인(LastError)만 [경고] 1줄로 남깁니다 -
  # 적용 실패(Update-InputRecolor)와 원인 변수를 함께 써서, 어느 쪽이든 먼저 난 하나만 기록합니다(Paint 마다 쓰면 로그가 넘침).
  # 예외는 여기서 멈춥니다(전체를 감싸고 로그 호출도 따로 감쌈) - 메시지 루프에서 불리므로 밖으로 새면 모달 오류 창이 떠 무인 운용이 멈춥니다
  try {
    if ($null -ne $script:inputRecolorError) { return }
    $recolorFaultText = '원인을 읽지 못함'
    foreach ($recolorEntry in @($script:inputRecolorPainters)) {
      if ($recolorEntry.Painter.LastError.Length -gt 0) { $recolorFaultText = $recolorEntry.Painter.LastError; break }
    }
    $script:inputRecolorError = $recolorFaultText
    try { Add-GuiLog "[경고] 다크 입력 칸을 다시 칠하지 못했습니다 - 그 칸은 윈도우 기본 모양으로 둡니다 (이후 예외는 기록하지 않음): $recolorFaultText" } catch { }
  } catch {
    if ($null -eq $script:inputRecolorError) { $script:inputRecolorError = $_.Exception.Message }
  }
}

function Update-InputRecolor {
  # 다크 입력 칸 통일 켜고 끄기 (갱신 8a - 전체 모드에서만: 다크 시작 · 전환 · 되돌림).
  # 다크: 장치가 없으면 만들고(Initialize-InputRecolor) → 장치마다 지금 팔레트의 색 대응 · 테두리를 넣고 켠 뒤 → 대상마다 다시 그리기를 요청합니다.
  # 라이트: 장치를 만든 적이 있을 때만 끕니다(없으면 아무 일도 안 함 - 형식 컴파일도 없음). 끄기는 두 번에 나눕니다 - 먼저 모든 장치를 끄고(장치마다 따로 받음),
  # 그다음에 다시 그리기를 요청합니다(하나가 실패해도 나머지가 켜진 채 남지 않게). 다크 쪽이 도중에 실패하면 같은 끄기로 모든 장치를 끈 상태에 맞춥니다.
  # 실패는 밖으로 내지 않습니다 - 전환은 계속하고 그 칸들만 윈도우 기본 모양으로 남습니다(장치가 안 만들어진다고 다크 자체를 되돌리지 않음).
  # 여기서 로그를 쓰지 않습니다 - 첫 실패의 원인을 담고 경고 글자를 보관만 하면 갱신 맨 끝(12 - Write-InputRecolorWarning)이 기록합니다.
  # 여기서 바로 쓰면 로그를 접은 화면에서 생긴 배지를 10번(잡아 둔 의미 되살리기)이 덮습니다
  $recolorFailure = $null
  $recolorTurnOff = ($script:uiTheme -ne 'dark')
  if (-not $recolorTurnOff) {
    try {
      if ($null -eq $script:inputRecolorPainters) { Initialize-InputRecolor }
      foreach ($recolorEntry in $script:inputRecolorPainters) {
        $recolorPlan = Get-InputRecolorPlan -Kind $recolorEntry.Kind
        $recolorEntry.Painter.EnabledMatrix = $recolorPlan.EnabledMatrix
        $recolorEntry.Painter.DisabledMatrix = $recolorPlan.DisabledMatrix
        $recolorEntry.Painter.BorderColor = $recolorPlan.BorderColor
        $recolorEntry.Painter.Active = $true
      }
      foreach ($recolorEntry in $script:inputRecolorPainters) { $recolorEntry.Painter.Target.Invalidate() }
    } catch {
      $recolorFailure = $_.Exception.Message
      $recolorTurnOff = $true
    }
  }
  if ($recolorTurnOff -and ($null -ne $script:inputRecolorPainters)) {
    foreach ($recolorEntry in $script:inputRecolorPainters) {
      try { $recolorEntry.Painter.Active = $false } catch { if ($null -eq $recolorFailure) { $recolorFailure = $_.Exception.Message } }
    }
    foreach ($recolorEntry in $script:inputRecolorPainters) {
      try { $recolorEntry.Painter.Target.Invalidate() } catch { if ($null -eq $recolorFailure) { $recolorFailure = $_.Exception.Message } }
    }
  }
  if (($null -ne $recolorFailure) -and ($null -eq $script:inputRecolorError)) {
    $script:inputRecolorError = $recolorFailure
    $script:inputRecolorPendingWarning = "[경고] 다크 입력 칸 통일을 적용하지 못했습니다 - 시간 · 목록 칸은 윈도우 기본 모양으로 둡니다 (이후 예외는 기록하지 않음): $recolorFailure"
  }
}

function Write-InputRecolorWarning {
  # 보관된 경고 기록 (갱신 12 - 맨 끝). Update-InputRecolor(8a)가 보관한 글자가 있으면 감싼 1줄로 남기고 비웁니다. 기록보다 먼저 비워,
  # 기록이 실패해도 다음 갱신이 같은 줄을 다시 쓰려 하지 않습니다(첫 1회). 예외를 내지 않습니다 - 갱신 함수는 안에서 예외를 받지 않아,
  # 여기서 새면 이미 끝난 전환이 되돌려집니다
  if ($null -eq $script:inputRecolorPendingWarning) { return }
  $recolorWarningText = [string]$script:inputRecolorPendingWarning
  $script:inputRecolorPendingWarning = $null
  try { Add-GuiLog $recolorWarningText } catch { }
}

function Invoke-HoneyThemeRefresh {
  # 화면 색 다시 칠하기 - 시작(인자 없음)과 전환(-Full)이 같은 함수를 탑니다 (설계 v3 2.3). 시작 모드는 예전 시작 문장 그대로에
  # 아이콘 단장(6)과 배지 시작 잔상 표시(6a)만 더했습니다 - 라이트 시작 화면이 지금과 픽셀까지 같아야 합니다(계약 L).
  # 전체 모드는 시작 때 한 번만 칠하던 색(토글 · 리스트 · 승인 조회 중 '시작 중…')을 다시 칠하고, 다크 입력 칸 통일 장치를 켜거나 끄고(8a),
  # 바꾸기 전에 잡아 둔 의미(-RestoreState - 상태줄 · 토글 6 · 냥코인 카드 · 배지 잔상)를 새 팔레트로 되살린 뒤 제목줄을 맞추고,
  # 8a 가 보관한 경고를 맨 끝에서 기록합니다(12 - 8a 의 실패는 그 함수가 안에서 받아 전환을 되돌리지 않습니다). 이 함수 안에서는 의미를 다시 잡지 않습니다 -
  # 일괄 적용이 덮은 뒤에 잡으면 부분 도색을 의미로 오인합니다. 안에서 예외를 받지 않습니다 - 전체 모드의 예외는 Invoke-ThemeSwitch 가 받아 되돌립니다.
  # 일괄 적용(1)과 대분류 · 슬라이더 재적용(5) 사이에는 줄을 늘리지 않습니다 - 둘이 1200자 안에 있어야 한다는 회귀 가드(리뷰 조건 E)가 있습니다
  param([switch]$Full, $RestoreState = $null)
  $form.BackColor = $script:themeBack
  Apply-HoneyTheme -Root $form
  # 강조색 지정 (일괄 적용 뒤 개별 덮어쓰기)
  $btnStart.BackColor = $script:themeHoney
  $btnStart.ForeColor = $script:themeHoneyInk
  $btnStart.FlatAppearance.BorderSize = 0
  $btnKill.BackColor = $script:themeDanger
  $btnKill.ForeColor = [System.Drawing.Color]::White
  $btnKill.FlatAppearance.BorderSize = 0
  $btnSafeStop.BackColor = $script:themeSafeStop
  $btnClearHelp.BackColor = $script:themeHoney
  $btnClearHelp.ForeColor = $script:themeHoneyInk
  if (-not $Full) { $lblStatus.ForeColor = $script:themeTitle }
  $lnkUpdate.LinkColor = $script:themeTitle          # 새 버전 링크도 꿀 갈색으로
  # 대분류 버튼·생활 슬라이더 카드의 상태 스타일 재적용 (Apply-HoneyTheme 가 모든 버튼을
  # 일반 스타일로 덮으므로 테마 '후'에 반드시 다시 그림 - 리뷰 조건 E)
  Update-MainCategoryVisual
  Update-LifeSliders
  # 6) 해/달 아이콘 단장 (직접 호출 - 감싸지 않음)
  Update-ThemeIconStyle
  if (-not $Full) {
    # 6a) 배지 시작 잔상 표시 - 창을 띄우기 전에 쌓인 배지 글자를 방금 일괄 적용이 기본 글자색으로 덮었으므로 그 사실만 기록합니다
    #     (대입 1문장이라 라이트 화소는 그대로. 다크로 바꿀 때 Restore-ThemeState 가 읽히는 색으로 칠합니다)
    $script:logBadgeStartAfterimage = (($script:hiddenLogErrors -gt 0) -or ($script:hiddenLogWarns -gt 0))
    return
  }
  # 7) 생성 때 한 번만 칠한 토글(테두리 · 눌린 바탕) - 설정/로그 탭 + 랜덤 4개
  Update-TabToggleStyle
  Update-CustomRandomToggleStyle -Toggle $chkCrRandom
  Update-CustomRandomToggleStyle -Toggle $chkAcrRandom
  Update-CustomRandomToggleStyle -Toggle $chkDcrRandom
  Update-CustomRandomToggleStyle -Toggle $chkLcrRandom
  # 8) 커스텀 리스트 표 4개 + 셀 편집 콤보
  Update-ListThemeColors
  # 8a) 다크 입력 칸 통일 - 시간 · 목록 칸과 잠긴 숫자 칸을 다시 칠하는 장치를 다크면 켜고 라이트면 끕니다 (실패는 안에서 받아 전환은 계속 · 경고는 보관만 → 12)
  Update-InputRecolor
  # 9) 승인 조회 중이면 '시작 중…' 표시를 되살립니다 - 위 강조색 지정이 시작 버튼을 꿀색으로 덮었기 때문입니다(그래서 그 뒤)
  if ($script:approvalPendingStart) { Set-StartButtonPending -Pending $true }
  # 10) 바꾸기 전에 잡아 둔 의미를 새 팔레트로 (7 · 8 · 9 뒤 - 그 단계들이 칠한 값을 의미대로 덮어야 함)
  Restore-ThemeState -State $RestoreState
  # 11) 제목줄 (DWM 속성 20 - 실패해도 전환은 성공으로 치고 [경고] 1줄)
  Set-TitleBarTheme -Dark ($script:uiTheme -eq 'dark')
  # 12) 8a 가 보관한 경고 기록 (맨 끝 - 8a 에서 바로 쓰면 로그를 접은 화면에서 생긴 배지를 10번이 덮음. 예외를 내지 않음)
  Write-InputRecolorWarning
}

function Invoke-ThemeSwitch {
  # 화면 색 전환 트랜잭션 - 다크 시작과 아이콘 클릭이 같은 함수를 탑니다 (설계 v3 1.2).
  # (1) 바꾸기 '전'(지금 팔레트 기준)에 복원 상태를 한 번만 잡고 → (2) 적용 → (3) 성공 + 클릭이면 저장 → 실패면 (4) 같은 상태로 되돌림 →
  # (5) 결과 1줄 기록. 세 try 에는 상태 변경과 원인 대입만 둡니다 - 기록을 try 안에 두면 기록 실패가 '되돌리지도 못함' 으로 잘못 분류되고,
  # 그 기록마저 실패하면 예외가 밖으로 샙니다. 기록은 try 가 다 끝난 뒤 감싼 1줄이라 기록 실패가 판정을 바꾸지 않습니다.
  # 저장(-Save · 클릭 경로뿐)이 아니면 이 함수 밖으로 예외가 나가지 않습니다. 실패 · 되돌림이면 저장하지 않아 다음 실행은 저장값(옛 모드)으로 뜹니다
  param([ValidateSet('light', 'dark')][string]$From, [ValidateSet('light', 'dark')][string]$To, [switch]$Save)
  # (1) 상태 잡기 - 팔레트를 바꾸기 전
  $restoreState = $null
  $stateError = $null
  try { $restoreState = Get-ThemeRestoreState } catch { $stateError = $_.Exception.Message }
  if ($null -ne $stateError) {
    try { Add-GuiLog "[경고] 화면 색 상태를 읽지 못해 바꾸지 않았습니다: $stateError" } catch { }
    return
  }
  # (2) 적용 - try 안에는 상태 변경만
  $applyError = $null
  try {
    Set-HoneyPalette -Theme $To
    Invoke-HoneyThemeRefresh -Full -RestoreState $restoreState
  } catch { $applyError = $_.Exception.Message }
  # (3) 성공 + 클릭일 때만 저장
  if ($null -eq $applyError) {
    if ($Save) { Save-UiThemeState }
    return
  }
  # (4) 되돌림 - (1) 의 같은 상태로
  $restoreError = $null
  try {
    Set-HoneyPalette -Theme $From
    Invoke-HoneyThemeRefresh -Full -RestoreState $restoreState
  } catch { $restoreError = $_.Exception.Message }
  # (5) 기록 - try 가 다 끝난 뒤 결과 1줄 (기록 실패는 되돌림 판정을 바꾸지 않음)
  $toName = $(if ($To -eq 'dark') { '다크' } else { '라이트' })
  $resultLine = $(if ($null -eq $restoreError) { "[경고] $toName 화면을 적용하지 못해 되돌렸습니다: $applyError" } else { "[경고] 화면 색을 되돌리지도 못했습니다: $applyError / $restoreError" })
  try { Add-GuiLog $resultLine } catch { }
}

# 상태줄 층 등록 - 처리기 정의 뒤 · 시작 갱신 직전 최상위 1곳입니다. 정의보다 먼저 대입이 일어나면 '명령 없음' 예외가 그 대입문으로 올라옵니다.
# 이보다 앞의 상태 색 대입은 기록되지 않지만 시작 갱신이 의미를 다시 정합니다(일괄 적용 → 섹션 제목색 = 'Title'). 처리기는 명명 함수 한 줄
$lblStatus.Add_ForeColorChanged({ Invoke-StatusColorChanged })
# 시작 갱신 - 늘 라이트로 칠합니다(예전 시작 문장 그대로 + 아이콘 단장 + 배지 잔상 표시)
Invoke-HoneyThemeRefresh
# 다크 시작 - 저장값이 다크면 창을 띄우기 전에 아이콘 클릭과 같은 전환을 1회 탑니다(저장 없음 - 시작 경로는 쓰지 않음).
# 실패는 전환 함수 안에서 받아 [경고] 1줄 + 라이트로 시작하고(저장이 없는 호출은 밖으로 예외를 내지 않음), 저장하지 않으므로 다음 실행도
# 다크를 다시 시도합니다 - 같은 경고가 신호입니다. 예외가 샜다면 창이 뜨기 전에 끝나 '실행 중 오류' 창 + 코드 1 이 되고 저장값이 남아
# 다음 실행도 같아 아이콘으로 되돌릴 기회가 없습니다
if ($script:uiThemeAtStart -eq 'dark') { Invoke-ThemeSwitch -From 'light' -To 'dark' }

# ============================================================
#  최신 버전 확인 (GitHub 릴리스, 시작 시 1회)
# ============================================================
# 백그라운드 러닝스페이스에서 확인하므로 GUI가 멈추지 않고, 실패(오프라인/비공개
# 저장소/요청 한도)는 조용히 무시하고 정상 시작합니다. 새 버전이 있으면 우하단
# 버전 표시가 다운로드 링크로 바뀝니다. 무인 운용을 방해하지 않도록 팝업은
# 절대 띄우지 않습니다.
$script:updateCheckPs = [System.Management.Automation.PowerShell]::Create()
[void]$script:updateCheckPs.AddScript({
    try {
      # PS 5.1 기본 설정에는 TLS 1.2가 빠져 있을 수 있어 추가합니다 (3072 = Tls12)
      [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
      # User-Agent 헤더가 없으면 GitHub API가 요청을 거부합니다
      $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/Myodong/HoneyNogi/releases/latest' `
        -Headers @{ 'User-Agent' = 'HoneyNogi-UpdateCheck' } -TimeoutSec 5
      return [string]$release.tag_name
    } catch { return '' }
  })
$script:updateCheckAsync = $script:updateCheckPs.BeginInvoke()
$script:updateTimer = New-Object System.Windows.Forms.Timer
$script:updateTimer.Interval = 1000
$script:updateTimer.Add_Tick({
    try {
    if (-not $script:updateCheckAsync.IsCompleted) { return }
    $script:updateTimer.Stop()
    $tag = ''
    try {
      $checkResult = $script:updateCheckPs.EndInvoke($script:updateCheckAsync)
      if ($checkResult -and $checkResult.Count -gt 0) { $tag = [string]$checkResult[0] }
    } catch { }
    try { $script:updateCheckPs.Dispose() } catch { }
    $remoteVersion = $null
    if (-not [System.Version]::TryParse(($tag -replace '^[vV]', ''), [ref]$remoteVersion)) { return }
    if ($remoteVersion -le [System.Version]$appVersion) { return }
    $lblVersion.Visible = $false
    # 링크 글자는 'v<번호> 다운로드' (2026-11-12 사용자 결정 '가' - 해/달 아이콘이 글자 왼쪽에 붙으므로 '로그 지우기' 버튼과 겹치지 않게 줄임)
    $lnkUpdate.Text = "v$remoteVersion 다운로드"
    $lnkUpdate.Visible = $true
    # 아이콘을 링크 글자 바로 왼쪽으로 - 글자가 들어간 뒤에 재야 하고, 팝업 조건 밖이라 실행 중 · 승인 대기로 팝업을 건너뛰어도 돕니다
    Update-ThemeIconPlacement -Button $btnThemeToggle -Label $lnkUpdate
    # 구버전 실행 시 새 버전 안내 팝업 (확인 1번 = 안내만, 자동 동작 없음).
    # 자동화가 이미 실행 중이면 팝업으로 방해하지 않고 우하단 링크만 보여줍니다.
    # 시작 승인 조회 대기 중에도 생략 (2026-08-01 전수 점검: 조회 중에는 running 이 아직
    # false 라 팝업이 뜰 수 있고, 모달이 열린 사이 승인 완료 → 워커가 팝업을 띄운 채 시작돼
    # '실행 중 팝업 생략' 규칙이 우회됐음)
    if (-not $script:running -and -not $script:approvalPendingStart) {
      [System.Windows.Forms.MessageBox]::Show(
        $form,
        ("새 버전 v$remoteVersion 이 나왔습니다!" + [Environment]::NewLine + [Environment]::NewLine +
          "우측 하단의 'v$remoteVersion 다운로드' 링크를 누르면" + [Environment]::NewLine +
          "다운로드 페이지가 열립니다."),
        '꿀비노기 업데이트 안내',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    }
    } catch {
      # 타이머 핸들러의 예외는 반드시 여기서 멈춰야 합니다 - 밖으로 나가면 PS 5.1 WinForms 가
      # 모달 오류 창을 띄워 메시지 루프가 정지하고, 무인 운용에서는 아무도 그 창을 못 닫습니다
      # (2026-08-10 10차 점검 - 실행으로 확인). 사유는 로그로 남기고 다음 틱에서 이어갑니다.
      try { Add-GuiLog "[오류] 내부 타이머(업데이트 확인) 처리 중 예외 - 자동화는 계속 시도합니다: $($_.Exception.Message)" } catch { }
    }
  })
$script:updateTimer.Start()

try {
  [void]$form.ShowDialog()
} finally {
  # 창을 닫을 때 폴링 타이머·업데이트 러닝스페이스·전역 뮤텍스를 명시적으로 정리합니다.
  # 프로세스 종료에만 맡기면 업데이트 확인 중 닫은 직후 재실행 시 뮤텍스가 잠깐 남을 수 있습니다.
  foreach ($uiTimer in @($hotkeyTimer, $timer, $script:updateTimer, $script:approvalTimer, $script:lifeSlideTimer, $script:timerResizeResult)) {
    if ($uiTimer) {
      try { $uiTimer.Stop() } catch { }
      try { $uiTimer.Dispose() } catch { }
    }
  }
  # ★ 아직 **끝나지 않은** 조회에는 동기 Stop()/Dispose() 를 부르면 안 됩니다. 둘 다 실행 중
  #   파이프라인이 끝날 때까지 블로킹합니다(PS 5.1 실측: 12초 슬립에 Stop 11.5초). 여기는
  #   폼 종료 경로라, 그 몇 분 동안 **프로세스가 살아 있는 채 Global 뮤텍스를 쥐고 있어**
  #   사용자가 컨트롤 패널을 다시 켜면 '이미 실행 중'으로 차단됩니다. 창은 이미 닫혔는데
  #   다시 열리지도 않는, 사용자 눈에는 완전한 고장입니다 (2026-08-10 10차 점검 -
  #   9차에서 타이머 쪽만 걷어내고 이 종료 경로는 그대로 남아 있었습니다).
  #   → 끝난 것만 정리하고, 진행 중인 것은 **비동기 정지 요청만** 던지고 버립니다.
  #     프로세스가 곧 끝나므로 러닝스페이스도 함께 사라집니다.
  foreach ($pendingPs in @(
      @{ Ps = $script:updateCheckPs; Async = $script:updateCheckAsync },
      @{ Ps = $script:approvalPs;    Async = $script:approvalAsync })) {
    if (-not $pendingPs.Ps) { continue }
    $stillRunning = ($pendingPs.Async -and -not $pendingPs.Async.IsCompleted)
    if ($stillRunning) {
      try { [void]$pendingPs.Ps.BeginStop($null, $null) } catch { }
      continue   # Dispose 도 블로킹이므로 부르지 않습니다
    }
    try { $pendingPs.Ps.Dispose() } catch { }
  }
  # 진행 중 슬라이드 정리 (스트립 Bitmap 등 - PictureBox.Dispose 는 Image 를 해제하지 않음.
  # 폼 종료 경로라 UI 복원 생략 - 리뷰 조건)
  try { Stop-LifeSlideNow -SkipUiRefresh } catch { }
  try { $form.Dispose() } catch { }
  # 생활 스킬 아이콘 Bitmap 해제 - Button.Dispose 는 할당된 Image 를 해제하지 않음 (리뷰 실험 확인)
  foreach ($lifeIconBmp in @($script:lifeSkillIcons.Values)) {
    try { $lifeIconBmp.Dispose() } catch { }
  }
  try { $script:lifeSkillIcons.Clear() } catch { }
  if ($guiMutexAcquired) {
    try { $script:guiMutex.ReleaseMutex() } catch { }
  }
  try { $script:guiMutex.Dispose() } catch { }
}

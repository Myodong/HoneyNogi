# 다른 창이 게임을 가릴 때 기다리는 함수 (2026-12-27 신설 - '다른 창' 설계의 시험 W1 ~ W25)
#
# 관측: 다른 창이 게임을 덮은 채 화면을 읽어 멈춘 일이 여섯 번 있었습니다(2026-09-04 ~ 12-03). 덮여 있으면 기다렸다가, 손을 뗀 지 설정한 초(처음 60)가 지나면 게임을 앞으로 올립니다.
#
# 시계 · 창 · 손은 가짜 세계(sim_cover_world.ps1)이고, 기다리기 · 올리기 · 입력 관측은 소스를 그대로 돌립니다. 행마다 한 줄로 견줍니다:
#   돌려준 값 · 올린 때(초) · 총 장부 · 손댐 장부 ⏎ 로그 전부
# 손으로 셈한 시간의 바탕: 올리기가 되면 0.51초(두 번 다 안 되면 1.02초) · 올린 뒤 0.65초 · 다시 보기까지 1초
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$workerPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}
foreach ($text in Import-WorkerFunctions ($coverWorldFunctions + @('Focus-Game', 'Invoke-AutoRefocus'))) { . ([scriptblock]::Create($text)) }
Check-Equal '준비: 시계 하나와 멈춤 셋을 가짜로 바꿈' ('{0} · {1}' -f $script:swappedClocks, $script:swappedExits) '1 · 3'

. $wrapFocus
function Move-CursorOutsideGame { param($Game) $script:worldEvents += '치움' }

$startLine = '[안내] 다른 창(chrome)이 게임을 가리고 있습니다 - 걷히거나 손을 뗀 지 60초가 지날 때까지 기다립니다'
$startLineSoon = '[안내] 다른 창(chrome)이 게임을 가리고 있습니다 - 걷히거나 손을 뗄 때까지 기다립니다'
$instantLine = '[안내] 다른 창(chrome)이 게임을 가려 게임을 앞으로 올렸습니다'
$focusWarnLine = '[경고] 게임 창 전면화를 두 번 시도했지만 실제 전면 루트 창으로 확인되지 않았습니다 - 입력 여부는 호출부가 결정합니다 (검증 입력은 건너뛰고, 그 외에는 기존대로 진행. 연속 실패 중에는 이 경고를 반복하지 않습니다)'
function Get-RaisedLine { param([string]$Waited) return "[안내] 게임을 앞으로 올렸습니다 - 이어서 진행합니다 ($Waited 기다림)" }
function Get-ClearLine { param([string]$Waited) return "[안내] 게임 화면이 다시 보입니다 - 이어서 진행합니다 ($Waited 기다림)" }
function Invoke-Case {
  # 한 번 부르고 한 줄로. How: 'usable' 기다리기 / 'hands' 손을 뗄 때까지도 / 'soon' 첫 판에서 올리기가 안 된 때 / 'yield' Wait-UserYieldEnd / 'read' 읽는 입구 / 'resumed' 방금 기다린 것을 잇는 부름
  param([string]$How = 'usable', [switch]$NoLogs)
  $output = @()
  $ended = ''
  try {
    $output = @(switch ($How) {
        'usable' { Wait-GameUsable -Game $fakeGame -Context '시험' }
        'hands' { Wait-GameUsable -Game $fakeGame -Context '시험' -UntilHandsOff }
        'soon' { Wait-GameUsable -Game $fakeGame -Context '시험' -RaiseSoon }
        'yield' { Wait-UserYieldEnd -Game $fakeGame -Context '시험' }
        'resumed' { Wait-GameUsable -Game $fakeGame -Context '시험' -Resumed }
        'read' { Wait-GameUncoveredForRead -Game $fakeGame }
      })
  } catch { $ended = "$($_.Exception.Message) ($(Get-WorldSeconds)초)" }
  $answer = $(if ($ended) { $ended } elseif ($output.Count -eq 0) { '값 없음' } else { $output -join ',' })
  $line = '{0} · {1} · {2}' -f $answer, (Get-RaiseText), (Get-LedgerText)
  if ($NoLogs) { return $line }
  return ($line + ' ⏎ ' + (Get-LogText))
}

# ── 안 기다리는 때 ──
Reset-World
Check-Equal 'W1 안 가려짐: 거짓 · 장부 0 · 로그 없음' (Invoke-Case) 'False · 올림 [] · 총 0 · 손댐 0 ⏎ (로그 없음)'
Reset-World -Covers 'top14:chrome' -IdleSeconds 0.1
Check-Equal 'W2 작은 남는 창: 기다리지 않음 · 처음 한 번만 적음' ((Invoke-Case) + ' → ' + (Invoke-Case)) `
  'False · 올림 [] · 총 0 · 손댐 0 ⏎ [안내] 작은 창(chrome)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다 → False · 올림 [] · 총 0 · 손댐 0 ⏎ [안내] 작은 창(chrome)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다'

# ── 올리는 때 ──
Reset-World -Covers 'plain100:chrome'
Check-Equal 'W3 손을 뗀 지 이미 61초: 바로 올리고 한 줄만' (Invoke-Case) "True · 올림 [0] · 총 1.16 · 손댐 0 ⏎ $instantLine"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Check-Equal 'W4 방금 손을 뗌: 60초까지 안 올리고 그 뒤 한 번' (Invoke-Case) "True · 올림 [60] · 총 61.16 · 손댐 0 ⏎ $startLine ⏎ $(Get-RaisedLine '61초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-Hands 40.2 45.2
Check-Equal 'W5 40초째에 덮은 창에서 글을 씀: 그때부터 다시 60초 · 손댐 0' (Invoke-Case) "True · 올림 [106] · 총 107.16 · 손댐 0 ⏎ $startLine ⏎ $(Get-RaisedLine '107초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-WorldEvent 10.3 -Touch { Set-GameFront }
Check-Equal 'W6 게임 창을 눌러 걷힘: 안 올림 · 손댐이 셈' (Invoke-Case) "True · 올림 [] · 총 11 · 손댐 1 ⏎ $startLine ⏎ $(Get-ClearLine '11초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-WorldEvent 10.3 -Touch { Close-Covers }
Check-Equal 'W6 덮은 창을 닫음: 안 올림 · 손댐이 셈' (Invoke-Case) "True · 올림 [] · 총 11 · 손댐 1 ⏎ $startLine ⏎ $(Get-ClearLine '11초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-WorldEvent 10.3 { Close-Covers }
Check-Equal 'W7 덮은 창이 저절로 닫힘: 안 올림 · 손댐 0' (Invoke-Case) "True · 올림 [] · 총 11 · 손댐 0 ⏎ $startLine ⏎ $(Get-ClearLine '11초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-Hands 0 300
Check-Equal 'W8 덮은 창에서 5분 내내 글을 씀: 그동안 안 올림 · 손댐 0' (Invoke-Case) "True · 올림 [360] · 총 361.16 · 손댐 0 ⏎ $startLine ⏎ $(Get-RaisedLine '6분 1초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1 -Refocus 0
Check-Equal 'W9 0초로 둠: 손을 뗀 지 2.5초가 지난 첫 확인에 올림' (Invoke-Case) "True · 올림 [3] · 총 4.16 · 손댐 0 ⏎ $startLineSoon ⏎ $(Get-RaisedLine '4초')"
foreach ($small in 1, 2) {
  Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1 -Refocus $small
  Check-Equal "W9 ${small}초로 둠: 2.5초 밑으로는 안 내려감" (Invoke-Case) "True · 올림 [3] · 총 4.16 · 손댐 0 ⏎ $startLineSoon ⏎ $(Get-RaisedLine '4초')"
}
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1 -Refocus 3
Check-Equal 'W9 3초로 둠: 3초에 올리고 글에도 3초' (Invoke-Case) "True · 올림 [3] · 총 4.16 · 손댐 0 ⏎ $($startLine.Replace('60초', '3초')) ⏎ $(Get-RaisedLine '4초')"
Reset-World -Covers 'plain100:chrome' -RaiseWorks $false
Add-WorldEvent 35.5 { Close-Covers }
Check-Equal 'W10 올리기가 안 됨: 8초 넘게 띄워 다시 · 전면화 경고는 처음 한 번 · 큰 창 경고 없음' (Invoke-Case) `
  "True · 올림 [0, 9.67, 19.34, 29.01] · 총 35.68 · 손댐 0 ⏎ $focusWarnLine ⏎ $startLine ⏎ $(Get-ClearLine '36초')"
Reset-World -Covers 'plain100:chrome' -RaiseWorks $false
Add-WorldEvent 3.5 { $script:rememberedDuring = $script:coverSurvivors.Count; Close-Covers }
[void](Invoke-Case)
Check-Equal 'W10 앞 창이 안 된 채 남은 창은 기억하지 않음' $script:rememberedDuring 0
Reset-World -Covers 'plain100:chrome' -RaiseWorks $false
Add-WorldEvent 5.5 -Touch
Add-WorldEvent 75.5 { Close-Covers }
Check-Equal 'W10 안 되는 사이 손을 대면 1분부터 다시 셈' (Invoke-Case -NoLogs) 'True · 올림 [0, 65.67, 75.34] · 총 77.01 · 손댐 0'

# ── 올려도 남는 창 ──
foreach ($refocus in 60, 0) {
  Reset-World -Covers 'sticky70:chrome' -Refocus $refocus
  Add-WorldEvent 200.3 { Close-Covers }
  Check-Equal "W11 올려도 남는 큰 창 (설정 ${refocus}초): 60초마다 다시 · 세 번째 확인에 [경고] 한 번 · 끝은 '다시 보입니다'" (Invoke-Case) `
    ("True · 올림 [0, 61.16, 122.32, 183.48] · 총 200.64 · 손댐 0 ⏎ $(if ($refocus) { $startLine } else { $startLineSoon }) ⏎ [경고] chrome 창이 게임을 가리고 있습니다 - 닫거나 옮겨 주세요 ⏎ " + (Get-ClearLine '3분 21초'))
}
Reset-World -Covers 'sticky70:chrome'
$warnedAt = @()
foreach ($at in 1.5, 2.5, 3.5) { Add-WorldEvent $at { $script:warnedAt += @($script:worldLogs | Where-Object { $_ -like '*경고*' }).Count } }
Add-WorldEvent 4.5 { Close-Covers }
[void](Invoke-Case)
Check-Equal 'W11 [경고] 는 세 번 이어서 보였을 때 (둘째 확인까지는 없음)' ($warnedAt -join '/') '0/0/1'
Reset-World -Covers 'sticky30:chrome'
Check-Equal 'W12 올려도 남는 작은 창: 한 번 올린 뒤 끝나고 다음 부름은 바로 거짓' ((Invoke-Case) + ' → ' + (Invoke-Case -NoLogs) + ' · ' + $script:worldLogs[-1]) `
  "True · 올림 [0] · 총 1.16 · 손댐 0 ⏎ $instantLine → False · 올림 [0] · 총 1.16 · 손댐 0 · [안내] 작은 창(chrome)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다"
Reset-World -State 1 -IdleSeconds 0.1
Check-Equal 'W13 최소화: 60초 뒤 올림 · 기억 안 함' ((Invoke-Case) + " · 기억 $($script:coverSurvivors.Count)") `
  "True · 올림 [60] · 총 61.16 · 손댐 0 ⏎ [안내] 게임 창이 최소화되어 있습니다 - 다시 열거나 손을 뗀 지 60초가 지날 때까지 기다립니다 ⏎ $(Get-RaisedLine '61초') · 기억 0"
Reset-World -State 1
Check-Equal 'W13 최소화 · 손을 뗀 지 이미 61초: 바로 올리고 한 줄' (Invoke-Case) 'True · 올림 [0] · 총 1.16 · 손댐 0 ⏎ [안내] 게임 창이 최소화되어 있어 게임을 앞으로 올렸습니다'
Reset-World -State 1 -IdleSeconds 0.1 -Refocus 0
Check-Equal 'W13 최소화 · 0초로 둠: 시작 줄' ($script:worldLogs.Count.ToString() + (Invoke-Case)) `
  "0True · 올림 [3] · 총 4.16 · 손댐 0 ⏎ [안내] 게임 창이 최소화되어 있습니다 - 다시 열거나 손을 뗄 때까지 기다립니다 ⏎ $(Get-RaisedLine '4초')"
# 이미 앞 창인데 덮인 때 - 전면화만으로는 안 올라와 맨 위로 옮기는 부름을 더합니다 (2026-12-27 진짜 창으로 확인)
Reset-World -Covers 'plain100:chrome' -Front
Check-Equal '14.1 이미 앞 창인데 덮임: 맨 위로 옮겨 걷힘 (자리 · 크기 그대로 · 앞 창 안 바꿈 · 기다리지 않는 꼴)' ((Invoke-Case) + ' · ' + ($script:worldEvents -join ',')) `
  "True · 올림 [0] · 총 1.16 · 손댐 0 ⏎ $instantLine · top 0/0,0,0,0/0x4013"
Reset-World
Focus-Game -Game $fakeGame -Force
Check-Equal '14.1 안 가려진 보통 때의 올리기에는 그 부름이 없음' ('{0} · {1}' -f (Get-RaiseText), ($script:worldEvents -join ',')) '올림 [0] · '

# ── 오래 기다릴 때 ──
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-Hands 0 700
Add-WorldEvent 660.3 { Close-Covers }
Check-Equal 'W14 11분: 10분에 안내 한 줄' (Invoke-Case) `
  "True · 올림 [] · 총 661 · 손댐 1 ⏎ $startLine ⏎ [안내] 게임이 아직 가려져 있어 기다리는 중입니다 (10분째) ⏎ $(Get-ClearLine '11분 1초')"
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Add-Hands 0 1300
Add-WorldEvent 1230.3 { Close-Covers }
Check-Equal 'W14 20분 30초: 10분마다' (Invoke-Case) `
  "True · 올림 [] · 총 1231 · 손댐 1 ⏎ $startLine ⏎ [안내] 게임이 아직 가려져 있어 기다리는 중입니다 (10분째) ⏎ [안내] 게임이 아직 가려져 있어 기다리는 중입니다 (20분째) ⏎ $(Get-ClearLine '20분 31초')"

# ── 기다리는 사이 게임이 사라짐: 창 좌표를 못 읽는 동안은 '걷혔다' 로 보지 않습니다 ──
function Start-LostGameCase { Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1; Add-Hands 0 100 }
Start-LostGameCase
Add-WorldEvent 5.3 { $script:world.State = 2; $script:world.Gone = $true }
Check-Equal 'W15 게임과 창이 함께 사라짐: 바로 코드 4' (Invoke-Case) `
  "멈춤 4 (6초) · 올림 [] · 총 0 · 손댐 0 ⏎ $startLine ⏎ [완료] 게임 프로세스가 종료되어 화면 캡처가 복구될 수 없습니다 - 대기를 멈추고 마칩니다. 게임을 다시 실행한 뒤 시작해 주세요."
Start-LostGameCase
Add-WorldEvent 5.3 { $script:world.State = 2 }
Check-Equal 'W15 창만 사라짐: 60초 뒤 코드 4' (Invoke-Case) `
  "멈춤 4 (66초) · 올림 [] · 총 0 · 손댐 0 ⏎ $startLine ⏎ [완료] 게임 창을 찾을 수 없는 상태가 60초 이상 이어졌습니다 - 대기를 멈추고 마칩니다. 게임 창을 다시 연 뒤 시작해 주세요."
Start-LostGameCase
Add-WorldEvent 5.3 { $script:world.State = 2 }
Add-WorldEvent 25.3 { $script:world.State = 0 }
Check-Equal 'W15 창이 20초 뒤 가려진 채 돌아옴: 이어서 기다림 · 손댐 0' (Invoke-Case) "True · 올림 [160] · 총 161.16 · 손댐 0 ⏎ $startLine ⏎ $(Get-RaisedLine '2분 41초')"
Reset-World -State 2
Add-WorldEvent 1.5 { $script:world.State = 0 }
Check-Equal "W15 이어서 기다리는 부름에서 창 좌표를 못 읽다가 돌아옴: 못 본 때이므로 '다시 보입니다'" (Invoke-Case 'resumed') "True · 올림 [] · 총 2 · 손댐 0 ⏎ $(Get-ClearLine '2초')"
foreach ($how in 'usable', 'read') {
  Reset-World -State 2
  Check-Equal "W15 처음부터 창 좌표를 못 읽으면 기다리지 않음 - 화면 끊김의 규칙이 맡음 ($how)" (Invoke-Case $how) 'False · 올림 [] · 총 0 · 손댐 0 ⏎ (로그 없음)'
}

# ── 조작을 기다리는 길 (Wait-UserYieldEnd) ──
$touchStart = '[안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 시험을 멈추고 기다립니다'
Reset-World
Check-Equal 'W16 조작도 가려짐도 없음: 바로 돌아옴' (Invoke-Case 'yield') '값 없음 · 올림 [] · 총 0 · 손댐 0 ⏎ (로그 없음)'
Reset-World -IdleSeconds 0.1
Add-Hands 0 70
Check-Equal 'W16 조작만: 지금 글 그대로 · 손댐 = 총' (Invoke-Case 'yield') `
  "값 없음 · 올림 [] · 총 73 · 손댐 73 ⏎ $touchStart ⏎ [안내] 사용자 조작이 계속되고 있어 시험 대기 중입니다 (60초 경과) ⏎ [안내] 사용자 조작 종료 - 시험을 다시 진행합니다 (73초 양보)"
Reset-World -IdleSeconds 2.485
[HoneyNogiInput]::TickCost = 10   # 들어올 때의 확인은 2.495초(손을 댐), 바로 다음 확인은 2.505초(뗌)
Check-Equal "W16 들어올 때만 손이 걸리고 곧 풀림: 가려진 적이 없으니 '다시 보입니다' 를 안 적음" (Invoke-Case 'yield') '값 없음 · 올림 [] · 총 0.01 · 손댐 0.01 ⏎ (로그 없음)'
Reset-World -IdleSeconds 0.1
Add-Hands 0 5
Add-WorldEvent 4.3 { Open-UserWindow }
Check-Equal 'W17 조작이 끝났는데 가려짐: 가려짐까지 기다림 · 게임이 보이던 동안의 손만 셈' (Invoke-Case 'yield') `
  "값 없음 · 올림 [65] · 총 66.16 · 손댐 5 ⏎ $touchStart ⏎ $startLine ⏎ $(Get-RaisedLine '66초')"
Reset-World -Covers 'plain100:chrome'
Add-Hands 0.6 3
Add-WorldEvent 2.3 { Open-UserWindow }
Add-WorldEvent 5.3 { Close-Covers }
Check-Equal "W17 올린 바로 뒤 손을 대서 이어 기다리다 다시 가려지고 사용자가 걷음: 끝 줄은 '올렸습니다' 가 아님" (Invoke-Case 'yield') `
  "값 없음 · 올림 [0] · 총 5.86 · 손댐 0 ⏎ $touchStart ⏎ $startLine ⏎ $(Get-ClearLine '6초')"
Reset-World -IdleSeconds 0.1
Add-WorldEvent 0.5 { Open-UserWindow }
Check-Equal 'W17 0초로 둔 때 조작을 기다리다 가려지면: 끝 줄은 가려짐 쪽 하나만' ($(  $script:refocusIdleSeconds = 0; Invoke-Case 'yield')) `
  "값 없음 · 올림 [3] · 총 4.16 · 손댐 1 ⏎ $touchStart ⏎ $startLineSoon ⏎ $(Get-RaisedLine '4초')"
Reset-World -IdleSeconds 0.1
Add-Hands 0 30
Check-Equal 'W18 읽는 입구: 나란히 두고 조작 중이면 안 기다림' ((Invoke-Case 'read') + ' · 번호 ' + $script:captureFailSerial + '/' + $script:captureLossSerial + ' · 물림 ' + $script:clickHoldAfterWait) `
  'False · 올림 [] · 총 0 · 손댐 0 ⏎ (로그 없음) · 번호 7/3 · 물림 False'
Reset-World -Covers 'plain100:chrome' -NewWorker -IdleSeconds 10
Check-Equal 'W19 갓 뜬 워커: 뜨기 10초 전에 손을 뗐으면 50초 뒤 올림' (Invoke-Case) "True · 올림 [50] · 총 51.16 · 손댐 0 ⏎ $startLine ⏎ $(Get-RaisedLine '51초')"
Reset-World -Covers 'plain100:chrome'
$usableOutput = @(Wait-GameUsable -Game $fakeGame)
Reset-World -Covers 'plain100:chrome'
$yieldOutput = @(Wait-UserYieldEnd -Game $fakeGame)
Reset-World -Covers 'plain100:chrome'
$focusOutput = @(Focus-Game -Game $fakeGame -Force)
Check-Equal 'W20 내보내는 값: 기다리기는 참 · 거짓 하나, 양보와 올리기는 없음' `
  ('{0}개 {1} · {2}개 · {3}개' -f $usableOutput.Count, $usableOutput[0].GetType().Name, $yieldOutput.Count, $focusOutput.Count) '1개 Boolean · 0개 · 0개'

# ── 1분 시계: 꿀비노기의 입력 바로 뒤에 들어온 짧은 입력도 셉니다 ──
Reset-World -Covers 'plain100:chrome'
[void](Invoke-Case)
Add-WorldEvent 1.56 -Touch { Open-UserWindow }
Start-Sleep -Milliseconds 840   # 2.00초
Check-Equal 'W21 올린 뒤 2.5초 안에 다시 덮고 손을 뗌: 1 ~ 2초가 아니라 60초 뒤' (Invoke-Case -NoLogs) 'True · 올림 [0, 61.7] · 총 61.32 · 손댐 0'
Reset-World
[HoneyNogiInput]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Register-SelfInput
Add-WorldEvent 0.8 -Touch { Open-UserWindow }
Start-Sleep -Milliseconds 1000
Check-Equal 'W22 누른 뒤 2.5초 안에 창을 열어 덮고 손을 뗌: 60초 뒤' (Invoke-Case -NoLogs) 'True · 올림 [61.7] · 총 61.16 · 손댐 0'
Reset-World -Covers 'plain100:chrome'
$script:world.AfterFocus = @({ Add-WorldEvent 0.7 -Touch { Open-UserWindow } })
Check-Equal 'W23 올리기가 돌아온 뒤 0.65초 사이에 다시 덮음: 8초가 아니라 60초 뒤 · 기억 안 함' ((Invoke-Case -NoLogs) + " · 기억 $($script:coverSurvivors.Count)") `
  'True · 올림 [0, 60.86] · 총 62.02 · 손댐 0 · 기억 0'

# ── 확인 고리 안 (워커가 연 화면을 여섯 번까지 보는 두 고리): 걷힌 순간의 손은 손댐으로 안 셈 ──
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
$script:coverConfirmWindow = $true
Add-WorldEvent 4.3 -Touch { Set-GameFront }
Check-Equal 'W24 확인 고리: 게임을 눌러 걷음 - 손댐 0' (Invoke-Case -NoLogs) 'True · 올림 [] · 총 5 · 손댐 0'
Reset-World -Covers 'top70:chrome' -Front -IdleSeconds 0.1
$script:coverConfirmWindow = $true
Add-Hands 0 10
Add-WorldEvent 20.3 { Close-Covers }
Check-Equal 'W24 확인 고리: 가려진 채 게임이 앞 창이고 손을 댐 - 셈' (Invoke-Case -NoLogs) 'True · 올림 [] · 총 21 · 손댐 12'
foreach ($confirm in $true, $false) {
  Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
  $script:coverConfirmWindow = $confirm
  Add-WorldEvent 3.9 -Touch { $script:world.Front = $true }
  Add-WorldEvent 4.15 { Close-Covers }
  Check-Equal "W24 게임을 눌렀는데 덮은 창이 0.25초 늦게 사라져 확인 한 번이 그 틈에 걸림 (확인 고리 $(if ($confirm) { '안 - 손댐 0' } else { '밖 - 셈' }))" (Invoke-Case -NoLogs) `
    "True · 올림 [] · 총 5 · 손댐 $(if ($confirm) { 0 } else { 2 })"
}
foreach ($confirm in $true, $false) {
  Reset-World -Covers 'plain100:chrome' -Front -IdleSeconds 2.485 -Refocus 0
  $script:coverConfirmWindow = $confirm
  [HoneyNogiInput]::TickCost = 10   # 들어올 때의 확인은 2.495초(손을 댐), 바로 다음 확인은 2.505초(뗌)
  $line = Invoke-Case -NoLogs
  Check-Equal "W24 들어올 때의 확인 한 번에만 손이 걸리고 곧바로 올려서 풀림 (확인 고리 $(if ($confirm) { '안 - 손댐 0' } else { '밖 - 셈' }))" `
    ('올림 {0}번 · 손댐 {1}' -f $script:raises.Count, $(if ($script:userTouchTotalMs -gt 2000) { '있음' } else { '0' })) "올림 1번 · 손댐 $(if ($confirm) { '0' } else { '있음' })"
}

# ── 첫 판에서 올리기가 안 된 때 (-RaiseSoon): 게임이 앞 창이 될 때까지만 서두릅니다 ──
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Check-Equal '6.6 서두름: 손을 뗀 지 2.5초면 올림 · 시작 줄은 손을 뗄 때까지' (Invoke-Case 'soon') "True · 올림 [3] · 총 4.16 · 손댐 0 ⏎ $startLineSoon ⏎ $(Get-RaisedLine '4초')"
Reset-World -Covers 'top70:chrome' -Front -IdleSeconds 0.1
Add-WorldEvent 90.3 { Close-Covers }
Check-Equal '6.6 서두름: 게임이 이미 앞 창이면 보통 때의 초 · 시작 줄도 60초' (Invoke-Case 'soon') `
  "True · 올림 [60] · 총 91.16 · 손댐 3 ⏎ $startLine ⏎ [경고] chrome 창이 게임을 가리고 있습니다 - 닫거나 옮겨 주세요 ⏎ $(Get-ClearLine '91초')"

# ── 프로그램 이름 (창 제목은 적지 않음) ──
foreach ($case in @(@('explorer', '다른 창(폴더 창 등)이', '폴더 창 등이'), @('ApplicationFrameHost', '다른 창(윈도우 앱)이', '윈도우 앱 창이'), @('HoneyNogi', '다른 창(꿀비노기)이', '꿀비노기 창이'),
    @('StartMenuExperienceHost', '다른 창(시작 메뉴)이', '시작 메뉴 창이'), @('SearchHost', '다른 창(시작 메뉴)이', '시작 메뉴 창이'), @('KakaoTalk', '다른 창(KakaoTalk)이', 'KakaoTalk 창이'), @('', '다른 창이', '다른 창이'))) {
  Reset-World -Covers "sticky70:$($case[0])"
  Add-WorldEvent 5.5 { Close-Covers }
  [void](Invoke-Case)
  Check-Equal "3.4 이름 '$($case[0])'" ($script:worldLogs[0..1] -join ' ⏎ ') `
    "[안내] $($case[1]) 게임을 가리고 있습니다 - 걷히거나 손을 뗀 지 60초가 지날 때까지 기다립니다 ⏎ [경고] $($case[2]) 게임을 가리고 있습니다 - 닫거나 옮겨 주세요"
}
Reset-World -Covers 'top14:chrome', 'plain60:KakaoTalk' -IdleSeconds 0.1
Add-WorldEvent 1.5 { Close-Covers }
[void](Invoke-Case)
Check-Equal '3.4 창이 여럿이면 올려서 걷힐 창의 이름을 적음' $script:worldLogs[0] '[안내] 다른 창(KakaoTalk)이 게임을 가리고 있습니다 - 걷히거나 손을 뗀 지 60초가 지날 때까지 기다립니다'
Reset-World -Covers 'top14:'
[void](Invoke-Case)
Check-Equal '3.4 이름을 모르는 작은 창' $script:worldLogs[0] '[안내] 작은 창이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다'
foreach ($case in @(@(0.4, '0초'), @(61.2, '61초'), @(119.4, '119초'), @(120, '2분'), @(492, '8분 12초'), @(3600, '60분'))) {
  Check-Equal "3.4 시간 글: $($case[0])초" (Get-WaitTimeText -Seconds $case[0]) $case[1]
}

if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails

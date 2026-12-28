# Press-KeyVerified (검증 키 입력) 동작 진리표 + 배선 가드 (2026-08-11 ④)
# 본체: mabinogi_run_once.ps1 Press-KeyVerified - 전면 확인 후에만 키를 정확히 1회 전송.
# 관측 근거: 2026-08-08 타 PC 제보(1908 창)(전면 아닌 게임에 C 키 무시 - 전역 입력이 다른 창으로 샘).
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')

$fails = 0
function Assert-Case {
  param([string]$Name, $Actual, $Expected)
  $actualText = if ($null -eq $Actual) { 'null' } else { "$Actual" }
  $expectedText = if ($null -eq $Expected) { 'null' } else { "$Expected" }
  if ($actualText -eq $expectedText) { Write-Host "OK   ${Name}: $actualText" }
  else { Write-Host "FAIL ${Name}: 실제 [$actualText] 기대 [$expectedText]"; $script:fails++ }
}

# ── 1. 동작 진리표 (본체 함수 + 스텁) ──────────────────────────────────────────
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') `
    -Names @('Press-KeyVerified', 'Get-FocusWithdrawDetail')) {
  . ([scriptblock]::Create($definition))
}
$script:keyVerifyWarnActive = $false
$script:logLines = @()
$script:fgSeq = @()          # Test-GameForeground 가 돌려줄 시퀀스 (소진 후 false)
$script:fgCalls = 0
$script:rawPresses = 0
$script:focusCalls = 0
function Write-RunLog { param([string]$Message) $script:logLines += $Message }
function Test-GameForeground { param($Game)
  $script:fgCalls++
  if ($script:fgSeq.Count -gt 0) { $v = $script:fgSeq[0]; $script:fgSeq = @($script:fgSeq | Select-Object -Skip 1); return $v }
  return $false
}
function Focus-Game { param($Game) $script:focusCalls++; $script:lastFocusOutcome = $(if ($script:fgSeq.Count -gt 0 -and $script:fgSeq[0]) { 'ok' } else { 'failed' }) }   # 올려 본 것 (물러난 때는 test_cover_input_yield)
function Test-GameCovered { param($Game) return $false }      # 여기는 안 가려진 때만 - 가려진 때는 test_cover_input_yield I6 · I21
function Get-UserHandsOffSeconds { return 60.0 }              # 손을 뗀 지 오래 - 고리 안에서 먼저 물러나지 않게. 까닭을 적을 때의 손은 아래 userTouching
function Press-KeyOnce { param([byte]$VirtualKey) $script:rawPresses++; $script:lastKeyPerformed = $true; $script:lastKeySkipReason = '' }   # 원문처럼 보냈다고 적음 (아래 3절이 원문을 봄)
function Start-Sleep { param([int]$Seconds, [int]$Milliseconds) }
$script:userTouching = $false
function Test-UserRecentlyActive { return $script:userTouching }   # 앞으로 못 올린 까닭이 사용자가 다른 창을 쓰는 중이어서인지

function Reset-KeyStub {
  param([bool[]]$Seq)
  $script:fgSeq = $Seq
  $script:fgCalls = 0
  $script:rawPresses = 0
  $script:focusCalls = 0
  $script:logLines = @()
  $script:keyVerifyWarnActive = $false
  $script:userTouching = $false
  $script:lastKeyPerformed = 'POISON'; $script:lastKeySkipReason = 'POISON'; $script:lastKeySkipDetail = 'POISON'   # 앞 키의 값이 남아 있어도 이번 결과로 덮이는지
}
function Get-KeySentText { return '{0}/{1}' -f $script:lastKeyPerformed, $script:lastKeySkipReason }

# 이미 전면: 전면화 시도 없이 즉시 1회 전송
Reset-KeyStub -Seq @($true)
$r = Press-KeyVerified -Game $null -VirtualKey ([byte]82) -Label 'R'
Assert-Case '전면이면 즉시 전송 1회' ('{0}/{1}/{2}' -f $r, $script:rawPresses, $script:focusCalls) 'True/1/0'
Assert-Case '보낸 키 - 보냈다고 적음 (까닭 없음)' (Get-KeySentText) 'True/'

# 첫 확인 실패 → 전면화 → 성공: 키는 정확히 1회
Reset-KeyStub -Seq @($false, $true)
$r = Press-KeyVerified -Game $null -VirtualKey ([byte]82)
Assert-Case '전면화 후 성공 - 키 1회' ('{0}/{1}' -f $r, $script:rawPresses) 'True/1'
Assert-Case '전면화 뒤 보낸 키 - 보냈다고 적음' (Get-KeySentText) 'True/'

# 전부 실패: 키 0회 + $false + 안내 1회
Reset-KeyStub -Seq @()
$r = Press-KeyVerified -Game $null -VirtualKey ([byte]82) -Label 'R 부활'
Assert-Case '전면 확인 전부 실패 - 키 0회' ('{0}/{1}' -f $r, $script:rawPresses) 'False/0'
Assert-Case '못 보낸 키 - 못 보냈다고 까닭과 함께 적음' (Get-KeySentText) 'False/not-foreground'
Assert-Case '실패 안내 로그 1회 (라벨 포함)' `
  (@($script:logLines | Where-Object { $_ -match '키 입력을 건너뛰었습니다.*R 부활' }).Count) '1'
# 연속 실패에서 안내가 쌓이지 않음
$r = Press-KeyVerified -Game $null -VirtualKey ([byte]82) -Label 'R 부활'
Assert-Case '연속 실패 - 안내 반복 없음' `
  (@($script:logLines | Where-Object { $_ -match '건너뛰었습니다' }).Count) '1'
# 회복 시 재개 안내
$script:fgSeq = @($true)
$r = Press-KeyVerified -Game $null -VirtualKey ([byte]82)
Assert-Case '회복 - 전송 재개 + 안내' ('{0}/{1}' -f $r, (@($script:logLines | Where-Object { $_ -match '재개' }).Count)) 'True/1'
Assert-Case '회복한 키 - 앞의 못 보낸 까닭이 남지 않음' (Get-KeySentText) 'True/'
# 세 번 다 앞으로 못 올렸는데 그때 손을 대고 있으면(다른 창에 글을 쓰는 중) 사용자 시간입니다: 부르는 쪽이 횟수를 안 쓰게 'user-active' 로 적고(규칙 4) 안내도 남기지 않습니다.
# 손을 안 대고 있었으면 지금처럼 '못 올림' 으로 적고 안내 한 번 (2026-12-27 '다른 창' 설계 6.5 - 가8). 값 = 보냄/누름/올리기/적은 결과/자세한 값/안내 줄 수
foreach ($touchCase in @(
    @{ Touching = $true; Name = '손을 대고 있음 → 사용자 시간 · 안내 없음'; Expect = 'False/0/3/False/user-active/touching/0' },
    @{ Touching = $false; Name = '손을 안 댐 → 못 올림 · 안내 1'; Expect = 'False/0/3/False/not-foreground//1' })) {
  Reset-KeyStub -Seq @()
  $script:userTouching = $touchCase.Touching
  $r = Press-KeyVerified -Game $null -VirtualKey ([byte]82) -Label 'R 부활'
  Assert-Case ('세 번 다 못 올림 - {0}' -f $touchCase.Name) `
    ('{0}/{1}/{2}/{3}/{4}/{5}' -f $r, $script:rawPresses, $script:focusCalls, (Get-KeySentText), $script:lastKeySkipDetail, $script:logLines.Count) $touchCase.Expect
}

# ── 1-2. 키 하나 보내기 (원문 Press-KeyOnce + 가짜 입력 형) - 보낸 뒤 '보냈다' 고 적음 (2026-12-27 '다른 창' 설계 6.5 - 가8) ──
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public static class HoneyNogiInput {
  public static List<string> Events = new List<string>();
  public static void keybd_event(byte key, byte scan, uint flags, UIntPtr extra) { Events.Add(key + (flags == 2 ? "뗌" : "누름")); }
}
'@
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Press-KeyOnce')) {
  . ([scriptblock]::Create($definition))
}
function Update-UserInputObservation { [HoneyNogiInput]::Events.Add('관측') }
function Register-SelfInput { [HoneyNogiInput]::Events.Add('자기') }
$script:lastKeyPerformed = 'POISON'; $script:lastKeySkipReason = 'POISON'
$onceOutput = @(Press-KeyOnce -VirtualKey ([byte]65))
Assert-Case '키 하나: 관측 → 누름 → 뗌 → 자기 입력 · 아무 값도 안 내보냄 · 보냈다고 적음' ('{0}|{1}|{2}' -f ([HoneyNogiInput]::Events -join ' '), $onceOutput.Count, (Get-KeySentText)) '관측 65누름 65뗌 자기|0|True/'

# ── 2. 배선 가드 (호출부가 검증 입력을 쓰는가) ────────────────────────────────
$workerRaw = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_run_once.ps1'))
Assert-Case '배선: R 부활이 검증 입력 경유 + 성공 시에만 계상' `
  ([bool]($workerRaw -match "(?s)if \(Press-KeyVerified -Game \`$Game -VirtualKey \(\[byte\]\`$reviveKey\)[^\)]*\) \{\s*\r?\n\s*Write-RunLog[^\r\n]*여기서 부활[^\r\n]*\r?\n\s*\`$dispatchKind = '가루 부활'")) 'True'   # 2026-09-25 상태 머신: 계상은 성공 확인 시점, 여기선 '보냈다' 기록만
Assert-Case '배선: 자동사냥 재개가 검증 입력 경유 + 성공 시에만 계상' `
  ([bool]($workerRaw -match '(?s)if \(Press-KeyVerified -Game \$Game -VirtualKey \(\[byte\]\$reviveResumeKey\)[^\)]*\) \{\s*\r?\n\s*\$autoHuntPresses\+\+')) 'True'
Assert-Case '배선: ASSIST 가 검증 입력 경유 + 성공 시에만 계상' `
  ([bool]($workerRaw -match '(?s)if \(Press-KeyVerified -Game \$Game -VirtualKey \(\[byte\]\$assistKey\)[^\)]*\) \{\s*\r?\n\s*\$assistPresses\+\+')) 'True'
Assert-Case '배선: 입장 직후 키가 검증 입력 경유 + 성공/생략 로그 분기' `
  ([bool]($workerRaw -match '(?s)if \(Press-KeyVerified -Game \$Game -VirtualKey \(\[byte\]\$action\.Key\)[\s\S]{0,40}\) \{[\s\S]{0,220}입력완료[\s\S]{0,120}\} else \{[\s\S]{0,220}건너뜀')) 'True'
Assert-Case '배선: 생활 C 키가 공용 검증 입력의 래퍼' `
  ([bool]($workerRaw -match '(?s)function Press-LifeMenuKey \{[^}]*Press-KeyVerified -Game \$Game -VirtualKey \(\[byte\]0x43\)')) 'True'
# 검증 입력은 '키 재시도'가 아니라 '전면 확인 재시도' - 함수 안에 Press-KeyOnce 는 1곳만
$kvBody = [string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Press-KeyVerified'))
$kvCode = (($kvBody -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case '배선: 검증 입력 안의 실제 전송은 1곳 (키 반복 금지)' `
  (@([regex]::Matches($kvCode, 'Press-KeyOnce')).Count) '1'
Assert-Case '배선: 경고 상태 플래그 초기화 존재' `
  ([bool]($workerRaw -match '(?m)^\$script:keyVerifyWarnActive = \$false')) 'True'

exit $fails

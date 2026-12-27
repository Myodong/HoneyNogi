# 어비스 파티 config 해석 Resolve-AbyssPartyConfig 의 두 사본 · 자리 · 진리표 · 워커 배선 · 옛 글자 · 커스텀 해석 · GUI 도우미 · GUI 커스텀 매칭 생산처 왕복 (2026-12-10 ⑥b 신설 · 2026-12-11 §9)
#   설계: .claude\설계\다시하기\v11_R7_⑥b_소비처_설명서_스키마.md 7.1 ⑦ · D1 ~ D4
# 문제: 매칭 config 가 '파티' + dungeons.partyRole 로 나뉘면서 옛 값('파티(파티장)' · '파티(파티원)' · dungeons.partyState)을 읽는 해석이
#   워커 · GUI 에 같은 본문의 두 사본으로 들어갑니다. 두 사본이 갈리면 같은 config 를 GUI 와 워커가 다르게 읽고, 사본이 저장소 묶음 안에
#   들어가면 워커에서는 최상위 호출보다 뒤에 정의돼 CommandNotFound 입니다(test_abyss_journal_store J14 는 이름 집합 · 본문만 견줘
#   두 사본을 양쪽 묶음에 함께 넣는 꼴을 못 잡음).
#   GUI 가 만드는 커스텀 매칭 글([추가] · 칸 편집)이 워커 허용 목록과 갈리면 그 항목은 형식 오류(코드 1)이거나 칸 편집이 조용히 안 됩니다(§9).
# 여기서 고정하는 것:
#   §0 소스 - 여섯 함수(Resolve GUI · 워커 사본 · GUI 도우미 · 워커 커스텀 해석 · GUI 칸 계획 · GUI 방식 옵션)가 1개씩 · 함수 안 exit 0건(같은 프로세스에서 부르기 전에
#      단언 - exit 는 행이 아니라 시험을 끝내 FAIL 줄 없이 통과로 보일 수 있음) · 함수 밖으로 빠져나가는 break · continue 0건(§0-2b - 부른 쪽
#      반복문을 끊어 행이 조용히 빠지거나, 반복문이 없으면 시험을 FAIL 줄 없이 끝냄) · Resolve 두 사본 · 도우미는 명령 호출 · 범위 지정 변수 ·
#      throw 0(순수 - D3) · 매개변수는 모두 [string](배열 입력이 -eq 배열 거르기로 바뀌지 않게 - 두 사본을 함께 고치면 §1 은 못 잡음)
#   §1 두 사본 본문 동일 - 주석 토큰만 뺀 토큰 열(Kind+Text · NewLine 포함 · 문자열 원문 · 대소문자 구분 - J14 와 같은 규칙) + 비교기 대조
#   §2 자리 - 세 정의가 저장소 묶음(머리 주석 ~ 끝 표지 주석) 밖의 최상위 문장 · 워커 사본 정의가 최상위 호출 문장보다 앞 ·
#      GUI 두 정의는 끝 표지 뒤 · Update-ConfigToLatest 정의 앞(D3 확정 자리)
#   §3 진리표 R1 ~ R10 + 더한 행 - 두 사본 각각(출력 1개 · hashtable · 키 셋 · Matching · PartyRole 은 대소문자까지 ·
#      Warning 은 빈 값 / 키 이름 · 값 글자 포함만 - 문구 전체는 다시 박지 않음) · 과도기 partyState 가 파티찾기 · 옛 파티원 매칭 줄보다도 먼저(R1d · R2d · R1e)
#   §4 워커 최상위 배선 - Resolve 대입(세 키 · 뿌리 · 기본값) · $abyssMatching 대입 · 경고 등록 if(조건 글 정확 일치) · 덮어쓰기 if 차례 ·
#      dungeons 세 키 읽기는 Resolve 호출 안 1곳씩 · $abyssMatching 비교 자리마다 그 비교를 담은 if 사슬(절 구성 · else) · 대입 글(W-h - 워커 전체 ·
#      호출 없는 -and 항은 정렬 · -or · -xor 항은 괄호째 · 리터럴 밖 공백만 접음) + 그 정규화가 같게 · 다르게 보는 꼴의 표본 다섯
#   §5 옛 줄 0 - 주석 뺀 워커 코드의 옛 두 글자는 Resolve 본문 안뿐 · $abyssMatching 대입은 2곳뿐(옛 별칭 대입 0)
#   §6 커스텀 해석(워커 실물) - '파티장' 받음 · 옛 두 글자 · '파티원' · '파티' 거부 · '파티 찾기' 는 '파티찾기' 로
#   §7 GUI 도우미(실물) - 정확히 '파티(파티장)' 만 '파티장', 그 밖 그대로
#   §8 주석 뺀 GUI 코드의 옛 두 글자는 Resolve GUI 사본 · 도우미 안뿐
#   §9 GUI 커스텀 매칭 생산처 셋([추가] 의 매칭 글 대입 · 칸 편집 매칭 열 선택지 · 방식 열 선택지 → 실물 방식 옵션 변환) → 워커 실물 해석 왕복
#      - 받는지 · 정규화된 매칭 글 · [추가] 는 갈래(if · elseif · else)와 조건 글까지(2026-12-11 변이 제안 - 셋 중 하나에 config 표기 '파티' 를 적은 꼴을
#      이 시험의 어느 행도 가르지 못함). [추가] 는 클릭 처리기 범위의 대입만 셉니다 - 처리기 밖 · 안쪽 블록 · 범위 접두를 가르는 표본 여섯(2026-12-11 구현 리뷰 ③)
# 끝 행이 돈 행 수를 고정합니다(중간에 조용히 끝나면 그 줄이 없음). 구현 전 소스에서는 §0 이 FAIL 하고 거기서 끝납니다.
# 본문 완주 표지(아래 finally - test_abyss_party_gui 꼴)가 끝 행에 못 닿은 꼴(같은 프로세스의 exit · 빠져나간 break · continue · 본문을 끊은 오류)을
#   FAIL 한 줄로 바꿉니다 - 러너는 FAIL 줄과 종료 코드만 보므로 끝 행이 없는 것만으로는 통과로 보입니다(2026-12-11 구현 리뷰 ② P1).
using namespace System.Management.Automation.Language
param([string]$WorkerPath = '', [string]$GuiPath = '')   # 변이 검증에서만: 바꾼 워커 · GUI 사본 경로 (없으면 이 저장소의 두 본체)
$ErrorActionPreference = 'Stop'
$fails = 0
$script:rowCount = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# ===== 상수 =====
$RESOLVE_NAME = 'Resolve-AbyssPartyConfig'
$HELPER_NAME = 'ConvertTo-AbyssCustomMatchingValue'
$CUSTOM_PARSE_NAME = 'ConvertFrom-AbyssCustomItemSpec'
$BUNDLE_HEADER_FRAGMENT = '어비스 완료 기록(handoff journal) 저장소'   # test_abyss_journal_store:79 와 같은 조각
$BUNDLE_END_FRAGMENT = '어비스 완료 기록 저장소 묶음 끝'                 # test_abyss_journal_store:80 와 같은 조각
$OLD_LEADER = '파티(파티장)'
$OLD_MEMBER = '파티(파티원)'
$CUSTOM_PREFIX = 'A|party|어려움|허상의 정박지|'   # 유효한 함께하기 접두(난이도 · 던전이 허용 목록 안) - 거부 행이 접두 때문에 헛통과하지 않게 C1 · C6 이 받음을 함께 봄
$CELL_PLAN_NAME = 'Get-AcrCellEditPlan'          # 어비스 리스트 칸 편집 계획(방식 열 2 · 매칭 열 5 의 선택지) - §9 에서 실물로 부름
$MODE_OPTION_NAME = 'ConvertFrom-AcrModeOption'  # 방식 열 선택지 글 → @{ Mode; Matching } - §9 에서 실물로 부름
$ADD_MATCHING_VARIABLE = 'acrMatchingText'       # [추가](btnAcrAdd) 가 만드는 항목의 매칭 글 변수 - §9 K1
$ADD_PARTY_CONDITION = 'if $rbAcrParty.Checked'  # [추가] 의 함께하기 절 표지(Get-IfBranchChain 꼴 - 'if ' + 조건 글) - 이 절 본문 안 대입만 함께하기 매칭으로 봄 - §9 K1
$ADD_BUTTON_VARIABLE = 'btnAcrAdd'               # [추가] 버튼 변수 - 처리기 = '$btnAcrAdd.Add_Click({ … })' 한 곳, 그 처리기 범위의 대입만 셈 - §9 K1

# ===== 도우미 =====
function Check-Equal {
    # 한 행 - 글로 바꿔 대소문자까지 견줍니다(-ceq: 'Member' 와 'member' 는 다른 값 - X3 · 변이 ⓜ)
    param([string]$Name, $Actual, $Expected)
    $script:rowCount++
    if ("$Actual" -ceq "$Expected") { "OK   $Name" } else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

function Get-EscapingJumpCount {
    # 뿌리(함수) 밖으로 빠져나가는 break · continue 수 - 뿌리 범위 안에 감싸는 반복문 · switch(LabeledStatementAst) · trap 이 없으면 셈.
    # 이름표가 있으면 같은 이름표여야 하고 상수가 아니면 빠져나가는 것으로 셈(test_abyss_party_gui Get-EscapingJumpCount 와 같은 규칙).
    # 같은 프로세스에서 부른 함수의 빠져나간 break · continue 는 부른 쪽 반복문을 끊어 행이 조용히 빠지거나, 반복문이 없으면 시험을 끝냅니다
    param($RootAst)
    $escapingCount = 0
    foreach ($jumpAst in @($RootAst.FindAll({ param($node) ($node -is [BreakStatementAst]) -or ($node -is [ContinueStatementAst]) }, $true))) {
        $jumpLabel = $null
        if ($jumpAst.Label) {
            if (-not ($jumpAst.Label -is [StringConstantExpressionAst])) { $escapingCount++; continue }
            $jumpLabel = [string]$jumpAst.Label.Value
        }
        $jumpEnclosed = $false
        $cursorAst = $jumpAst.Parent
        while (($null -ne $cursorAst) -and ($cursorAst.Extent.StartOffset -ge $RootAst.Extent.StartOffset) -and
            ($cursorAst.Extent.EndOffset -le $RootAst.Extent.EndOffset)) {
            if ($cursorAst -is [TrapStatementAst]) { $jumpEnclosed = $true; break }
            if (($cursorAst -is [LabeledStatementAst]) -and ((-not $jumpLabel) -or ([string]$cursorAst.Label -eq $jumpLabel))) { $jumpEnclosed = $true; break }
            if (($cursorAst -is [FunctionDefinitionAst]) -and ($cursorAst.Extent.StartOffset -ne $RootAst.Extent.StartOffset)) { break }
            $cursorAst = $cursorAst.Parent
        }
        if (-not $jumpEnclosed) { $escapingCount++ }
    }
    return $escapingCount
}

function Remove-CommentsByTokens {
    # 주석 토큰을 같은 길이 공백으로(줄바꿈 보존) - 위치가 원문과 같아 AST 오프셋으로 잘라 쓸 수 있습니다
    # (test_abyss_handoff_start:394 와 같은 구현 - 덧붙이기라 큰 워커에서도 선형)
    param([string]$Text, $Tokens)
    $builder = New-Object System.Text.StringBuilder ($Text.Length)
    $position = 0
    foreach ($token in $Tokens) {
        if ($token.Kind -ne [TokenKind]::Comment) { continue }
        [void]$builder.Append($Text, $position, $token.Extent.StartOffset - $position)
        [void]$builder.Append(($token.Text -replace '[^\r\n]', ' '))
        $position = $token.Extent.EndOffset
    }
    [void]$builder.Append($Text, $position, $Text.Length - $position)
    return $builder.ToString()
}

function Read-SourceModel {
    # 소스 하나 → @{ Path; Text; Ast; Tokens; CodeText(주석 뺀 사본); Functions(함수 정의 전부 - 문서 차례) }.
    # ParseInput 이라 오프셋이 Text 와 같습니다. 큰 워커를 한 번만 파싱 · 한 번만 훑게 함수 정의를 여기서 모읍니다
    param([string]$Path)
    $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
    $tokens = $null
    $parseErrors = $null
    $ast = [Parser]::ParseInput($text, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors.Count -gt 0) { throw ('파서 오류 {0}건({1}): {2}' -f $parseErrors.Count, $Path, $parseErrors[0].Message) }
    $functions = @($ast.FindAll({ param($node) $node -is [FunctionDefinitionAst] }, $true))
    return @{ Path = $Path; Text = $text; Ast = $ast; Tokens = $tokens; CodeText = (Remove-CommentsByTokens -Text $text -Tokens $tokens); Functions = $functions }
}

function Get-DefinitionFacts {
    # 이름이 같은 함수 정의(깊이 무관) → @{ Total; First(첫 정의 · 없으면 $null); TopLevel(첫 정의가 최상위 문장인가) }
    # 열쇠를 Count 로 두지 않습니다 - hashtable 은 .Count 속성이 열쇠보다 먼저 읽힘
    param([hashtable]$Model, [string]$Name)
    $found = @($Model.Functions | Where-Object { $_.Name -eq $Name })
    $result = @{ Total = $found.Count; First = $null; TopLevel = $false }
    if ($found.Count -eq 0) { return $result }
    $result.First = $found[0]
    $start = $found[0].Extent.StartOffset
    $result.TopLevel = (@($Model.Ast.EndBlock.Statements | Where-Object { ($_ -is [FunctionDefinitionAst]) -and ($_.Extent.StartOffset -eq $start) }).Count -eq 1)
    return $result
}

function Get-BundleRange {
    # 저장소 묶음 @{ Start(머리 주석 시작); End(끝 표지 주석 시작) } - 표지는 1개씩(journal_store Get-JournalBundle 과 같은 조각 ·
    # 같은 경계 규칙). 아니면 throw - 준비 단계에서 FAIL 로 끝남
    param([hashtable]$Model)
    $headers = New-Object System.Collections.Generic.List[object]
    $endMarkers = New-Object System.Collections.Generic.List[object]
    foreach ($token in $Model.Tokens) {
        if ($token.Kind -ne [TokenKind]::Comment) { continue }
        if ($token.Text.Contains($BUNDLE_HEADER_FRAGMENT)) { $headers.Add($token) }
        if ($token.Text.Contains($BUNDLE_END_FRAGMENT)) { $endMarkers.Add($token) }
    }
    if (($headers.Count -ne 1) -or ($endMarkers.Count -ne 1)) { throw ('묶음 표지 머리 {0}개 · 끝 {1}개(1개씩이어야 함): {2}' -f $headers.Count, $endMarkers.Count, $Model.Path) }
    if ($endMarkers[0].Extent.StartOffset -le $headers[0].Extent.StartOffset) { throw ('묶음 끝 표지가 머리 주석보다 앞입니다: {0}' -f $Model.Path) }
    return @{ Start = $headers[0].Extent.StartOffset; End = $endMarkers[0].Extent.StartOffset }
}

function Test-InsideBundle {
    # journal_store Get-JournalBundle 과 같은 기준 - 정의 시작이 [머리 주석 시작, 끝 표지 시작] 안이면 묶음 안
    param($Definition, [hashtable]$Range)
    $start = $Definition.Extent.StartOffset
    return (($start -ge $Range.Start) -and ($start -le $Range.End))
}

function Test-AstWithin {
    # 안쪽 노드가 바깥 노드의 범위 안인가(오프셋 비교 - 둘 중 하나가 없으면 거짓)
    param($Inner, $Outer)
    if (($null -eq $Inner) -or ($null -eq $Outer)) { return $false }
    return (($Inner.Extent.StartOffset -ge $Outer.Extent.StartOffset) -and ($Inner.Extent.EndOffset -le $Outer.Extent.EndOffset))
}

function Get-TokenSequence {
    # [StartOffset, EndOffset) 안에서 주석 · 입력 끝을 뺀 'Kind<탭>Text' 열 (test_abyss_journal_store:414 와 같은 구현 -
    # 토큰 사이 공백은 토큰이 아니라 빠지고, NewLine 토큰과 문자열 원문은 남음)
    param($Tokens, [int]$StartOffset, [int]$EndOffset)
    $low = 0
    $high = $Tokens.Count
    while ($low -lt $high) {
        $middle = [int][Math]::Floor(($low + $high) / 2)
        if ($Tokens[$middle].Extent.StartOffset -lt $StartOffset) { $low = $middle + 1 } else { $high = $middle }
    }
    $sequence = New-Object System.Collections.Generic.List[string]
    for ($index = $low; $index -lt $Tokens.Count; $index++) {
        $token = $Tokens[$index]
        if ($token.Extent.EndOffset -gt $EndOffset) { break }
        if ($token.Kind -eq [TokenKind]::Comment) { continue }
        if ($token.Kind -eq [TokenKind]::EndOfInput) { continue }
        $sequence.Add(([string]$token.Kind) + "`t" + $token.Text)
    }
    return $sequence.ToArray()
}

function Get-TextTokenSequence {
    # 함수 원문 하나를 따로 파싱한 토큰 열(비교기 대조용 - 같은 규칙)
    param([string]$Text)
    $tokens = $null
    $parseErrors = $null
    [void][Parser]::ParseInput($Text, [ref]$tokens, [ref]$parseErrors)
    return (Get-TokenSequence -Tokens $tokens -StartOffset 0 -EndOffset $Text.Length)
}

function Get-FirstDifference {
    # 두 토큰 열의 첫 차이 위치(같으면 -1) - 대소문자까지(-cne: 'leader' 와 'Leader' 는 다른 값)
    param([string[]]$Left, [string[]]$Right)
    $leftCount = @($Left).Count
    $rightCount = @($Right).Count
    $count = [Math]::Min($leftCount, $rightCount)
    for ($index = 0; $index -lt $count; $index++) {
        if ($Left[$index] -cne $Right[$index]) { return $index }
    }
    if ($leftCount -ne $rightCount) { return $count }
    return -1
}

function Get-PurityText {
    # 명령 호출 수 / 범위 지정 변수 수 / throw 수 - 순수 함수(D3 '입력만 봄 · 실패 경로 없음')는 0/0/0
    param($Definition)
    $commands = @($Definition.FindAll({ param($node) $node -is [CommandAst] }, $true)).Count
    $qualified = @($Definition.FindAll({ param($node) ($node -is [VariableExpressionAst]) -and -not $node.VariablePath.IsUnqualified }, $true)).Count
    $throws = @($Definition.FindAll({ param($node) $node -is [ThrowStatementAst] }, $true)).Count
    return ('{0}/{1}/{2}' -f $commands, $qualified, $throws)
}

function Format-Placement {
    # '정의 수 · 최상위 여부 · 묶음 안팎' - 정의가 없으면 '정의 없음'
    param([hashtable]$DefinitionFacts, [hashtable]$Range)
    if ($null -eq $DefinitionFacts.First) { return '정의 없음' }
    $level = $(if ($DefinitionFacts.TopLevel) { '최상위' } else { '최상위 아님' })
    $where = $(if (Test-InsideBundle -Definition $DefinitionFacts.First -Range $Range) { '묶음 안' } else { '묶음 밖' })
    return ('{0} · {1} · {2}' -f $DefinitionFacts.Total, $level, $where)
}

function Get-CommandArguments {
    # 명령 AST 의 인자 → 순서 있는 사전: '-이름 값' · '-이름:값' 은 이름 열쇠로, 위치 인자는 '#0' · '#1' … 열쇠로
    param($CommandAst)
    $arguments = [ordered]@{}
    $elements = @($CommandAst.CommandElements)
    $position = 0
    for ($index = 1; $index -lt $elements.Count; $index++) {
        $element = $elements[$index]
        if ($element -is [CommandParameterAst]) {
            if ($null -ne $element.Argument) { $arguments[$element.ParameterName] = $element.Argument; continue }
            if ((($index + 1) -lt $elements.Count) -and -not ($elements[$index + 1] -is [CommandParameterAst])) {
                $arguments[$element.ParameterName] = $elements[$index + 1]
                $index++
                continue
            }
            $arguments[$element.ParameterName] = $null
            continue
        }
        $arguments[('#' + $position)] = $element
        $position++
    }
    return $arguments
}

function Get-ConfigPathText {
    # Get-ConfigValue 경로 인자(@('dungeons', 'matching'))의 문자열 상수를 '.' 로 이은 글 - 없으면 ''
    param($PathAst)
    if ($null -eq $PathAst) { return '' }
    return (@($PathAst.FindAll({ param($node) $node -is [StringConstantExpressionAst] }, $true) | ForEach-Object { $_.Value }) -join '.')
}

function Format-ConfigRead {
    # 인자 안 Get-ConfigValue 하나 → '뿌리|경로|기본값'(예 '$config|dungeons.matching|우연한 만남'). 없거나 2개 이상이면 그 사실
    param($ArgumentAst)
    if ($null -eq $ArgumentAst) { return '인자 없음' }
    $reads = @($ArgumentAst.FindAll({ param($node) ($node -is [CommandAst]) -and ($node.GetCommandName() -eq 'Get-ConfigValue') }, $true))
    if ($reads.Count -ne 1) { return ('Get-ConfigValue {0}개' -f $reads.Count) }
    $readArguments = Get-CommandArguments -CommandAst $reads[0]
    $root = $(if ($readArguments.Contains('#0')) { $readArguments['#0'].Extent.Text } else { '(없음)' })
    $default = $readArguments['#2']
    $defaultText = $(if ($null -eq $default) { '(없음)' } elseif ($default -is [StringConstantExpressionAst]) { $default.Value } else { '식 ' + $default.Extent.Text })
    return ('{0}|{1}|{2}' -f $root, (Get-ConfigPathText -PathAst $readArguments['#1']), $defaultText)
}

function Get-WorkerWiring {
    # 워커 최상위 배선 → @{ Statement(Resolve 호출을 오른쪽 전체로 둔 최상위 대입); Call(그 호출); VariableText(대입 왼쪽 원문 -
    # 예 '$abyssPartyConfig'); Problem(못 찾은 까닭 - 찾으면 '') }. 결과 변수 이름은 R7 예를 박지 않고 여기서 캡처합니다
    param([hashtable]$Model, $ResolveDefinition, [object[]]$Commands)
    $result = @{ Statement = $null; Call = $null; VariableText = ''; Problem = '' }
    $calls = @($Commands | Where-Object { ($_.GetCommandName() -eq $RESOLVE_NAME) -and -not (Test-AstWithin -Inner $_ -Outer $ResolveDefinition) })
    if ($calls.Count -ne 1) { $result.Problem = ('정의 밖 호출 {0}곳' -f $calls.Count); return $result }
    $callStart = $calls[0].Extent.StartOffset
    $statement = @($Model.Ast.EndBlock.Statements | Where-Object { ($_.Extent.StartOffset -le $callStart) -and ($callStart -lt $_.Extent.EndOffset) }) | Select-Object -First 1
    if ($null -eq $statement) { $result.Problem = '최상위 문장 밖'; return $result }
    if (-not ($statement -is [AssignmentStatementAst])) { $result.Problem = '최상위 대입이 아님'; return $result }
    $right = $statement.Right
    $onlyCall = ($right -is [PipelineAst]) -and (@($right.PipelineElements).Count -eq 1) -and
        ($right.PipelineElements[0].Extent.StartOffset -eq $callStart) -and ($right.PipelineElements[0].Extent.EndOffset -eq $calls[0].Extent.EndOffset)
    if (-not $onlyCall) { $result.Problem = '대입 오른쪽이 호출 하나가 아님'; return $result }
    if (-not (($statement.Left -is [VariableExpressionAst]) -and $statement.Left.VariablePath.IsUnqualified)) { $result.Problem = '대입 왼쪽이 범위 없는 변수가 아님'; return $result }
    $result.Statement = $statement
    $result.Call = $calls[0]
    $result.VariableText = $statement.Left.Extent.Text
    return $result
}

function Get-NormalizedCodeText {
    # AST 하나의 주석 뺀 글(CodeText 는 같은 오프셋 - Read-SourceModel 의 사본 · 합성 표본은 표본 글 그대로) - 문자열 리터럴 밖의 공백 · 줄바꿈 연속만 공백 하나로
    #   접고 앞뒤를 다듬습니다(§4 W-h). 리터럴(작은 · 큰따옴표 문자열 노드 - 맨 낱말도 같은 노드지만 공백이 없음) 안은 그대로 둡니다
    #   (2026-12-11 구현 리뷰 ③ P2 - 전체를 접으면 '우연한  만남' 처럼 비교 값 안 공백만 바뀐 꼴이 같은 글로 지나감)
    param([string]$CodeText, $Node)
    $nodeStart = $Node.Extent.StartOffset
    $nodeLength = $Node.Extent.EndOffset - $nodeStart
    $literalMask = New-Object 'System.Boolean[]' $nodeLength
    foreach ($literalAst in @($Node.FindAll({ param($inner) ($inner -is [StringConstantExpressionAst]) -or ($inner -is [ExpandableStringExpressionAst]) }, $true))) {
        for ($maskOffset = $literalAst.Extent.StartOffset; $maskOffset -lt $literalAst.Extent.EndOffset; $maskOffset++) { $literalMask[$maskOffset - $nodeStart] = $true }
    }
    $textBuilder = New-Object System.Text.StringBuilder
    $spacePending = $false
    for ($charIndex = 0; $charIndex -lt $nodeLength; $charIndex++) {
        $currentChar = $CodeText[$nodeStart + $charIndex]
        if ((-not $literalMask[$charIndex]) -and [char]::IsWhiteSpace($currentChar)) { $spacePending = $true; continue }
        if ($spacePending -and ($textBuilder.Length -gt 0)) { [void]$textBuilder.Append(' ') }
        $spacePending = $false
        [void]$textBuilder.Append($currentChar)
    }
    return $textBuilder.ToString()
}

function Get-UnwrappedExpression {
    # 값이 같은 겉껍질(식 문장 · 요소 하나뿐인 파이프라인 · 괄호)을 벗긴 식(§4 W-h). 괄호 안이 명령 · 대입이면 괄호째 둡니다(식 안 호출은 괄호가 있어야 함)
    param($Node)
    $currentNode = $Node
    while ($true) {
        if (($currentNode -is [CommandExpressionAst]) -and ($currentNode.Redirections.Count -eq 0)) { $currentNode = $currentNode.Expression; continue }
        $pipelineNode = $null
        if ($currentNode -is [ParenExpressionAst]) { $pipelineNode = $currentNode.Pipeline } elseif ($currentNode -is [PipelineAst]) { $pipelineNode = $currentNode }
        if (($pipelineNode -is [PipelineAst]) -and ($pipelineNode.PipelineElements.Count -eq 1) -and ($pipelineNode.PipelineElements[0] -is [CommandExpressionAst]) -and
            ($pipelineNode.PipelineElements[0].Redirections.Count -eq 0)) {
            $currentNode = $pipelineNode.PipelineElements[0].Expression
            continue
        }
        return $currentNode
    }
}

function Get-AndTerms {
    # '-and' 사슬의 항을 소스 차례로 냅니다(§4 W-h). '-and' 는 왼쪽 결합이라 왼쪽 · 오른쪽을 차례로 펴고, 괄호로 묶인 '-and' 도 Get-UnwrappedExpression 으로 벗겨 폄
    param($Node)
    $termNode = Get-UnwrappedExpression $Node
    if (($termNode -is [BinaryExpressionAst]) -and ($termNode.Operator -eq [TokenKind]::And)) {
        Get-AndTerms $termNode.Left
        Get-AndTerms $termNode.Right
        return
    }
    $termNode
}

function Format-ConditionTerms {
    # 조건 · 대입 오른쪽 식 → '-and' 항을 ' -and ' 로 이은 글(§4 W-h). 항마다 Get-NormalizedCodeText(리터럴 밖 공백만 접음).
    #   호출(명령 · 메서드)이 없는 항뿐이면 항을 서수 차례로 정렬합니다 - 지금 워커 네 자리의 항(변수 · 상수 · '-not' · '-eq' · '-ne')은 차례를 바꿔도 결과가
    #   같음(2026-12-11 구현 리뷰 ③ P2: 디스패치의 두 '-ne' 항 차례만 바꾼 꼴이 FAIL 하던 과고정 · 워커에 Set-StrictMode 0 건이라 정의 안 된 변수 읽기도 오류가
    #   아님). 호출 항이 하나라도 있으면 소스 차례 그대로 - 단락 평가 차례가 호출 여부를 가름(동료 필요 팝업 판독은 매칭이 우연한 만남일 때만 돎).
    #   호출 없이 차례가 뜻을 바꾸는 항(괄호 대입 · '++' / '--' · '-match' 뒤 '$Matches' 읽기 · 실패하는 형 변환 · 인덱스)은 가르지 않습니다 - 지금 네 자리 0 ·
    #   관측 0 이라 막지 않음(그런 항을 더할 때 이 정렬 조건을 함께 봄 - 2026-12-11 리뷰 ③ 반영 뒤 점검).
    #   '-or' · '-xor' 항은 괄호를 씌워 적습니다 - '-and' 와 우선순위가 같아(왼쪽 결합) 벗긴 채 이으면 '$a -and ($b -or $c)' 와 '$a -and $b -or $c'
    #   (다른 식)가 같은 글이 됨(항 겉괄호를 벗기며 생긴 틈 - 2026-12-11 리뷰 ③ 반영 뒤 점검 · 표본 5)
    param([string]$CodeText, $Node)
    $termNodes = @(Get-AndTerms $Node)
    $termTexts = [string[]]@($termNodes | ForEach-Object {
            $termText = Get-NormalizedCodeText -CodeText $CodeText -Node $_
            if (($_ -is [BinaryExpressionAst]) -and (($_.Operator -eq [TokenKind]::Or) -or ($_.Operator -eq [TokenKind]::Xor))) { '(' + $termText + ')' } else { $termText }
        })
    $callTermCount = @($termNodes | Where-Object { $null -ne $_.Find({ param($inner) ($inner -is [CommandAst]) -or ($inner -is [InvokeMemberExpressionAst]) }, $true) }).Count
    if ($callTermCount -eq 0) { [Array]::Sort($termTexts, [StringComparer]::Ordinal) }
    return ($termTexts -join ' -and ')
}

function Get-MatchingComparisonContexts {
    # $abyssMatching 비교 자리 → 그 비교를 담은 자리 글(문서 차례 · 같은 if 사슬 · 같은 대입은 한 번만 - §4 W-h).
    #   비교 = $abyssMatching(범위 접두는 §5 O-3 과 같은 규칙으로 뗌)이 비교 연산자의 피연산자인 자리 - 괄호 · 형 변환으로 감싼 피연산자('($abyssMatching) -eq …' ·
    #   '[string]$abyssMatching -eq …')도 셉니다(2026-12-11 구현 리뷰 ③ - 직접 부모만 보던 수집이 빠뜨림).
    #   자리 글 = 비교를 담은 가장 가까운 ① if 사슬: 'if 사슬 ' + 절마다 'if [조건]' · 'elseif [조건]' + else 가 있으면 'else'(절 연결 - 어느 사슬의 몇째 절인지까지)
    #   ② 대입: '대입 <왼쪽> <연산자> <오른쪽>'(연산자는 토큰 글 그대로 - '+=' 를 '=' 로 적던 꼴을 고침) ③ 둘 다 없으면 '기타 <비교식>'.
    #   조건 · 오른쪽 글은 Format-ConditionTerms. 문장 묶음(StatementBlockAst · NamedBlockAst)에서 멈춰 if 본문 · 스크립트 블록 본문을 넘지 않습니다 -
    #   param 기본값 · 특성 인자 안의 비교는 예외로 바깥 조건 · 대입까지 올라감(2026-12-11 워커에 그런 자리 0)
    param($RootAst, [string]$CodeText)
    $comparisonNodes = New-Object System.Collections.Generic.List[object]
    $variableNodes = @($RootAst.FindAll({ param($node)
                ($node -is [VariableExpressionAst]) -and
                ((([string]$node.VariablePath.UserPath) -replace '^(?i)(script|global|local|private):', '') -eq 'abyssMatching') }, $true))
    foreach ($variableNode in $variableNodes) {
        $operandNode = $variableNode
        while ($true) {
            $operandParent = $operandNode.Parent
            if ($operandParent -is [ConvertExpressionAst]) { $operandNode = $operandParent; continue }
            if (($operandParent -is [CommandExpressionAst]) -and ($operandParent.Parent -is [PipelineAst]) -and ($operandParent.Parent.PipelineElements.Count -eq 1) -and
                ($operandParent.Parent.Parent -is [ParenExpressionAst])) { $operandNode = $operandParent.Parent.Parent; continue }
            break
        }
        $comparisonNode = $operandNode.Parent
        if (-not (($comparisonNode -is [BinaryExpressionAst]) -and
                ([string]$comparisonNode.Operator -match '^(I|C)(eq|ne|gt|ge|lt|le|like|notlike|match|notmatch|contains|notcontains|in|notin)$'))) { continue }
        if (@($comparisonNodes | Where-Object { [object]::ReferenceEquals($_, $comparisonNode) }).Count -eq 0) { $comparisonNodes.Add($comparisonNode) }
    }
    $seenContexts = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($comparisonNode in @($comparisonNodes | Sort-Object { $_.Extent.StartOffset })) {
        $contextKey = $null
        $contextText = $null
        $childNode = $comparisonNode
        $cursorNode = $comparisonNode.Parent
        while (($null -ne $cursorNode) -and -not (($cursorNode -is [StatementBlockAst]) -or ($cursorNode -is [NamedBlockAst]))) {
            if (($cursorNode -is [IfStatementAst]) -and (@($cursorNode.Clauses | Where-Object { [object]::ReferenceEquals($_.Item1, $childNode) }).Count -gt 0)) {
                $clauseTexts = @(for ($clauseIndex = 0; $clauseIndex -lt $cursorNode.Clauses.Count; $clauseIndex++) {
                        '{0} [{1}]' -f $(if ($clauseIndex -eq 0) { 'if' } else { 'elseif' }), (Format-ConditionTerms -CodeText $CodeText -Node $cursorNode.Clauses[$clauseIndex].Item1)
                    })
                if ($null -ne $cursorNode.ElseClause) { $clauseTexts += 'else' }
                $contextKey = 'if:' + $cursorNode.Extent.StartOffset
                $contextText = 'if 사슬 ' + ($clauseTexts -join ' · ')
                break
            }
            if (($cursorNode -is [AssignmentStatementAst]) -and [object]::ReferenceEquals($cursorNode.Right, $childNode)) {
                $contextKey = 'assign:' + $cursorNode.Extent.StartOffset
                $contextText = '대입 {0} {1} {2}' -f (Get-NormalizedCodeText -CodeText $CodeText -Node $cursorNode.Left), [TokenTraits]::Text($cursorNode.Operator),
                    (Format-ConditionTerms -CodeText $CodeText -Node $cursorNode.Right)
                break
            }
            $childNode = $cursorNode
            $cursorNode = $cursorNode.Parent
        }
        if ($null -eq $contextKey) {
            $contextKey = 'other:' + $comparisonNode.Extent.StartOffset
            $contextText = '기타 ' + (Get-NormalizedCodeText -CodeText $CodeText -Node $comparisonNode)
        }
        if ($seenContexts.Add($contextKey)) { $contextText }
    }
}

function Get-SampleAst {
    # 합성 표본 글 → AST(§4 W-h · §9 K1 표본 - 실물 소스는 꼴마다 한 자리뿐이라 판정의 다른 갈래는 표본으로만 돎). 파스 오류면 throw - 표본을 잘못 적은 꼴이 행 FAIL 로 보이게
    param([string]$SampleText)
    $sampleTokens = $null
    $sampleErrors = $null
    $sampleAst = [Parser]::ParseInput($SampleText, [ref]$sampleTokens, [ref]$sampleErrors)
    if (($null -ne $sampleErrors) -and ($sampleErrors.Count -gt 0)) { throw ('표본 파스 오류 {0}건: {1}' -f $sampleErrors.Count, $sampleErrors[0].Message) }
    return $sampleAst
}

function Get-LiteralOutside {
    # 주석 뺀 글에서 글자 조각이 나온 자리 가운데 주어진 정의들 밖인 것 → '조각:줄' 을 ',' 로(없으면 '없음')
    param([string]$CodeText, [string[]]$Literals, [object[]]$AllowedDefinitions)
    $found = New-Object System.Collections.Generic.List[string]
    foreach ($literal in $Literals) {
        $at = $CodeText.IndexOf($literal, [StringComparison]::Ordinal)
        while ($at -ge 0) {
            $inside = $false
            foreach ($definition in $AllowedDefinitions) {
                if (($null -ne $definition) -and ($at -ge $definition.Extent.StartOffset) -and ($at -lt $definition.Extent.EndOffset)) { $inside = $true }
            }
            if (-not $inside) { $found.Add(('{0}:{1}' -f $literal, $CodeText.Substring(0, $at).Split("`n").Count)) }
            $at = $CodeText.IndexOf($literal, $at + $literal.Length, [StringComparison]::Ordinal)
        }
    }
    if ($found.Count -eq 0) { return '없음' }
    return ($found -join ',')
}

function Test-LiteralWithin {
    # 정의 범위(주석 뺀 글) 안에 글자 조각이 있는가 - 정의가 없으면 거짓
    param([string]$CodeText, [string]$Literal, $Definition)
    if ($null -eq $Definition) { return $false }
    return $CodeText.Substring($Definition.Extent.StartOffset, $Definition.Extent.EndOffset - $Definition.Extent.StartOffset).Contains($Literal)
}

function Format-ResolveOutput {
    # Resolve 출력 → 'Matching/PartyRole/경고표지'. 출력 1개 · hashtable · Warning 문자열이 아니면 그 사실을 글로(FAIL 줄에 보임).
    # 경고표지: 빈 값 = '경고없음', 아니면 '경고(' + 조각마다 있음/없음 + ')' - 문구 전체는 다시 박지 않습니다(R7 7.1 · 열린 점 O4)
    param([object[]]$Outputs, [string[]]$WarningFragments)
    if ($Outputs.Count -ne 1) { return ('출력 {0}개' -f $Outputs.Count) }
    $result = $Outputs[0]
    if (-not ($result -is [hashtable])) { return ('출력 꼴 {0}' -f $(if ($null -eq $result) { 'null' } else { $result.GetType().Name })) }
    $warning = $result['Warning']
    if (-not ($warning -is [string])) { return 'Warning 이 문자열 아님' }
    $mark = '경고없음'
    if ($warning -ne '') {
        $marks = foreach ($fragment in @($WarningFragments)) {
            if ([string]::IsNullOrEmpty($fragment)) { continue }
            if ($warning.Contains($fragment)) { '있음' } else { '없음' }
        }
        $mark = '경고(' + (@($marks) -join ',') + ')'
    }
    return ('{0}/{1}/{2}' -f $result['Matching'], $result['PartyRole'], $mark)
}

function Get-ResolveShape {
    # 출력 모양 - R5 입력 한 번의 키 셋(정렬 · 대소문자 그대로)
    try {
        $outputs = @(Resolve-AbyssPartyConfig -Matching '파티' -PartyRole 'leader' -PartyState '')
        if (($outputs.Count -ne 1) -or -not ($outputs[0] -is [hashtable])) { return ('출력 {0}개 또는 hashtable 아님' -f $outputs.Count) }
        return (@($outputs[0].Keys | Sort-Object) -join ',')
    } catch {
        return ('threw: ' + $_.Exception.Message)
    }
}

function Test-ResolveRow {
    # 진리표 한 행 - 지금 정의된 사본(GUI 또는 워커)을 부릅니다. 예외는 행의 FAIL 로
    param([string]$Prefix, [hashtable]$Row)
    try {
        $outputs = @(Resolve-AbyssPartyConfig -Matching $Row.M -PartyRole $Row.R -PartyState $Row.S)
        $actual = Format-ResolveOutput -Outputs $outputs -WarningFragments @($Row.W)
    } catch {
        $actual = 'threw: ' + $_.Exception.Message
    }
    Check-Equal ('§3 {0} {1} {2}' -f $Prefix, $Row.Id, $Row.Note) $actual $Row.Expect
}

function Format-CustomItem {
    # 커스텀 항목 → 'Kind/Mode/Difficulty/Dungeon/Matching' · 없으면 'null' (test_abyss_custom_worker Describe-AbyssItem 에 Kind 를 더한 꼴)
    param($Item)
    if ($null -eq $Item) { return 'null' }
    return ('{0}/{1}/{2}/{3}/{4}' -f $Item.Kind, $Item.Mode, $Item.Difficulty, $Item.Dungeon, $Item.Matching)
}

function Format-HelperOutput {
    # 도우미 출력 → '[값]'(출력 1개 · 문자열일 때) - 빈 값 · 앞뒤 공백이 FAIL 줄에 보이게 괄호로 감쌈
    param([object[]]$Outputs)
    if ($Outputs.Count -ne 1) { return ('출력 {0}개' -f $Outputs.Count) }
    if (-not ($Outputs[0] -is [string])) { return ('출력 꼴 {0}' -f $(if ($null -eq $Outputs[0]) { 'null' } else { $Outputs[0].GetType().Name })) }
    return ('[' + $Outputs[0] + ']')
}

function Get-CustomRoundTrip {
    # 방식 · 매칭 글 → 워커 실물 해석(§6 에서 올린 ConvertFrom-AbyssCustomItemSpec)의 결과를 Format-CustomItem 꼴로(§9). 토큰은 §6 접두에서 방식 조각만
    # 바꾼 글 - 난이도 '어려움' · 던전 '허상의 정박지' 는 두 방식 모두 허용 목록 안이라 결과는 방식 · 매칭으로만 갈림. 예외는 결과 글로
    param([string]$Mode, [string]$Matching)
    try {
        return (Format-CustomItem -Item (ConvertFrom-AbyssCustomItemSpec -Spec ($CUSTOM_PREFIX.Replace('|party|', ('|' + $Mode + '|')) + $Matching)))
    } catch {
        return ('threw: ' + $_.Exception.Message)
    }
}

function Get-IfBranchChain {
    # 노드를 품은 if 갈래를 안쪽부터 바깥쪽으로 - 첫 절 본문이면 'if <조건 글>', 둘째 절부터 'elseif <조건 글>'(괄호 뺀 원문), else 본문이면 'else'(§9 K1).
    # if · elseif 를 가르는 까닭(2026-12-11 변이 제안 - 같은 줄 이웃): [추가] 의 'elseif → if' 는 사슬을 둘로 갈라 뒤 if 의 else 가 앞 갈래 글을 덮어쓰는데
    #   (파티 찾기 → 우연한 만남), 조건 글만 적으면 세 항목이 그대로라 가르지 못합니다.
    # test_abyss_exit_button Get-IfConditionChain 과 같은 찾기 - 여기는 함수 정의에서 멈추지 않고 -StopAst(§9 K1 은 [추가] 처리기 스크립트 블록)까지, 없으면 뿌리까지 감.
    #   스크립트 블록 경계는 넘습니다 - 처리기 안 '& { … }' 속 대입도 갈래를 적고, 범위는 Get-AddMatchingEntries 가 따로 표지로 적음
    param($Node, $StopAst = $null)
    $chain = @()
    $childAst = $Node
    $parentAst = $Node.Parent
    while (($null -ne $parentAst) -and -not [object]::ReferenceEquals($parentAst, $StopAst)) {
        if ($parentAst -is [IfStatementAst]) {
            for ($clauseIndex = 0; $clauseIndex -lt $parentAst.Clauses.Count; $clauseIndex++) {
                $clause = $parentAst.Clauses[$clauseIndex]
                if ([object]::ReferenceEquals($clause.Item2, $childAst)) {
                    $clauseKeyword = $(if ($clauseIndex -eq 0) { 'if' } else { 'elseif' })
                    $chain += ($clauseKeyword + ' ' + [string]$clause.Item1.Extent.Text)
                }
            }
            if ([object]::ReferenceEquals($parentAst.ElseClause, $childAst)) { $chain += 'else' }
        }
        $childAst = $parentAst
        $parentAst = $parentAst.Parent
    }
    return $chain
}

function Get-AddMatchingEntries {
    # [추가](btnAcrAdd) 클릭 처리기 안 '$acrMatchingText' 대입 가운데 함께하기 절 본문 안의 것(소스 차례) → @{ Problem; Entries } (§9 K1).
    #   처리기 = '$btnAcrAdd.Add_Click({ … })' 정확히 한 곳(아니면 Problem = '처리기 N'). 처리기 밖 대입(다른 함수 · 최상위)은 처리기 지역 변수를 바꾸지 않아
    #   세지 않습니다. 처리기 안이라도 처리기 범위라는 근거가 없는 대입은 표지를 붙여 기대 글과 어긋나게 합니다 - 안쪽 스크립트 블록('& { … }' · 함수 정의 등 -
    #   '안쪽 블록') · local: 밖의 범위 접두('범위 script' 등). 2026-12-11 구현 리뷰 ③ P1: '& { $acrMatchingText = '파티장' }' 을 K1 이 같은 글로 받았음 - 처리기에는
    #   '없음' 이 남아 [추가] 가 함께하기 + '—' 로 저장되고 워커가 거부. '. { }' · ForEach-Object 블록처럼 같은 범위에서 도는 블록도 '안쪽 블록' 으로, 같은
    #   범위에 쓰는 'private:' 도 '범위 private' 로 적습니다(보수 - 읽는 쪽이 인자로 넘기는지까지 보지 않음 · 2026-12-11 처리기 안 안쪽 블록 · private: 0).
    #   형을 붙인 '[string]$acrMatchingText = …' 는 같은 변수라 셉니다. if 가 아닌 감싼 문(trap · 반복문 · catch · switch - 보통 클릭에서 본문이 돌지 않을 수
    #   있음)은 가르지 않습니다 - 갈래 글은 if 만 적음(뜻 없는 꼴이라 막지 않음 · 관측 0 - 2026-12-11 리뷰 ③ 반영 뒤 점검)
    param($RootAst)
    $handlerCalls = @($RootAst.FindAll({ param($node)
                ($node -is [InvokeMemberExpressionAst]) -and ($node.Expression -is [VariableExpressionAst]) -and
                ((([string]$node.Expression.VariablePath.UserPath) -replace '^(?i)(script|global|local|private):', '') -eq $ADD_BUTTON_VARIABLE) -and
                ([string]$node.Member.Extent.Text -eq 'Add_Click') }, $true))
    if ($handlerCalls.Count -ne 1) { return @{ Problem = ('처리기 {0}' -f $handlerCalls.Count); Entries = @() } }
    $handlerArguments = @($handlerCalls[0].Arguments)
    if (($handlerArguments.Count -ne 1) -or -not ($handlerArguments[0] -is [ScriptBlockExpressionAst])) {
        return @{ Problem = '처리기 인자가 스크립트 블록 하나가 아님'; Entries = @() }
    }
    $handlerBlock = $handlerArguments[0].ScriptBlock
    $handlerAssignments = @($handlerBlock.FindAll({ param($node) $node -is [AssignmentStatementAst] }, $true) | Sort-Object { $_.Extent.StartOffset })
    $entries = @(foreach ($assignmentAst in $handlerAssignments) {
            $leftAst = $assignmentAst.Left
            while ($leftAst -is [ConvertExpressionAst]) { $leftAst = $leftAst.Child }
            if (-not ($leftAst -is [VariableExpressionAst])) { continue }
            $variablePath = [string]$leftAst.VariablePath.UserPath
            $scopePrefix = ''
            $variableName = $variablePath
            $colonIndex = $variablePath.IndexOf(':')
            if ($colonIndex -gt 0) { $scopePrefix = $variablePath.Substring(0, $colonIndex); $variableName = $variablePath.Substring($colonIndex + 1) }
            if ($variableName -ne $ADD_MATCHING_VARIABLE) { continue }
            $branchChain = @(Get-IfBranchChain -Node $assignmentAst -StopAst $handlerBlock)
            if ($branchChain -cnotcontains $ADD_PARTY_CONDITION) { continue }
            $scopeNode = $assignmentAst.Parent
            while (($null -ne $scopeNode) -and -not ($scopeNode -is [ScriptBlockAst])) { $scopeNode = $scopeNode.Parent }
            $noteParts = @()
            if (-not [object]::ReferenceEquals($scopeNode, $handlerBlock)) { $noteParts += '안쪽 블록' }
            if ($scopePrefix -and ($scopePrefix -ne 'local')) { $noteParts += ('범위 ' + $scopePrefix) }
            $literalValue = $null
            if (($assignmentAst.Operator -eq [TokenKind]::Equals) -and ($assignmentAst.Right -is [CommandExpressionAst]) -and
                ($assignmentAst.Right.Expression -is [StringConstantExpressionAst])) { $literalValue = [string]$assignmentAst.Right.Expression.Value }
            [pscustomobject]@{
                Branch = $branchChain[0]; Value = $literalValue; ExpressionText = [string]$assignmentAst.Extent.Text
                Note = $(if ($noteParts.Count -gt 0) { ' (' + ($noteParts -join ' · ') + ')' } else { '' })
            }
        })
    return @{ Problem = ''; Entries = $entries }
}

function Format-AddMatchingReport {
    # Get-AddMatchingEntries 결과 → 한 줄 글(항목을 ' ; ' 로 이음 - §9 K1). 항목 = 갈래 + 글 + 표지('식 …' 은 리터럴이 아닌 대입).
    #   -RoundTrip 이면 리터럴 글마다 워커 실물 해석을 ' → ' 로 이어 적음(실물 행)
    param([hashtable]$Report, [switch]$RoundTrip)
    if ($Report.Problem) { return [string]$Report.Problem }
    $entries = @($Report.Entries)
    if ($entries.Count -eq 0) { return '함께하기 절 안 대입 없음' }
    $entryTexts = @(foreach ($entry in $entries) {
            if ($null -eq $entry.Value) { '{0} 식 {1}{2}' -f $entry.Branch, $entry.ExpressionText, $entry.Note }
            elseif ($RoundTrip) { '{0} {1}{2} → {3}' -f $entry.Branch, $entry.Value, $entry.Note, (Get-CustomRoundTrip -Mode 'party' -Matching $entry.Value) }
            else { '{0} {1}{2}' -f $entry.Branch, $entry.Value, $entry.Note }
        })
    return ($entryTexts -join ' ; ')
}

# ===== 행 자료 =====
# 진리표(s = PartyState · m = Matching · r = PartyRole - R7 D3 표). W = 경고에 들어 있어야 할 조각(값이 빈 값이면 키 이름만)
$RESOLVE_ROWS = @(
    # R1 · R2 - 과도기 partyState 의 옛 두 값이 m · r 을 이김(표 차례상 옛 m 글자보다도 먼저)
    @{ Id = 'R1a'; Note = 's 옛 파티장 + m 우연한 만남 + r member'; M = '우연한 만남'; R = 'member'; S = '파티(파티장)'; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'R1b'; Note = 's 옛 파티장 + m 파티 + r member'; M = '파티'; R = 'member'; S = '파티(파티장)'; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'R1c'; Note = 's 옛 파티장 + m 빈 값(R10 경고 자리) + r 빈 값'; M = ''; R = ''; S = '파티(파티장)'; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'R2a'; Note = 's 옛 파티원 + m 우연한 만남 + r leader'; M = '우연한 만남'; R = 'leader'; S = '파티(파티원)'; W = @(); Expect = '파티원/member/경고없음' }
    @{ Id = 'R2b'; Note = 's 옛 파티원 + m 파티 + r leader'; M = '파티'; R = 'leader'; S = '파티(파티원)'; W = @(); Expect = '파티원/member/경고없음' }
    @{ Id = 'R2c'; Note = 's 옛 파티원 + m 옛 파티장 - s 가 먼저'; M = '파티(파티장)'; R = 'leader'; S = '파티(파티원)'; W = @(); Expect = '파티원/member/경고없음' }
    # R1d · R2d · R1e (2026-12-11 변이 제안 - R4(파티찾기) 줄을 두 사본 모두 R1 · R2 줄 앞으로 옮긴 꼴을 이 시험의 어느 행도 가르지 못함: m 파티찾기 + s 옛 값
    #   행이 없었고, 두 사본을 같게 고치면 §1 도 못 잡음). R1d · R2d 가 그 자리(R1 · R2 사이로 옮기면 R2d 만 잡음)이고, R1e 는 같은 꼴의 이웃 - R9(옛 파티원
    #   매칭) 줄을 R1 앞으로 옮긴 꼴(R2c 의 거울)입니다. R9 줄을 R1 · R2 사이로 옮긴 꼴은 출력이 같아(옛 파티원 s 는 R2 가 같은 값을 냄) 행으로 가르지 않고,
    #   R8 줄을 R2 앞(R1 앞 포함)으로 옮긴 꼴은 R2c 가 잡습니다
    @{ Id = 'R1d'; Note = 's 옛 파티장 + m 파티찾기 + r member - s 가 먼저'; M = '파티찾기'; R = 'member'; S = '파티(파티장)'; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'R2d'; Note = 's 옛 파티원 + m 파티찾기 + r leader - s 가 먼저'; M = '파티찾기'; R = 'leader'; S = '파티(파티원)'; W = @(); Expect = '파티원/member/경고없음' }
    @{ Id = 'R1e'; Note = 's 옛 파티장 + m 옛 파티원 + r member - s 가 먼저(R2c 의 거울)'; M = '파티(파티원)'; R = 'member'; S = '파티(파티장)'; W = @(); Expect = '파티장/leader/경고없음' }
    # R3 · R4 - 역할이 쓰이지 않는 매칭: r 정규화(member 만 member) · 경고 없음
    @{ Id = 'R3a'; Note = 'm 우연한 만남 + r member'; M = '우연한 만남'; R = 'member'; S = ''; W = @(); Expect = '우연한 만남/member/경고없음' }
    @{ Id = 'R3b'; Note = 'm 우연한 만남 + r 빈 값'; M = '우연한 만남'; R = ''; S = ''; W = @(); Expect = '우연한 만남/leader/경고없음' }
    @{ Id = 'R3c'; Note = 'm 우연한 만남 + r 모르는 값 - 경고 없음'; M = '우연한 만남'; R = 'boss'; S = ''; W = @(); Expect = '우연한 만남/leader/경고없음' }
    @{ Id = 'R4a'; Note = 'm 파티찾기 + r member'; M = '파티찾기'; R = 'member'; S = ''; W = @(); Expect = '파티찾기/member/경고없음' }
    @{ Id = 'R4b'; Note = 'm 파티찾기 + r 빈 값'; M = '파티찾기'; R = ''; S = ''; W = @(); Expect = '파티찾기/leader/경고없음' }
    @{ Id = 'R4c'; Note = 'm 파티찾기 + r 모르는 값 - 경고 없음'; M = '파티찾기'; R = 'boss'; S = ''; W = @(); Expect = '파티찾기/leader/경고없음' }
    # R5 ~ R7 - 새 꼴 파티 + 역할
    @{ Id = 'R5'; Note = 'm 파티 + r leader'; M = '파티'; R = 'leader'; S = ''; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'R6'; Note = 'm 파티 + r member'; M = '파티'; R = 'member'; S = ''; W = @(); Expect = '파티원/member/경고없음' }
    @{ Id = 'R7a'; Note = 'm 파티 + r 빈 값 - 파티장 + 역할 경고'; M = '파티'; R = ''; S = ''; W = @('partyRole'); Expect = '파티장/leader/경고(있음)' }
    @{ Id = 'R7b'; Note = 'm 파티 + r 모르는 값 - 파티장 + 역할 경고(키 · 값)'; M = '파티'; R = 'boss'; S = ''; W = @('partyRole', 'boss'); Expect = '파티장/leader/경고(있음,있음)' }
    # R8 · R9 - 옛 매칭 글자(r 무관)
    @{ Id = 'R8'; Note = 'm 옛 파티장 + r 빈 값'; M = '파티(파티장)'; R = ''; S = ''; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'R9'; Note = 'm 옛 파티원 + r 빈 값'; M = '파티(파티원)'; R = ''; S = ''; W = @(); Expect = '파티원/member/경고없음' }
    # R10 - 모르는 매칭: 우연한 만남 + r 정규화 + 매칭 경고
    @{ Id = 'R10a'; Note = 'm 빈 값'; M = ''; R = ''; S = ''; W = @('matching'); Expect = '우연한 만남/leader/경고(있음)' }
    @{ Id = 'R10b'; Note = 'm 파티원(옛 별칭 - 답변 3 폐기)'; M = '파티원'; R = ''; S = ''; W = @('matching', '파티원'); Expect = '우연한 만남/leader/경고(있음,있음)' }
    @{ Id = 'R10c'; Note = 'm 파티 찾기(공백 - config 에는 GUI 가 쓴 적 없는 값)'; M = '파티 찾기'; R = ''; S = ''; W = @('matching', '파티 찾기'); Expect = '우연한 만남/leader/경고(있음,있음)' }
    @{ Id = 'R10d'; Note = 'm 임의 글자'; M = 'xyz'; R = ''; S = ''; W = @('matching', 'xyz'); Expect = '우연한 만남/leader/경고(있음,있음)' }
    @{ Id = 'R10e'; Note = 'm 임의 글자 + r member - R10 도 r 정규화'; M = 'xyz'; R = 'member'; S = ''; W = @('matching', 'xyz'); Expect = '우연한 만남/member/경고(있음,있음)' }
    # R7 7.1 이 더한 행 - 옛 글자가 r 을 이김(M11) · r 대소문자 무시(D3)
    @{ Id = 'X1'; Note = 'R8 + r member - 옛 파티장 글자가 이김'; M = '파티(파티장)'; R = 'member'; S = ''; W = @(); Expect = '파티장/leader/경고없음' }
    @{ Id = 'X2'; Note = 'R9 + r leader - 옛 파티원 글자가 이김'; M = '파티(파티원)'; R = 'leader'; S = ''; W = @(); Expect = '파티원/member/경고없음' }
    @{ Id = 'X3'; Note = 'm 파티 + r Member(손 편집) - 출력은 소문자'; M = '파티'; R = 'Member'; S = ''; W = @(); Expect = '파티원/member/경고없음' }
    @{ Id = 'X4'; Note = 'm 파티 + r LEADER(손 편집) - 출력은 소문자'; M = '파티'; R = 'LEADER'; S = ''; W = @(); Expect = '파티장/leader/경고없음' }
    # 이 시험이 더한 행 - D3 문장(s 는 옛 두 값만 · 앞뒤 공백 그대로 · 비교는 대소문자 무시)
    @{ Id = 'Y1'; Note = 's 파티 - 옛 두 값 밖이라 보지 않음'; M = '우연한 만남'; R = ''; S = '파티'; W = @(); Expect = '우연한 만남/leader/경고없음' }
    @{ Id = 'Y2'; Note = 's 파티원 - 옛 두 값 밖이라 보지 않음'; M = '파티찾기'; R = 'member'; S = '파티원'; W = @(); Expect = '파티찾기/member/경고없음' }
    @{ Id = 'Y3'; Note = 'm 끝 공백 파티 - 공백을 지우지 않아 R10'; M = '파티 '; R = 'member'; S = ''; W = @('matching'); Expect = '우연한 만남/member/경고(있음)' }
    @{ Id = 'Y4'; Note = 'r 끝 공백 member - 공백을 지우지 않아 R7'; M = '파티'; R = 'member '; S = ''; W = @('partyRole'); Expect = '파티장/leader/경고(있음)' }
    @{ Id = 'Y5'; Note = 'm 우연한 만남 + r MEMBER - r 정규화도 대소문자 무시'; M = '우연한 만남'; R = 'MEMBER'; S = ''; W = @(); Expect = '우연한 만남/member/경고없음' }
    # [string] 매개변수 계약 - 배열은 공백으로 이은 글자 하나('파티 파티')라 R10. 형이 없으면 -eq '파티' 가 배열 거르기로 참이 되어 파티원으로 샘
    @{ Id = 'Y6'; Note = 'm 배열(파티 · 파티) - [string] 이 글자 하나로 받아 R10'; M = @('파티', '파티'); R = 'member'; S = ''; W = @('matching', '파티 파티'); Expect = '우연한 만남/member/경고(있음,있음)' }
)
$CUSTOM_ROWS = @(
    @{ Id = 'C1'; Tail = '파티장'; Expect = 'abyss/party/어려움/허상의 정박지/파티장'; Note = '새 토큰을 받음(R7 W1 · D7)' }
    @{ Id = 'C2'; Tail = '파티(파티장)'; Expect = 'null'; Note = '옛 토큰은 형식 오류(R7 W1 - 정규화는 GUI 이전 · 불러오기, D2)' }
    @{ Id = 'C3'; Tail = '파티(파티원)'; Expect = 'null'; Note = '거부(지금과 같음)' }
    @{ Id = 'C4'; Tail = '파티원'; Expect = 'null'; Note = '거부(D1 닫힌 값 집합 · v10 1.5 이어받음)' }
    @{ Id = 'C5'; Tail = '파티'; Expect = 'null'; Note = '거부(D1 - 받으면 파티장 분기의 else 인 파티 찾기 갈래로 샘)' }
    @{ Id = 'C6'; Tail = '파티 찾기'; Expect = 'abyss/party/어려움/허상의 정박지/파티찾기'; Note = '공백 표기는 파티찾기로(워커 커스텀 해석의 정규화 그대로)' }
)
$HELPER_ROWS = @(
    @{ Id = 'H1'; Given = '파티(파티장)'; Expect = '[파티장]' }
    @{ Id = 'H2'; Given = '파티장'; Expect = '[파티장]' }
    @{ Id = 'H3'; Given = '우연한 만남'; Expect = '[우연한 만남]' }
    @{ Id = 'H4'; Given = '파티 찾기'; Expect = '[파티 찾기]' }
    @{ Id = 'H5'; Given = '파티(파티원)'; Expect = '[파티(파티원)]' }
    @{ Id = 'H6'; Given = '없음'; Expect = '[없음]' }
    @{ Id = 'H7'; Given = ''; Expect = '[]' }
    @{ Id = 'H8'; Given = ' 파티(파티장)'; Expect = '[ 파티(파티장)]' }
    @{ Id = 'H9'; Given = '파티(파티장) '; Expect = '[파티(파티장) ]' }
)

# ===== 준비 =====
$guiSourcePath = $(if ($GuiPath) { $GuiPath } else { Join-Path $projectRoot 'mabinogi_gui.ps1' })
$workerSourcePath = $(if ($WorkerPath) { $WorkerPath } else { Join-Path $projectRoot 'mabinogi_run_once.ps1' })
try {
    $guiModel = Read-SourceModel -Path $guiSourcePath
    $workerModel = Read-SourceModel -Path $workerSourcePath
    $guiBundle = Get-BundleRange -Model $guiModel
    $workerBundle = Get-BundleRange -Model $workerModel
} catch {
    "FAIL 준비: $($_.Exception.Message)"
    exit 1
}

# ── §0 소스 ──
$facts = [ordered]@{
    'GUI Resolve'      = (Get-DefinitionFacts -Model $guiModel -Name $RESOLVE_NAME)
    '워커 Resolve'     = (Get-DefinitionFacts -Model $workerModel -Name $RESOLVE_NAME)
    'GUI 도우미'       = (Get-DefinitionFacts -Model $guiModel -Name $HELPER_NAME)
    '워커 커스텀 해석' = (Get-DefinitionFacts -Model $workerModel -Name $CUSTOM_PARSE_NAME)
    'GUI 칸 계획'      = (Get-DefinitionFacts -Model $guiModel -Name $CELL_PLAN_NAME)
    'GUI 방식 옵션'    = (Get-DefinitionFacts -Model $guiModel -Name $MODE_OPTION_NAME)
}
# 함수마다 '0' 인 글 - §0-2 · §0-2b 의 기대 글과 아래 게이트가 같은 글을 봄(2026-12-11 §9 보강에서 넷 → 여섯: 리터럴로 두면 게이트 글만
#   옛 개수로 남을 때 행이 다 통과한 채 exit 0 - FAIL 줄 없이 본문을 건너뜀)
$allZeroText = (@($facts.Keys | ForEach-Object { '0' }) -join ' · ')
Check-Equal '§0-1 정의 수(깊이 무관): GUI Resolve · 워커 Resolve · GUI 도우미 · 워커 커스텀 해석 · GUI 칸 계획 · GUI 방식 옵션 (다시 정의하면 실물은 나중 정의 - 이 시험은 첫 정의를 돌림)' `
    (@($facts.Values | ForEach-Object { $_.Total }) -join ' · ') '1 · 1 · 1 · 1 · 1 · 1'
$exitCounts = @($facts.Values | ForEach-Object {
        if ($null -eq $_.First) { '없음' } else { @($_.First.FindAll({ param($node) $node -is [ExitStatementAst] }, $true)).Count }
    })
Check-Equal '§0-2 정적: 여섯 함수 안 exit 0건 (같은 프로세스 실행 - exit 는 시험을 FAIL 줄 없이 끝냄)' ($exitCounts -join ' · ') $allZeroText
$jumpCounts = @($facts.Values | ForEach-Object {
        if ($null -eq $_.First) { '없음' } else { Get-EscapingJumpCount $_.First }
    })
Check-Equal '§0-2b 정적: 여섯 함수 밖으로 빠져나가는 break · continue 0건 (같은 프로세스 실행 - 부른 쪽 반복문을 끊어 행이 조용히 빠지거나, 반복문이 없으면 시험을 FAIL 줄 없이 끝냄)' `
    ($jumpCounts -join ' · ') $allZeroText
if ((($exitCounts -join ' · ') -ne $allZeroText) -or (($jumpCounts -join ' · ') -ne $allZeroText)) { exit $fails }   # 없거나 exit · 빠져나가는 점프가 든 함수는 부르지 않고 여기서 끝냄(구현 전 붉은 시작도 여기)
# 본문 완주 표지(test_abyss_party_gui 꼴): 본문 try 의 마지막 문장에서만 참. finally 가 거짓을 보면 FAIL 한 줄 - §0-2 · §0-2b 가 실물을 부르기 전에
#   막고, 이 표지는 그 밖의 꼴(정적 행이 못 보는 탈출 · 본문을 끊은 오류 · 시험 자신의 실수)을 받습니다(2026-12-11 구현 리뷰 ② P1)
$script:bodyCompleted = $false
try {
    $guiResolve = $facts['GUI Resolve'].First
    $workerResolve = $facts['워커 Resolve'].First
    $helperDefinition = $facts['GUI 도우미'].First
    Check-Equal '§0-3 정적: Resolve GUI · 워커 사본 · GUI 도우미의 명령 호출 / 범위 지정 변수 / throw (순수 - 입력만 보고 경고는 돌려주기만, D3)' `
        ('{0} · {1} · {2}' -f (Get-PurityText -Definition $guiResolve), (Get-PurityText -Definition $workerResolve), (Get-PurityText -Definition $helperDefinition)) '0/0/0 · 0/0/0 · 0/0/0'
    $parameterTypeTexts = foreach ($definition in @($guiResolve, $workerResolve, $helperDefinition)) {
        # 이름=형(param 블록 · 함수 머리 괄호 어느 쪽이든). 형이 없으면 Object
        $parameters = $(if ($null -ne $definition.Body.ParamBlock) { @($definition.Body.ParamBlock.Parameters) } else { @($definition.Parameters) })
        (@($parameters | Where-Object { $null -ne $_ } | ForEach-Object { '{0}={1}' -f $_.Name.VariablePath.UserPath, $_.StaticType.Name }) -join ',')
    }
    Check-Equal '§0-4 정적: Resolve GUI · 워커 사본 · GUI 도우미의 매개변수 형 ([string] - 생략 · $null · 배열도 글자 하나로 받아 -eq 가 배열 거르기로 바뀌지 않음, D3)' `
        (@($parameterTypeTexts) -join ' · ') 'Matching=String,PartyRole=String,PartyState=String · Matching=String,PartyRole=String,PartyState=String · Matching=String'
    # 워커 명령은 이름 둘만 한 번 훑어 모읍니다(배선 · 세 키 읽기)
    $workerCommands = @($workerModel.Ast.FindAll({ param($node) ($node -is [CommandAst]) -and (@($RESOLVE_NAME, 'Get-ConfigValue') -contains $node.GetCommandName()) }, $true))
    $wiring = Get-WorkerWiring -Model $workerModel -ResolveDefinition $workerResolve -Commands $workerCommands

    # ── §1 두 사본 본문 동일 ──
    try {
        $guiResolveTokens = @(Get-TokenSequence -Tokens $guiModel.Tokens -StartOffset $guiResolve.Extent.StartOffset -EndOffset $guiResolve.Extent.EndOffset)
        $workerResolveTokens = @(Get-TokenSequence -Tokens $workerModel.Tokens -StartOffset $workerResolve.Extent.StartOffset -EndOffset $workerResolve.Extent.EndOffset)
        $at = Get-FirstDifference -Left $guiResolveTokens -Right $workerResolveTokens
        Check-Equal '§1-1 두 사본: 주석 토큰만 뺀 토큰 열이 같음 (Kind+Text · NewLine 포함 · 문자열 원문 · 대소문자 구분 - journal_store J14 와 같은 규칙)' `
            $(if ($at -lt 0) { '같음' } else { '다름 - 토큰 ' + $at }) '같음'
        # 비교기 대조 - GUI 사본 원문을 메모리에서만 바꿔 같은 규칙으로 견줍니다
        $sampleText = $guiResolve.Extent.Text
        $baseline = @(Get-TextTokenSequence -Text $sampleText)
        Check-Equal '§1-2 대조: 함수만 따로 파싱한 토큰 열 = 파일 파싱 토큰 열' (Get-FirstDifference -Left $baseline -Right $guiResolveTokens) -1
        $sampleTokens = $null
        $sampleErrors = $null
        [void][Parser]::ParseInput($sampleText, [ref]$sampleTokens, [ref]$sampleErrors)
        $literalToken = @($sampleTokens | Where-Object { ($_.Kind -eq [TokenKind]::StringLiteral) -and ($_.Text.Length -gt 2) }) | Select-Object -First 1
        $lowerToken = @($sampleTokens | Where-Object { ($_.Kind -eq [TokenKind]::StringLiteral) -and ($_.Text -cmatch '[a-z]') }) | Select-Object -First 1
        $equalsToken = @($sampleTokens | Where-Object { $_.Kind -eq [TokenKind]::Equals }) | Select-Object -First 1
        $newLineToken = @($sampleTokens | Where-Object { $_.Kind -eq [TokenKind]::NewLine }) | Select-Object -First 1
        if (($null -eq $literalToken) -or ($null -eq $lowerToken) -or ($null -eq $equalsToken) -or ($null -eq $newLineToken)) {
            Check-Equal '§1-3 대조 재료(문자열 · 소문자 든 문자열 · 대입 · 줄바꿈 토큰)' '없음' '있음'
        } else {
            $charAt = $literalToken.Extent.StartOffset + 1
            $charChanged = $sampleText.Remove($charAt, 1).Insert($charAt, [string][char]([int]$sampleText[$charAt] + 1))
            Check-Equal '§1-3 대조: 문자열 안 글자 1개 바꿈 = 다름' ((Get-FirstDifference -Left $baseline -Right @(Get-TextTokenSequence -Text $charChanged)) -ge 0) 'True'
            $caseAt = $lowerToken.Extent.StartOffset + ([regex]::Match($lowerToken.Text, '[a-z]')).Index
            $caseChanged = $sampleText.Remove($caseAt, 1).Insert($caseAt, ([string]$sampleText[$caseAt]).ToUpperInvariant())
            Check-Equal '§1-4 대조: 문자열 안 소문자 1개를 대문자로 = 다름 (대소문자 구분 - leader 와 Leader)' ((Get-FirstDifference -Left $baseline -Right @(Get-TextTokenSequence -Text $caseChanged)) -ge 0) 'True'
            $spacesAdded = $sampleText.Insert($equalsToken.Extent.StartOffset, '   ')
            Check-Equal '§1-5 대조: 토큰 사이 공백 추가 = 같음' (Get-FirstDifference -Left $baseline -Right @(Get-TextTokenSequence -Text $spacesAdded)) -1
            $blankLineAdded = $sampleText.Insert($newLineToken.Extent.EndOffset, "`r`n")
            Check-Equal '§1-6 대조: 빈 줄 1개 추가 = 다름 (NewLine 토큰 보존 - 주석만 있는 줄 수도 두 사본이 같아야 함)' ((Get-FirstDifference -Left $baseline -Right @(Get-TextTokenSequence -Text $blankLineAdded)) -ge 0) 'True'
        }
    } catch {
        "FAIL §1 실행 중 예상 밖 예외: $($_.Exception.Message)"
        $fails++
    }

    # ── §2 자리 ──
    try {
        Check-Equal '§2 P1 [GUI 사본] Resolve 정의: 정의 수 · 최상위 · 저장소 묶음(묶음 머리 · 끝 표지 사이) 밖' (Format-Placement -DefinitionFacts $facts['GUI Resolve'] -Range $guiBundle) '1 · 최상위 · 묶음 밖'
        Check-Equal '§2 P2 [워커 사본] Resolve 정의: 정의 수 · 최상위 · 저장소 묶음(묶음 머리 · 끝 표지 사이) 밖' (Format-Placement -DefinitionFacts $facts['워커 Resolve'] -Range $workerBundle) '1 · 최상위 · 묶음 밖'
        Check-Equal '§2 P3 GUI 도우미 정의: 정의 수 · 최상위 · 저장소 묶음 밖' (Format-Placement -DefinitionFacts $facts['GUI 도우미'] -Range $guiBundle) '1 · 최상위 · 묶음 밖'
        $p4 = $(if ($null -eq $wiring.Statement) { '최상위 Resolve 대입 없음 - ' + $wiring.Problem } else { [string]($workerResolve.Extent.EndOffset -lt $wiring.Statement.Extent.StartOffset) })
        Check-Equal '§2 P4 워커 사본 정의 끝 < 최상위 Resolve 대입 시작 (스크립트는 정의를 끌어올리지 않음 - 뒤면 실행에서 CommandNotFound)' $p4 'True'
        $updateFacts = Get-DefinitionFacts -Model $guiModel -Name 'Update-ConfigToLatest'
        $p5 = foreach ($definition in @($guiResolve, $helperDefinition)) {
            if ($null -eq $updateFacts.First) { '이전 함수 없음'; continue }
            [string](($definition.Extent.StartOffset -gt $guiBundle.End) -and ($definition.Extent.EndOffset -lt $updateFacts.First.Extent.StartOffset))
        }
        Check-Equal '§2 P5 GUI Resolve · 도우미: 묶음 끝 표지 뒤 · Update-ConfigToLatest 정의 앞 (D3 확정 자리 - 첫 이전 호출보다도 앞)' (@($p5) -join ' · ') 'True · True'
    } catch {
        "FAIL §2 실행 중 예상 밖 예외: $($_.Exception.Message)"
        $fails++
    }

    # ── §3 진리표 (두 사본 각각 - GUI 사본을 정의해 돌리고 워커 사본으로 다시 정의해 같은 행을 돌림) ──
    $copyTexts = [ordered]@{ '[GUI 사본]' = $guiResolve.Extent.Text; '[워커 사본]' = $workerResolve.Extent.Text }
    foreach ($copyPrefix in @($copyTexts.Keys)) {
        try {
            Invoke-Expression $copyTexts[$copyPrefix]   # 최상위 문장 안이라 스크립트 범위에 정의 - 다음 사본이 같은 이름을 덮어씀
        } catch {
            "FAIL §3 $copyPrefix 정의 실패: $($_.Exception.Message)"
            $fails++
            continue
        }
        Check-Equal ('§3 {0} S 출력 모양: 키 셋(대소문자까지 · hashtable - D3 서명)' -f $copyPrefix) (Get-ResolveShape) 'Matching,PartyRole,Warning'
        foreach ($row in $RESOLVE_ROWS) { Test-ResolveRow -Prefix $copyPrefix -Row $row }
    }

    # ── §4 워커 최상위 배선 ──
    try {
        Check-Equal '§4 W-a Resolve 호출: 워커 정의 밖 1곳 · 최상위 대입의 오른쪽 전체 · 왼쪽은 범위 없는 변수 (D3 쓰는 곳 1)' `
            $(if ($wiring.Problem) { $wiring.Problem } else { '1곳 · 최상위 대입' }) '1곳 · 최상위 대입'
        $parameterTexts = foreach ($parameterName in @('Matching', 'PartyRole', 'PartyState')) {
            if ($null -eq $wiring.Call) { '{0}=찾지 못함' -f $parameterName; continue }
            $resolveArguments = Get-CommandArguments -CommandAst $wiring.Call
            '{0}={1}' -f $parameterName, (Format-ConfigRead -ArgumentAst $resolveArguments[$parameterName])
        }
        Check-Equal '§4 W-b 세 키: 이름 인자마다 Get-ConfigValue 하나(뿌리|경로|기본값 - D3 쓰는 곳 1)' (@($parameterTexts) -join ' · ') `
            'Matching=$config|dungeons.matching|우연한 만남 · PartyRole=$config|dungeons.partyRole|leader · PartyState=$config|dungeons.partyState|'
        $topStatements = @($workerModel.Ast.EndBlock.Statements)
        $resultMatching = '[string]' + $wiring.VariableText + '.Matching'
        $resultWarning = $wiring.VariableText + '.Warning'
        $matchingAssignments = @($topStatements | Where-Object { ($_ -is [AssignmentStatementAst]) -and ($_.Left.Extent.Text -ceq '$abyssMatching') -and ($_.Right.Extent.Text -ceq $resultMatching) })
        Check-Equal '§4 W-c 최상위 $abyssMatching = [string]<Resolve 결과>.Matching 1곳' $matchingAssignments.Count 1
        # W-d 조건은 글 정확 일치로 봅니다 - W-e 처럼 절 조건 원문(Extent.Text)을 견주되 여기는 -ceq 로 대소문자까지(2026-12-11 변이 제안 - 조건을
        #   '-not <결과>.Warning' 으로 뒤집은 꼴을 옛 포함 검사(.Contains)는 가르지 못함). 같은 뜻으로 고쳐 써도(예: -ne 빈 값) 이 행을 함께 고칩니다
        $warningIfs = @($topStatements | Where-Object {
                ($_ -is [IfStatementAst]) -and ($_.Clauses.Count -eq 1) -and ($null -eq $_.ElseClause) -and ($wiring.VariableText -ne '') -and
                ($_.Clauses[0].Item1.Extent.Text -ceq $resultWarning) -and
                (@($_.Clauses[0].Item2.FindAll({ param($node) ($node -is [CommandAst]) -and ($node.GetCommandName() -eq 'Add-ConfigValidationWarning') -and $node.Extent.Text.Contains($resultWarning) }, $true)).Count -eq 1)
            })
        Check-Equal '§4 W-d 경고 등록 if 1개: 최상위 · else 없음 · 조건 글이 정확히 <결과>.Warning(-not 등 덧붙임 없음) · 본문에 그 값을 넘기는 Add-ConfigValidationWarning 하나' $warningIfs.Count 1
        $overrideIfs = @($topStatements | Where-Object { ($_ -is [IfStatementAst]) -and ($_.Clauses[0].Item1.Extent.Text -eq '$script:abyssCustomPreparsed') -and $_.Clauses[0].Item2.Extent.Text.Contains('$dungeonMode = ') })
        Check-Equal '§4 W-e 커스텀 덮어쓰기 if 1개 (test_abyss_handoff_gui 의 덮어쓰기 if 찾기와 같음)' $overrideIfs.Count 1
        $order = '찾지 못함'
        if (($null -ne $wiring.Statement) -and ($matchingAssignments.Count -eq 1) -and ($warningIfs.Count -eq 1) -and ($overrideIfs.Count -eq 1)) {
            $resolveAt = $wiring.Statement.Extent.StartOffset
            $matchingAt = $matchingAssignments[0].Extent.StartOffset
            $warningAt = $warningIfs[0].Extent.StartOffset
            $overrideAt = $overrideIfs[0].Extent.StartOffset
            $order = '{0} · {1}' -f (($resolveAt -lt $matchingAt) -and ($matchingAt -lt $overrideAt)), (($resolveAt -lt $warningAt) -and ($warningAt -lt $overrideAt))
        }
        Check-Equal '§4 W-f 차례: Resolve 대입 < $abyssMatching 대입 < 덮어쓰기 if · Resolve 대입 < 경고 if < 덮어쓰기 if' $order 'True · True'
        $readTexts = foreach ($key in @('matching', 'partyRole', 'partyState')) {
            $matched = @($workerCommands | Where-Object {
                    if ($_.GetCommandName() -ne 'Get-ConfigValue') { return $false }
                    $readArguments = Get-CommandArguments -CommandAst $_
                    (Get-ConfigPathText -PathAst $readArguments['#1']) -ceq ('dungeons.' + $key)
                })
            $inside = @($matched | Where-Object { Test-AstWithin -Inner $_ -Outer $wiring.Call })
            '{0} {1}(Resolve 인자 안 {2})' -f $key, $matched.Count, $inside.Count
        }
        Check-Equal '§4 W-g dungeons 세 키 읽기: 워커 전체에서 1곳씩 · 모두 Resolve 호출 안 (옛 matching · partyState 줄이 남지 않음 - R7 W2)' (@($readTexts) -join ' · ') `
            'matching 1(Resolve 인자 안 1) · partyRole 1(Resolve 인자 안 1) · partyState 1(Resolve 인자 안 1)'
        # W-h (2026-12-11 변이 제안 - 다음 셋을 이 시험의 어느 행도 가르지 못함: 입장 갈래 if 사슬 첫 절의 값 '파티장' → '파티'(config 값과 워커 안 값을
        #   헷갈린 꼴 - 파티장이 파티 찾기 갈래로 샘) · 같은 조건을 Resolve 결과 .PartyRole -eq 'leader' 로 바꾼 꼴(해석된 역할이 leader 이면 우연한 만남 ·
        #   파티찾기도 파티장 갈래로 샘) · 파티원 디스패치 조건에서 방식 항 $dungeonMode -eq 'party' 를 뺀 꼴 - §4 의 다른 행은 최상위 배선 · Resolve 호출 ·
        #   dungeons 키 읽기만 보고 $abyssMatching 비교는 보지 않음)
        #   $abyssMatching 비교 자리마다 그 비교를 담은 if 사슬 · 대입 글(Get-MatchingComparisonContexts - 문서 차례). 쓰기(대입 왼쪽 - W-c · §5 O-3 이 고정)와
        #   비교가 아닌 읽기(Test-AbyssRetryRoute -Matching 인자 - test_abyss_party_leader P5e-2 가 그 대입 오른쪽 글을 고정)는 뺍니다. switch ($abyssMatching) 는
        #   비교 연산자가 아니라 들어가지 않습니다.
        #   같게 보는 것(2026-12-11 구현 리뷰 ③ P2 - 과고정): 호출 없는 '-and' 항의 차례 · 항 겉괄호 · 리터럴 밖 공백 · 줄바꿈의 연속(한 칸으로 접음 - 공백 유무 ·
        #   백틱 줄 이음은 다르게 봄 · 반영 뒤 점검). 다르게 보는 것: 항 더하기 · 빼기 ·
        #   바꾸기, 호출 항이 있는 조건의 항 차례(단락 평가), '-or' · '-xor' 항의 괄호 유무(표본 5), 리터럴 안 글자 · 공백, 비교를 담은 자리(if 사슬의 절 구성 ·
        #   else 유무 · 대입 연산자). 비교를 중간
        #   변수로 꺼낸 꼴도 자리가 if 에서 대입으로 바뀌어 다르게 봅니다 - 그 변수가 어느 갈래를 가르는지는 이 행이 따라가지 않으므로 고친 사람이 이 행을 함께
        #   고치며 봅니다(같은 리뷰가 과고정으로 든 꼴이지만 받지 않음 - 변수 흐름을 따라가는 셈은 이 행의 몫을 넘음).
        #   고칠 때: 비교 자리를 더하거나 빼거나, 그 비교를 담은 조건 · 대입 글을 고치면(다른 항 포함 - 디스패치의 $contentCategory · $deepMode 항, 동료 필요
        #   팝업 호출 등) 이 행을 함께 고칩니다. 디스패치 대입은 test_abyss_party_member 의 디스패치 정규식도 앞 · 끝을 봅니다
        #   2026-12-21(구현 명세 ⑥d 8.1 · 8.3): '이 실행이 파티장 판인가'(Test-AbyssPartyLeaderRun 의 return - 방식 항까지 네 칸은 test_abyss_party_leader LR0)가
        #   늘었고, 파티장은 첫 입장 함수가 입장 확인까지 맡아 공용 매칭 대기 앞 안내가 '파티장이 아닐 때만' 으로 바뀌었습니다(4 → 5곳)
        $comparisonContexts = @(Get-MatchingComparisonContexts -RootAst $workerModel.Ast -CodeText $workerModel.CodeText)
        $expectedComparisonContexts = @(
            '기타 $abyssMatching -eq ''파티장'''
            '대입 $abyssPartyMemberRun = $abyssMatching -eq ''파티원'' -and $contentCategory -ne ''dungeon'' -and $contentCategory -ne ''hunting'' -and $dungeonMode -eq ''party'' -and -not $deepMode -and -not $script:customMode -and -not $script:customSpecInvalid'
            'if 사슬 if [$abyssMatching -eq ''파티장''] · elseif [$abyssMatching -eq ''우연한 만남''] · else'
            'if 사슬 if [$abyssMatching -ne ''파티장'']'
            'if 사슬 if [$abyssMatching -eq ''우연한 만남'' -and (Test-AbyssPartyNeededPopup -Game $game)]'
        )
        Check-Equal '§4 W-h $abyssMatching 비교 자리: 워커 전체에서 비교마다 그 비교를 담은 if 사슬(절 구성 · else) · 대입 글 (주석 뺀 · 호출 없는 -and 항은 정렬 · 리터럴 밖 공백만 접음 · 문서 차례 - 파티장 판 판정 · 파티원 디스패치 · 입장 갈래 if 사슬 · 매칭 대기 안내 · 동료 필요 팝업 복구)' `
            ('{0}: {1}' -f $comparisonContexts.Count, ($comparisonContexts -join ' | ')) ('{0}: {1}' -f $expectedComparisonContexts.Count, ($expectedComparisonContexts -join ' | '))
        # W-h 표본 1 ~ 5(2026-12-11 구현 리뷰 ③ P2 · 5 는 반영 뒤 점검) - 위 정규화가 같게 · 다르게 보는 꼴을 표본으로 고정(실물 워커는 꼴마다 한 자리뿐이라 판정의 다른 갈래는
        #   표본으로만 돎). 표본마다 자리 글을 ' | ' 로, 표본끼리는 ' ¦ ' 로 이음
        $comparisonSampleRows = @(
            @{
                Id = 'W-h 표본 1 호출 없는 항 차례 · 항 겉괄호 · 리터럴 밖 공백 · 줄바꿈(항 사이 · 항 안)만 다른 대입 둘 → 같은 글'
                Samples = @(
                    '$run = ((-not $deepMode) -and $dungeonMode -eq ''party'' -and $abyssMatching -eq ''파티원'')',
                    ('$run = ($abyssMatching   -eq' + "`n" + '      ''파티원'' -and' + "`n" + '    -not $deepMode   -and ($dungeonMode -eq ''party''))'))
                Expect = @(
                    '대입 $run = $abyssMatching -eq ''파티원'' -and $dungeonMode -eq ''party'' -and -not $deepMode',
                    '대입 $run = $abyssMatching -eq ''파티원'' -and $dungeonMode -eq ''party'' -and -not $deepMode')
            },
            @{
                Id = 'W-h 표본 2 호출 항이 있는 조건의 항 차례 · 리터럴 안 공백만 다른 조건 → 다른 글'
                Samples = @(
                    'if ($abyssMatching -eq ''우연한 만남'' -and (Test-Popup -Game $game)) { }',
                    'if ((Test-Popup -Game $game) -and $abyssMatching -eq ''우연한 만남'') { }',
                    'if ($abyssMatching -eq ''우연한  만남'' -and (Test-Popup -Game $game)) { }')
                Expect = @(
                    'if 사슬 if [$abyssMatching -eq ''우연한 만남'' -and (Test-Popup -Game $game)]',
                    'if 사슬 if [(Test-Popup -Game $game) -and $abyssMatching -eq ''우연한 만남'']',
                    'if 사슬 if [$abyssMatching -eq ''우연한  만남'' -and (Test-Popup -Game $game)]')
            },
            @{
                Id = 'W-h 표본 3 괄호 · 형 변환으로 감싼 피연산자도 셈(꼴마다 다른 if) · 복합 대입 연산자 그대로'
                Samples = @(
                    ('if (($abyssMatching) -eq ''파티장'') { }' + "`n" + 'if ([string]$abyssMatching -eq ''우연한 만남'') { }' + "`n" + '$waitCount += $abyssMatching -eq ''파티원'''))
                Expect = @('if 사슬 if [($abyssMatching) -eq ''파티장''] | if 사슬 if [[string]$abyssMatching -eq ''우연한 만남''] | 대입 $waitCount += $abyssMatching -eq ''파티원''')
            },
            @{
                Id = 'W-h 표본 4 절 연결 - 같은 비교 둘이라도 elseif 를 다른 if 사슬로 옮긴 꼴 → 다른 글'
                Samples = @(
                    'if ($abyssMatching -eq ''파티장'') { } elseif ($abyssMatching -eq ''우연한 만남'') { } else { }',
                    ('if ($abyssMatching -eq ''파티장'') { }' + "`n" + 'if ($ready) { } elseif ($abyssMatching -eq ''우연한 만남'') { } else { }'))
                Expect = @(
                    'if 사슬 if [$abyssMatching -eq ''파티장''] · elseif [$abyssMatching -eq ''우연한 만남''] · else',
                    'if 사슬 if [$abyssMatching -eq ''파티장''] | if 사슬 if [$ready] · elseif [$abyssMatching -eq ''우연한 만남''] · else')
            },
            @{
                Id = 'W-h 표본 5 ''-or'' 항은 괄호째 - 같은 ''-or'' 항의 자리만 바꾼 꼴은 같은 글 · 괄호를 뺀 꼴(다른 식)은 다른 글'
                Samples = @(
                    '$run = $abyssMatching -eq ''파티원'' -and ($deepMode -or $quickMode)',
                    '$run = ($deepMode -or $quickMode) -and $abyssMatching -eq ''파티원''',
                    '$run = $abyssMatching -eq ''파티원'' -and $deepMode -or $quickMode')
                Expect = @(
                    '대입 $run = $abyssMatching -eq ''파티원'' -and ($deepMode -or $quickMode)',
                    '대입 $run = $abyssMatching -eq ''파티원'' -and ($deepMode -or $quickMode)',
                    '대입 $run = ($abyssMatching -eq ''파티원'' -and $deepMode -or $quickMode)')
            })
        foreach ($comparisonSampleRow in $comparisonSampleRows) {
            try {
                $comparisonSampleText = (@($comparisonSampleRow.Samples | ForEach-Object {
                            (@(Get-MatchingComparisonContexts -RootAst (Get-SampleAst $_) -CodeText $_) -join ' | ') }) -join ' ¦ ')
            } catch {
                $comparisonSampleText = 'threw: ' + $_.Exception.Message
            }
            Check-Equal ('§4 ' + $comparisonSampleRow.Id) $comparisonSampleText ($comparisonSampleRow.Expect -join ' ¦ ')
        }
    } catch {
        "FAIL §4 실행 중 예상 밖 예외: $($_.Exception.Message)"
        $fails++
    }

    # ── §5 옛 줄 0 (워커) ──
    try {
        Check-Equal '§5 O-1 주석 뺀 워커 코드: 옛 두 글자가 Resolve 워커 사본 밖에 0 (조각:줄 - R7 W1 ~ W5 가 지움)' `
            (Get-LiteralOutside -CodeText $workerModel.CodeText -Literals @($OLD_LEADER, $OLD_MEMBER) -AllowedDefinitions @($workerResolve)) '없음'
        Check-Equal '§5 O-2 Resolve 워커 사본 안(주석 뺀 코드)에 옛 두 글자 각각 있음 (O-1 이 헛통과하지 않게)' `
            ('{0} · {1}' -f (Test-LiteralWithin -CodeText $workerModel.CodeText -Literal $OLD_LEADER -Definition $workerResolve),
                (Test-LiteralWithin -CodeText $workerModel.CodeText -Literal $OLD_MEMBER -Definition $workerResolve)) 'True · True'
        $matchingWrites = @($workerModel.Ast.FindAll({ param($node)
                    ($node -is [AssignmentStatementAst]) -and ($node.Left -is [VariableExpressionAst]) -and
                    ((([string]$node.Left.VariablePath.UserPath) -replace '^(?i)(script|global|local|private):', '') -eq 'abyssMatching') }, $true) |
                ForEach-Object { $_.Right.Extent.Text })
        $resultName = $(if ($wiring.VariableText) { $wiring.VariableText } else { '$abyssPartyConfig' })
        Check-Equal '§5 O-3 $abyssMatching 대입: 워커 전체에서 2곳뿐(최상위 Resolve 결과 · 커스텀 덮어쓰기 - 옛 별칭 대입 0)' `
            ('{0}: {1}' -f $matchingWrites.Count, ($matchingWrites -join ' | ')) ('2: [string]{0}.Matching | [string]$script:abyssCustomPreparsed.Matching' -f $resultName)
    } catch {
        "FAIL §5 실행 중 예상 밖 예외: $($_.Exception.Message)"
        $fails++
    }

    # ── §6 커스텀 해석(워커 실물) ──
    try {
        # 커스텀 해석이 받는 던전 이름의 원본 표 (시즌3 - 2026-12-23) - 소스 대입 그대로
        Invoke-Expression ([string]$workerModel.Ast.Find({ param($node) ($node -is [AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$abyssDungeonTable') }, $true).Extent.Text)
        Invoke-Expression $facts['워커 커스텀 해석'].First.Extent.Text
    } catch {
        "FAIL §6 정의 실패: $($_.Exception.Message)"
        $fails++
    }
    foreach ($row in $CUSTOM_ROWS) {
        try {
            $actual = Format-CustomItem -Item (ConvertFrom-AbyssCustomItemSpec -Spec ($CUSTOM_PREFIX + $row.Tail))
        } catch {
            $actual = 'threw: ' + $_.Exception.Message
        }
        Check-Equal ('§6 {0} 커스텀 해석 접두 + {1} - {2}' -f $row.Id, $row.Tail, $row.Note) $actual $row.Expect
    }

    # ── §7 GUI 도우미(실물 - 위치 인자 하나로 부름: 매개변수 이름은 구현이 정함) ──
    try {
        Invoke-Expression $helperDefinition.Extent.Text
    } catch {
        "FAIL §7 정의 실패: $($_.Exception.Message)"
        $fails++
    }
    foreach ($row in $HELPER_ROWS) {
        try {
            $actual = Format-HelperOutput -Outputs @(ConvertTo-AbyssCustomMatchingValue $row.Given)
        } catch {
            $actual = 'threw: ' + $_.Exception.Message
        }
        Check-Equal ('§7 {0} 도우미 [{1}] → {2}' -f $row.Id, $row.Given, $row.Expect) $actual $row.Expect
    }

    # ── §8 옛 글자 0 (GUI) ──
    try {
        Check-Equal '§8 G-1 주석 뺀 GUI 코드: 옛 두 글자가 Resolve GUI 사본 · 도우미 밖에 0 (조각:줄 - R7 G1 · G6 · G8 · G11 ~ G18 이 지움)' `
            (Get-LiteralOutside -CodeText $guiModel.CodeText -Literals @($OLD_LEADER, $OLD_MEMBER) -AllowedDefinitions @($guiResolve, $helperDefinition)) '없음'
        Check-Equal '§8 G-2 Resolve GUI 사본 안 옛 두 글자 · 도우미 안 파티(파티장) 있음 (G-1 이 헛통과하지 않게)' `
            ('{0} · {1} · {2}' -f (Test-LiteralWithin -CodeText $guiModel.CodeText -Literal $OLD_LEADER -Definition $guiResolve),
                (Test-LiteralWithin -CodeText $guiModel.CodeText -Literal $OLD_MEMBER -Definition $guiResolve),
                (Test-LiteralWithin -CodeText $guiModel.CodeText -Literal $OLD_LEADER -Definition $helperDefinition)) 'True · True · True'
    } catch {
        "FAIL §8 실행 중 예상 밖 예외: $($_.Exception.Message)"
        $fails++
    }

    # ── §9 GUI 커스텀 매칭 생산처 → 워커 실물 해석 왕복 ──
    # 2026-12-11 변이 제안 - [추가] 의 매칭 글 대입 · 칸 편집 매칭 열(5) 선택지 · 방식 열(2) 선택지의 '파티장' 을 config 표기 '파티' 로 적은 꼴을 이 시험의
    #   어느 행도 가르지 못함(제안 때 시험 전체에 acrMatchingText 0건 · test_custom_cell_edit 은 선택지 개수 · 리터럴 넘기기만 · §6 은 시험 안 글자만 · §8 은
    #   옛 두 글자만 봄). 워커가 거부하면 그 커스텀 항목은 형식 오류(코드 1)로 끝나고, 방식 열은 변환이 null 이면 칸 편집이 조용히 아무것도 하지 않습니다.
    # 혼자하기: 워커는 매칭 조각을 보지 않고 '없음' 이고 GUI 도 혼자하기 매칭을 '없음' 으로 덮어 씀([추가] Add-AbyssCustomListRow · 칸 편집
    #   Convert-AcrItemsForGlobalSetting · 토큰 Format-CustomItemToken) - [추가] 의 기본 대입 '없음' 은 넣지 않음(값을 바꿔도 동작이 같음). 방식 열의
    #   '혼자하기' 는 넣음 - 변환이 null 이 아닌지 · 방식 글을 워커가 받는지가 동작을 가름.
    # 이 절이 고정하지 않는 것: 기본 대입의 자리(함께하기 if 앞) · [추가] 의 방식 계산 $acrMode(함께하기 if 와 같은 조건의 party / solo - 맞바꾸면 함께하기
    #   항목이 solo 로, 혼자하기 항목이 party + 매칭 없음(워커 거부)으로 저장됨 - 어느 시험도 고정하지 않는 원래 틈) · 행 추가 호출의 -Mode · -Matching 인자
    try {
        Invoke-Expression $facts['GUI 칸 계획'].First.Extent.Text
        Invoke-Expression $facts['GUI 방식 옵션'].First.Extent.Text
    } catch {
        "FAIL §9 정의 실패: $($_.Exception.Message)"
        $fails++
    }
    # K1 - [추가] 클릭 처리기 범위의 매칭 글 대입 가운데 함께하기 절 본문 안의 것(소스 차례 - Get-AddMatchingEntries). 항목 = 가장 안쪽 if 갈래(if · elseif +
    #   조건 글, else) + 글 → 워커 해석. 갈래까지 보는 것은 같은 줄의 조건 복사 · elseif → if 실수 때문 - 파티장 갈래 조건에 파티 찾기 라디오를 적으면 글은
    #   그대로라 왕복만으로는 통과하고 그 갈래가 영영 타지 않아 [추가] 의 파티장이 우연한 만남이 됨. 처리기 밖 · 안쪽 블록 · 범위 접두는 Get-AddMatchingEntries
    #   머리 주석(2026-12-11 변이 제안 - $script: 접두 · 2026-12-11 구현 리뷰 ③ P1 - '& { … }' 로 감싼 꼴). 행마다 실제값을 try 안에서 계산하고 행은 try 밖에서
    #   찍음(예외여도 행 ID 가 FAIL 줄에 남음)
    try {
        $addText = Format-AddMatchingReport -Report (Get-AddMatchingEntries -RootAst $guiModel.Ast) -RoundTrip
    } catch {
        $addText = 'threw: ' + $_.Exception.Message
    }
    Check-Equal '§9 K1 [추가](btnAcrAdd) 처리기 범위의 함께하기 매칭 글 대입(소스 차례 · 가장 안쪽 if 갈래(if · elseif + 조건 글, else) + 글) → 워커 실물 해석' $addText `
        'if $rbAcrFindParty.Checked 파티 찾기 → abyss/party/어려움/허상의 정박지/파티찾기 ; elseif $rbAcrPartyLead.Checked 파티장 → abyss/party/어려움/허상의 정박지/파티장 ; else 우연한 만남 → abyss/party/어려움/허상의 정박지/우연한 만남'
    # K1a ~ K1f 표본(2026-12-11 구현 리뷰 ③ P1) - 처리기 수 · 처리기 밖 · 안쪽 블록 · script 접두 · local 면제 갈래마다 한 꼴(실물 GUI 는 정상 꼴 하나라 다른
    #   갈래는 표본으로만 돎). 형 붙은 왼쪽 벗기기와 -StopAst(갈래를 처리기에서 멈춤)는 표본이 없음 - 둘 다 같은 꼴을 다른 글로 보는 헛 FAIL 만 막는 갈래라
    #   깨져도 보이는 FAIL 이 남음(조용한 통과 아님 - 2026-12-11 리뷰 ③ 반영 뒤 점검).
    #   틀의 __LEAD_BODY__ 자리에 파티장 갈래 본문을 넣음. 표본은 워커 해석까지 잇지 않음(갈래 · 글 · 표지만)
    $addSampleTemplate = @(
        '$btnAcrAdd.Add_Click({',
        '    $acrMatchingText = ''없음''',
        '    if ($rbAcrParty.Checked) {',
        '        if ($rbAcrFindParty.Checked) { $acrMatchingText = ''파티 찾기'' }',
        '        elseif ($rbAcrPartyLead.Checked) { __LEAD_BODY__ }',
        '        else { $acrMatchingText = ''우연한 만남'' }',
        '    }',
        '    Add-AbyssCustomListRow -Matching $acrMatchingText',
        '})') -join "`n"
    $addSampleNormal = $addSampleTemplate.Replace('__LEAD_BODY__', '$acrMatchingText = ''파티장''')
    $addSampleOutside = @(
        'function Set-AcrMatchingText {',
        '    if ($rbAcrParty.Checked) {',
        '        if ($rbAcrFindParty.Checked) { $acrMatchingText = ''파티 찾기'' }',
        '        elseif ($rbAcrPartyLead.Checked) { $acrMatchingText = ''파티장'' }',
        '        else { $acrMatchingText = ''우연한 만남'' }',
        '    }',
        '}',
        '$btnAcrAdd.Add_Click({',
        '    $acrMatchingText = ''없음''',
        '    Set-AcrMatchingText',
        '    Add-AbyssCustomListRow -Matching $acrMatchingText',
        '})') -join "`n"
    $addSampleExpectNormal = 'if $rbAcrFindParty.Checked 파티 찾기 ; elseif $rbAcrPartyLead.Checked 파티장 ; else 우연한 만남'
    $addSampleRows = @(
        @{ Id = 'K1a 표본 정상'; Text = $addSampleNormal; Expect = $addSampleExpectNormal },
        @{ Id = 'K1b 표본 파티장 대입을 ''& { … }'' 로 감쌈(자식 범위 - 처리기 지역 변수는 그대로 없음)'
            Text = $addSampleTemplate.Replace('__LEAD_BODY__', '& { $acrMatchingText = ''파티장'' }')
            Expect = 'if $rbAcrFindParty.Checked 파티 찾기 ; elseif $rbAcrPartyLead.Checked 파티장 (안쪽 블록) ; else 우연한 만남' },
        @{ Id = 'K1c 표본 $script: 접두(처리기 지역 변수는 그대로 없음)'
            Text = $addSampleTemplate.Replace('__LEAD_BODY__', '$script:acrMatchingText = ''파티장''')
            Expect = 'if $rbAcrFindParty.Checked 파티 찾기 ; elseif $rbAcrPartyLead.Checked 파티장 (범위 script) ; else 우연한 만남' },
        @{ Id = 'K1d 표본 $local: 접두(같은 범위 - 정상과 같은 글)'
            Text = $addSampleTemplate.Replace('__LEAD_BODY__', '$local:acrMatchingText = ''파티장'''); Expect = $addSampleExpectNormal },
        @{ Id = 'K1e 표본 함께하기 절을 처리기 밖 함수로 옮김(함수 범위 대입)'; Text = $addSampleOutside; Expect = '함께하기 절 안 대입 없음' },
        @{ Id = 'K1f 표본 처리기 둘'; Text = ($addSampleNormal + "`n" + $addSampleNormal); Expect = '처리기 2' })
    foreach ($addSampleRow in $addSampleRows) {
        try {
            $addSampleText = Format-AddMatchingReport -Report (Get-AddMatchingEntries -RootAst (Get-SampleAst $addSampleRow.Text))
        } catch {
            $addSampleText = 'threw: ' + $_.Exception.Message
        }
        Check-Equal ('§9 ' + $addSampleRow.Id) $addSampleText $addSampleRow.Expect
    }

    # K2 - 칸 편집 매칭 열(5) 선택지. Invoke-AcrCellEdit 는 고른 글을 그대로 함께하기 매칭으로 적용(@{ Mode = 'party'; Matching = $Value })
    $cellItem = [pscustomobject]@{ kind = 'abyss'; mode = 'party'; difficulty = '어려움'; dungeon = '허상의 정박지'; matching = '파티장' }
    try {
        $matchingPlan = Get-AcrCellEditPlan -ColumnIndex 5 -Item $cellItem
        $matchingText = '계획 없음'
        if ($null -ne $matchingPlan) {
            $matchingText = (@($matchingPlan.Options | ForEach-Object { '{0} → {1}' -f $_, (Get-CustomRoundTrip -Mode 'party' -Matching $_) }) -join ' ; ')
        }
    } catch {
        $matchingText = 'threw: ' + $_.Exception.Message
    }
    Check-Equal '§9 K2 칸 편집 매칭 열(5) 선택지 → 함께하기 항목으로 워커 실물 해석' $matchingText `
        '우연한 만남 → abyss/party/어려움/허상의 정박지/우연한 만남 ; 파티 찾기 → abyss/party/어려움/허상의 정박지/파티찾기 ; 파티장 → abyss/party/어려움/허상의 정박지/파티장'

    # K3 - 칸 편집 방식 열(2) 선택지 → 실물 방식 옵션 변환 → 워커 해석. 변환이 null 이면 Invoke-AcrCellEdit 가 조용히 돌아감(로그 없음)
    try {
        $modePlan = Get-AcrCellEditPlan -ColumnIndex 2 -Item $cellItem
        $modeText = '계획 없음'
        if ($null -ne $modePlan) {
            $modeText = (@($modePlan.Options | ForEach-Object {
                        $modeTarget = ConvertFrom-AcrModeOption -OptionText $_
                        if ($null -eq $modeTarget) { '{0} → null' -f $_ } else {
                            '{0} → {1}/{2} → {3}' -f $_, $modeTarget.Mode, $modeTarget.Matching, (Get-CustomRoundTrip -Mode ([string]$modeTarget.Mode) -Matching ([string]$modeTarget.Matching))
                        }
                    }) -join ' ; ')
        }
    } catch {
        $modeText = 'threw: ' + $_.Exception.Message
    }
    Check-Equal '§9 K3 칸 편집 방식 열(2) 선택지 → 실물 방식 옵션 변환(null 이면 칸 편집이 조용히 안 됨) → 워커 실물 해석' $modeText `
        '혼자하기 → solo/없음 → abyss/solo/어려움/허상의 정박지/없음 ; 함께하기 · 우연한 만남 → party/우연한 만남 → abyss/party/어려움/허상의 정박지/우연한 만남 ; 함께하기 · 파티 찾기 → party/파티 찾기 → abyss/party/어려움/허상의 정박지/파티찾기 ; 함께하기 · 파티장 → party/파티장 → abyss/party/어려움/허상의 정박지/파티장'

    # 끝 행 - 본문이 끝까지 돌았을 때만 찍힙니다(행이 조용히 빠졌으면 수가 어긋남 · 아예 못 닿으면 아래 완주 표지가 FAIL 한 줄)
    # 132 = §0 5 · §1 6 · §2 5 · §3 74(두 사본 × 37) · §4 13(W-h 표본 5 포함) · §5 3 · §6 6 · §7 9 · §8 2 · §9 9(K1 표본 6 포함)
    Check-Equal '끝: 이 줄 앞까지 돈 행 수' $script:rowCount 132
    $script:bodyCompleted = $true
} finally {
    if (-not $script:bodyCompleted) {
        'FAIL 본문이 끝까지 돌지 않았습니다 (같은 프로세스에서 부른 함수의 exit · 빠져나간 break · continue, 또는 본문을 끊은 오류 - 오류면 그 글과 종료 코드 1 이 이어짐)'
        $script:fails++
    }
}
exit $fails

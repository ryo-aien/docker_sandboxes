# devbox 用 Docker Sandboxes ラッパー(PowerShell 版)
#
# !!! 未検証 !!!
# このファイルは bin/sandbox(bash 版。macOS で検証済み)を移植したもので、
# Windows / PowerShell では一度も実行していない。動作は保証しない。
# 挙動の基準は bash 版と VERIFICATION.md。
#
# 使い方: pwsh bin/sandbox.ps1 [claude|codex|shell|plan|port|cp|stop|rebuild|doctor|help] [引数...]

$ErrorActionPreference = 'Stop'

$EnvDir  = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$EnvFile = Join-Path $EnvDir 'sbxenv.yaml'
$Name    = (Select-String -Path $EnvFile -Pattern '^name:\s*([A-Za-z0-9.-]+)' | Select-Object -First 1).Matches[0].Groups[1].Value
$MinSbxVersion = [version]'0.51.0'   # これより前の sbx cp に CVE-2026-103916 がある
$DockerSize = if ($env:DOCKER_SANDBOXES_DOCKER_SIZE) { $env:DOCKER_SANDBOXES_DOCKER_SIZE } else { '20g' }

$ClaudeFlags = @('--dangerously-skip-permissions')
$CodexFlags  = @('--dangerously-bypass-approvals-and-sandbox')

function Die($msg) { Write-Error $msg; exit 1 }

if (-not (Get-Command sbx -ErrorAction SilentlyContinue)) { Die 'sbx が見つかりません。README.md を参照してください' }
if (-not $Name) { Die "$EnvFile から name を読めません" }

function Get-SbxVersion {
  $out = (& sbx version 2>$null) -join "`n"
  if ($out -match 'v(\d+\.\d+\.\d+)') { return [version]$Matches[1] }
  return $null
}

function Test-SbxVersion {
  $v = Get-SbxVersion
  if (-not $v) { Write-Warning 'sbx のバージョンを取得できません' }
  elseif ($v -lt $MinSbxVersion) { Write-Warning "sbx v$v は v$MinSbxVersion 未満です(sbx cp に CVE-2026-103916)。更新してください" }
}

function Test-Exists { (& sbx ls -q 2>$null) -contains $Name }

function Ensure-Sandbox {
  if (-not (Test-Exists)) {
    Write-Host "sandbox '$Name' がないので作成します(Docker 容量: $DockerSize)"
    $env:DOCKER_SANDBOXES_DOCKER_SIZE = $DockerSize
    & sbx env create $EnvDir
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  }
}

function Convert-CpArg($a) { if ($a.StartsWith(':')) { "$Name$a" } else { $a } }

function Show-Usage {
@"
使い方: sandbox.ps1 [サブコマンド] [引数...]

  claude [引数...]   sandbox がなければ作成し、Claude Code を承認スキップで起動
  codex  [引数...]   同じ sandbox で Codex を承認スキップで起動
  shell              シェルで入る(引数なしの既定)
  plan               環境ファイルの適用内容を表示
  port <N>           sandbox のポート N をホストの同じ番号に公開
  cp <SRC> <DST>     ファイルをコピー。sandbox 側は ':/絶対パス'
  stop               停止
  rebuild            削除して作り直す(会話履歴・ログイン状態が消える)
  doctor             バージョン、状態、ポート、認証の設定状況を表示
"@
}

$Cmd  = if ($args.Count -gt 0) { $args[0] } else { 'shell' }
$Rest = if ($args.Count -gt 1) { $args[1..($args.Count - 1)] } else { @() }

switch ($Cmd) {
  'claude' { Test-SbxVersion; Ensure-Sandbox; & sbx run --name $Name -- claude @ClaudeFlags @Rest; exit $LASTEXITCODE }
  'codex'  { Test-SbxVersion; Ensure-Sandbox; & sbx run --name $Name -- codex @CodexFlags @Rest; exit $LASTEXITCODE }
  'shell'  { Test-SbxVersion; Ensure-Sandbox; & sbx run --name $Name; exit $LASTEXITCODE }
  'plan'   { Test-SbxVersion; & sbx env plan $EnvDir; exit $LASTEXITCODE }
  'port'   {
    if ($Rest.Count -ne 1 -or $Rest[0] -notmatch '^\d+$' -or [int]$Rest[0] -lt 1 -or [int]$Rest[0] -gt 65535) { Die '使い方: sandbox.ps1 port <1-65535>' }
    if (-not (Test-Exists)) { Die "sandbox '$Name' がありません" }
    & sbx port publish $Name "$($Rest[0]):$($Rest[0])"; exit $LASTEXITCODE
  }
  'cp' {
    if ($Rest.Count -ne 2) { Die '使い方: sandbox.ps1 cp <SRC> <DST>' }
    if (-not (Test-Exists)) { Die "sandbox '$Name' がありません" }
    & sbx cp (Convert-CpArg $Rest[0]) (Convert-CpArg $Rest[1]); exit $LASTEXITCODE
  }
  'stop' {
    if (-not (Test-Exists)) { Write-Host "sandbox '$Name' はありません"; exit 0 }
    & sbx stop $Name; exit $LASTEXITCODE
  }
  'rebuild' {
    Test-SbxVersion
    if (Test-Exists) {
      Write-Host "sandbox '$Name' を削除して作り直します。"
      Write-Host '  消えるもの: Claude Code / Codex の会話履歴とログイン状態、sandbox 内 Docker のデータ'
      Write-Host '  残るもの:   ワークスペースのファイル、ホストの secret'
      $ans = Read-Host '続けますか? [y/N]'
      if ($ans -notin @('y', 'Y', 'yes')) { Write-Host '中止しました'; exit 1 }
      & sbx env rm --force $EnvDir
      if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
    Ensure-Sandbox
  }
  'doctor' {
    $v = Get-SbxVersion
    Write-Host '== sbx'; Write-Host "version: $v(必須: v$MinSbxVersion 以上)"; Test-SbxVersion
    Write-Host "`n== sandbox: $Name"
    if (Test-Exists) { & sbx ls; Write-Host "`n== ports"; & sbx port ls $Name } else { Write-Host '未作成' }
    Write-Host "`n== host secrets(値は表示しない)"; & sbx secret ls
    Write-Host "`n== host settings"
    foreach ($k in 'ssh.agentForwardingEnabled', 'telemetry.disabled', 'diagnostics.autoUpload') {
      Write-Host ("{0,-28} {1}" -f $k, (& sbx settings get $k 2>$null))
    }
  }
  { $_ -in 'help', '-h', '--help' } { Show-Usage }
  default { Show-Usage; exit 2 }
}

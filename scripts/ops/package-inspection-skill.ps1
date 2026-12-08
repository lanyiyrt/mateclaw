param([string] $Output)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if (!$Output) { $Output = Join-Path $root 'mateclaw-server/target/inspection-assistant.zip' }
$skill = Join-Path $PSScriptRoot 'skills/inspection-assistant'
New-Item -ItemType Directory -Force (Split-Path -Parent $Output) | Out-Null
Compress-Archive -Path (Join-Path $skill 'SKILL.md'),(Join-Path $skill 'references') -DestinationPath $Output -Force
Write-Output $Output

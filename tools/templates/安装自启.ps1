$exe = Join-Path $PSScriptRoot 'ai_timekeeper.exe'
if (-not (Test-Path $exe)) { Write-Error "找不到 $exe，请先完整解压目录"; exit 1 }
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
Set-ItemProperty -Path $key -Name 'AI Timekeeper' -Value ('"' + $exe + '"')
Write-Host "已设置开机自启：$exe"

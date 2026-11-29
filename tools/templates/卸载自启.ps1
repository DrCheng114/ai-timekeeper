$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
Remove-ItemProperty -Path $key -Name 'AI Timekeeper' -ErrorAction SilentlyContinue
Write-Host '已取消开机自启'

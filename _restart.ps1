$me = $PID
Get-CimInstance Win32_Process |
  Where-Object { $_.CommandLine -match 'pet\.ps1' -and $_.ProcessId -ne $me } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Milliseconds 500
$dir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
Remove-Item (Join-Path $dir 'approve_req.txt'),(Join-Path $dir 'approve_resp.txt') -ErrorAction SilentlyContinue
Start-Process wscript.exe 'C:\Users\18620\.cursor\cursor-pet\start-pet.vbs'
'RESTARTED'

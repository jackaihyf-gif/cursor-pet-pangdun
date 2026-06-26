$p = Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'pet\.ps1' }
if ($p) { $p | ForEach-Object { "RUNNING pid=$($_.ProcessId)" } } else { 'NOT RUNNING' }

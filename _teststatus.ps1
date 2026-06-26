$hook = 'C:\Users\18620\.cursor\hooks\cursor-pet-status.ps1'
$statusFile = Join-Path $env:USERPROFILE '.cursor\cursor-pet\status.txt'

function Run($mode, $json) {
    $out = $json | & powershell -NoProfile -ExecutionPolicy Bypass -File $hook $mode 2>$null
    Start-Sleep -Milliseconds 80
    $st = ''
    if (Test-Path $statusFile) { $st = (Get-Content $statusFile -Raw).Trim() }
    '{0,-9} | in={1,-46} | out={2,-6} | status.txt={3}' -f $mode, $json, $out, $st
}

Run 'editing' '{"file_path":"a.ts","edits":[]}'
Run 'shell'   '{"command":"npm run build"}'
Run 'shell'   '{"command":"npm test"}'
Run 'shell'   '{"command":"pytest -q tests/"}'
Run 'shell'   '{"command":"cargo test"}'
Run 'fail'    '{"failure_type":"error","is_interrupt":false}'
Run 'fail'    '{"failure_type":"permission_denied","is_interrupt":false}'
Run 'fail'    '{"failure_type":"error","is_interrupt":true}'
Run 'stop'    '{"status":"completed","loop_count":0}'
Run 'stop'    '{"status":"error","loop_count":0}'
Run 'stop'    '{"status":"aborted","loop_count":0}'

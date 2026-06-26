Add-Type -AssemblyName System.Drawing
Get-ChildItem 'C:\Users\18620\.cursor\cursor-pet\*.png' | Sort-Object Name | ForEach-Object {
    $img = [System.Drawing.Image]::FromFile($_.FullName)
    '{0,-26} {1}x{2}' -f $_.Name, $img.Width, $img.Height
    $img.Dispose()
}

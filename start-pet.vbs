' Launches the Cursor Desktop Pet completely hidden (no console window).
' Double-click this file to start your pet.
Dim shell, petPath
Set shell = CreateObject("WScript.Shell")
petPath = shell.ExpandEnvironmentStrings("%USERPROFILE%") & "\.cursor\cursor-pet\pet.ps1"
shell.Run "powershell -NoProfile -ExecutionPolicy Bypass -File """ & petPath & """", 0, False

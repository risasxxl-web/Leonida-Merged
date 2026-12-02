@echo off
rem Windows 10 only (Windows 11 has it already). Downloads Microsoft's newer Direct3D 12 runtime (D3D12Core.dll of
rem the D3D12 Agility SDK, about 22 MB, from Microsoft's own package on nuget.org) into the D3D12 folder beside
rem leonida.exe. The script checks the file against a known hash and Microsoft's signature. The file is Microsoft's,
rem under Microsoft's licence (saved beside it); this package does not carry it.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0get-d3d12.ps1" -To "%~dp0D3D12"
echo.
pause

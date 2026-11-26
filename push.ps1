# يرفع «90 دقيقة» للآيفون على مستودع عامّ مؤقّت (kiraq00009) ويشغّل البناء السحابيّ
Set-Location $PSScriptRoot
$gh = "C:\Program Files\GitHub CLI\gh.exe"
& $gh auth status
if (-not (Test-Path .git)) { git init -q -b main }
git add -A
git -c user.name=kiraq00009 -c user.email=kiraq00009@users.noreply.github.com commit -qm "90 دقيقة iOS 2.2.0" 2>$null
& $gh repo view kiraq00009/n90-ios *> $null
if ($LASTEXITCODE -ne 0) { & $gh repo create kiraq00009/n90-ios --public --source . --push } else { git push -u origin main }
Start-Sleep 15
& $gh run list -R kiraq00009/n90-ios -L 3

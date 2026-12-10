# Signs up the fictional demo student in the fixtures build (in-memory account) on the emulator
# named by $env:ANDROID_SERIAL. Fictional data only.
$adb = "C:\Developement\andriodsdk\platform-tools\adb.exe"
$s = $env:ANDROID_SERIAL
$py = { param($a) & python adb_tools.py @a }
Set-Location $PSScriptRoot
python adb_tools.py wait "Welcome back" 40
python adb_tools.py tap "Create an account"; Start-Sleep 2
python adb_tools.py tapxy 540 858; Start-Sleep 1
python adb_tools.py type "Nour"; & $adb -s $s shell input keyevent 61
python adb_tools.py type "Ahmed"; & $adb -s $s shell input keyevent 61
python adb_tools.py type "Hassan"; python adb_tools.py back; Start-Sleep 1
python adb_tools.py tap "Date of birth"; Start-Sleep 2
python adb_tools.py tap "15, Wednesday, December 15, 2010"; python adb_tools.py tapx "OK"; Start-Sleep 1
python adb_tools.py swipe up; Start-Sleep 1
python adb_tools.py tapxy 540 610; Start-Sleep 1
python adb_tools.py type "01012345678"; & $adb -s $s shell input keyevent 61
python adb_tools.py type "nour.demo@example.test"; & $adb -s $s shell input keyevent 61
python adb_tools.py type "password1"; python adb_tools.py back; Start-Sleep 1
python adb_tools.py tap "Area: not chosen"; Start-Sleep 2
python adb_tools.py tap "Cairo"; Start-Sleep 2
python adb_tools.py tapx "Shoubra"; Start-Sleep 2
python adb_tools.py tap "Education system: not chosen"; Start-Sleep 2
python adb_tools.py tapx "Thanaweya Amma"; Start-Sleep 2
python adb_tools.py tap "Grade: not chosen"; Start-Sleep 2
python adb_tools.py tapx "Secondary 2"; Start-Sleep 2
python adb_tools.py tap "Branch: not chosen"; Start-Sleep 2
python adb_tools.py tapx "Scientific"; Start-Sleep 2
python adb_tools.py tap "Create account" 1; Start-Sleep 5
python adb_tools.py texts | Select-Object -First 6

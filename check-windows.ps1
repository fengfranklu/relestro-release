$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if ($env:RUNNER_ENVIRONMENT_CHECK -ne 'github-hosted' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Use a fresh hosted x64 runner' }
Write-Host (Get-CimInstance Win32_OperatingSystem).Caption
Write-Host "Interactive desktop: $([Environment]::UserInteractive)"
$dest = Join-Path $env:LOCALAPPDATA 'Programs\Relestro'
$profileRoot = Join-Path $env:LOCALAPPDATA 'Relestro'
$exe = Join-Path $dest 'Relestro.Desktop.exe'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Relestro.lnk'
$installer = Join-Path $env:RUNNER_TEMP 'Relestro-Setup-Windows.exe'
foreach ($item in @($dest,$profileRoot,$shortcut)) {
    if (Test-Path -LiteralPath $item) { throw "Not a clean account: $item" }
}
Write-Host 'PASS: clean destination, Start menu and profile'
curl.exe -fsSL --proto '=https' --retry 2 --max-time 100 -o $installer https://github.com/fengfranklu/relestro-release/releases/download/v0.4.0/Relestro-Setup-Windows.exe
if ($LASTEXITCODE -or (Get-FileHash $installer).Hash -ne '5d295725e6a7ee5d595d26d105c59c8b5717fdd4e0af181a07a49480ae54e9f9') { throw 'Bad installer download' }
function Confirm-RelestroFile($Path) {
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    if ($sig.Status -ne 'Valid' -or !$sig.TimeStamperCertificate -or
        $sig.SignerCertificate.GetNameInfo([Security.Cryptography.X509Certificates.X509NameType]::SimpleName,$false) -ne 'Mclean Systems Research Group, LLC') {
        throw "Signature verification failed: $($sig.Status)"
    }
    Write-Host "PASS: timestamp and publisher on $(Split-Path $Path -Leaf)"
}
Confirm-RelestroFile $installer
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class RelestroDialog {
    private delegate bool Callback(IntPtr hwnd, IntPtr arg);
    [DllImport("user32.dll")] static extern bool EnumWindows(Callback cb, IntPtr arg);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr hwnd, Callback cb, IntPtr arg);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr hwnd,StringBuilder text,int count);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr SendMessage(IntPtr h,uint msg,IntPtr count,StringBuilder text);
    [DllImport("user32.dll")] static extern IntPtr GetDlgItem(IntPtr hwnd,int id);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr hwnd,uint msg,IntPtr w,IntPtr l);
    public static string Answer(uint wanted, string prefix, int button) {
        string result = "";
        EnumWindows((hwnd,unused) => {
            uint pid; GetWindowThreadProcessId(hwnd,out pid);
            if (pid!=wanted || !IsWindowVisible(hwnd)) return true;
            var title=new StringBuilder(256);
            GetWindowText(hwnd,title,title.Capacity);
            if (title.ToString()!="Relestro Setup") return true;
            var contents=new StringBuilder();
            EnumChildWindows(hwnd,(child,ignored)=>{
                var part=new StringBuilder(1024);
                SendMessage(child,13,(IntPtr)part.Capacity,part);
                contents.AppendLine(part.ToString()); return true;
            },IntPtr.Zero);
            if (!contents.ToString().Contains(prefix)) {result=contents.ToString(); return false;}
            var control=GetDlgItem(hwnd,button);
            if (control!=IntPtr.Zero && PostMessage(control,245,IntPtr.Zero,IntPtr.Zero)) result="clicked";
            return false;
        },IntPtr.Zero);
        return result;
    }
}
'@
function Confirm-SetupPrompt($Process, $Text, $Button) {
    $last = ''
    for ($i=0; $i -lt 240; $i++) {
        if ($Process.HasExited) { throw "Setup exited before '$Text' with code $($Process.ExitCode)" }
        $result = [RelestroDialog]::Answer($Process.Id, $Text, $Button)
        if ($result -eq 'clicked') { Write-Host "PASS: $Text"; return }
        if ($result -match 'Access to the path|Installation check failed|Unhandled exception') {
            Write-Host "Setup error: $result"
            Write-Host "Installed executable present: $(Test-Path $exe)"
            Write-Host "Start menu link present: $(Test-Path $shortcut)"
            $left = @(Get-ChildItem (Split-Path $dest) -Filter '.Relestro-*' -Force -ErrorAction SilentlyContinue)
            Write-Host "Remaining staging directories: $($left.Count)"
            throw 'Setup reported an installation error'
        }
        if ($result) { $last=$result }
        Start-Sleep -Milliseconds 250
    }
    throw "Missing prompt '$Text'. Last dialog: $last"
}
function Confirm-Desktop {
    for ($i=0; $i -lt 160; $i++) {
        $app = Get-Process -Name 'Relestro.Desktop' -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq $exe -and $_.MainWindowTitle -eq 'Relestro · Installed' } | Select-Object -First 1
        if ($app) {
            Start-Sleep -Seconds 3
            $app.Refresh()
            if ($app.HasExited -or !$app.Responding -or !$app.MainWindowHandle) { throw 'Window stopped responding' }
            Write-Host "PASS: $($app.MainWindowTitle), installed location, responsive window"
            # Get-Process gave us a window owned by the installer or Explorer.
            # Retain a process handle before requesting exit so its code remains available.
            $watch = [Diagnostics.Process]::GetProcessById($app.Id)
            $held = $watch.SafeHandle
            if (!$watch.CloseMainWindow()) { throw 'Close request was rejected' }
            if (!$watch.WaitForExit(20000)) { throw 'Timed out waiting for app to quit' }
            Write-Host "Window closed with exit code $($watch.ExitCode)"
            if ($watch.ExitCode -ne 0) {
                Get-WinEvent -FilterHashtable @{LogName='Application'; StartTime=(Get-Date).AddMinutes(-2)} -ErrorAction SilentlyContinue |
                    Where-Object { $_.Message -match 'Relestro.Desktop' } | Select-Object -First 3 -ExpandProperty Message
                throw 'Application did not close cleanly'
            }
            $watch.Dispose()
            return
        }
        Start-Sleep -Milliseconds 250
    }
    throw 'No installed window'
}
$setup = Start-Process -FilePath $installer -PassThru
Confirm-SetupPrompt $setup 'Install Relestro for your Windows account?' 1
Confirm-SetupPrompt $setup 'Relestro is installed. Open it now?' 6
if (!$setup.WaitForExit(30000) -or $setup.ExitCode -ne 0) { throw "Setup failed: $($setup.ExitCode)" }
Confirm-RelestroFile $exe
if ((Get-Item $exe).VersionInfo.FileVersion -notmatch '^0\.4\.0(\.|$)') { throw 'Unexpected installed version' }
if (!(Test-Path -LiteralPath $shortcut)) { throw 'Missing Start menu shortcut' }
$link = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
if ($link.TargetPath -ne $exe) { throw 'Start menu target mismatch' }
Confirm-Desktop
Start-Process -FilePath $shortcut
Confirm-Desktop
$smoke = Start-Process -FilePath $exe -ArgumentList '--local-smoke-test' -PassThru -Wait
if ($smoke.ExitCode -ne 0) { throw 'Installed local check failed' }
if (!(Test-Path -LiteralPath $profileRoot)) { throw 'No profile created' }
$marker = Join-Path $profileRoot 'test-retention.txt'
Set-Content -LiteralPath $marker -Value 'retained' -NoNewline
Remove-Item -LiteralPath $shortcut
Remove-Item -LiteralPath $dest -Recurse -Force
if ((Test-Path $dest) -or (Test-Path $shortcut) -or (Get-Content $marker -Raw) -ne 'retained') { throw 'Removal or retention failed' }
Write-Host 'PASS: installed smoke test, Start menu relaunch, removal and profile marker preservation'

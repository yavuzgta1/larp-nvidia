[CmdletBinding()]
param([switch]$ScanOnly)
$ErrorActionPreference = 'Stop'

function Open-OptionalUpdates([string]$reason) {
    Write-Output "$reason Select Windows Update > Advanced options > Optional updates to review display drivers."
    if ($ScanOnly) { return }
    Add-Type -AssemblyName System.Windows.Forms
    $answer = [Windows.Forms.MessageBox]::Show("$reason`n`nOpen Windows Update to select and install a display driver?", 'Display driver', 'YesNo')
    if ($answer -eq 'Yes') { Start-Process 'ms-settings:windowsupdate-optionalupdates' }
}

Write-Output 'Checking Windows Update for applicable display drivers...'
try {
    $session = New-Object -ComObject Microsoft.Update.Session
    $session.ClientApplicationID = 'larp-nvidia launcher'
    $result = $session.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Driver'")
    if ($result.ResultCode -ne 2) { throw "Windows Update search returned status $($result.ResultCode)." }
    $drivers = @($result.Updates | Where-Object { $_.DriverClass -eq 'Display' } | Sort-Object DriverVerDate -Descending)
    if (!$drivers.Count) { Write-Output 'Windows Update offers no display driver for this system.'; return }
    foreach ($driver in $drivers) { Write-Output $driver.Title }
    if ($ScanOnly) { return }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (!$principal.IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)) {
        Open-OptionalUpdates "Windows found $($drivers.Count) applicable display driver(s). Driver downloads require administrator access."
        return
    }
    Add-Type -AssemblyName System.Windows.Forms
    foreach ($driver in $drivers) {
        if ($driver.IsDownloaded) { Write-Output "Already downloaded: $($driver.Title)"; continue }
        $message = "Download this applicable driver to the Windows Update cache?`n`n$($driver.Title)`n$($driver.DriverHardwareID)"
        if (!$driver.EulaAccepted) { $message += "`n`n$($driver.EulaText)" }
        if ([Windows.Forms.MessageBox]::Show($message,'Display driver','YesNo') -ne 'Yes') { continue }
        if (!$driver.EulaAccepted) { $driver.AcceptEula() }
        $collection = New-Object -ComObject Microsoft.Update.UpdateColl
        [void]$collection.Add($driver)
        $downloader = $session.CreateUpdateDownloader()
        $downloader.Updates = $collection
        $download = $downloader.Download()
        if ($download.ResultCode -ne 2) { throw "Download failed ($($download.GetUpdateResult(0).HResult))." }
        Write-Output "Downloaded: $($driver.Title). Open Windows Update to review installation."
    }
} catch {
    if ($ScanOnly) { throw }
    Open-OptionalUpdates $_.Exception.Message
}

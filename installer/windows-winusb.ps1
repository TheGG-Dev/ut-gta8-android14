# winusb.ps1 install|revert  (must run elevated)
# install: bind Windows' inbox "WinUsb Device" driver to the Samsung Download
#          Mode device USB\VID_04E8&PID_685D (like Device Manager > pick from list).
# revert:  remove that device node and rescan, so the Samsung driver comes back.
param([string]$mode = 'install')
$hwid = 'USB\VID_04E8&PID_685D'
$dev = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like "$hwid\*" } | Select-Object -First 1
if (-not $dev) { "no present device $hwid (tablet not in Download Mode?)"; exit 2 }
"device: $($dev.InstanceId) [$($dev.FriendlyName)] service=$((Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName DEVPKEY_Device_Service).Data)"

if ($mode -eq 'revert') {
  pnputil /remove-device "$($dev.InstanceId)"
  Start-Sleep -Seconds 2
  pnputil /scan-devices
  Start-Sleep -Seconds 5
  Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like "$hwid*" } | ForEach-Object { "$($_.InstanceId) -> $((Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_Service).Data)" }
  exit 0
}

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class SA {
  [StructLayout(LayoutKind.Sequential)] public struct SP_DEVINFO_DATA { public int cbSize; public Guid ClassGuid; public int DevInst; public IntPtr Reserved; }
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct SP_DRVINFO_DATA {
    public int cbSize; public int DriverType; public IntPtr Reserved;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string Description;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string MfgName;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string ProviderName;
    public long DriverDate; public long DriverVersion; }
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct SP_DEVINSTALL_PARAMS {
    public int cbSize; public int Flags; public int FlagsEx; public IntPtr hwndParent; public IntPtr InstallMsgHandler;
    public IntPtr InstallMsgHandlerContext; public IntPtr FileQueue; public IntPtr ClassInstallReserved; public int Reserved;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=260)] public string DriverPath; }
  [DllImport("setupapi.dll", SetLastError=true)] public static extern IntPtr SetupDiCreateDeviceInfoList(IntPtr g, IntPtr hwnd);
  [DllImport("setupapi.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SetupDiOpenDeviceInfo(IntPtr set, string id, IntPtr hwnd, int flags, ref SP_DEVINFO_DATA d);
  [DllImport("setupapi.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SetupDiGetDeviceInstallParams(IntPtr set, ref SP_DEVINFO_DATA d, ref SP_DEVINSTALL_PARAMS p);
  [DllImport("setupapi.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SetupDiSetDeviceInstallParams(IntPtr set, ref SP_DEVINFO_DATA d, ref SP_DEVINSTALL_PARAMS p);
  [DllImport("setupapi.dll", SetLastError=true)] public static extern bool SetupDiBuildDriverInfoList(IntPtr set, ref SP_DEVINFO_DATA d, int type);
  [DllImport("setupapi.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SetupDiEnumDriverInfo(IntPtr set, ref SP_DEVINFO_DATA d, int type, int idx, ref SP_DRVINFO_DATA dr);
  [DllImport("setupapi.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SetupDiSetSelectedDriver(IntPtr set, ref SP_DEVINFO_DATA d, ref SP_DRVINFO_DATA dr);
  [DllImport("setupapi.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SetupDiSetDeviceRegistryProperty(IntPtr set, ref SP_DEVINFO_DATA d, int prop, byte[] buf, int size);
  [DllImport("newdev.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool DiInstallDevice(IntPtr hwnd, IntPtr set, ref SP_DEVINFO_DATA d, ref SP_DRVINFO_DATA dr, int flags, out bool reboot);
  [DllImport("setupapi.dll")] public static extern bool SetupDiDestroyDeviceInfoList(IntPtr set);
  [DllImport("setupapi.dll")] public static extern bool SetupDiDestroyDriverInfoList(IntPtr set, ref SP_DEVINFO_DATA d, int type);
}
'@
$usbClass = [Guid]'88BAE032-5A81-49f0-BC3D-A4FF138216D6'   # USBDevice class (winusb.inf)
$set = [SA]::SetupDiCreateDeviceInfoList([IntPtr]::Zero, [IntPtr]::Zero)
$d = New-Object SA+SP_DEVINFO_DATA; $d.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($d)
if (-not [SA]::SetupDiOpenDeviceInfo($set, $dev.InstanceId, [IntPtr]::Zero, 0, [ref]$d)) { "OpenDeviceInfo failed 0x{0:X8}" -f [Runtime.InteropServices.Marshal]::GetLastWin32Error(); exit 3 }
# build the class driver list for USBDevice, including excluded models (what "pick from list" shows)
$p = New-Object SA+SP_DEVINSTALL_PARAMS; $p.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($p)
[void][SA]::SetupDiGetDeviceInstallParams($set, [ref]$d, [ref]$p)
$p.FlagsEx = $p.FlagsEx -bor 0x00000800   # DI_FLAGSEX_ALLOWEXCLUDEDDRVS
[void][SA]::SetupDiSetDeviceInstallParams($set, [ref]$d, [ref]$p)
function Find-WinUsb {
  if (-not [SA]::SetupDiBuildDriverInfoList($set, [ref]$d, 1)) { "BuildDriverInfoList failed $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"; return $false }  # SPDIT_CLASSDRIVER
  for ($i = 0; [SA]::SetupDiEnumDriverInfo($set, [ref]$d, 1, $i, [ref]$script:dr); $i++) {
    "driver $i : $($script:dr.Description) / $($script:dr.MfgName)"
    if ($script:dr.Description -eq 'WinUsb Device') { return $true }
  }
  return $false
}
$dr = New-Object SA+SP_DRVINFO_DATA; $dr.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($dr)
$r = Find-WinUsb; $found = ($r | Select-Object -Last 1) -eq $true; $r | Where-Object { $_ -isnot [bool] }
if (-not $found) {
  'not offered under the current class; setting the device class to USBDevice and retrying'
  $b = [Text.Encoding]::Unicode.GetBytes('{88BAE032-5A81-49f0-BC3D-A4FF138216D6}' + [char]0)
  [void][SA]::SetupDiDestroyDriverInfoList($set, [ref]$d, 1)
  [void][SA]::SetupDiSetDeviceInstallParams($set, [ref]$d, [ref]$p)
  if (-not [SA]::SetupDiSetDeviceRegistryProperty($set, [ref]$d, 8, $b, $b.Length)) { "set class failed $([Runtime.InteropServices.Marshal]::GetLastWin32Error())" }
  $r = Find-WinUsb; $found = ($r | Select-Object -Last 1) -eq $true; $r | Where-Object { $_ -isnot [bool] }
}
if (-not $found) { 'WinUsb Device not offered'; exit 5 }
if (-not [SA]::SetupDiSetSelectedDriver($set, [ref]$d, [ref]$dr)) { "SetSelectedDriver failed $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"; exit 6 }
$reboot = $false
if (-not [SA]::DiInstallDevice([IntPtr]::Zero, $set, [ref]$d, [ref]$dr, 0, [ref]$reboot)) { "DiInstallDevice failed $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"; exit 7 }
"installed WinUSB, reboot needed: $reboot"
[void][SA]::SetupDiDestroyDeviceInfoList($set)
Start-Sleep -Seconds 3
Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like "$hwid*" } | ForEach-Object { "$($_.InstanceId) -> $((Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_Service).Data)" }

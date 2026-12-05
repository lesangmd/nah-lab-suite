# NAH LabSuite - signed one-time repair runner for Windows 1.3.39/1.3.43
# This source is UTF-8 BOM and Authenticode-signed before inclusion in the signed EXE.
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$thumb='77EFA11665FC70E54D392A3582AFB2C2F484230E'
$releaseSha='d694b895fe7471cd26640e7c21a8b97931bcd3a97f45a73d31a0f457b072f88c'
$scriptSha='f5bbbed5500a44c8333256bc72124049ab147b4691ab98352f4f8819aa38e246'
$work=Join-Path $env:LOCALAPPDATA 'NAH-LabSuite-Updates'
New-Item -ItemType Directory -Path $work -Force | Out-Null
$log=Join-Path $work 'recovery.log'
function Note([string]$s){Write-Host $s;Add-Content -LiteralPath $log -Value ((Get-Date -Format o)+' '+$s) -Encoding UTF8}
function CheckSigner([string]$f){
  $s=Get-AuthenticodeSignature -LiteralPath $f
  if($null -eq $s.SignerCertificate -or $s.SignerCertificate.Thumbprint.ToUpperInvariant() -ne $thumb){throw 'Unrecognized Authenticode signing identity.'}
  if($s.Status -ne 'Valid'){throw ('Windows does not trust the original hospital signing certificate: '+$s.Status)}
}
function IsInstall([string]$p){
  if(-not $p){return $false}
  (Test-Path -LiteralPath (Join-Path $p 'NAH-LAB-SUITE.exe') -PathType Leaf) -and
  (Test-Path -LiteralPath (Join-Path $p 'NAH-UPDATE.ps1') -PathType Leaf)
}
function InstallPaths {
  $list=New-Object 'System.Collections.Generic.List[string]'
  try{foreach($p in @(Get-CimInstance -ClassName Win32_Process -Filter "Name='NAH-LAB-SUITE.exe'" -ErrorAction Stop)){
    if($p.ExecutablePath){[void]$list.Add([IO.Path]::GetDirectoryName($p.ExecutablePath))}
  }}catch{}
  try{foreach($p in @(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue)){
    if($p.Path){[void]$list.Add([IO.Path]::GetDirectoryName($p.Path))}
  }}catch{}
  [void]$list.Add((Join-Path $env:LOCALAPPDATA 'Programs\NAH LAB SUITE'))
  foreach($v in @('1.3.39','1.3.43','1.3.38')){[void]$list.Add(('D:\NAH-LabSuite-Windows-v'+$v))}
  try{
    $lnk=Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\NAH LAB SUITE.lnk'
    if(Test-Path -LiteralPath $lnk){
      $exe=(New-Object -ComObject WScript.Shell).CreateShortcut($lnk).TargetPath
      if($exe -and [IO.Path]::GetFileName($exe) -ieq 'NAH-LAB-SUITE.exe'){[void]$list.Add([IO.Path]::GetDirectoryName($exe))}
    }
  }catch{}
  @($list | Where-Object {IsInstall $_} | Select-Object -Unique)
}
try {
  [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
  Note 'NAH LabSuite - automatic repair and update (signed bootstrap)'
  $paths=@(InstallPaths)
  if($paths.Count -eq 0){
    Note 'The active installation could not be detected automatically.'
    $folder=Read-Host 'Enter the folder containing NAH-LAB-SUITE.exe'
    if(-not (IsInstall $folder)){throw 'Invalid installation directory.'}
  }elseif($paths.Count -eq 1){$folder=$paths[0]}
  else{
    Note 'Several installed copies were found:'
    for($i=0;$i -lt $paths.Count;$i++){Note ("$($i+1). "+$paths[$i])}
    $n=Read-Host 'Choose the ACTIVE installation number'
    $choice=0
    if(-not [int]::TryParse($n,[ref]$choice) -or $choice -lt 1 -or $choice -gt $paths.Count){throw 'Invalid selection.'}
    $folder=$paths[$choice-1]
  }
  $folder=[IO.Path]::GetFullPath($folder.Trim('"'))
  $exe=Join-Path $folder 'NAH-LAB-SUITE.exe'
  $target=Join-Path $folder 'NAH-UPDATE.ps1'
  # Old EXE preflight: do not execute a legacy binary with invalid signature.
  # Keep strict Authenticode checks on the NEW recovery payload and updater.
  $oldSig=Get-AuthenticodeSignature -LiteralPath $exe
  if($null -eq $oldSig.SignerCertificate -or $oldSig.SignerCertificate.Thumbprint.ToUpperInvariant() -ne $thumb){throw 'Legacy signer mismatch. IT inspection required.'}
  if($oldSig.Status -ne 'Valid'){
    Note ('Legacy EXE signature status: '+$oldSig.Status+'; '+$oldSig.StatusMessage)
    Note ('Old EXE SHA-256: '+(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash)
    if($oldSig.Status -ne 'UnknownError'){throw 'Unsupported signature status on old EXE.'}
    $oldVer=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion
    if($oldVer -notmatch '^1\.3\.(38|39|43)(\.\d+)?
  if($ver -match '^\d+\.\d+\.\d+(?:\.\d+)?$' -and [version]$ver -ge [version]'1.3.49'){
    Note ('Already running Windows v'+$ver);exit 0
  }
  Note ('Old Windows '+$ver+': '+$folder)
  if((Read-Host 'Repair signed updater and upgrade now? Type YES') -cne 'YES'){
    Note 'Cancelled; no application files were changed.';exit 0
  }
  $url='https://www.sachyhoc.com/wp-json/nah-iso15189/v1/app/update-manifest'
  $m=Invoke-RestMethod -Uri ($url+'?_ts='+[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 25
  $r=$m.platforms.desktop
  if($null -eq $r -or $r.version -ne '1.3.49' -or $r.available -ne $true -or $r.releaseReady -ne $true -or
     $r.signatureRequired -ne $true -or $r.sha256.ToLowerInvariant() -ne $releaseSha -or
     $r.authenticodeSignerThumbprint.ToUpperInvariant() -ne $thumb){throw 'The official Windows v1.3.49 release is not ready or signed correctly.'}
  $u=[Uri]$r.downloadUrl
  if($u.Scheme -ne 'https' -or $u.Host -notin @('sachyhoc.com','www.sachyhoc.com') -or
     $u.AbsolutePath -notmatch '^/wp-content/plugins/nah-iso15189-suite_?/updates/NAH-LabSuite-Windows-Native-v1\.3\.49-RELEASE\.zip$' -or
     $u.Query -or $u.Fragment -or $u.UserInfo){throw 'Untrusted release URL.'}
  $zipPath=Join-Path $work 'recovery-v1.3.49.zip'
  Note 'Downloading official ZIP automatically...'
  Invoke-WebRequest -UseBasicParsing -Uri $u.AbsoluteUri -OutFile $zipPath -TimeoutSec 240 -MaximumRedirection 0
  if((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $releaseSha){throw 'Official ZIP SHA-256 mismatch.'}
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $signedScript=Join-Path $work 'NAH-UPDATE-signed-v1.3.49.ps1'
  $zip=[IO.Compression.ZipFile]::OpenRead($zipPath)
  try{
    $entries=@($zip.Entries | Where-Object { $_.FullName -ceq 'NAH-LabSuite-Windows-v1.3.49/NAH-UPDATE.ps1' })
    if($entries.Count -ne 1 -or $entries[0].Length -lt 1000 -or $entries[0].Length -gt 131072){throw 'Invalid ZIP updater entry.'}
    $inputStream=$entries[0].Open()
    try{$outputStream=[IO.File]::Create($signedScript);try{$inputStream.CopyTo($outputStream)}finally{$outputStream.Dispose()}}
    finally{$inputStream.Dispose()}
  }finally{$zip.Dispose()}
  $bytes=[IO.File]::ReadAllBytes($signedScript)
  if($bytes.Length -lt 4 -or $bytes[0] -ne 239 -or $bytes[1] -ne 187 -or $bytes[2] -ne 191){throw 'Updater lacks UTF-8 BOM.'}
  if((Get-FileHash -LiteralPath $signedScript -Algorithm SHA256).Hash.ToLowerInvariant() -ne $scriptSha){throw 'Updater SHA-256 mismatch.'}
  $tokens=$null;$errors=$null
  [System.Management.Automation.Language.Parser]::ParseFile($signedScript,[ref]$tokens,[ref]$errors)|Out-Null
  if($errors.Count -gt 0){throw 'Windows PowerShell 5.1 cannot parse the signed updater.'}
  CheckSigner $signedScript
  Note 'Signed fix verified (ZIP checksum, updater checksum, signer and PowerShell parser).'
  if(@(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue).Count -gt 0){
    Note 'Save work and close NAH LAB SUITE to continue.'
    $deadline=[DateTime]::UtcNow.AddMinutes(10)
    while(@(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue).Count -gt 0){
      if([DateTime]::UtcNow -gt $deadline){throw 'Timed out waiting for application to close; no files changed.'}
      Start-Sleep -Seconds 2
    }
  }
  $backup=$target+'.original-'+(Get-Date -Format yyyyMMdd-HHmmss)
  Copy-Item -LiteralPath $target -Destination $backup -Force
  try{
    Copy-Item -LiteralPath $signedScript -Destination $target -Force
    if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant() -ne $scriptSha){throw 'Updater copy checksum mismatch.'}
    CheckSigner $target
  }catch{Copy-Item -LiteralPath $backup -Destination $target -Force;throw}
  Note ('Updater restored. Backup: '+$backup)
  Note 'Running the signed in-place updater...'
  & powershell.exe -NoLogo -NoProfile -File $target
  if($LASTEXITCODE -ne 0){throw 'Update did not finish. Signed updater remains fixed; check updater.log.'}
  # The updater may install into the standard per-user folder instead of D:.
  $candidatePaths=@($exe, (Join-Path $env:LOCALAPPDATA 'Programs\NAH LAB SUITE\NAH-LAB-SUITE.exe'))
  $validInstalled=@()
  foreach($candidate in ($candidatePaths | Select-Object -Unique)){
    if(Test-Path -LiteralPath $candidate -PathType Leaf){
      $candidateVersion=[Diagnostics.FileVersionInfo]::GetVersionInfo($candidate).FileVersion
      $candidateSignature=Get-AuthenticodeSignature -LiteralPath $candidate
      if($candidateVersion -match '^\d+\.\d+\.\d+(?:\.\d+)?
}catch{
  Note ('ERROR: '+$_.Exception.Message)
  Note ('Details: '+$log)
  Read-Host 'Press Enter to close'
  exit 1
}){throw 'Old EXE version not supported for exceptional recovery.'}
    Note 'The historical EXE will not be executed by recovery. The newly downloaded ZIP and updater must pass strict SHA-256 and valid Authenticode verification.'
    if((Read-Host 'Confirm legacy signature recovery by typing RECOVER') -cne 'RECOVER'){Note 'Cancelled. No files changed.';exit 0}
  }
  $ver=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion
  if($ver -match '^\d+\.\d+\.\d+(?:\.\d+)?$' -and [version]$ver -ge [version]'1.3.49'){
    Note ('Already running Windows v'+$ver);exit 0
  }
  Note ('Old Windows '+$ver+': '+$folder)
  if((Read-Host 'Repair signed updater and upgrade now? Type YES') -cne 'YES'){
    Note 'Cancelled; no application files were changed.';exit 0
  }
  $url='https://www.sachyhoc.com/wp-json/nah-iso15189/v1/app/update-manifest'
  $m=Invoke-RestMethod -Uri ($url+'?_ts='+[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 25
  $r=$m.platforms.desktop
  if($null -eq $r -or $r.version -ne '1.3.49' -or $r.available -ne $true -or $r.releaseReady -ne $true -or
     $r.signatureRequired -ne $true -or $r.sha256.ToLowerInvariant() -ne $releaseSha -or
     $r.authenticodeSignerThumbprint.ToUpperInvariant() -ne $thumb){throw 'The official Windows v1.3.49 release is not ready or signed correctly.'}
  $u=[Uri]$r.downloadUrl
  if($u.Scheme -ne 'https' -or $u.Host -notin @('sachyhoc.com','www.sachyhoc.com') -or
     $u.AbsolutePath -notmatch '^/wp-content/plugins/nah-iso15189-suite_?/updates/NAH-LabSuite-Windows-Native-v1\.3\.49-RELEASE\.zip$' -or
     $u.Query -or $u.Fragment -or $u.UserInfo){throw 'Untrusted release URL.'}
  $zipPath=Join-Path $work 'recovery-v1.3.49.zip'
  Note 'Downloading official ZIP automatically...'
  Invoke-WebRequest -UseBasicParsing -Uri $u.AbsoluteUri -OutFile $zipPath -TimeoutSec 240 -MaximumRedirection 0
  if((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $releaseSha){throw 'Official ZIP SHA-256 mismatch.'}
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $signedScript=Join-Path $work 'NAH-UPDATE-signed-v1.3.49.ps1'
  $zip=[IO.Compression.ZipFile]::OpenRead($zipPath)
  try{
    $entries=@($zip.Entries | Where-Object { $_.FullName -ceq 'NAH-LabSuite-Windows-v1.3.49/NAH-UPDATE.ps1' })
    if($entries.Count -ne 1 -or $entries[0].Length -lt 1000 -or $entries[0].Length -gt 131072){throw 'Invalid ZIP updater entry.'}
    $inputStream=$entries[0].Open()
    try{$outputStream=[IO.File]::Create($signedScript);try{$inputStream.CopyTo($outputStream)}finally{$outputStream.Dispose()}}
    finally{$inputStream.Dispose()}
  }finally{$zip.Dispose()}
  $bytes=[IO.File]::ReadAllBytes($signedScript)
  if($bytes.Length -lt 4 -or $bytes[0] -ne 239 -or $bytes[1] -ne 187 -or $bytes[2] -ne 191){throw 'Updater lacks UTF-8 BOM.'}
  if((Get-FileHash -LiteralPath $signedScript -Algorithm SHA256).Hash.ToLowerInvariant() -ne $scriptSha){throw 'Updater SHA-256 mismatch.'}
  $tokens=$null;$errors=$null
  [System.Management.Automation.Language.Parser]::ParseFile($signedScript,[ref]$tokens,[ref]$errors)|Out-Null
  if($errors.Count -gt 0){throw 'Windows PowerShell 5.1 cannot parse the signed updater.'}
  CheckSigner $signedScript
  Note 'Signed fix verified (ZIP checksum, updater checksum, signer and PowerShell parser).'
  if(@(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue).Count -gt 0){
    Note 'Save work and close NAH LAB SUITE to continue.'
    $deadline=[DateTime]::UtcNow.AddMinutes(10)
    while(@(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue).Count -gt 0){
      if([DateTime]::UtcNow -gt $deadline){throw 'Timed out waiting for application to close; no files changed.'}
      Start-Sleep -Seconds 2
    }
  }
  $backup=$target+'.original-'+(Get-Date -Format yyyyMMdd-HHmmss)
  Copy-Item -LiteralPath $target -Destination $backup -Force
  try{
    Copy-Item -LiteralPath $signedScript -Destination $target -Force
    if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant() -ne $scriptSha){throw 'Updater copy checksum mismatch.'}
    CheckSigner $target
  }catch{Copy-Item -LiteralPath $backup -Destination $target -Force;throw}
  Note ('Updater restored. Backup: '+$backup)
  Note 'Running the signed in-place updater...'
  & powershell.exe -NoLogo -NoProfile -File $target
  if($LASTEXITCODE -ne 0){throw 'Update did not finish. Signed updater remains fixed; check updater.log.'}
  $got=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion
  if($got -notmatch '^\d+\.\d+\.\d+(?:\.\d+)?$' -or [version]$got -lt [version]'1.3.49'){throw 'Update did not change the installed version.'}
  Note ('SUCCESS: Windows '+$got+' installed. Reopen your existing shortcut.')
}catch{
  Note ('ERROR: '+$_.Exception.Message)
  Note ('Details: '+$log)
  Read-Host 'Press Enter to close'
  exit 1
} -and [version]$candidateVersion -ge [version]'1.3.49' -and
        $candidateSignature.SignerCertificate -and $candidateSignature.SignerCertificate.Thumbprint.ToUpperInvariant() -eq $thumb -and $candidateSignature.Status -eq 'Valid'){
        $validInstalled+=($candidate+' : '+$candidateVersion)
      }
    }
  }
  if($validInstalled.Count -eq 0){throw 'Update completed but no verified v1.3.49 installation found. Consult updater.log.'}
  Note ('SUCCESS: '+($validInstalled -join '; '))
  Note 'Use the new installed executable; do not run legacy EXE with invalid signature.'
}catch{
  Note ('ERROR: '+$_.Exception.Message)
  Note ('Details: '+$log)
  Read-Host 'Press Enter to close'
  exit 1
}){throw 'Old EXE version not supported for exceptional recovery.'}
    Note 'The historical EXE will not be executed by recovery. The newly downloaded ZIP and updater must pass strict SHA-256 and valid Authenticode verification.'
    if((Read-Host 'Confirm legacy signature recovery by typing RECOVER') -cne 'RECOVER'){Note 'Cancelled. No files changed.';exit 0}
  }
  $ver=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion
  if($ver -match '^\d+\.\d+\.\d+(?:\.\d+)?$' -and [version]$ver -ge [version]'1.3.49'){
    Note ('Already running Windows v'+$ver);exit 0
  }
  Note ('Old Windows '+$ver+': '+$folder)
  if((Read-Host 'Repair signed updater and upgrade now? Type YES') -cne 'YES'){
    Note 'Cancelled; no application files were changed.';exit 0
  }
  $url='https://www.sachyhoc.com/wp-json/nah-iso15189/v1/app/update-manifest'
  $m=Invoke-RestMethod -Uri ($url+'?_ts='+[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 25
  $r=$m.platforms.desktop
  if($null -eq $r -or $r.version -ne '1.3.49' -or $r.available -ne $true -or $r.releaseReady -ne $true -or
     $r.signatureRequired -ne $true -or $r.sha256.ToLowerInvariant() -ne $releaseSha -or
     $r.authenticodeSignerThumbprint.ToUpperInvariant() -ne $thumb){throw 'The official Windows v1.3.49 release is not ready or signed correctly.'}
  $u=[Uri]$r.downloadUrl
  if($u.Scheme -ne 'https' -or $u.Host -notin @('sachyhoc.com','www.sachyhoc.com') -or
     $u.AbsolutePath -notmatch '^/wp-content/plugins/nah-iso15189-suite_?/updates/NAH-LabSuite-Windows-Native-v1\.3\.49-RELEASE\.zip$' -or
     $u.Query -or $u.Fragment -or $u.UserInfo){throw 'Untrusted release URL.'}
  $zipPath=Join-Path $work 'recovery-v1.3.49.zip'
  Note 'Downloading official ZIP automatically...'
  Invoke-WebRequest -UseBasicParsing -Uri $u.AbsoluteUri -OutFile $zipPath -TimeoutSec 240 -MaximumRedirection 0
  if((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $releaseSha){throw 'Official ZIP SHA-256 mismatch.'}
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $signedScript=Join-Path $work 'NAH-UPDATE-signed-v1.3.49.ps1'
  $zip=[IO.Compression.ZipFile]::OpenRead($zipPath)
  try{
    $entries=@($zip.Entries | Where-Object { $_.FullName -ceq 'NAH-LabSuite-Windows-v1.3.49/NAH-UPDATE.ps1' })
    if($entries.Count -ne 1 -or $entries[0].Length -lt 1000 -or $entries[0].Length -gt 131072){throw 'Invalid ZIP updater entry.'}
    $inputStream=$entries[0].Open()
    try{$outputStream=[IO.File]::Create($signedScript);try{$inputStream.CopyTo($outputStream)}finally{$outputStream.Dispose()}}
    finally{$inputStream.Dispose()}
  }finally{$zip.Dispose()}
  $bytes=[IO.File]::ReadAllBytes($signedScript)
  if($bytes.Length -lt 4 -or $bytes[0] -ne 239 -or $bytes[1] -ne 187 -or $bytes[2] -ne 191){throw 'Updater lacks UTF-8 BOM.'}
  if((Get-FileHash -LiteralPath $signedScript -Algorithm SHA256).Hash.ToLowerInvariant() -ne $scriptSha){throw 'Updater SHA-256 mismatch.'}
  $tokens=$null;$errors=$null
  [System.Management.Automation.Language.Parser]::ParseFile($signedScript,[ref]$tokens,[ref]$errors)|Out-Null
  if($errors.Count -gt 0){throw 'Windows PowerShell 5.1 cannot parse the signed updater.'}
  CheckSigner $signedScript
  Note 'Signed fix verified (ZIP checksum, updater checksum, signer and PowerShell parser).'
  if(@(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue).Count -gt 0){
    Note 'Save work and close NAH LAB SUITE to continue.'
    $deadline=[DateTime]::UtcNow.AddMinutes(10)
    while(@(Get-Process -Name 'NAH-LAB-SUITE' -ErrorAction SilentlyContinue).Count -gt 0){
      if([DateTime]::UtcNow -gt $deadline){throw 'Timed out waiting for application to close; no files changed.'}
      Start-Sleep -Seconds 2
    }
  }
  $backup=$target+'.original-'+(Get-Date -Format yyyyMMdd-HHmmss)
  Copy-Item -LiteralPath $target -Destination $backup -Force
  try{
    Copy-Item -LiteralPath $signedScript -Destination $target -Force
    if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant() -ne $scriptSha){throw 'Updater copy checksum mismatch.'}
    CheckSigner $target
  }catch{Copy-Item -LiteralPath $backup -Destination $target -Force;throw}
  Note ('Updater restored. Backup: '+$backup)
  Note 'Running the signed in-place updater...'
  & powershell.exe -NoLogo -NoProfile -File $target
  if($LASTEXITCODE -ne 0){throw 'Update did not finish. Signed updater remains fixed; check updater.log.'}
  $got=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion
  if($got -notmatch '^\d+\.\d+\.\d+(?:\.\d+)?$' -or [version]$got -lt [version]'1.3.49'){throw 'Update did not change the installed version.'}
  Note ('SUCCESS: Windows '+$got+' installed. Reopen your existing shortcut.')
}catch{
  Note ('ERROR: '+$_.Exception.Message)
  Note ('Details: '+$log)
  Read-Host 'Press Enter to close'
  exit 1
}
# Interactive smoke qualification only, never run in host or session 0.
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
if($root -notmatch '^C:\\Rustified\\Alpha4-A-\d{8}-\d{6}-[a-f0-9]{8}$' -or -not(Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt') -or (Get-Process -Id $PID).SessionId -eq 0){throw 'STOP: interactive lab VM only.'}
$manifest=Get-Content -LiteralPath "$root\manifest.json" -Raw | ConvertFrom-Json
if($manifest.batch -ne 'alpha4-a' -or @($manifest.packages).Count -ne 10){throw 'STOP: invalid manifest.'}
$fixtures="$root\fixtures"
if(-not(Test-Path -LiteralPath $fixtures)){New-Item -ItemType Directory -Path $fixtures | Out-Null}
if((Get-Item -LiteralPath $fixtures).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'STOP: fixture path invalid.'}
'Rustified Windows - Alpha 4 A','Text file for local editing and search.','0123456789' | Set-Content -LiteralPath "$fixtures\sample.txt" -Encoding UTF8
Add-Type -AssemblyName System.Drawing
$bmp=New-Object Drawing.Bitmap 320,200
$g=[Drawing.Graphics]::FromImage($bmp)
try{
    $g.Clear([Drawing.Color]::White)
    $g.FillRectangle([Drawing.Brushes]::DarkOrange,20,20,280,160)
    $g.DrawString('Rustified Alpha 4',[Drawing.SystemFonts]::DefaultFont,[Drawing.Brushes]::Black,35,70)
    $bmp.Save("$fixtures\sample.png",[Drawing.Imaging.ImageFormat]::Png)
}finally{$g.Dispose();$bmp.Dispose()}
# Minimal one-page PDF, with byte-accurate xref offsets.
$stream='BT /F1 20 Tf 50 740 Td (Rustified Alpha 4 - PDF test) Tj ET'
$nl=[char]10
$objects=@(
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    ("<< /Length "+$stream.Length+" >>"+$nl+"stream"+$nl+$stream+$nl+"endstream")
)
$pdf="%PDF-1.4"+$nl
$offsets=@(0)
for($i=0;$i -lt $objects.Count;$i++){
    $offsets+=$pdf.Length
    $pdf+=("{0} 0 obj" -f ($i+1))+$nl+$objects[$i]+$nl+'endobj'+$nl
}
$xref=$pdf.Length
$pdf+="xref"+$nl+"0 6"+$nl+"0000000000 65535 f "+$nl
foreach($n in $offsets[1..5]){$pdf+=('{0:D10} 00000 n ' -f $n)+$nl}
$pdf+="trailer"+$nl+"<< /Size 6 /Root 1 0 R >>"+$nl+"startxref"+$nl+$xref+$nl+"%%EOF"+$nl
[IO.File]::WriteAllText("$fixtures\sample.pdf",$pdf,[Text.Encoding]::ASCII)
# Two-second PCM WAV, no external media.
$w=New-Object IO.BinaryWriter ([IO.File]::Create("$fixtures\sample.wav"))
try{
    $samples=16000
    $w.Write([Text.Encoding]::ASCII.GetBytes('RIFF'));$w.Write([int](36+2*$samples))
    $w.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '));$w.Write([int]16)
    $w.Write([int16]1);$w.Write([int16]1);$w.Write([int]8000);$w.Write([int]16000)
    $w.Write([int16]2);$w.Write([int16]16);$w.Write([Text.Encoding]::ASCII.GetBytes('data'));$w.Write([int](2*$samples))
    for($i=0;$i -lt $samples;$i++){$w.Write([int16](2000*[Math]::Sin(2*[Math]::PI*440*$i/8000)))}
}finally{$w.Dispose()}
Compress-Archive -LiteralPath "$fixtures\sample.txt","$fixtures\sample.png" -DestinationPath "$fixtures\sample.zip" -Force
$checks=[ordered]@{
    sonarpad='Open sample.txt, edit and save a copy. Check French availability.'
    calccraft='Calculate 12*12 = 144. Check basic and scientific modes.'
    paintfe='Open sample.png, edit it and save a copy.'
    vivi='Open sample.wav and check playback controls and time progress. Audio output depends on VM device.'
    barepdf='Open sample.pdf, check text, zoom and page rendering.'
    clipo='Capture a window or area, save a local image. Do not enable sharing or persistent startup.'
    hatchzip='Extract sample.zip into a new folder under fixtures, check both files.'
    ibisoffice='Open the office UI; create and save a local test document or spreadsheet. If separate app executables, test relevant ones; do not run helpers.'
    mailcraft='Open UI and settings only. Do not add a real account or try to sync.'
    zed='Run installer in lab only, decline optional autostart/defaults/account prompts if offered, open sample.txt in Zed. GPU failures may be VM limitations.'
}
$path="$root\gui-results.json"
$results=@()
if(Test-Path -LiteralPath $path){
    $old=Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    $results=@($old.Results)
}
function Save-Results {
    [pscustomobject]@{Scope='Manual guest smoke tests, not full replacement qualification';Run=(Split-Path -Leaf $root);UpdatedUtc=[DateTime]::UtcNow.ToString('o');Results=$results} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $path -Encoding UTF8
}
Write-Host "TEST FILES: $fixtures"
Write-Host 'Close each candidate normally before the next test. No accounts, no online actions, no default associations.'
Write-Host 'P=basic function passed; F=failed; S=skipped/blocked; Q=quit. Previous PASS tests are skipped on resume.'
foreach($p in $manifest.packages){
    if(@($results | Where-Object {$_.Id -eq $p.id -and $_.Status -eq 'PASS'}).Count -ne 0){continue}
    $app=Join-Path "$root\apps" $p.id
    if((Get-Item -LiteralPath $app).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'STOP: app directory is reparse point.'}
    $exes=@(Get-ChildItem -LiteralPath $app -Recurse -File -Filter '*.exe' | Sort-Object FullName)
    if($exes.Count -eq 0){throw "STOP: missing executable $($p.id)"}
    Write-Host ""
    Write-Host "=== $($p.id) $($p.tag) ===" -ForegroundColor Cyan
    Write-Host $checks[$p.id]
    for($i=0;$i -lt $exes.Count;$i++){Write-Host ("{0}: {1}" -f ($i+1),$exes[$i].FullName)}
    while($true){
        $choice=Read-Host 'Executable number to launch (Enter=1, S=skip, Q=quit)'
        if($choice -match '^[qQ]$'){Save-Results;return}
        if($choice -match '^[sS]$'){break}
        if($choice -eq ''){$choice='1'}
        if($choice -notmatch '^\d{1,3}$' -or [int]$choice -lt 1 -or [int]$choice -gt $exes.Count){continue}
        $exe=$exes[[int]$choice-1]
        if($exe.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'STOP: executable reparse point.'}
        try{
            $proc=Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName -PassThru
            Write-Host "Started PID $($proc.Id); this alone is not PASS."
        }catch{Write-Warning $_.Exception.Message}
        break
    }
    if($choice -match '^[sS]$'){$status='SKIPPED';$note='Not launched'}
    else{
        do{$answer=Read-Host 'After testing and closing app: P=pass F=fail S=blocked Q=quit'}while($answer -notmatch '^[pPfFsSqQ]$')
        if($answer -match '^[qQ]$'){Save-Results;return}
        $status=switch($answer.ToUpperInvariant()){'P'{'PASS'} 'F'{'FAIL'} 'S'{'BLOCKED'}}
        $note=Read-Host 'Optional note (required for failure or blocked)'
        if($status -ne 'PASS' -and [string]::IsNullOrWhiteSpace($note)){$note='Reason not supplied; inspect manually.'}
    }
    $results=@($results | Where-Object Id -ne $p.id)+@([pscustomobject]@{Id=$p.id;Status=$status;Note=$note;Version=$p.tag})
    Save-Results
}
$results | Format-Table Id,Status,Note -AutoSize
Write-Host "REPORT: $path"

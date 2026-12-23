#requires -Version 7.3
param([ValidatePattern('^v\d+\.\d+\.\d+$')][string]$Version)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
Set-Location $PSScriptRoot
$repo='unionofblackbean/tide-arena'
if ((git branch --show-current) -ne 'main' -or (git remote get-url --push origin) -ne "https://github.com/$repo.git"){throw "Check main and origin"}
if (git status --porcelain --untracked-files=no){throw 'Commit the intended changes first.'}
$sha=git rev-parse HEAD
git fetch origin --tags
$tags=@(git tag --list 'v*' --sort=-version:refname | Where-Object {$_ -match '^v\d+\.\d+\.\d+$'})
if (!$Version){
    $headTag=git tag --points-at HEAD | Where-Object {$_ -in $tags} | Select-Object -First 1
    if ($headTag){$Version=$headTag}
    if (!$Version){
        if (!$tags.Count){$Version='v0.1.0'}
        else{$v=[version]$tags[0].Substring(1); $Version="v$($v.Major).$($v.Minor).$($v.Build+1)"}
    }
}
if ($Version -in $tags -and (git rev-list -n 1 $Version) -ne $sha){throw 'Version already used'}
$existing=gh release list --repo $repo --limit 100 --json tagName,isDraft | ConvertFrom-Json | Where-Object tagName -eq $Version
if ($existing -and !$existing.isDraft){throw "Already published $Version"}
$godot=$env:GODOT_BIN
if (!$godot){$godot=git config --get --default godot godot.bin}
$profileDir=$env:GODOT_PROFILE
if (!$profileDir){$profileDir=git config --get --default "$env:APPDATA" godot.profile}

$dir=Join-Path $PSScriptRoot "Build/releases/$Version/$([guid]::NewGuid().ToString('N').Substring(0,8))"
New-Item -Type Directory -Path $dir | Out-Null
Write-Host "$Version $sha $dir"
git archive --format=zip --output="$dir/source.zip" $sha
[IO.Compression.ZipFile]::ExtractToDirectory("$dir/source.zip","$dir/source")
$game="$dir/source/Arena"
$preset="$game/export_presets.cfg"
$cfg=(Get-Content $preset -Raw).Replace('org.tidearena.prototype','org.tidearena.characters0016').Replace('package/name="潮汐乱斗"','package/name="潮汐乱斗·角色测试"')
$v=[version]$Version.Substring(1)
$code=1+1000000*$v.Major+1000*$v.Minor+$v.Build
$cfg=$cfg.Replace('[preset.1.options]',"[preset.1.options]`nversion/code=$code`nversion/name=`"$v`"")
Set-Content $preset $cfg -Encoding utf8
function Invoke-TideGodot([string]$label,[string[]]$arguments,[string]$expect=''){
    Write-Host "Godot $label"
    # Isolate the exporter profile without changing GitHub CLI credential lookup.
    $roaming=$env:APPDATA
    $local=$env:LOCALAPPDATA
    try {
        $env:APPDATA=$profileDir
        if (Test-Path "$profileDir/local"){$env:LOCALAPPDATA="$profileDir/local"}
        & $godot --headless --path $game @arguments *> "$dir/$label.log"
    } finally {
        $env:APPDATA=$roaming
        $env:LOCALAPPDATA=$local
    }
    $log=Get-Content "$dir/$label.log" -Raw
    if ($log -match 'SCRIPT ERROR|Parse Error|Assertion failed|Export failed' -or $log -notmatch $expect){throw "See $dir/$label.log"}
}
Invoke-TideGodot import @('--import')
Invoke-TideGodot checks @('--script','checks.gd','--quit-after','20000') 'PASS '
Invoke-TideGodot duo @('--script','../QA/duo_checks.gd','--quit-after','30000') 'PASS 12 waves'
Invoke-TideGodot v019 @('--script','../QA/v019_checks.gd','--quit-after','30000') 'v019 CHECKS 38 FAILS 0'
Invoke-TideGodot venue @('--script','../QA/venue_checks.gd','--quit-after','20000') 'venue CHECKS 10 FAILS 0'
Invoke-TideGodot ui @('--script','../QA/ui_checks.gd','--quit-after','20000') 'UI CHECKS FAILS 0'
Invoke-TideGodot windows @('--export-release','Windows',"$dir/TideArena.exe")
Invoke-TideGodot android @('--export-debug','Android',"$dir/TideArena.apk")
$assets=@('TideArena.exe','TideArena.apk','TideArena-Models.zip','TideArena-Server.zip')
$models="$dir/source/Characters"
foreach($item in Get-ChildItem "$game/actors" -Filter *.glb){
    if ((Get-FileHash $item.FullName).Hash -ne (Get-FileHash "$models/export/$($item.Name)").Hash){throw "GLB mismatch $item"}
}
Compress-Archive -Path "$models/gallery.html","$models/ref","$models/review","$models/export" -DestinationPath "$dir/TideArena-Models.zip"
if (!(Test-Path "$dir/source/Server/lobby_server.py")){throw 'Server package missing from source snapshot'}
Compress-Archive -Path "$dir/source/Server/*" -DestinationPath "$dir/TideArena-Server.zip"
$hashes=foreach($name in $assets){
    $file=Get-Item "$dir/$name"
    # 服务端包本身只有几 KB，其余产物都要有完整体积。
    if ($name -ne 'TideArena-Server.zip' -and $file.Length -lt 1000000){throw "Incomplete artifact $name"}
    "$((Get-FileHash $file.FullName -Algorithm SHA256).Hash.ToLower())  $name"
}
Set-Content "$dir/SHA256SUMS.txt" $hashes -Encoding ascii
$assets+='SHA256SUMS.txt'
$files=@($assets | ForEach-Object {"$dir/$_"})
if ((git rev-parse HEAD) -ne $sha){throw 'HEAD changed during build'}
if ($Version -notin $tags){git tag $Version $sha}
git push --atomic -u origin main "refs/tags/$Version"
$notes=@"
22 名可选角色，支持局域网 3v3 与机器人补位。本版服务端新增 Windows 一键启动 Server/start-windows.bat：双击自动找本机 Python 3 与 Godot（环境变量 GODOT_BIN → 仓库本地 git 配置 godot.bin → PATH），在 0.0.0.0:8080 起大厅，新房间按需拉起独立服（UDP 27700 起），控制台打印联机地址与健康检查提示；带参数「start-windows.bat 2」可 2 人即自动开局（空位 AI 补齐）；按 Ctrl+C 停止大厅时同时关掉已开房间与独立服。其余保持：原生头像对话框、Esc 暂停面板、组队卡片房间可换位、快速试玩用所选角色、场地泥沼/跳板/定时刷新的血包护甲，服务端附 TideArena-Server.zip。

$(git log -1 --format=%s)

- Windows x64 下载 TideArena.exe。
- Android ARM64 下载 TideArena.apk，使用调试签名，尚未经过真机验证。
- TideArena-Models.zip 含 22 份角色 GLB、对照图和离线图鉴，解压后打开 gallery.html。
- TideArena-Server.zip 是对局服务端（房间大厅 + systemd + nginx 模板 + 部署脚本 + Windows 一键启动 start-windows.bat），域名请自行填在 deploy.env 里，仓库与安装包内不含域名。
- 联机玩家请使用同一版本。SHA256SUMS.txt 提供文件校验值。
"@
if (!$existing){gh release create $Version --repo $repo --verify-tag --draft --title "潮汐乱斗 $Version" --notes $notes}
gh release upload $Version @files --repo $repo --clobber
$uploaded=gh release view $Version --repo $repo --json assets --jq '.assets[] | select(.state=="uploaded") | .name'
foreach($name in $assets){if($name -notin $uploaded){throw "Missing upload $name"}}
gh release edit $Version --repo $repo --draft=false --latest
gh release view $Version --repo $repo --json url,assets --jq '.url, .assets[].name'

param([string]$Jar,[string]$Config,[int]$Port=18088,[string]$ListenAddress='127.0.0.1')
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if(!$Jar){$Jar=Join-Path $root 'mateclaw-server/target/mateclaw-server-3.1.0.jar'}
if(!(Test-Path -LiteralPath $Jar)){throw 'Build MateClaw 3.1 first; the default package is mateclaw-server/target/mateclaw-server-3.1.0.jar.'}
$javaCandidates=@();if($env:JAVA_HOME){$javaCandidates+=Join-Path $env:JAVA_HOME 'bin/java.exe'}
$javaCandidates+='C:/Program Files/Java/latest/jdk-21/bin/java.exe';$javaCandidates+='D:/Program Files/Java/jdk-21/bin/java.exe'
$java=$javaCandidates|Where-Object {Test-Path -LiteralPath $_}|Select-Object -First 1
if(!$java){$javaCommand=Get-Command java -ErrorAction SilentlyContinue;if($javaCommand){$java=$javaCommand.Source}}
if(!$java){throw 'JDK21 is required. Set JAVA_HOME.'}
if(!$env:JWT_SECRET){
 $envFile=Join-Path $root '.env.local'
 if(Test-Path -LiteralPath $envFile){foreach($line in [IO.File]::ReadAllLines($envFile)){if($line -match '^JWT_SECRET=(.*)$'){$env:JWT_SECRET=$Matches[1].Trim().Trim('"').Trim("'");break}}}
}
if(!$env:JWT_SECRET -or [Text.Encoding]::UTF8.GetByteCount($env:JWT_SECRET) -lt 32){throw 'Set a new JWT_SECRET of at least 32 bytes for this environment, or create .env.local. Keep that value for subsequent restarts.'}
$launchArgs=@('-jar',$Jar,"--server.address=$ListenAddress","--server.port=$Port")
# Official fresh-environment defaults or the server's external configuration apply.
if($Config){
 $configPath=(Resolve-Path -LiteralPath $Config).Path.Replace('\','/')
 $launchArgs+="--spring.config.additional-location=file:$configPath"
}
Push-Location $root
try{& $java @launchArgs;if($LASTEXITCODE -ne 0){throw "MateClaw exited with code $LASTEXITCODE"}}finally{Pop-Location}

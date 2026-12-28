param([Parameter(Mandatory=$true)][ValidateSet('guard','build','encrypt','verify','sign','publish')][string]$Phase)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$PSNativeCommandUseErrorActionPreference=$false
function Need([bool]$ok,[string]$code){if(!$ok){throw $code}}
function Sha([string]$path){(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()}
function HashBytes([byte[]]$bytes){[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()}
$utf8=[Text.UTF8Encoding]::new($false,$true)
$repo='loudply0-eng/khadimi-almoti-releases';$file='Khadimi-Windows-win-x64.zip';$app='خادمي المطيع.exe'
$expectedSpki='ff946d0e8b88d2cdb82ca22adc81d46fddb8d080b42d2b7ab78aa8c1e7c42717'
$publicPem=@'
-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAmak4PhzdQkWgGmviB0qd
BDD4CoKr65alGD6FF7QhG4E864nG/OgTpZBFLK/4S/xco+LDejjLOwg7269BAzIX
Y8GQLEb9N52JipVjqcGE0hRg5RoDpcYT00JvrbSccUrDpvNHZE98KozRXxL1rS6n
SNU2FNXYr0/whZdIaoYS1vg+ZuMsuB8/8Y30VqcAnn6QsxRkKYl60u0/3/Vhyhho
DrN/T1HiS8dpwIW/HCNZLJ4QmSf7kaVqlA8ve5MgWTCqEWe6YO3giVJi/fVw6QtC
yqXZ7lj7roXEnh8YFlFxYLeUnsCdPdhHqjVQWKbL6AXCDzup1fQjzzmi89PlvXSi
1CYpdqSGDWrsDj7H8JBYT5VoIuxTtw6ma0B3WBPL0H2g34ELJAjrrFQkWyvazAFX
ISZj6PpD6gpdm0ZZqmSEsiXVYMgCux/CBJYlJ6LQIN5lILHP3ogjVn29mYQCgnJD
sKt5O+6yl7U8RQz+XuNfbhW0kNOG0URMXFSvG8O3uE1FAgMBAAE=
-----END PUBLIC KEY-----
'@
$versionPattern='^(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})$'
Need ($env:GITHUB_ACTIONS-ceq 'true' -and $env:GITHUB_REPOSITORY-ceq $repo -and $env:GITHUB_REPOSITORY_ID-ceq '1468493536' -and $env:GITHUB_REPOSITORY_OWNER_ID-ceq '277810005' -and $env:GITHUB_ACTOR_ID-ceq '277810005' -and $env:GITHUB_ACTOR-ceq 'loudply0-eng' -and $env:GITHUB_TRIGGERING_ACTOR-ceq 'loudply0-eng' -and $env:GITHUB_EVENT_NAME-ceq 'workflow_dispatch' -and $env:GITHUB_REF-ceq 'refs/heads/main' -and $env:GITHUB_REF_PROTECTED-ceq 'true' -and $env:GITHUB_RUN_ATTEMPT-ceq '1' -and $env:GITHUB_SHA-ceq $env:EXPECTED_REVIEWED_SHA -and $env:GITHUB_WORKFLOW_SHA-ceq $env:EXPECTED_REVIEWED_SHA -and $env:GITHUB_WORKFLOW_REF-ceq "$repo/.github/workflows/khadimi-secure-stable-automation.yml@refs/heads/main") 'REVIEWED_CONTEXT_HOLD'
Need ($env:REQUESTED_SOURCE-cmatch '^[0-9a-f]{40}$' -and $env:REQUESTED_SOURCE-cne ('0'*40) -and $env:EXPECTED_REVIEWED_SHA-cmatch '^[0-9a-f]{40}$') 'SOURCE_IDENTITY_HOLD'
Need ($env:RELEASE_VERSION-cmatch $versionPattern -and $env:MINIMUM_SUPPORTED_VERSION-cmatch $versionPattern -and $env:EXPECTED_CURRENT_VERSION-cmatch $versionPattern) 'VERSION_FORMAT_HOLD'
Need ([Version]$env:RELEASE_VERSION-gt [Version]$env:EXPECTED_CURRENT_VERSION -and [Version]$env:MINIMUM_SUPPORTED_VERSION-le [Version]$env:EXPECTED_CURRENT_VERSION) 'MONOTONIC_VERSION_HOLD'
Need ($env:PUBLISH_RELEASE-in @('true','false')) 'MODE_HOLD'
$sourceSha=$env:REQUESTED_SOURCE;$version=$env:RELEASE_VERSION;$current=$env:EXPECTED_CURRENT_VERSION;$minimum=$env:MINIMUM_SUPPORTED_VERSION
$root=Join-Path ([IO.Path]::GetFullPath($env:RUNNER_TEMP)) ("KhadimiRelease-"+$env:GITHUB_RUN_ID+"-1")
function SafeDir([string]$p){Need ([IO.Path]::GetFullPath($p)-ceq $p) 'PATH_HOLD';for($d=[IO.DirectoryInfo]::new($p);$null-ne $d;$d=$d.Parent){if($d.Exists){Need (($d.Attributes-band [IO.FileAttributes]::ReparsePoint)-eq 0) 'REPARSE_HOLD'}}}
function NewDir([string]$p){SafeDir $p;Need (!(Test-Path -LiteralPath $p)) 'NO_CLOBBER_HOLD';$null=New-Item -ItemType Directory -Path $p;SafeDir $p}
function Output([string]$name,[string]$value){Need ($name-cmatch '^[a-z_]+$' -and $value-cnotmatch '[\r\n]') 'OUTPUT_HOLD';[IO.File]::AppendAllText($env:GITHUB_OUTPUT,"$name=$value"+[Environment]::NewLine,$utf8)}
function WriteNew([string]$p,[byte[]]$b){SafeDir ([IO.Path]::GetDirectoryName($p));$f=[IO.FileStream]::new($p,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,4096,[IO.FileOptions]::WriteThrough);try{$f.Write($b,0,$b.Length);$f.Flush($true)}finally{$f.Dispose()}}
function Get-PublicRsa {
    $p=[Security.Cryptography.RSA]::Create()
    try{$p.ImportFromPem($publicPem);Need ($p.KeySize-eq 3072 -and (HashBytes ($p.ExportSubjectPublicKeyInfo()))-ceq $expectedSpki) 'PUBLIC_TRUST_HOLD';return $p}catch{$p.Dispose();throw}
}
function ReadBinding {
    Need ($env:PACKAGE_SHA-cmatch '^[0-9a-f]{64}$' -and $env:PACKAGE_SIZE-cmatch '^[1-9][0-9]{0,8}$' -and $env:PACKAGE_SOURCE-ceq $sourceSha) 'PACKAGE_BINDING_HOLD'
    $n=[long]$env:PACKAGE_SIZE;Need ($n-gt 0 -and $n-le 512MB) 'PACKAGE_SIZE_HOLD'
    return @{sha=$env:PACKAGE_SHA;size=$n}
}
function Aad($b){
    return ,$utf8.GetBytes((@('KHADIMI-ARTIFACT-GCM-V1',$repo,$env:GITHUB_RUN_ID,'1',$env:EXPECTED_REVIEWED_SHA,$sourceSha,$version,$minimum,$current,$b.sha,$b.size.ToString([Globalization.CultureInfo]::InvariantCulture)) -join "`n")+"`n")
}
function TransportKey {
    Need (![string]::IsNullOrWhiteSpace($env:TRANSPORT_KEY)) 'TRANSPORT_KEY_MISSING'
    $raw=$env:TRANSPORT_KEY.Trim();Remove-Item Env:TRANSPORT_KEY -ErrorAction Stop
    $key=[Convert]::FromBase64String($raw);$raw=$null;Need ($key.Length-eq 32) 'TRANSPORT_KEY_SIZE_HOLD'
    return ,$key
}
function CheckArchive([byte[]]$data){
    $ms=[IO.MemoryStream]::new($data,$false);$zip=[IO.Compression.ZipArchive]::new($ms,[IO.Compression.ZipArchiveMode]::Read,$false)
    try{Need ($zip.Entries.Count-eq 1 -and $zip.Entries[0].FullName-ceq $app -and $zip.Entries[0].Name-ceq $app -and $zip.Entries[0].Length-gt 0 -and $zip.Entries[0].Length-le 900MB) 'ONE_ENTRY_ZIP_HOLD'}finally{$zip.Dispose();$ms.Dispose()}
}
function DecryptPackage([string]$path,$b){
    Need ($env:CIPHER_SHA-cmatch '^[0-9a-f]{64}$' -and (Sha $path)-ceq $env:CIPHER_SHA -and (Get-Item -LiteralPath $path).Length-eq ($b.size+28)) 'CIPHER_BINDING_HOLD'
    [byte[]]$blob=[IO.File]::ReadAllBytes($path);[byte[]]$nonce=$blob[0..11];[byte[]]$tag=$blob[12..27];[byte[]]$cipher=[byte[]]::new([int]$b.size);[Array]::Copy($blob,28,$cipher,0,$cipher.Length)
    [byte[]]$plain=[byte[]]::new($cipher.Length);[byte[]]$key=TransportKey;$g=$null
    try{$g=[Security.Cryptography.AesGcm]::new($key,16);$g.Decrypt($nonce,$cipher,$tag,$plain,(Aad $b));Need ((HashBytes $plain)-ceq $b.sha) 'PLAIN_DIGEST_HOLD';CheckArchive $plain;return ,$plain}
    finally{if($g){$g.Dispose()};[Security.Cryptography.CryptographicOperations]::ZeroMemory($key)}
}
function SigningPayload($m){
    $fields=@('KhadimiUpdateManifestV1','schemaVersion=1',('applicationId='+$m.applicationId),('channel='+$m.channel),('version='+$m.version),('publishedUtc='+$m.publishedUtc),('downloadUrl='+$m.downloadUrl),('fileName='+$m.fileName),('sizeBytes='+([long]$m.sizeBytes).ToString([Globalization.CultureInfo]::InvariantCulture)),('sha256='+$m.sha256),('minimumSupportedVersion='+$m.minimumSupportedVersion))
    foreach($f in $fields){Need ($f-cnotmatch '[\r\n]') 'MANIFEST_NEWLINE_HOLD'}
    return ,$utf8.GetBytes(($fields -join "`n")+"`n")
}
function ReadManifest([string]$manifestPath){
    Need ((Get-Item -LiteralPath $manifestPath).Length-le 65536) 'MANIFEST_SIZE_HOLD'
    $doc=[System.Text.Json.JsonDocument]::Parse([IO.File]::ReadAllText($manifestPath,$utf8))
    try{
        $rootElement=$doc.RootElement
        $names=@('schemaVersion','applicationId','channel','version','publishedUtc','downloadUrl','fileName','sizeBytes','sha256','minimumSupportedVersion','signature')
        Need ($rootElement.ValueKind-eq [System.Text.Json.JsonValueKind]::Object) 'MANIFEST_OBJECT_HOLD'
        $actual=@($rootElement.EnumerateObject()|ForEach-Object Name)
        Need ($actual.Count-eq $names.Count -and @($actual|Sort-Object -Unique -CaseSensitive).Count-eq $names.Count -and @($names|Where-Object {$actual-cnotcontains $_}).Count-eq 0) 'MANIFEST_FIELDS_HOLD'
        $result=[ordered]@{}
        foreach($name in $names){
            $v=$rootElement.GetProperty($name)
            if($name-in @('schemaVersion','sizeBytes')){$result[$name]=$v.GetInt64()}else{$result[$name]=$v.GetString()}
        }
        return $result
    }finally{$doc.Dispose()}
}
function CheckManifest([string]$manifestPath,[string]$expectedVersion,[string]$expectedMinimum,[string]$expectedHash,[long]$expectedSize){
    Need ((Get-Item -LiteralPath $manifestPath).Length-le 65536) 'MANIFEST_SIZE_HOLD'
    $m=ReadManifest $manifestPath
    Need ($m.schemaVersion-eq 1 -and $m.applicationId-ceq 'KhadimiNext' -and $m.channel-ceq 'stable' -and $m.version-ceq $expectedVersion -and $m.minimumSupportedVersion-ceq $expectedMinimum -and $m.fileName-ceq $file -and $m.downloadUrl-ceq "https://github.com/$repo/releases/download/v$expectedVersion/$file" -and $m.sha256-ceq $expectedHash -and [long]$m.sizeBytes-eq $expectedSize -and $m.publishedUtc-cmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$') 'MANIFEST_BINDING_HOLD'
    [byte[]]$sig=[Convert]::FromBase64String($m.signature);Need ($sig.Length-eq 384) 'SIGNATURE_SIZE_HOLD';$rsa=Get-PublicRsa
    try{Need ($rsa.VerifyData((SigningPayload $m),$sig,[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pss)) 'ORIGINAL_SIGNATURE_HOLD'}finally{$rsa.Dispose()}
    return $m
}
function RunDotnet([string[]]$dotArgs,[string]$name){
    $log=Join-Path $root ($name+'.local.log')
    & dotnet @dotArgs *> $log
    $rc=$LASTEXITCODE
    $auditWarnings=[regex]::IsMatch([IO.File]::ReadAllText($log),'\bNU190[0-5]\b')
    if($rc-ne 0 -or $auditWarnings){
        $codes=@([regex]::Matches([IO.File]::ReadAllText($log),'\b(?:CS|MSB|NETSDK|NU|MC)\d{3,5}\b')|ForEach-Object Value|Sort-Object -Unique|Select-Object -First 15)
        if($codes.Count-gt 0){Write-Host ('BUILD_DIAGNOSTIC_CODES: '+($codes-join ','))}
        throw "DOTNET_$($name.ToUpperInvariant())_HOLD"
    }
}
switch($Phase){
 'guard' {
    Output 'source_sha' $sourceSha
    Write-Host 'REVIEWED_EXACT_RELEASE_REQUEST_ACCEPTED_NO_KEY'
 }
 'build' {
    NewDir $root
    $source=Join-Path $env:GITHUB_WORKSPACE 'source';SafeDir $source;Need (Test-Path -LiteralPath (Join-Path $source 'KhadimiNext.csproj') -PathType Leaf) 'SOURCE_PROJECT_HOLD'
    $actual=git -C $source rev-parse HEAD;if($LASTEXITCODE-ne 0){throw 'SOURCE_HEAD_LOOKUP_HOLD'};Need ($actual-ceq $sourceSha) 'SOURCE_SHA_HOLD'
    $config=git -C $source config --local --get-regexp '^(http\..*\.extraheader|core\.sshcommand)$' 2>$null;Need ($LASTEXITCODE-eq 1 -and !$config) 'SOURCE_CREDENTIAL_RESIDUE_HOLD'
    $pins=@{
    'App.xaml.cs' = 'adc96b4deac01cb888c21953413f76093163a0c4'
    'src/Services/UpdateFeedClient.cs' = '886d8998b34745311ef4bf73702e95bde3688ff8'
    'src/Services/UpdateInstallerLauncher.cs' = '25c59d483ee8b3e6ff5940af1cf8b723725d15bb'
    'src/Services/UpdateInstallerRunner.cs' = '10b5726b9b7987ef763840ba2d97f269271f1b8d'
    'src/Services/UpdateManifestVerifier.cs' = '7e58a86a37086da43e5f3b1fb3f8f4f97f1aa402'
    'src/Services/UpdatePackageArchive.cs' = '6d8fc45f607ed00dc43a87187f5ee348bd5aadb0'
    'src/Services/UpdatePackageDownloader.cs' = '164d7de38146404e72e59ef4257a9463884ac2d8'
    'src/Services/UpdatePublisherKey.cs' = 'bf1df926bdb01b71969c2f06199b0ef078c09f7e'
    'src/Services/UpdateService.cs' = '7956d5cad473a572194ff875773c99fbb0d8bb67'
    'src/Resources/UpdatePublisherPublicKey.pem' = '3c37c89342c78c17786b444376fbd54a94ec23ea'
    }
    foreach($p in $pins.Keys){$line=git -C $source ls-tree HEAD -- $p;Need ($LASTEXITCODE-eq 0 -and $line-ceq ('100644 blob '+$pins[$p]+"`t"+$p)) 'ORIGINAL_UPDATER_PIN_CHANGED_TARGETED_QA_REQUIRED'}
    [byte[]]$lock=[Convert]::FromBase64String('ewogICJ2ZXJzaW9uIjogMSwKICAiZGVwZW5kZW5jaWVzIjogewogICAgIm5ldDEwLjAtd2luZG93czcuMCI6IHsKICAgICAgIkNsb3NlZFhNTCI6IHsKICAgICAgICAidHlwZSI6ICJEaXJlY3QiLAogICAgICAgICJyZXF1ZXN0ZWQiOiAiWzAuMTA1LjEsICkiLAogICAgICAgICJyZXNvbHZlZCI6ICIwLjEwNS4xIiwKICAgICAgICAiY29udGVudEhhc2giOiAiWDFydUlQOWgyRkJFSzdqbU8wcGVxM3M2L1pxdDV2ZTVhOWY5a242V1VqZHNVV3ZHYlFscXh1R0x6ODIyeHVGTGxtblNlQWZXRlRHZVgvdFpsbUF0K2c9PSIsCiAgICAgICAgImRlcGVuZGVuY2llcyI6IHsKICAgICAgICAgICJDbG9zZWRYTUwuUGFyc2VyIjogIjIuMC4wIiwKICAgICAgICAgICJEb2N1bWVudEZvcm1hdC5PcGVuWG1sIjogIlszLjEuMSwgNC4wLjApIiwKICAgICAgICAgICJFeGNlbE51bWJlckZvcm1hdCI6ICIxLjEuMCIsCiAgICAgICAgICAiUkJ1c2guU2lnbmVkIjogIjQuMC4wIiwKICAgICAgICAgICJTaXhMYWJvcnMuRm9udHMiOiAiWzEuMC4wLCAzLjAuMCkiCiAgICAgICAgfQogICAgICB9LAogICAgICAiTWljcm9zb2Z0Lk5FVC5JTExpbmsuVGFza3MiOiB7CiAgICAgICAgInR5cGUiOiAiRGlyZWN0IiwKICAgICAgICAicmVxdWVzdGVkIjogIlsxMC4wLjE2LCApIiwKICAgICAgICAicmVzb2x2ZWQiOiAiMTAuMC4xNiIsCiAgICAgICAgImNvbnRlbnRIYXNoIjogIlE5SXB0NmIvY0wyS2Y2Ynh1NDMyeGpVVWNjdnpCY3NVcS80S2k4YStaY0R2czJWejRVNGptVnp0L2lPS2ZGb29FWG1pTFM0TlFQZ3AvR21Pbnk4eS9RPT0iCiAgICAgIH0sCiAgICAgICJOQXVkaW8iOiB7CiAgICAgICAgInR5cGUiOiAiRGlyZWN0IiwKICAgICAgICAicmVxdWVzdGVkIjogIlsyLjIuMSwgKSIsCiAgICAgICAgInJlc29sdmVkIjogIjIuMi4xIiwKICAgICAgICAiY29udGVudEhhc2giOiAiYzBEendpeXlrbE0wVFAzOVk3Uk9id08zUWtXZWNnTTZINjBpa2lFbnNWL2FFQUpQYmo1TUZDTGFEOEJTZkt1WmUwSEd1aDlHUkdXV2xKbVN4RGM5TUE9PSIsCiAgICAgICAgImRlcGVuZGVuY2llcyI6IHsKICAgICAgICAgICJOQXVkaW8uQXNpbyI6ICIyLjIuMSIsCiAgICAgICAgICAiTkF1ZGlvLkNvcmUiOiAiMi4yLjEiLAogICAgICAgICAgIk5BdWRpby5NaWRpIjogIjIuMi4xIiwKICAgICAgICAgICJOQXVkaW8uV2FzYXBpIjogIjIuMi4xIiwKICAgICAgICAgICJOQXVkaW8uV2luRm9ybXMiOiAiMi4yLjEiLAogICAgICAgICAgIk5BdWRpby5XaW5NTSI6ICIyLjIuMSIKICAgICAgICB9CiAgICAgIH0sCiAgICAgICJQZGZQaWciOiB7CiAgICAgICAgInR5cGUiOiAiRGlyZWN0IiwKICAgICAgICAicmVxdWVzdGVkIjogIlswLjEuMTYsICkiLAogICAgICAgICJyZXNvbHZlZCI6ICIwLjEuMTYiLAogICAgICAgICJjb250ZW50SGFzaCI6ICJxUWNic05NWVZZK0s1RUxwdGF4MlM4dGhOTWswK3JTUXEzSC9LZFlqM0xMY2tvOHlUQ3o4eTVLSXZzS3hJeUF1VE4wWllObmZzWmtNKzBFdnhUd0hWQT09IgogICAgICB9LAogICAgICAiU3lzdGVtLlNwZWVjaCI6IHsKICAgICAgICAidHlwZSI6ICJEaXJlY3QiLAogICAgICAgICJyZXF1ZXN0ZWQiOiAiWzEwLjAuMTQsICkiLAogICAgICAgICJyZXNvbHZlZCI6ICIxMC4wLjE0IiwKICAgICAgICAiY29udGVudEhhc2giOiAiMjVocEl1Rmp1UmZHRXdMa3l2WnRGZ01ZR2FYSWd5U3QxVlpQdko1S05pSUtvVEtQeU1VL0FacUVxOTEydm5CV2x5b2tmZmE2ODlPNmhkdWg4cFU3b1E9PSIKICAgICAgfSwKICAgICAgIkNsb3NlZFhNTC5QYXJzZXIiOiB7CiAgICAgICAgInR5cGUiOiAiVHJhbnNpdGl2ZSIsCiAgICAgICAgInJlc29sdmVkIjogIjIuMC4wIiwKICAgICAgICAiY29udGVudEhhc2giOiAibmdUcWpZcmVEWU55dEcxVzVkM2V3SHN3MHVrbW1yZ1Y3RUtuUzQvNDByWG9ZWkd0MDdqckJ2bytOK0d4VDQ5cmNhZ2VVTVVpcHJWMGpZVDRud1ZCSFE9PSIKICAgICAgfSwKICAgICAgIkRvY3VtZW50Rm9ybWF0Lk9wZW5YbWwiOiB7CiAgICAgICAgInR5cGUiOiAiVHJhbnNpdGl2ZSIsCiAgICAgICAgInJlc29sdmVkIjogIjMuMS4xIiwKICAgICAgICAiY29udGVudEhhc2giOiAiMno5UUJ6ZVRMTk5LV005U2FPU0RNZWdmUWsvN2hEdUVsT3NtRjc3cEtaTWtGUlAvR0hBL1cvNHlPQVFEOWtuMTVOL0ZzRnhIbjNRVllrYXR1WmdoaUE9PSIsCiAgICAgICAgImRlcGVuZGVuY2llcyI6IHsKICAgICAgICAgICJEb2N1bWVudEZvcm1hdC5PcGVuWG1sLkZyYW1ld29yayI6ICIzLjEuMSIKICAgICAgICB9CiAgICAgIH0sCiAgICAgICJEb2N1bWVudEZvcm1hdC5PcGVuWG1sLkZyYW1ld29yayI6IHsKICAgICAgICAidHlwZSI6ICJUcmFuc2l0aXZlIiwKICAgICAgICAicmVzb2x2ZWQiOiAiMy4xLjEiLAogICAgICAgICJjb250ZW50SGFzaCI6ICI2QVBFcC9FbFpWNThTLzR2OG1mNEtlM09ORURPUnM2NE1xZEQ2NFo3d1dwY0hBTkI5b292UXNHSXd0cWpuS2lodWxPajdUMGE2SXhISUhPZk1xS09uZz09IgogICAgICB9LAogICAgICAiRXhjZWxOdW1iZXJGb3JtYXQiOiB7CiAgICAgICAgInR5cGUiOiAiVHJhbnNpdGl2ZSIsCiAgICAgICAgInJlc29sdmVkIjogIjEuMS4wIiwKICAgICAgICAiY29udGVudEhhc2giOiAiUjNCVkhQczlPK1JrRXhiWllUR1QwKzlITGJpOFpyTmlqMVl6aXl3NnpuZDNKN1AzdW9JUjA3dXdUTEdPb2d0ejFwNiswc25hNjZlQm9YdTd0QmlWUUE9PSIKICAgICAgfSwKICAgICAgIk5BdWRpby5Bc2lvIjogewogICAgICAgICJ0eXBlIjogIlRyYW5zaXRpdmUiLAogICAgICAgICJyZXNvbHZlZCI6ICIyLjIuMSIsCiAgICAgICAgImNvbnRlbnRIYXNoIjogImhRZ2x5T1Q1aVQzWHVHcEJQOFpHMCthb3F3UmZpZEhqVE5laHBvV3dYMGc2S0pFZ3RIMlZhcU0ybnVKMm1oZUtaYS9JQnFCNFlRVFpWdnJJYXB6Zk9BPT0iLAogICAgICAgICJkZXBlbmRlbmNpZXMiOiB7CiAgICAgICAgICAiTkF1ZGlvLkNvcmUiOiAiMi4yLjEiCiAgICAgICAgfQogICAgICB9LAogICAgICAiTkF1ZGlvLkNvcmUiOiB7CiAgICAgICAgInR5cGUiOiAiVHJhbnNpdGl2ZSIsCiAgICAgICAgInJlc29sdmVkIjogIjIuMi4xIiwKICAgICAgICAiY29udGVudEhhc2giOiAiR2drZFA2Sy83RnFYRm83dUh2b3FHWlRKdlc0ejhnMklmZmhPTzRKSGFMektDZERPVUV6Vkt0dmVvWmtDdVVYOGVWMkhBSU5xaTdWRnFsRm5kcm56L2c9PSIKICAgICAgfSwKICAgICAgIk5BdWRpby5NaWRpIjogewogICAgICAgICJ0eXBlIjogIlRyYW5zaXRpdmUiLAogICAgICAgICJyZXNvbHZlZCI6ICIyLjIuMSIsCiAgICAgICAgImNvbnRlbnRIYXNoIjogIjZyMjN5bEdvNWFlUDAyV0ZYc1BxdXowVDBoRkpXeWgrN3QrK3R6MTl0YzNLcjM4TkhtK1o5aitGaUF2K3hrSDh0WnFYSnF1czlROHA2dTdiaWRJZ2J3PT0iLAogICAgICAgICJkZXBlbmRlbmNpZXMiOiB7CiAgICAgICAgICAiTkF1ZGlvLkNvcmUiOiAiMi4yLjEiCiAgICAgICAgfQogICAgICB9LAogICAgICAiTkF1ZGlvLldhc2FwaSI6IHsKICAgICAgICAidHlwZSI6ICJUcmFuc2l0aXZlIiwKICAgICAgICAicmVzb2x2ZWQiOiAiMi4yLjEiLAogICAgICAgICJjb250ZW50SGFzaCI6ICJsRmZYb3FhY1paZTBXcU5DaEpnR1lJK1hWL24vNjFMelBIVDNDMUNKcDRraG94ZW8yc3ppeVg1d3pOWVdlQ01OYnNXeEZ2VDNiM2lYZVkxVVlqQmhadz09IiwKICAgICAgICAiZGVwZW5kZW5jaWVzIjogewogICAgICAgICAgIk5BdWRpby5Db3JlIjogIjIuMi4xIgogICAgICAgIH0KICAgICAgfSwKICAgICAgIk5BdWRpby5XaW5Gb3JtcyI6IHsKICAgICAgICAidHlwZSI6ICJUcmFuc2l0aXZlIiwKICAgICAgICAicmVzb2x2ZWQiOiAiMi4yLjEiLAogICAgICAgICJjb250ZW50SGFzaCI6ICJEbERrZXdZMW15WTBBKzNOcllSSkQrTVpoWlYweXkxbU5GNmRja0IyN0lROVhDcy9NeTVJcDhCWmNvU0hPc2FQU2UyR0Fqdm9hRG5rNk45dzh4VHY3dz09IiwKICAgICAgICAiZGVwZW5kZW5jaWVzIjogewogICAgICAgICAgIk5BdWRpby5XaW5NTSI6ICIyLjIuMSIKICAgICAgICB9CiAgICAgIH0sCiAgICAgICJOQXVkaW8uV2luTU0iOiB7CiAgICAgICAgInR5cGUiOiAiVHJhbnNpdGl2ZSIsCiAgICAgICAgInJlc29sdmVkIjogIjIuMi4xIiwKICAgICAgICAiY29udGVudEhhc2giOiAieEZIUkZ3SDR4NmFxM0l4UmJld3ZPMzN1Z0pSdlpGRU9mTzYyaTd1UUpSVU5XMmNudTZCZUJUSFVTMEpENUtCdWNaYkhaYVlxeFFHOGR3WjQ3ZXpRdVE9PSIsCiAgICAgICAgImRlcGVuZGVuY2llcyI6IHsKICAgICAgICAgICJOQXVkaW8uQ29yZSI6ICIyLjIuMSIKICAgICAgICB9CiAgICAgIH0sCiAgICAgICJSQnVzaC5TaWduZWQiOiB7CiAgICAgICAgInR5cGUiOiAiVHJhbnNpdGl2ZSIsCiAgICAgICAgInJlc29sdmVkIjogIjQuMC4wIiwKICAgICAgICAiY29udGVudEhhc2giOiAiYVA1S1F4TDVSbkZOR1cxZjBldVlWQmZDYXRrTHc1aUV6TVJKY1hLcThMV1dQNENwMytxb1NxMXREREwydnZKMnJNMHljaG1WTWEyVmFFS0xTNnVYNHc9PSIKICAgICAgfSwKICAgICAgIlNpeExhYm9ycy5Gb250cyI6IHsKICAgICAgICAidHlwZSI6ICJUcmFuc2l0aXZlIiwKICAgICAgICAicmVzb2x2ZWQiOiAiMS4wLjAiLAogICAgICAgICJjb250ZW50SGFzaCI6ICJMRlFzQ1psVjB4bFV5WEFPTVVvNWtrU2wrOHpBUVhYYmJkd1djaHRrMEI0bzd6b3RaaFFzUU9jSlVFTEdIZGZQZm0veERBc3o2aE9OQXVWMjViSmFBZz09IgogICAgICB9CiAgICB9LAogICAgIm5ldDEwLjAtd2luZG93czcuMC93aW4teDY0IjogewogICAgICAiU3lzdGVtLlNwZWVjaCI6IHsKICAgICAgICAidHlwZSI6ICJEaXJlY3QiLAogICAgICAgICJyZXF1ZXN0ZWQiOiAiWzEwLjAuMTQsICkiLAogICAgICAgICJyZXNvbHZlZCI6ICIxMC4wLjE0IiwKICAgICAgICAiY29udGVudEhhc2giOiAiMjVocEl1Rmp1UmZHRXdMa3l2WnRGZ01ZR2FYSWd5U3QxVlpQdko1S05pSUtvVEtQeU1VL0FacUVxOTEydm5CV2x5b2tmZmE2ODlPNmhkdWg4cFU3b1E9PSIKICAgICAgfQogICAgfQogIH0KfQ==')
    Need ((HashBytes $lock)-ceq '7788cb3f929fdb9630361abe5014ba5d205e6f46707b43645b3c78242084f74c') 'LOCK_PIN_HOLD'
    $lockFile=Join-Path $source 'packages.lock.json';if(Test-Path -LiteralPath $lockFile){Need ((Sha $lockFile)-ceq (HashBytes $lock)) 'LOCK_CHANGE_REVIEW_HOLD'}else{WriteNew $lockFile $lock}
    $cfg=Join-Path $root 'NuGet.Config';WriteNew $cfg ($utf8.GetBytes('<configuration><packageSources><clear/><add key="nuget.org" value="https://api.nuget.org/v3/index.json" protocolVersion="3"/></packageSources><fallbackPackageFolders><clear/></fallbackPackageFolders><packageSourceMapping><clear/><packageSource key="nuget.org"><package pattern="*"/></packageSource></packageSourceMapping></configuration>'))
    $packages=Join-Path $root 'packages';NewDir $packages;$env:NUGET_PACKAGES=$packages
    $out=Join-Path $root 'publish';NewDir $out
    Push-Location $source
    try{
        $sdk=dotnet --version;Need ($LASTEXITCODE-eq 0 -and $sdk-ceq '10.0.405') 'SDK_PIN_HOLD'
        RunDotnet @('restore','KhadimiNext.csproj','--configfile',$cfg,'--locked-mode','-r','win-x64','-p:SelfContained=true','-p:PublishSingleFile=true','-p:RestoreAdditionalProjectSources=','-p:RestoreFallbackFolders=','-p:NuGetAudit=true','-p:NuGetAuditMode=all') 'restore'
        RunDotnet @('publish','KhadimiNext.csproj','--no-restore','--configuration','Release','--runtime','win-x64','--self-contained','true','--output',$out,'-p:PublishSingleFile=true','-p:ContinuousIntegrationBuild=true',"-p:Version=$version") 'publish'
    }finally{Pop-Location}
    $files=@(Get-ChildItem -LiteralPath $out -Force);Need ($files.Count-eq 1 -and !$files[0].PSIsContainer -and $files[0].Name-ceq $app -and ($files[0].Attributes-band [IO.FileAttributes]::ReparsePoint)-eq 0 -and [Diagnostics.FileVersionInfo]::GetVersionInfo($files[0].FullName).FileVersion-ceq "$version.0") 'FULL_PRODUCT_ONE_EXE_VERSION_HOLD'
    $zipPath=Join-Path $root $file;Need (!(Test-Path -LiteralPath $zipPath)) 'ZIP_NO_CLOBBER_HOLD'
    $stream=[IO.FileStream]::new($zipPath,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{$archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create,$true);try{$null=[IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$files[0].FullName,$app,[IO.Compression.CompressionLevel]::Optimal)}finally{$archive.Dispose()};$stream.Flush($true)}finally{$stream.Dispose()}
    $size=(Get-Item -LiteralPath $zipPath).Length;Need ($size-gt 0 -and $size-le 512MB) 'PACKAGE_SIZE_HOLD'
    CheckArchive ([IO.File]::ReadAllBytes($zipPath));Output 'sha' (Sha $zipPath);Output 'size' $size.ToString([Globalization.CultureInfo]::InvariantCulture);Output 'source' $sourceSha
    Write-Host 'EXACT_SOURCE_ORIGINAL_UPDATER_FULL_ONE_EXE_BUILD_PASS_NO_SIGN'
 }
 'encrypt' {
    $b=ReadBinding;$zip=Join-Path $root $file;Need ((Sha $zip)-ceq $b.sha -and (Get-Item -LiteralPath $zip).Length-eq $b.size) 'BUILD_PACKAGE_CHANGED'
    [byte[]]$plain=[IO.File]::ReadAllBytes($zip);CheckArchive $plain
    [byte[]]$key=TransportKey;[byte[]]$nonce=[byte[]]::new(12);[Security.Cryptography.RandomNumberGenerator]::Fill($nonce);[byte[]]$tag=[byte[]]::new(16);[byte[]]$cipher=[byte[]]::new($plain.Length);$g=$null
    try{$g=[Security.Cryptography.AesGcm]::new($key,16);$g.Encrypt($nonce,$plain,$cipher,$tag,(Aad $b));$path=Join-Path $root 'package.enc';$f=[IO.FileStream]::new($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,4096,[IO.FileOptions]::WriteThrough);try{$f.Write($nonce,0,12);$f.Write($tag,0,16);$f.Write($cipher,0,$cipher.Length);$f.Flush($true)}finally{$f.Dispose()};Output 'cipher_sha' (Sha $path)}
    finally{if($g){$g.Dispose()};[Security.Cryptography.CryptographicOperations]::ZeroMemory($key);[Security.Cryptography.CryptographicOperations]::ZeroMemory($plain)}
    Write-Host 'ENCRYPTED_ARTIFACT_ONLY_NO_UNSIGNED_UPLOAD'
 }
 'verify' {
    $b=ReadBinding;$plain=DecryptPackage (Join-Path $root 'package.enc') $b
    try{Output 'verified_sha' $b.sha;Output 'verified_size' $b.size.ToString([Globalization.CultureInfo]::InvariantCulture);Output 'verified_source' $sourceSha;Output 'verified_cipher' $env:CIPHER_SHA}finally{[Security.Cryptography.CryptographicOperations]::ZeroMemory($plain)}
    Write-Host 'INDEPENDENT_TRANSPORT_AND_ONE_ENTRY_DIGEST_VERIFIED_NO_SIGN'
 }
 'sign' {
    Need ($env:PUBLISH_RELEASE-ceq 'true') 'SIGN_NOT_AUTHORIZED_BY_INPUT'
    $b=ReadBinding;Need ($env:VERIFIED_CIPHER-cmatch '^[0-9a-f]{64}$') 'VERIFIER_OUTPUT_HOLD'
    Need (![string]::IsNullOrWhiteSpace($env:ORIGINAL_SIGNING_PEM)) 'ORIGINAL_ENV_KEY_MISSING'
    $sk=$env:ORIGINAL_SIGNING_PEM;Remove-Item Env:ORIGINAL_SIGNING_PEM -ErrorAction Stop
    NewDir $root
    $m=[ordered]@{schemaVersion=1;applicationId='KhadimiNext';channel='stable';version=$version;publishedUtc=[DateTimeOffset]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture);downloadUrl="https://github.com/$repo/releases/download/v$version/$file";fileName=$file;sizeBytes=$b.size;sha256=$b.sha;minimumSupportedVersion=$minimum;signature=''}
    $rsa=[Security.Cryptography.RSA]::Create()
    try{
        $rsa.ImportFromPem($sk);$sk=$null
        Need ($rsa.KeySize-eq 3072 -and (HashBytes ($rsa.ExportSubjectPublicKeyInfo()))-ceq $expectedSpki) 'ORIGINAL_SIGNER_IDENTITY_HOLD'
        $m.signature=[Convert]::ToBase64String($rsa.SignData((SigningPayload $m),[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pss))
    }finally{$sk=$null;$rsa.Dispose()}
    $manifest=Join-Path $root 'latest.json';WriteNew $manifest ($utf8.GetBytes(($m|ConvertTo-Json -Compress)+"`n"))
    $null=CheckManifest $manifest $version $minimum $b.sha $b.size
    WriteNew (Join-Path $root 'SHA256SUMS.txt') ([Text.Encoding]::ASCII.GetBytes($b.sha+'  '+$file+"`n"))
    Output 'manifest_sha' (Sha $manifest)
    Write-Host 'ORIGINAL_SIGNED_CANONICAL_METADATA_VERIFIED_NO_PUBLISH'
 }
 'publish' {
    Need ($env:PUBLISH_RELEASE-ceq 'true') 'PUBLISH_NOT_AUTHORIZED_BY_INPUT'
    $b=ReadBinding;Need ($env:MANIFEST_SHA-cmatch '^[0-9a-f]{64}$') 'SIGNER_OUTPUT_HOLD'
    $manifest=Join-Path $root 'latest.json';$sums=Join-Path $root 'SHA256SUMS.txt';Need ((Sha $manifest)-ceq $env:MANIFEST_SHA -and [IO.File]::ReadAllText($sums)-ceq ($b.sha+'  '+$file+"`n")) 'SIGNED_ASSET_BINDING_HOLD'
    $null=CheckManifest $manifest $version $minimum $b.sha $b.size
    $plain=DecryptPackage (Join-Path $root 'package.enc') $b
    $zip=Join-Path $root $file;try{WriteNew $zip $plain}finally{[Security.Cryptography.CryptographicOperations]::ZeroMemory($plain)}
    Need ((Sha $zip)-ceq $b.sha) 'PUBLISH_PACKAGE_READBACK_HOLD'
    $before=gh api "repos/$repo/releases/latest"|ConvertFrom-Json;Need ($LASTEXITCODE-eq 0 -and $before.tag_name-ceq "v$current" -and !$before.draft -and !$before.prerelease) 'CURRENT_STABLE_CHANGED_HOLD'
    $oldId=$before.id;Need (@($before.assets|Where-Object name -ceq 'latest.json').Count-eq 1 -and @($before.assets|Where-Object name -ceq $file).Count-eq 1) 'CURRENT_ASSET_HOLD'
    $previousDir=Join-Path $root 'current';NewDir $previousDir
    gh release download "v$current" -R $repo --pattern latest.json --dir $previousDir *> $null;Need ($LASTEXITCODE-eq 0) 'CURRENT_MANIFEST_DOWNLOAD_HOLD'
    $oldMeta=@($before.assets|Where-Object name -ceq 'latest.json')[0];$oldZip=@($before.assets|Where-Object name -ceq $file)[0];$oldJson=Join-Path $previousDir 'latest.json'
    Need ($oldMeta.digest-ceq ('sha256:'+(Sha $oldJson)) -and $oldZip.digest-cmatch '^sha256:[0-9a-f]{64}$') 'CURRENT_ASSET_DIGEST_HOLD'
    $oldManifest=ReadManifest $oldJson
    $null=CheckManifest $oldJson $current $oldManifest.minimumSupportedVersion $oldZip.digest.Substring(7) ([long]$oldZip.size)
    # Drafts may not resolve by tag before promotion; discover through the authenticated list.
    function FindExactRelease([string]$tagName){
        $pages=gh api --paginate --slurp "repos/$repo/releases?per_page=100"|ConvertFrom-Json -NoEnumerate
        Need ($LASTEXITCODE-eq 0) 'RELEASE_LIST_HOLD'
        $matches=@(foreach($page in $pages){foreach($r in $page){if($r.tag_name-ceq $tagName){$r}}})
        Need ($matches.Count-le 1) 'RELEASE_TAG_AMBIGUITY_HOLD'
        return ,$matches
    }
    $tag="v$version"
    Need ((FindExactRelease $tag).Count-eq 0) 'EXISTING_RELEASE_OR_DRAFT_HOLD'
    foreach($endpoint in @("repos/$repo/releases/tags/$tag","repos/$repo/git/ref/tags/$tag")){
        $result=gh api -i $endpoint 2>&1|Out-String;Need ($LASTEXITCODE-ne 0 -and $result-match '(?m)HTTP/[0-9.]+ 404') 'EXISTING_TAG_OR_UNKNOWN_HOLD'
    }
    gh release create $tag $zip $sums $manifest -R $repo --draft --target $env:EXPECTED_REVIEWED_SHA --title "Khadimi Al-Muti $tag" --notes "Signed stable update; original RSA-PSS manifest." *> $null
    Need ($LASTEXITCODE-eq 0) 'DRAFT_OUTCOME_HOLD_DO_NOT_RETRY'
    $expected=@{$file=@{sha=$b.sha;size=$b.size};'SHA256SUMS.txt'=@{sha=(Sha $sums);size=(Get-Item -LiteralPath $sums).Length};'latest.json'=@{sha=(Sha $manifest);size=(Get-Item -LiteralPath $manifest).Length}}
    $draft=$null;$draftId=$null;$complete=$false
    for($i=0;$i-lt 6;$i++){
        $found=FindExactRelease $tag
        if($found.Count-eq 0){Start-Sleep -Seconds 3;continue}
        if($null-eq $draftId){$draftId=$found[0].id}else{Need ($draftId-eq $found[0].id) 'DRAFT_ID_CHANGED_HOLD'}
        Need ($draftId-gt 0) 'DRAFT_ID_HOLD'
        $draft=gh api "repos/$repo/releases/$draftId"|ConvertFrom-Json
        Need ($LASTEXITCODE-eq 0 -and $draft.id-eq $draftId -and $draft.draft -and !$draft.prerelease -and $draft.tag_name-ceq $tag -and $draft.target_commitish-ceq $env:EXPECTED_REVIEWED_SHA) 'DRAFT_IDENTITY_HOLD'
        Need (@($draft.assets).Count-le 3) 'UNEXPECTED_DRAFT_ASSET_HOLD'
        $complete=(@($draft.assets).Count-eq 3 -and @($draft.assets.name|Sort-Object -Unique -CaseSensitive).Count-eq 3)
        foreach($a in @($draft.assets)){if(!$expected.ContainsKey($a.name) -or $a.size-ne $expected[$a.name].size -or $a.digest-cne ('sha256:'+$expected[$a.name].sha)){$complete=$false}}
        if($complete){break};Start-Sleep -Seconds 3
    }
    Need ($complete -and $null-ne $draftId) 'DRAFT_ASSET_DIGEST_HOLD'
    $again=gh api "repos/$repo/releases/latest"|ConvertFrom-Json;Need ($LASTEXITCODE-eq 0 -and $again.id-eq $oldId -and $again.tag_name-ceq "v$current") 'CURRENT_STABLE_CHANGED_BEFORE_PROMOTION'
    $promotion=@{draft=$false;make_latest='true'}|ConvertTo-Json -Compress|gh api --method PATCH "repos/$repo/releases/$draftId" --input -|ConvertFrom-Json
    Need ($LASTEXITCODE-eq 0 -and $promotion.id-eq $draftId -and !$promotion.draft -and !$promotion.prerelease -and $promotion.tag_name-ceq $tag) 'PROMOTION_OUTCOME_HOLD_DO_NOT_RETRY'
    $latest=gh api "repos/$repo/releases/latest"|ConvertFrom-Json;Need ($LASTEXITCODE-eq 0 -and $latest.id-eq $draftId -and $latest.tag_name-ceq $tag -and !$latest.draft -and !$latest.prerelease -and @($latest.assets).Count-eq 3 -and @($latest.assets.name|Sort-Object -Unique -CaseSensitive).Count-eq 3) 'LATEST_RELEASE_READBACK_HOLD'
    foreach($a in @($latest.assets)){Need ($expected.ContainsKey($a.name) -and $a.size-eq $expected[$a.name].size -and $a.digest-ceq ('sha256:'+$expected[$a.name].sha)) 'LATEST_ASSET_READBACK_HOLD'}
    Write-Host "OFFICIAL_STABLE_PROMOTED_VERIFIED $tag"
 }
}

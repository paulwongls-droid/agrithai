<#
.SYNOPSIS
    Generates an Android upload keystore for AgriThai and writes android/key.properties.

.DESCRIPTION
    Run this once per developer machine. The keystore is written outside the repo
    by default (~/upload-keystore.jks) so it can never be accidentally committed.
    Passwords are read interactively (Read-Host -AsSecureString) so they never
    appear in shell history or in any tracked file.

    After this script succeeds, `flutter build appbundle --release` will produce
    a Play-Store-ready signed AAB at build/app/outputs/bundle/release/app-release.aab.

    KEEP THE GENERATED .jks FILE AND PASSWORDS SAFE.
    If you lose them you will not be able to publish updates to your app on
    Google Play (with Play App Signing you can request an upload key reset, but
    do not rely on it).

.PARAMETER KeystorePath
    Where to write the .jks file. Defaults to "$HOME/upload-keystore.jks".

.PARAMETER Alias
    Key alias inside the keystore. Defaults to "upload".

.PARAMETER ValidityDays
    Certificate validity. Defaults to 10000 days (~27 years), per Flutter docs
    and Play Store recommendation of >=25 years.

.EXAMPLE
    pwsh -File tool/generate_upload_keystore.ps1
#>

[CmdletBinding()]
param(
    [string]$KeystorePath = (Join-Path $HOME "upload-keystore.jks"),
    [string]$Alias = "upload",
    [int]$ValidityDays = 10000
)

$ErrorActionPreference = "Stop"

function Resolve-Keytool {
    $candidates = @(
        "keytool",
        "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe",
        "C:\Program Files\Android\Android Studio\jre\bin\keytool.exe"
    )
    if ($env:JAVA_HOME) {
        $candidates += (Join-Path $env:JAVA_HOME "bin\keytool.exe")
    }
    foreach ($c in $candidates) {
        $resolved = Get-Command $c -ErrorAction SilentlyContinue
        if ($resolved) { return $resolved.Source }
    }
    throw "keytool not found. Install a JDK or open Android Studio at least once, then re-run."
}

$keytool = Resolve-Keytool
Write-Host "Using keytool: $keytool"

if (Test-Path $KeystorePath) {
    throw "Keystore already exists at $KeystorePath. Refusing to overwrite. Delete it manually if you really want to regenerate."
}

$keyPropsPath = Join-Path $PSScriptRoot "..\android\key.properties"
$keyPropsPath = [System.IO.Path]::GetFullPath($keyPropsPath)
if (Test-Path $keyPropsPath) {
    throw "android/key.properties already exists at $keyPropsPath. Refusing to overwrite."
}

Write-Host ""
Write-Host "You will be prompted for:"
Write-Host "  1) A keystore password (>= 6 chars; save it in a password manager)."
Write-Host "  2) The same password again to confirm."
Write-Host "  3) Distinguished Name fields (organization info on the certificate)."
Write-Host ""
Write-Host "The same password is used for both the keystore and the key entry."
Write-Host ""

$pwd1 = Read-Host -AsSecureString -Prompt "New keystore password"
$pwd2 = Read-Host -AsSecureString -Prompt "Confirm password"

$bstr1 = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($pwd1)
$bstr2 = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($pwd2)
try {
    $plain1 = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr1)
    $plain2 = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr2)
    if ($plain1 -ne $plain2) { throw "Passwords do not match." }
    if ($plain1.Length -lt 6) { throw "Password must be at least 6 characters." }

    $cn = Read-Host "Common Name (e.g. AgriThai)"
    if ([string]::IsNullOrWhiteSpace($cn)) { $cn = "AgriThai" }
    $ou = Read-Host "Organizational Unit (e.g. Mobile, blank ok)"
    $org = Read-Host "Organization (e.g. AgriThai)"
    if ([string]::IsNullOrWhiteSpace($org)) { $org = $cn }
    $city = Read-Host "City/Locality (e.g. Bangkok)"
    $state = Read-Host "State/Province (e.g. Bangkok)"
    $country = Read-Host "Country code, 2 letters (e.g. TH)"
    if ([string]::IsNullOrWhiteSpace($country)) { $country = "TH" }

    $dnParts = @("CN=$cn")
    if (-not [string]::IsNullOrWhiteSpace($ou))    { $dnParts += "OU=$ou" }
    if (-not [string]::IsNullOrWhiteSpace($org))   { $dnParts += "O=$org" }
    if (-not [string]::IsNullOrWhiteSpace($city))  { $dnParts += "L=$city" }
    if (-not [string]::IsNullOrWhiteSpace($state)) { $dnParts += "ST=$state" }
    if (-not [string]::IsNullOrWhiteSpace($country)) { $dnParts += "C=$country" }
    $dname = $dnParts -join ", "

    Write-Host ""
    Write-Host "Generating keystore at $KeystorePath ..."

    & $keytool -genkeypair `
        -v `
        -keystore $KeystorePath `
        -storetype JKS `
        -keyalg RSA `
        -keysize 2048 `
        -validity $ValidityDays `
        -alias $Alias `
        -storepass $plain1 `
        -keypass $plain1 `
        -dname $dname

    if ($LASTEXITCODE -ne 0) { throw "keytool failed with exit code $LASTEXITCODE." }

    # Forward slashes work in Java Properties files on Windows and avoid escaping issues.
    $storeFileForGradle = $KeystorePath -replace '\\', '/'

    $keyPropsContents = @"
storePassword=$plain1
keyPassword=$plain1
keyAlias=$Alias
storeFile=$storeFileForGradle
"@

    Set-Content -Path $keyPropsPath -Value $keyPropsContents -Encoding ASCII -NoNewline
    Write-Host ""
    Write-Host "Wrote $keyPropsPath (gitignored)."
} finally {
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr1)
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr2)
}

Write-Host ""
Write-Host "Done."
Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. Back up the keystore file ($KeystorePath) and the password somewhere safe."
Write-Host "     Losing them means you cannot publish updates."
Write-Host "  2. Run: flutter build appbundle --release"
Write-Host "  3. Verify signing: keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab"
Write-Host "  4. Note the SHA-256 from step 3 - you will need it later for App Links assetlinks.json."

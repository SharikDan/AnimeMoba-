# ============================================================
# STAGE 1: Check all dependencies
# ============================================================
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host ""
Write-Host "===========================================================" -ForegroundColor Magenta
Write-Host "STAGE 1: Checking dependencies for AnimeMoba" -ForegroundColor Magenta
Write-Host "===========================================================" -ForegroundColor Magenta
Write-Host ""

$allGood = $true

# 1. Git
Write-Host "[1/8] Checking Git..." -ForegroundColor Cyan
if (Get-Command git -ErrorAction SilentlyContinue) {
    $gitVersion = git --version
    Write-Host "  OK: $gitVersion" -ForegroundColor Green
} else {
    Write-Host "  FAIL: Git NOT FOUND!" -ForegroundColor Red
    Write-Host "  Install: https://git-scm.com/download/win" -ForegroundColor Yellow
    $allGood = $false
}

# 2. Flutter
Write-Host ""
Write-Host "[2/8] Checking Flutter..." -ForegroundColor Cyan
if (Get-Command flutter -ErrorAction SilentlyContinue) {
    $flutterVersion = flutter --version | Select-String "Flutter" | Select-Object -First 1
    Write-Host "  OK: $flutterVersion" -ForegroundColor Green
    
    if ($flutterVersion -match "3.7.12") {
        Write-Host "  PERFECT: Version for Windows 7!" -ForegroundColor Green
    } else {
        Write-Host "  WARNING: For Windows 7 recommend Flutter 3.7.12" -ForegroundColor Yellow
        Write-Host "  Switch: flutter version 3.7.12" -ForegroundColor Yellow
    }
} else {
    Write-Host "  FAIL: Flutter NOT FOUND!" -ForegroundColor Red
    Write-Host "  Install: https://docs.flutter.dev/get-started/install/windows" -ForegroundColor Yellow
    $allGood = $false
}

# 3. CMake
Write-Host ""
Write-Host "[3/8] Checking CMake..." -ForegroundColor Cyan
if (Get-Command cmake -ErrorAction SilentlyContinue) {
    $cmakeVersion = cmake --version | Select-String "version" | Select-Object -First 1
    Write-Host "  OK: $cmakeVersion" -ForegroundColor Green
} else {
    Write-Host "  FAIL: CMake NOT FOUND!" -ForegroundColor Red
    Write-Host "  Install: https://cmake.org/download/" -ForegroundColor Yellow
    $allGood = $false
}

# 4. Visual Studio
Write-Host ""
Write-Host "[4/8] Checking Visual Studio..." -ForegroundColor Cyan
$vsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vsWhere) {
    $vsVersion = & $vsWhere -latest -property displayName
    Write-Host "  OK: $vsVersion" -ForegroundColor Green
    
    $cppWorkload = & $vsWhere -latest -requires Microsoft.VisualStudio.Workload.NativeDesktop
    if ($cppWorkload) {
        Write-Host "  OK: C++ workload installed" -ForegroundColor Green
    } else {
        Write-Host "  WARNING: C++ workload NOT FOUND!" -ForegroundColor Yellow
        Write-Host "  Open Visual Studio Installer and add:" -ForegroundColor Yellow
        Write-Host "  'Desktop development with C++'" -ForegroundColor Yellow
    }
} else {
    Write-Host "  FAIL: Visual Studio NOT FOUND!" -ForegroundColor Red
    Write-Host "  Install: https://visualstudio.microsoft.com/downloads/" -ForegroundColor Yellow
    Write-Host "  IMPORTANT: Select 'Desktop development with C++' during install" -ForegroundColor Yellow
    $allGood = $false
}

# 5. Java
Write-Host ""
Write-Host "[5/8] Checking Java..." -ForegroundColor Cyan
if (Get-Command java -ErrorAction SilentlyContinue) {
    $javaVersion = java -version 2>&1 | Select-String "version" | Select-Object -First 1
    Write-Host "  OK: $javaVersion" -ForegroundColor Green
} else {
    Write-Host "  FAIL: Java NOT FOUND!" -ForegroundColor Red
    Write-Host "  Install JDK 11: https://www.azul.com/downloads/?version=java-11-lts&package=jdk" -ForegroundColor Yellow
    $allGood = $false
}

# 6. Android SDK
Write-Host ""
Write-Host "[6/8] Checking Android SDK..." -ForegroundColor Cyan
$androidHome = $env:ANDROID_HOME
if ($androidHome -and (Test-Path $androidHome)) {
    Write-Host "  OK: ANDROID_HOME = $androidHome" -ForegroundColor Green
} else {
    $localAppData = $env:LOCALAPPDATA
    $defaultSdkPath = "$localAppData\Android\Sdk"
    if (Test-Path $defaultSdkPath) {
        Write-Host "  OK: Android SDK found: $defaultSdkPath" -ForegroundColor Green
        Write-Host "  TIP: Set ANDROID_HOME environment variable" -ForegroundColor Yellow
    } else {
        Write-Host "  FAIL: Android SDK NOT FOUND!" -ForegroundColor Red
        Write-Host "  Install Android Studio: https://developer.android.com/studio" -ForegroundColor Yellow
        $allGood = $false
    }
}

# 7. Android NDK
Write-Host ""
Write-Host "[7/8] Checking Android NDK..." -ForegroundColor Cyan
$ndkFound = $false
$ndkPaths = @(
    "$env:LOCALAPPDATA\Android\Sdk\ndk",
    "$env:ANDROID_HOME\ndk"
)

foreach ($ndkPath in $ndkPaths) {
    if (Test-Path $ndkPath) {
        $ndkVersions = Get-ChildItem $ndkPath -Directory | Select-Object -ExpandProperty Name
        if ($ndkVersions.Count -gt 0) {
            Write-Host "  OK: NDK found: $($ndkVersions -join ', ')" -ForegroundColor Green
            $ndkFound = $true
            break
        }
    }
}

if (-not $ndkFound) {
    Write-Host "  FAIL: Android NDK NOT FOUND!" -ForegroundColor Red
    Write-Host "  Open Android Studio > SDK Manager > SDK Tools > NDK (Side by side)" -ForegroundColor Yellow
    $allGood = $false
}

# 8. GitHub CLI
Write-Host ""
Write-Host "[8/8] Checking GitHub CLI (optional)..." -ForegroundColor Cyan
if (Get-Command gh -ErrorAction SilentlyContinue) {
    Write-Host "  OK: GitHub CLI installed" -ForegroundColor Green
} else {
    Write-Host "  INFO: GitHub CLI not installed (not critical)" -ForegroundColor Yellow
    Write-Host "  Install: https://cli.github.com/" -ForegroundColor Yellow
}

# RESULT
Write-Host ""
Write-Host "===========================================================" -ForegroundColor Magenta
if ($allGood) {
    Write-Host "SUCCESS: All dependencies found! Ready to continue!" -ForegroundColor Green
    Write-Host "===========================================================" -ForegroundColor Magenta
    Write-Host ""
    Write-Host "NEXT: Run .\02_create_folders.ps1" -ForegroundColor Yellow
} else {
    Write-Host "FAIL: Some dependencies missing!" -ForegroundColor Red
    Write-Host "===========================================================" -ForegroundColor Magenta
    Write-Host ""
    Write-Host "FIX: Install missing components and run script again." -ForegroundColor Yellow
}
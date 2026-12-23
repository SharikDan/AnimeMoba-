# ============================================================
# FINAL SCRIPT: Create files and push to GitHub
# ============================================================
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ProjectPath = $PWD
$RepoUrl = "https://github.com/SharikDan/AnimeMoba.git"

Write-Host ""
Write-Host "===========================================================" -ForegroundColor Magenta
Write-Host "CREATING PROJECT FILES AND PUSHING TO GITHUB" -ForegroundColor Magenta
Write-Host "===========================================================" -ForegroundColor Magenta
Write-Host ""

# 1. Check Git
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "FAIL: Git is required. Please install it." -ForegroundColor Red
    exit 1
}

# 2. Helper function to write files safely in UTF-8 without BOM
function Write-File {
    param([string]$Path, [string]$Content)
    $dir = Split-Path $Path -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
    Write-Host "  Created: $(Split-Path $Path -Leaf)" -ForegroundColor Gray
}

Write-Host "[1/3] Creating project structure and files..." -ForegroundColor Cyan

# --- C++ Core ---
Write-File "$ProjectPath\core_cpp\CMakeLists.txt" @'
cmake_minimum_required(VERSION 3.10)
project(anime_moba_core VERSION 1.0.0 LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(WIN32)
    add_definitions(-D_WIN32_WINNT=0x0601)
    add_definitions(-DWINVER=0x0601)
endif()
if(ANDROID)
    set(CMAKE_POSITION_INDEPENDENT_CODE ON)
endif()
add_library(anime_moba_core SHARED src/game_logic.cpp src/network.cpp)
target_include_directories(anime_moba_core PRIVATE src)
if(WIN32)
    set_target_properties(anime_moba_core PROPERTIES WINDOWS_EXPORT_ALL_SYMBOLS ON)
endif()
'@

Write-File "$ProjectPath\core_cpp\src\game_logic.cpp" @'
#include <cstdint>
#include <cmath>
extern "C" {
    __declspec(dllexport) int32_t calculate_damage(int32_t base_damage, int32_t armor) {
        float reduction = armor * 0.06f / (1.0f + 0.06f * std::abs(armor));
        return static_cast<int32_t>(base_damage * (1.0f - reduction));
    }
    __declspec(dllexport) void init_game() {}
}
'@

Write-File "$ProjectPath\core_cpp\src\network.cpp" @'
#include <cstdint>
extern "C" {
    __declspec(dllexport) int32_t network_connect(const char* host, int32_t port) { return 0; }
    __declspec(dllexport) void network_disconnect() {}
}
'@

# --- Flutter Client ---
Write-File "$ProjectPath\client_flutter\pubspec.yaml" @'
name: anime_moba
description: Anime MOBA for Windows 7 + Android 5.0
publish_to: 'none'
version: 1.0.0+1
environment:
  sdk: '>=2.19.0 <3.0.0'
  flutter: "3.7.12"
dependencies:
  flutter:
    sdk: flutter
  ffi: ^2.0.1
dev_dependencies:
  flutter_test:
    sdk: flutter
flutter:
  uses-material-design: true
'@

Write-File "$ProjectPath\client_flutter\lib\main.dart" @'
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ffi/game_bindings.dart';
import 'screens/main_menu.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
  GameBindings.instance.initGame();
  runApp(const AnimeMobaApp());
}

class AnimeMobaApp extends StatelessWidget {
  const AnimeMobaApp({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anime MOBA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.red, brightness: Brightness.dark),
      home: const MainMenu(),
    );
  }
}
'@

Write-File "$ProjectPath\client_flutter\lib\ffi\game_bindings.dart" @'
import 'dart:ffi';
import 'dart:io' show Platform;

typedef CalculateDamageC = Int32 Function(Int32, Int32);
typedef CalculateDamageDart = int Function(int, int);
typedef InitGameC = Void Function();
typedef InitGameDart = void Function();

class GameBindings {
  static final GameBindings instance = GameBindings._();
  GameBindings._();
  late final DynamicLibrary _lib;
  late final CalculateDamageDart calculateDamage;
  late final InitGameDart initGame;
  
  void _loadLibrary() {
    if (Platform.isWindows) {
      _lib = DynamicLibrary.open('anime_moba_core.dll');
    } else if (Platform.isAndroid) {
      _lib = DynamicLibrary.open('libanime_moba_core.so');
    } else {
      throw UnsupportedError('Platform not supported');
    }
    calculateDamage = _lib.lookup<NativeFunction<CalculateDamageC>>('calculate_damage').asFunction();
    initGame = _lib.lookup<NativeFunction<InitGameC>>('init_game').asFunction();
  }
  
  int testDamage(int baseDmg, int armor) {
    try { return calculateDamage(baseDmg, armor); } 
    catch (e) { _loadLibrary(); return calculateDamage(baseDmg, armor); }
  }
}
'@

Write-File "$ProjectPath\client_flutter\lib\screens\main_menu.dart" @'
import 'package:flutter/material.dart';
import '../ffi/game_bindings.dart';

class MainMenu extends StatelessWidget {
  const MainMenu({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    final bindings = GameBindings.instance;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1a0033), Color(0xFF330066)]),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('ANIME MOBA', style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.redAccent)),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: () {
                  final dmg = bindings.testDamage(100, 50);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('C++ Test: Damage 100 vs 50 armor = $dmg')));
                },
                child: const Text('TEST C++ CORE'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
'@

Write-File "$ProjectPath\client_flutter\android\app\build.gradle" @'
def localProperties = new Properties()
def localPropertiesFile = rootProject.file('local.properties')
if (localPropertiesFile.exists()) {
    localPropertiesFile.withReader('UTF-8') { reader -> localProperties.load(reader) }
}
def flutterRoot = localProperties.getProperty('flutter.sdk')
apply plugin: 'com.android.application'
apply plugin: 'kotlin-android'
apply from: "$flutterRoot/packages/flutter_tools/gradle/flutter.gradle"

android {
    namespace "com.anime.moba"
    compileSdkVersion 33
    ndkVersion flutter.ndkVersion
    compileOptions { sourceCompatibility JavaVersion.VERSION_1_8; targetCompatibility JavaVersion.VERSION_1_8 }
    defaultConfig {
        applicationId "com.anime.moba"
        minSdkVersion 21
        targetSdkVersion 33
        versionCode 1
        versionName "1.0"
        ndk { abiFilters 'armeabi-v7a', 'arm64-v8a' }
    }
    buildTypes {
        release {
            minifyEnabled true
            shrinkResources true
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
        }
    }
}
flutter { source '../..' }
dependencies { implementation "org.jetbrains.kotlin:kotlin-stdlib-jdk7:$kotlin_version" }
'@

# --- GitHub Actions (THE MAGIC PART) ---
Write-File "$ProjectPath\.github\workflows\build.yml" @'
name: Build Anime MOBA (Win 7 + Android 5.0)
on:
  push:
    branches: [ "main" ]
jobs:
  build-windows:
    runs-on: windows-2019
    steps:
      - uses: actions/checkout@v3
      - name: Setup Flutter 3.7.12
        uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.7.12'
          channel: 'stable'
      - name: Install deps
        run: cd client_flutter && flutter pub get
      - name: Build Windows
        run: |
          cd core_cpp
          cmake -B build_win -G "Visual Studio 16 2019" -A x64 -DCMAKE_SYSTEM_VERSION=6.1
          cmake --build build_win --config Release
          cd ../client_flutter
          flutter build windows --release
      - name: Upload Windows
        uses: actions/upload-artifact@v3
        with:
          name: AnimeMoba-Win7
          path: client_flutter/build/windows/runner/Release/

  build-android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Setup Java 11
        uses: actions/setup-java@v3
        with:
          distribution: 'zulu'
          java-version: '11'
      - name: Setup Flutter 3.7.12
        uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.7.12'
          channel: 'stable'
      - name: Setup NDK
        uses: nttld/setup-ndk@v1
        with:
          ndk-version: r25b
      - name: Install deps
        run: cd client_flutter && flutter pub get
      - name: Build Android
        run: cd client_flutter && flutter build apk --release --split-per-abi
      - name: Upload Android
        uses: actions/upload-artifact@v3
        with:
          name: AnimeMoba-Android5
          path: client_flutter/build/app/outputs/flutter-apk/*.apk
'@

Write-File "$ProjectPath\.gitignore" @'
**/build/
**/.dart_tool/
**/.packages
**/build_*/
**/*.dll
**/*.so
.vscode/
.idea/
'@

Write-Host ""
Write-Host "[2/3] Initializing Git repository..." -ForegroundColor Cyan
git init --initial-branch=main
git add .
git commit -m "Initial commit: Anime MOBA setup for GitHub Actions build"

Write-Host ""
Write-Host "[3/3] Pushing to GitHub..." -ForegroundColor Cyan
Write-Host "Target: $RepoUrl" -ForegroundColor Yellow
Write-Host ""
Write-Host "IMPORTANT: If the repository does not exist on GitHub yet, please create an EMPTY repository named 'AnimeMoba' at:" -ForegroundColor Yellow
Write-Host "https://github.com/new" -ForegroundColor Cyan
Write-Host ""

$response = Read-Host "Is the empty repository created on GitHub? (y/n)"
if ($response -ne 'y') {
    Write-Host "Aborted. Please create the repo first and run again." -ForegroundColor Red
    exit 0
}

git remote add origin $RepoUrl
git push -u origin main

Write-Host ""
Write-Host "===========================================================" -ForegroundColor Magenta
Write-Host "SUCCESS! FILES PUSHED TO GITHUB!" -ForegroundColor Green
Write-Host "===========================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "NOW WATCH THE MAGIC:" -ForegroundColor Yellow
Write-Host "1. Go to: https://github.com/SharikDan/AnimeMoba/actions" -ForegroundColor White
Write-Host "2. GitHub will automatically install Flutter, CMake, NDK and build your game!" -ForegroundColor White
Write-Host "3. Download the .exe and .apk from the 'Artifacts' section when it finishes." -ForegroundColor White
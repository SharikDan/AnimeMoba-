Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = "AnimeMoba Setup"
$form.Size = New-Object System.Drawing.Size(650, 550)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)

$logBox = New-Object System.Windows.Forms.RichTextBox
$logBox.Size = New-Object System.Drawing.Size(610, 250)
$logBox.Location = New-Object System.Drawing.Point(10, 10)
$logBox.ReadOnly = $true
$logBox.BackColor = [System.Drawing.Color]::FromArgb(20, 20, 20)
$logBox.ForeColor = [System.Drawing.Color]::LimeGreen
$logBox.Font = New-Object System.Drawing.Font("Consolas", 10)
$logBox.ScrollBars = "Vertical"
$form.Controls.Add($logBox)

function Log {
    param([string]$msg, [string]$color = "LimeGreen")
    $logBox.SelectionStart = $logBox.TextLength
    $logBox.SelectionColor = [System.Drawing.Color]::$color
    $logBox.AppendText("$msg`r`n")
    $logBox.ScrollToCaret()
    $form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
}

$btnCheck = New-Object System.Windows.Forms.Button
$btnCheck.Text = "1. Check Dependencies (Git, Flutter)"
$btnCheck.Size = New-Object System.Drawing.Size(610, 40)
$btnCheck.Location = New-Object System.Drawing.Point(10, 270)
$btnCheck.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$btnCheck.ForeColor = "White"
$btnCheck.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnCheck)

$btnCheck.Add_Click({
    Log "[CHECK] Checking dependencies..." "Yellow"
    if (Get-Command git -ErrorAction SilentlyContinue) { Log "  [OK] Git installed" } else { Log "  [FAIL] Git NOT FOUND" "Red" }
    if (Get-Command flutter -ErrorAction SilentlyContinue) { Log "  [OK] Flutter installed" } else { Log "  [WARN] Flutter NOT FOUND (GitHub Actions will build it)" "Yellow" }
    Log "[DONE] Check complete." "LimeGreen"
})

$btnCreate = New-Object System.Windows.Forms.Button
$btnCreate.Text = "2. Create Project Files"
$btnCreate.Size = New-Object System.Drawing.Size(610, 40)
$btnCreate.Location = New-Object System.Drawing.Point(10, 320)
$btnCreate.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$btnCreate.ForeColor = "White"
$btnCreate.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnCreate)

$btnCreate.Add_Click({
    Log "[CREATE] Creating project structure..." "Yellow"
    $ProjectPath = $PWD.Path
    
    function Write-File {
        param([string]$Path, [string]$Content)
        $dir = Split-Path $Path -Parent
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        $utf8NoBom = New-Object System.Text.UTF8Encoding $false
        [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
    }

    Write-File "$ProjectPath\client_flutter\pubspec.yaml" @"
name: anime_moba
description: Anime MOBA
publish_to: 'none'
version: 1.0.0+1
environment:
  sdk: '>=2.19.0 <3.0.0'
  flutter: "3.7.12"
dependencies:
  flutter:
    sdk: flutter
  ffi: ^2.0.1
flutter:
  uses-material-design: true
"@

    Write-File "$ProjectPath\client_flutter\lib\main.dart" @"
import 'package:flutter/material.dart';
void main() => runApp(const MyApp());
class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anime MOBA',
      theme: ThemeData(primarySwatch: Colors.red, brightness: Brightness.dark),
      home: Scaffold(
        appBar: AppBar(title: const Text('Anime MOBA')),
        body: const Center(child: Text('Hello SharikDan! Game loading...', style: TextStyle(fontSize: 24))),
      ),
    );
  }
}
"@
    
    New-Item -ItemType Directory -Force -Path "$ProjectPath\core_cpp" | Out-Null

    Log "[DONE] Project files created!" "LimeGreen"
})

$btnPush = New-Object System.Windows.Forms.Button
$btnPush.Text = "3. Push to GitHub (SharikDan/AnimeMoba-)"
$btnPush.Size = New-Object System.Drawing.Size(610, 40)
$btnPush.Location = New-Object System.Drawing.Point(10, 370)
$btnPush.BackColor = [System.Drawing.Color]::FromArgb(40, 167, 69)
$btnPush.ForeColor = "White"
$btnPush.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnPush)

$btnPush.Add_Click({
    Log "[PUSH] Initializing Git..." "Yellow"
    $RepoUrl = "https://github.com/SharikDan/AnimeMoba-.git"
    
    try {
        if (-not (Test-Path ".git")) {
            Log "  Initializing repository..." "Cyan"
            git init --initial-branch=main | Out-Null
        }
        
        Log "  Adding files..." "Cyan"
        git add . | Out-Null
        
        Log "  Creating commit..." "Cyan"
        git commit -m "GUI Setup: Initial commit" | Out-Null
        
        git remote remove origin 2>$null
        git remote add origin $RepoUrl
        
        Log "  [WARN] Browser may open for GitHub login." "Yellow"
        Log "  [WARN] Use Personal Access Token (PAT) as password!" "Yellow"
        
        git push -u origin main
        
        Log "[DONE] PUSHED TO GITHUB!" "LimeGreen"
    } catch {
        Log "[ERROR] $_" "Red"
    }
})

$btnOpen = New-Object System.Windows.Forms.Button
$btnOpen.Text = "4. Open GitHub Actions"
$btnOpen.Size = New-Object System.Drawing.Size(610, 40)
$btnOpen.Location = New-Object System.Drawing.Point(10, 420)
$btnOpen.BackColor = [System.Drawing.Color]::FromArgb(255, 193, 7)
$btnOpen.ForeColor = "Black"
$btnOpen.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnOpen)

$btnOpen.Add_Click({
    Log "[OPEN] Opening browser..." "Cyan"
    Start-Process "https://github.com/SharikDan/AnimeMoba-/actions"
})

Log "[WELCOME] AnimeMoba Setup GUI loaded!" "Magenta"
Log "[INFO] Click buttons: 1 -> 2 -> 3 -> 4" "White"
$form.ShowDialog()
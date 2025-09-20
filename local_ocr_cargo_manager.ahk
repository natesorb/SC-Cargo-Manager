; Star Citizen Cargo Manager - Enhanced Tesseract OCR Version
; Combined OCR capture and cargo management in one application
; Press F9 to capture missions, F10 to set region, F11 to show GUI

#NoEnv
#SingleInstance Force
#Persistent

; Configuration
IniFile := A_ScriptDir . "\SCCargoManager.ini"
DataFile := A_ScriptDir . "\missions.json"

; Global variables
global TesseractPath := "C:\Program Files\Tesseract-OCR\tesseract.exe"
global CaptureX := 0
global CaptureY := 0
global CaptureW := 800
global CaptureH := 600

; Mission data
Missions := Object()
MissionId := 1
CurrentDeliveries := Object()

; Load configuration and data
LoadConfig()
LoadMissions()

; Create the main GUI
CreateMainGUI()

; Hotkeys
F9::CaptureAndProcess()
F10::SetCaptureRegion()
F11::ShowMainGUI()
F12::ShowHelp()

return ; End of auto-execute section

; ===== CONFIGURATION FUNCTIONS =====
LoadConfig() {
    ; Skip Tesseract path loading - use hardcoded value
    
    ; Load capture region settings
    IniRead, CaptureX, %IniFile%, Region, X, 0
    IniRead, CaptureY, %IniFile%, Region, Y, 0
    IniRead, CaptureW, %IniFile%, Region, W, 800
    IniRead, CaptureH, %IniFile%, Region, H, 600
    
    ; Validate capture region
    if (CaptureX < 0 or CaptureY < 0 or CaptureW <= 0 or CaptureH <= 0) {
        SetDefaultRegion()
    }
}

SaveConfig() {
    ; Force create the INI file if it doesn't exist
    if (!FileExist(IniFile)) {
        FileAppend, [Settings]`n, %IniFile%
    }
    
    ; Save Tesseract path to INI
    IniWrite, %TesseractPath%, %IniFile%, Settings, TesseractPath
    
    ; Save capture region to INI
    IniWrite, %CaptureX%, %IniFile%, Region, X
    IniWrite, %CaptureY%, %IniFile%, Region, Y
    IniWrite, %CaptureW%, %IniFile%, Region, W
    IniWrite, %CaptureH%, %IniFile%, Region, H
    
    ; Debug: Verify file was created
    if (FileExist(IniFile)) {
        ShowStatus("Config saved successfully")
    } else {
        ShowStatus("Config save failed")
    }
}

DetectTesseract() {
    ; Try common installation paths
    TestPaths := Object()
    TestPaths[1] := "tesseract.exe"
    TestPaths[2] := A_ScriptDir . "\tesseract.exe"
    TestPaths[3] := "C:\Program Files\Tesseract-OCR\tesseract.exe"
    TestPaths[4] := "C:\Program Files (x86)\Tesseract-OCR\tesseract.exe"
    TestPaths[5] := A_ProgramFiles . "\Tesseract-OCR\tesseract.exe"
    
    Loop 5 {
        TestPath := TestPaths[A_Index]
        if (FileExist(TestPath)) {
            TesseractPath := TestPath
            return
        }
    }
    
    ; Check if tesseract is in PATH
    RunWait, where tesseract > "%A_ScriptDir%\tesseract_path.txt" 2>nul, , Hide
    if (FileExist(A_ScriptDir . "\tesseract_path.txt")) {
        FileRead, FoundPath, %A_ScriptDir%\tesseract_path.txt
        FoundPath := Trim(FoundPath)
        if (FoundPath != "" and FileExist(FoundPath)) {
            TesseractPath := FoundPath
        }
        FileDelete, %A_ScriptDir%\tesseract_path.txt
    }
}

SetDefaultRegion() {
    ; Use a reasonable default region (center-right portion of screen)
    CaptureX := Round(A_ScreenWidth * 0.25)
    CaptureY := Round(A_ScreenHeight * 0.15)
    CaptureW := Round(A_ScreenWidth * 0.5)
    CaptureH := Round(A_ScreenHeight * 0.7)
    
    ; Ensure minimum size
    if (CaptureW < 400)
        CaptureW := 400
    if (CaptureH < 300)
        CaptureH := 300
}

; ===== MAIN GUI CREATION =====
CreateMainGUI() {
    ; Declare all GUI control variables as global (required in AutoHotkey v1)
    global MainTabs, StatsTotal, StatsDeliveries, StatsSCU, StatsContainers
    global MissionList, DeliveryList, CargoLayout, MaterialSummary
    global TesseractPathEdit, TesseractStatus, CaptureRegionText
    
    Gui, Main:New, +Resize +MinSize600x500, Star Citizen Cargo Manager - Enhanced Tesseract OCR
    
    ; Create tabs for organization
    Gui, Main:Add, Tab3, x10 y10 w780 h580 vMainTabs, Missions|Cargo Layout|Settings
    
    ; ===== MISSIONS TAB =====
    Gui, Main:Tab, 1
    
    ; Statistics section
    Gui, Main:Add, GroupBox, x20 y40 w750 h80, Mission Statistics
    Gui, Main:Add, Text, x30 y60 w100 h20, Total Missions:
    Gui, Main:Add, Text, x130 y60 w60 h20 Center Border vStatsTotal, 0
    Gui, Main:Add, Text, x200 y60 w100 h20, Total Deliveries:
    Gui, Main:Add, Text, x300 y60 w60 h20 Center Border vStatsDeliveries, 0
    Gui, Main:Add, Text, x370 y60 w80 h20, Total SCU:
    Gui, Main:Add, Text, x450 y60 w60 h20 Center Border vStatsSCU, 0
    Gui, Main:Add, Text, x520 y60 w100 h20, Total Containers:
    Gui, Main:Add, Text, x620 y60 w60 h20 Center Border vStatsContainers, 0
    
    ; Control buttons
    Gui, Main:Add, Button, x30 y85 w100 h25 gCaptureScreen, F9: Capture Screen
    Gui, Main:Add, Button, x140 y85 w100 h25 gSetRegion, F10: Set Region
    Gui, Main:Add, Button, x250 y85 w100 h25 gManualEntry, Add Manual Entry
    Gui, Main:Add, Button, x360 y85 w80 h25 gClearAll, Clear All
    Gui, Main:Add, Button, x450 y85 w80 h25 gExportData, Export
    Gui, Main:Add, Button, x540 y85 w80 h25 gImportData, Import
    Gui, Main:Add, Button, x630 y85 w80 h25 gCalculateOptimal, Calculate
    
    ; Mission list
    Gui, Main:Add, Text, x20 y130 w200 h20, Active Missions:
    Gui, Main:Add, ListView, x20 y150 w750 h200 Grid LV0x4000 vMissionList gMissionListClick, Mission|Contractor|Pickup|Deliveries|Total SCU
    
    ; Delivery details
    Gui, Main:Add, Text, x20 y360 w200 h20, Selected Mission Deliveries:
    Gui, Main:Add, ListView, x20 y380 w750 h140 Grid vDeliveryList, Quantity|Material|Destination
    
    ; ===== CARGO LAYOUT TAB =====
    Gui, Main:Tab, 2
    
    ; Cargo layout display
    Gui, Main:Add, Text, x20 y40 w300 h20, Optimized Cargo Bay Layout:
    Gui, Main:Add, Button, x650 y40 w120 h25 gRefreshLayout, Refresh Layout
    Gui, Main:Add, Edit, x20 y70 w750 h380 ReadOnly VScroll vCargoLayout
    
    ; Material summary
    Gui, Main:Add, Text, x20 y460 w200 h20, Material Summary:
    Gui, Main:Add, Edit, x20 y480 w750 h80 ReadOnly VScroll vMaterialSummary
    
    ; ===== SETTINGS TAB =====
    Gui, Main:Tab, 3
    
    ; Tesseract Settings
    Gui, Main:Add, GroupBox, x20 y40 w750 h140, Enhanced Tesseract OCR Settings
    Gui, Main:Add, Text, x30 y60 w100 h20, Tesseract Path:
    Gui, Main:Add, Edit, x130 y60 w320 h20 vTesseractPathEdit
    Gui, Main:Add, Button, x460 y60 w60 h25 gSaveTesseractPath, Save
    Gui, Main:Add, Button, x530 y60 w80 h25 gBrowseTesseract, Browse
    Gui, Main:Add, Button, x620 y60 w90 h25 gDetectTesseractBtn, Auto-Detect
    Gui, Main:Add, Text, x30 y85 w80 h20, Status:
    Gui, Main:Add, Text, x110 y85 w400 h20 vTesseractStatus, Loading...
    Gui, Main:Add, Button, x520 y85 w80 h25 gTestTesseract, Test OCR
    Gui, Main:Add, Button, x610 y85 w100 h25 gDownloadTesseract, Download Tesseract
    Gui, Main:Add, Text, x30 y110 w680 h50, Enhanced OCR with image preprocessing and multiple PSM modes.`nDebug output saved to debug_ocr_output.txt for troubleshooting.`nLocal OCR - no internet connection required!
    
    ; Capture Settings
    Gui, Main:Add, GroupBox, x20 y190 w750 h120, Screen Capture Settings
    Gui, Main:Add, Text, x30 y210 w100 h20, Capture Region:
    Gui, Main:Add, Text, x130 y210 w200 h20 vCaptureRegionText, Not Set
    Gui, Main:Add, Button, x340 y210 w100 h25 gSetRegion, Set Region (F10)
    Gui, Main:Add, Button, x450 y210 w100 h25 gTestCapture, Test Capture
    Gui, Main:Add, Button, x560 y210 w100 h25 gShowRegion, Show Region
    Gui, Main:Add, Text, x30 y240 w680 h50, Position the capture region over the Star Citizen mission objectives area.`nThe region should include all delivery details clearly visible on screen.
    
    ; Debug section
    Gui, Main:Add, GroupBox, x20 y320 w750 h80, Debug Information
    Gui, Main:Add, Button, x30 y340 w120 h25 gShowDebugInfo, Show Debug Info
    Gui, Main:Add, Button, x160 y340 w120 h25 gTestScreenshot, Test Screenshot Only
    Gui, Main:Add, Button, x290 y340 w120 h25 gOpenDebugFile, Open Debug File
    Gui, Main:Add, Text, x30 y370 w680 h20, Use these tools to diagnose capture and OCR issues.
    
    ; About section
    Gui, Main:Add, GroupBox, x20 y410 w750 h100, About
    Gui, Main:Add, Text, x30 y430 w700 h60, Star Citizen Cargo Manager v3.1 - Enhanced Tesseract Edition`nAutomatically captures and organizes cargo delivery missions using local OCR.`nPress F9 to capture, F10 to set region, F11 to show this window.`n`nEnhanced with image preprocessing and intelligent text parsing!
    
    ; Set initial values
    UpdateAllDisplays()
    
    ; Event handlers
    Gui, Main:Add, Button, x350 y570 w100 h25 Default gRefreshAll, Refresh All
    
    ; Show the GUI
    Gui, Main:Show, w800 h600
    
    return
}

; ===== GUI EVENT HANDLERS =====
MainGuiClose:
MainGuiEscape:
    ExitApp
return

RefreshAll:
    UpdateAllDisplays()
return

; Mission list selection changed
MissionListClick:
    if (A_GuiEvent = "Normal") {
        Gui, Main:Default
        Gui, Main:ListView, MissionList
        SelectedRow := LV_GetNext()
        if (SelectedRow > 0) {
            LV_GetText(MissionName, SelectedRow, 1)
            ; Find mission and show its deliveries
            MaxIndex := Missions.MaxIndex()
            if (MaxIndex != "") {
                Loop %MaxIndex%
                {
                    Mission := Missions[A_Index]
                    if (IsObject(Mission) and Mission.Name = MissionName) {
                        ShowMissionDeliveries(Mission)
                        break
                    }
                }
            }
        }
    }
return

ShowMissionDeliveries(Mission) {
    Gui, Main:Default
    Gui, Main:ListView, DeliveryList
    LV_Delete()
    
    DeliveryMax := Mission.Deliveries.MaxIndex()
    if (DeliveryMax != "") {
        Loop %DeliveryMax%
        {
            Delivery := Mission.Deliveries[A_Index]
            if (IsObject(Delivery)) {
                LV_Add("", Delivery.Quantity, Delivery.Material, Delivery.Destination)
            }
        }
    }
    
    ; Auto-size columns
    Loop 3 {
        LV_ModifyCol(A_Index, "AutoHdr")
    }
}

; ===== BUTTON HANDLERS =====
CaptureScreen:
    CaptureAndProcess()
return

SetRegion:
    SetCaptureRegion()
return

ManualEntry:
    ShowManualEntryDialog()
return

ClearAll:
    MsgBox, 4, Confirm, Are you sure you want to clear all missions?
    IfMsgBox Yes
    {
        Missions := Object()
        UpdateAllDisplays()
        SaveMissions()
        ShowStatus("All missions cleared")
    }
return

ExportData:
    ExportMissions()
return

ImportData:
    ImportMissions()
return

CalculateOptimal:
    UpdateCargoLayout()
    ShowStatus("Cargo layout calculated")
return

RefreshLayout:
    UpdateCargoLayout()
return

SaveTesseractPath:
    GuiControlGet, TesseractPath, Main:, TesseractPathEdit
    SaveConfig()
    UpdateTesseractStatus()
    ShowStatus("Tesseract path saved")
return

BrowseTesseract:
    FileSelectFile, SelectedPath, 1, , Select Tesseract Executable, Executable Files (*.exe)
    if (SelectedPath != "") {
        TesseractPath := SelectedPath
        GuiControl, Main:, TesseractPathEdit, %TesseractPath%
        SaveConfig()
        UpdateTesseractStatus()
        ShowStatus("Tesseract path updated")
    }
return

DetectTesseractBtn:
    DetectTesseract()
    SaveConfig()
    UpdateTesseractStatus()
    ShowStatus("Auto-detection completed")
return

TestTesseract:
    if (TesseractPath = "" or !FileExist(TesseractPath)) {
        MsgBox, 48, Tesseract Not Found, Please set the Tesseract path first or use Auto-Detect
        return
    }
    
    ShowStatus("Testing enhanced Tesseract OCR...")
    
    ; Create a simple test image (small text image)
    TestFile := A_ScriptDir . "\tesseract_test.png"
    
    ; Create minimal test image using PowerShell
    PSCommand := "Add-Type -AssemblyName System.Drawing; "
    PSCommand .= "$bmp = New-Object System.Drawing.Bitmap(400, 200); "
    PSCommand .= "$graphics = [System.Drawing.Graphics]::FromImage($bmp); "
    PSCommand .= "$graphics.Clear([System.Drawing.Color]::White); "
    PSCommand .= "$font = New-Object System.Drawing.Font('Arial', 14); "
    PSCommand .= "$graphics.DrawString('Deliver 10 SCU of Aluminum to Port Tressler', $font, [System.Drawing.Brushes]::Black, 10, 10); "
    PSCommand .= "$graphics.DrawString('Deliver 5 SCU of Processed Food to Teasa Spaceport', $font, [System.Drawing.Brushes]::Black, 10, 40); "
    PSCommand .= "$bmp.Save('" . StrReplace(TestFile, "\", "\\") . "', [System.Drawing.Imaging.ImageFormat]::Png); "
    PSCommand .= "$graphics.Dispose(); $bmp.Dispose(); $font.Dispose()"
    
    RunWait, powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -Command "%PSCommand%", , Hide
    
    if (FileExist(TestFile)) {
        TestResult := CallTesseractOCR(TestFile)
        FileDelete, %TestFile%
        
        if (TestResult != "") {
            MsgBox, 64, Enhanced Tesseract Test Success, Enhanced Tesseract is working!`nOCR returned:`n%TestResult%`n`nCheck debug_ocr_output.txt for processing details.
            ShowStatus("Enhanced Tesseract test successful")
        } else {
            MsgBox, 16, Tesseract Test Failed, Enhanced Tesseract test failed. Check the path and try again.
            ShowStatus("Tesseract test failed")
        }
    } else {
        MsgBox, 16, Test Image Failed, Could not create test image for Tesseract testing
        ShowStatus("Test image creation failed")
    }
return

DownloadTesseract:
    MsgBox, 4, Download Tesseract, This will open the Tesseract download page.`n`nRecommended: Download the Windows installer from GitHub.`nAfter installation, use Auto-Detect or browse to tesseract.exe`n`nOpen download page?
    IfMsgBox Yes
    {
        Run, https://github.com/UB-Mannheim/tesseract/wiki
    }
return

TestCapture:
    TestCaptureRegion()
return

ShowRegion:
    if (CaptureW = 0 or CaptureH = 0) {
        MsgBox, 48, Error, Please set capture region first using F10
        return
    }
    
    ; Show a visual indicator of the capture region
    Gui, Region:New, +AlwaysOnTop -MaximizeBox -MinimizeBox +LastFound +ToolWindow, Capture Region
    Gui, Region:Color, Red
    WinSet, Transparent, 100
    Gui, Region:Show, x%CaptureX% y%CaptureY% w%CaptureW% h%CaptureH%
    
    SetTimer, HideRegion, 3000
    ShowStatus("Showing capture region for 3 seconds")
return

HideRegion:
    SetTimer, HideRegion, Off
    Gui, Region:Destroy
return

ShowDebugInfo:
    DebugInfo := "=== DEBUG INFORMATION ===`n`n"
    DebugInfo .= "Capture Region:`n"
    DebugInfo .= "X: " . CaptureX . "`n"
    DebugInfo .= "Y: " . CaptureY . "`n"
    DebugInfo .= "Width: " . CaptureW . "`n"
    DebugInfo .= "Height: " . CaptureH . "`n`n"
    DebugInfo .= "Screen Resolution: " . A_ScreenWidth . "x" . A_ScreenHeight . "`n"
    DebugInfo .= "Tesseract Path: " . (TesseractPath != "" ? TesseractPath : "Not Set") . "`n"
    DebugInfo .= "Tesseract Available: " . (TesseractPath != "" and FileExist(TesseractPath) ? "Yes" : "No") . "`n"
    DebugInfo .= "PowerShell Available: " . (FileExist("C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe") ? "Yes" : "No") . "`n"
    DebugInfo .= "Script Directory: " . A_ScriptDir . "`n"
    DebugInfo .= "INI File: " . (FileExist(IniFile) ? "Exists" : "Missing") . "`n"
    DebugInfo .= "Debug File: " . (FileExist(A_ScriptDir . "\debug_ocr_output.txt") ? "Exists" : "Not Created Yet") . "`n"
    DebugInfo .= "`nMission Count: " . (IsObject(Missions) ? (Missions.MaxIndex() ? Missions.MaxIndex() : 0) : 0) . "`n"
    
    MsgBox, 64, Debug Information, %DebugInfo%
return

OpenDebugFile:
    DebugFile := A_ScriptDir . "\debug_ocr_output.txt"
    if (FileExist(DebugFile)) {
        Run, notepad.exe "%DebugFile%"
    } else {
        MsgBox, 48, Debug File Not Found, Debug file not found. Capture a mission first (F9) to generate debug output.
    }
return

TestScreenshot:
    if (CaptureW = 0 or CaptureH = 0) {
        MsgBox, 48, Error, Please set capture region first using F10
        return
    }
    
    ShowStatus("Testing screenshot capture...")
    
    TestFile := A_ScriptDir . "\debug_screenshot.png"
    if (CaptureScreenshot(TestFile)) {
        MsgBox, 64, Screenshot Test Success, Screenshot captured successfully!`nFile: %TestFile%`nOpening now...
        Run, "%TestFile%"
        ShowStatus("Screenshot test successful")
    } else {
        MsgBox, 16, Screenshot Test Failed, Screenshot capture failed. See debug info for details.
        ShowStatus("Screenshot test failed")
    }
return

; ===== ENHANCED OCR FUNCTIONS =====
CallTesseractOCR(ImageFile) {
    if (TesseractPath = "" or !FileExist(TesseractPath)) {
        return ""
    }
    
    ; Enhanced preprocessing: Resize image for better OCR
    ProcessedImageFile := A_ScriptDir . "\processed_screenshot.png"
    
    ; Preprocess image using PowerShell to improve OCR accuracy
    PreprocessImage(ImageFile, ProcessedImageFile)
    
    ; Run Tesseract OCR with multiple attempts using different PSM modes
    OCRText := ""
    
    ; Try PSM 6 (single uniform block) first
    OCRText := RunTesseractWithPSM(ProcessedImageFile, 6)
    
    ; If that fails, try PSM 4 (single column of text)
    if (OCRText = "" or StrLen(OCRText) < 20) {
        OCRText := RunTesseractWithPSM(ProcessedImageFile, 4)
    }
    
    ; If still poor results, try PSM 3 (fully automatic)
    if (OCRText = "" or StrLen(OCRText) < 20) {
        OCRText := RunTesseractWithPSM(ProcessedImageFile, 3)
    }
    
    ; Cleanup
    FileDelete, %ProcessedImageFile%
    
    ; Enhanced post-processing
    OCRText := EnhancedTextCleaning(OCRText)
    
    return OCRText
}

PreprocessImage(InputFile, OutputFile) {
    ; Use PowerShell to enhance image for OCR
    PSCommand := "Add-Type -AssemblyName System.Drawing; "
    PSCommand .= "$img = [System.Drawing.Image]::FromFile('" . StrReplace(InputFile, "\", "\\") . "'); "
    PSCommand .= "$newWidth = $img.Width * 2; "
    PSCommand .= "$newHeight = $img.Height * 2; "
    PSCommand .= "$newImg = New-Object System.Drawing.Bitmap($newWidth, $newHeight); "
    PSCommand .= "$graphics = [System.Drawing.Graphics]::FromImage($newImg); "
    PSCommand .= "$graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic; "
    PSCommand .= "$graphics.DrawImage($img, 0, 0, $newWidth, $newHeight); "
    PSCommand .= "$newImg.Save('" . StrReplace(OutputFile, "\", "\\") . "', [System.Drawing.Imaging.ImageFormat]::Png); "
    PSCommand .= "$graphics.Dispose(); $newImg.Dispose(); $img.Dispose()"
    
    RunWait, powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -Command "%PSCommand%", , Hide
    
    ; If preprocessing failed, use original
    if (!FileExist(OutputFile)) {
        FileCopy, %InputFile%, %OutputFile%
    }
}

RunTesseractWithPSM(ImageFile, PSMMode) {
    OutputFile := A_ScriptDir . "\tesseract_output_" . PSMMode
    FileDelete, %OutputFile%.txt
    
    ; Enhanced Tesseract command with better settings for game UI
    TesseractCmd := """" . TesseractPath . """ """ . ImageFile . """ """ . OutputFile . """ -l eng --psm " . PSMMode
    TesseractCmd .= " -c tessedit_char_whitelist=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.,-/()'\"": "
    TesseractCmd .= " -c preserve_interword_spaces=1"
    
    RunWait, %TesseractCmd%, , Hide
    
    ; Read result
    FileRead, OCRText, %OutputFile%.txt
    FileDelete, %OutputFile%.txt
    
    return OCRText
}

EnhancedTextCleaning(Text) {
    if (Text = "") {
        return ""
    }
    
    ; Remove carriage returns and normalize line breaks
    StringReplace, Text, Text, `r`n, `n, All
    StringReplace, Text, Text, `r, `n, All
    
    ; Aggressive word separation - add spaces before capital letters in concatenated text
    Text := RegExReplace(Text, "([a-z])([A-Z])", "$1 $2")
    
    ; Add spaces around numbers followed by letters
    Text := RegExReplace(Text, "(\d)([A-Za-z])", "$1 $2")
    
    ; Add spaces around letters followed by numbers
    Text := RegExReplace(Text, "([A-Za-z])(\d)", "$1 $2")
    
    ; Fix common concatenated words specific to Star Citizen
    StringReplace, Text, Text, DeliverSCU, Deliver SCU, All
    StringReplace, Text, Text, SCUof, SCU of, All
    StringReplace, Text, Text, toEverus, to Everus, All
    StringReplace, Text, Text, toPort, to Port, All
    StringReplace, Text, Text, toHDPC, to HDPC, All
    StringReplace, Text, Text, toTeasa, to Teasa, All
    StringReplace, Text, Text, toSakura, to Sakura, All
    StringReplace, Text, Text, toBaijini, to Baijini, All
    StringReplace, Text, Text, fromEverus, from Everus, All
    StringReplace, Text, Text, fromMagnus, from Magnus, All
    StringReplace, Text, Text, fromTeasa, from Teasa, All
    StringReplace, Text, Text, fromHDMS, from HDMS, All
    StringReplace, Text, Text, fromCRU, from CRU, All
    
    ; Fix material names
    StringReplace, Text, Text, ofAluminum, of Aluminum, All
    StringReplace, Text, Text, ofTitanium, of Titanium, All
    StringReplace, Text, Text, ofStims, of Stims, All
    StringReplace, Text, Text, ofWaste, of Waste, All
    StringReplace, Text, Text, ofQuartz, of Quartz, All
    StringReplace, Text, Text, ofPressurized, of Pressurized, All
    StringReplace, Text, Text, ofProcessed, of Processed, All
    StringReplace, Text, Text, ofAgricultural, of Agricultural, All
    
    ; Fix location names that get concatenated
    StringReplace, Text, Text, EverusHarbor, Everus Harbor, All
    StringReplace, Text, Text, PortTressler, Port Tressler, All
    StringReplace, Text, Text, TeasaSpaceport, Teasa Spaceport, All
    StringReplace, Text, Text, HDPCCassillo, HDPC-Cassillo, All
    StringReplace, Text, Text, SakuraSun, Sakura Sun, All
    StringReplace, Text, Text, MagnoliaWorkcenter, Magnolia Workcenter, All
    StringReplace, Text, Text, BaijiniPoint, Baijini Point, All
    StringReplace, Text, Text, FaithfulDream, Faithful Dream, All
    StringReplace, Text, Text, AmbitiousDream, Ambitious Dream, All
    StringReplace, Text, Text, MagnusGateway, Magnus Gateway, All
    
    ; Fix common OCR errors
    StringReplace, Text, Text, 0/, 0/, All  ; Already correct
    StringReplace, Text, Text, O/, 0/, All  ; O mistaken for 0
    StringReplace, Text, Text, l/, 1/, All  ; l mistaken for 1
    
    ; Multiple spaces to single space
    Text := RegExReplace(Text, "\s+", " ")
    
    ; Trim whitespace
    Text := Trim(Text)
    
    return Text
}

; ===== CORE FUNCTIONALITY - SIMPLIFIED =====
CaptureAndProcess() {
    if (TesseractPath = "" or !FileExist(TesseractPath)) {
        MsgBox, 48, Tesseract Required, Please set Tesseract path in Settings first
        return
    }
    
    if (CaptureW = 0 or CaptureH = 0) {
        MsgBox, 48, Region Required, Please set capture region using F10 first
        return
    }
    
    ShowStatus("Capturing screen...")
    
    ; Take screenshot
    ScreenshotFile := A_ScriptDir . "\temp_screenshot.png"
    if (!CaptureScreenshot(ScreenshotFile)) {
        ShowStatus("Failed to capture screenshot")
        return
    }
    
    ShowStatus("Processing with OCR...")
    
    ; Send to OCR
    OCRText := CallTesseractOCR(ScreenshotFile)
    FileDelete, %ScreenshotFile%
    
    if (OCRText = "") {
        ShowStatus("OCR failed")
        return
    }
    
    ShowStatus("Parsing mission data...")
    
    ; Parse deliveries - SIMPLIFIED
    ParsedDeliveries := ParseMissionTextSimple(OCRText)
    
    DeliveryCount := ParsedDeliveries.MaxIndex()
    if (DeliveryCount = "") {
        DeliveryCount := 0
    }
    
    if (DeliveryCount = 0) {
        MsgBox, 48, No Data Found, No deliveries found in screenshot
        ShowStatus("No deliveries found")
        return
    }
    
    ; Add directly to GUI - SKIP complex objects
    ShowStatus("Adding to mission list...")
    AddDeliveriesToGUI(ParsedDeliveries)
    
    ShowStatus("Added " . DeliveryCount . " deliveries")
}

; SIMPLIFIED parsing that returns simple array
ParseMissionTextSimple(Text) {
    Deliveries := Object()
    DeliveryIndex := 1
    
    ; Debug output
    DebugFile := A_ScriptDir . "\debug_simple.txt"
    FileDelete, %DebugFile%
    FileAppend, SIMPLE PARSING`n, %DebugFile%
    FileAppend, Input text: %Text%`n`n, %DebugFile%
    
    ; Get container size for calculation (not display)
    MaxContainerSize := ExtractMaxContainerSize(Text)
    FileAppend, Max container size: %MaxContainerSize%`n, %DebugFile%
    
    ; Simple regex to find deliveries - WORKING pattern for concatenated OCR
    ; Just target the specific concatenation: "Materialto Destination"
    Text := RegExReplace(Text, "([a-z])to ([A-Z])", "$1 to $2")  ; Fix "Materialto Destination"
    Text := RegExReplace(Text, "([a-z])to([A-Z])", "$1 to $2")   ; Fix "Materialto Destination" (no space after)
    
    FileAppend, Text after preprocessing: %Text%`n, %DebugFile%
    
    Pos := 1
    while (Pos := RegExMatch(Text, "i)deliver\s*(\d+)(?:/\d+)?\s*scu\s*of\s*([a-z\s\-'()]+?)\s+to\s+([a-z\s\-'()]+?)(?:\s|$|\.)", Match, Pos)) {
        Quantity := Match1
        Material := Trim(Match2)
        Destination := Trim(Match3)
        
        FileAppend, RAW MATCH: Q=%Quantity% M=[%Material%] D=[%Destination%]`n, %DebugFile%
        
        ; Clean up
        Material := RegExReplace(Material, "[.,;:]+$", "")
        Destination := RegExReplace(Destination, "\s+(need|should|credits|just|drop|freight).*$", "", "i")
        Destination := RegExReplace(Destination, "[.,;:]+$", "")
        
        ; Limit destination length
        if (StrLen(Destination) > 30) {
            Destination := SubStr(Destination, 1, 30)
        }
        
        ; Validate
        if (Quantity >= 1 and Quantity <= 500 and StrLen(Material) >= 2 and StrLen(Destination) >= 3) {
            DeliveryItem := Object()
            DeliveryItem["Quantity"] := Quantity
            DeliveryItem["Material"] := Material
            DeliveryItem["Destination"] := Destination
            DeliveryItem["MaxContainer"] := MaxContainerSize
            
            Deliveries[DeliveryIndex] := DeliveryItem
            DeliveryIndex++
            
            FileAppend, FOUND: %Quantity% SCU of %Material% to %Destination%`n, %DebugFile%
        } else {
            MaterialLen := StrLen(Material)
            DestinationLen := StrLen(Destination)
            FileAppend, REJECTED: Q=%Quantity% M=[%Material%] D=[%Destination%] (lengths: %MaterialLen%/%DestinationLen%)`n, %DebugFile%
        }
        
        Pos := Match.Pos[0] + Match.Len[0]
    }
    
    DeliveryCount := Deliveries.MaxIndex()
    if (DeliveryCount = "") {
        DeliveryCount := 0
    }
    FileAppend, Total deliveries found: %DeliveryCount%`n, %DebugFile%
    return Deliveries
}

; Add deliveries directly to GUI ListView
AddDeliveriesToGUI(Deliveries) {
    DebugFile := A_ScriptDir . "\debug_simple.txt"
    FileAppend, `nADDING TO GUI:`n, %DebugFile%
    
    ; Switch to missions tab and mission list view
    Gui, Main:Default
    Gui, Main:ListView, MissionList
    
    ; Get delivery count
    DeliveryCount := Deliveries.MaxIndex()
    if (DeliveryCount = "") {
        DeliveryCount := 0
    }
    
    ; Add each delivery as a separate row (AutoHotkey v1 compatible loop)
    Loop %DeliveryCount% {
        delivery := Deliveries[A_Index]
        
        ; Create simple mission name with timestamp
        FormatTime, TimeString, , HH:mm:ss
        MissionName := "Mission " . TimeString . "." . A_Index
        
        ; Extract values with bracket notation (AutoHotkey v1)
        DeliveryQuantity := delivery["Quantity"]
        DeliveryMaterial := delivery["Material"]
        DeliveryDestination := delivery["Destination"]
        
        ; Add to ListView: Mission|Contractor|Pickup|Deliveries|Total SCU
        LV_Add("", MissionName, "Auto Import", "Unknown", "1", DeliveryQuantity)
        
        FileAppend, Added to GUI: %MissionName% - %DeliveryQuantity% SCU %DeliveryMaterial% to %DeliveryDestination%`n, %DebugFile%
    }
    
    ; Auto-size columns
    Loop 5 {
        LV_ModifyCol(A_Index, "AutoHdr")
    }
    
    ; Update stats manually
    UpdateStatsSimple()
    
    FileAppend, GUI update complete`n, %DebugFile%
}

; Simple stats update
UpdateStatsSimple() {
    Gui, Main:Default
    Gui, Main:ListView, MissionList
    
    TotalMissions := LV_GetCount()
    TotalSCU := 0
    
    ; Sum up SCU from all rows
    Loop %TotalMissions% {
        LV_GetText(SCU, A_Index, 5)  ; Column 5 is Total SCU
        TotalSCU += SCU
    }
    
    ; Update stats display
    GuiControl, Main:, StatsTotal, %TotalMissions%
    GuiControl, Main:, StatsDeliveries, %TotalMissions%
    GuiControl, Main:, StatsSCU, %TotalSCU%
    GuiControl, Main:, StatsContainers, %TotalMissions%
}

CaptureScreenshot(OutputFile) {
    FileDelete, %OutputFile%
    
    ; Validate capture region
    if (CaptureW <= 0 or CaptureH <= 0) {
        return false
    }
    
    ; Ensure variables are numbers
    CaptureX := CaptureX + 0
    CaptureY := CaptureY + 0
    CaptureW := CaptureW + 0
    CaptureH := CaptureH + 0
    
    ; Method 1: Simple PowerShell approach
    OutputFileEscaped := StrReplace(OutputFile, "\", "\\")
    PSCommand := "Add-Type -AssemblyName System.Windows.Forms; "
    PSCommand .= "Add-Type -AssemblyName System.Drawing; "
    PSCommand .= "$bounds = New-Object Drawing.Rectangle(" . CaptureX . "," . CaptureY . "," . CaptureW . "," . CaptureH . "); "
    PSCommand .= "$bmp = New-Object Drawing.Bitmap(" . CaptureW . "," . CaptureH . "); "
    PSCommand .= "$graphics = [Drawing.Graphics]::FromImage($bmp); "
    PSCommand .= "$graphics.CopyFromScreen($bounds.Location, [Drawing.Point]::Empty, $bounds.Size); "
    PSCommand .= "$bmp.Save('" . OutputFileEscaped . "', [Drawing.Imaging.ImageFormat]::Png); "
    PSCommand .= "$graphics.Dispose(); $bmp.Dispose()"
    
    RunWait, powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -Command "%PSCommand%", , Hide
    
    if (FileExist(OutputFile)) {
        return true
    }
    
    ; Method 2: Alternative PowerShell syntax
    PSCommand2 := "[System.Reflection.Assembly]::LoadWithPartialName('System.Drawing'); "
    PSCommand2 .= "[System.Reflection.Assembly]::LoadWithPartialName('System.Windows.Forms'); "
    PSCommand2 .= "$bounds = New-Object System.Drawing.Rectangle(" . CaptureX . "," . CaptureY . "," . CaptureW . "," . CaptureH . "); "
    PSCommand2 .= "$bmp = New-Object System.Drawing.Bitmap(" . CaptureW . "," . CaptureH . "); "
    PSCommand2 .= "$graphics = [System.Drawing.Graphics]::FromImage($bmp); "
    PSCommand2 .= "$graphics.CopyFromScreen(" . CaptureX . "," . CaptureY . ", 0, 0, (New-Object System.Drawing.Size(" . CaptureW . "," . CaptureH . "))); "
    PSCommand2 .= "$bmp.Save('" . OutputFileEscaped . "'); "
    PSCommand2 .= "$graphics.Dispose(); $bmp.Dispose()"
    
    RunWait, powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -Command "%PSCommand2%", , Hide
    
    if (FileExist(OutputFile)) {
        return true
    }
    
    ; Method 3: File-based PowerShell command
    PSFile := A_ScriptDir . "\temp_screenshot.ps1"
    FileDelete, %PSFile%
    
    PSContent := "Add-Type -AssemblyName System.Windows.Forms`n"
    PSContent .= "Add-Type -AssemblyName System.Drawing`n"
    PSContent .= "$bounds = New-Object Drawing.Rectangle(" . CaptureX . "," . CaptureY . "," . CaptureW . "," . CaptureH . ")`n"
    PSContent .= "$bmp = New-Object Drawing.Bitmap(" . CaptureW . "," . CaptureH . ")`n"
    PSContent .= "$graphics = [Drawing.Graphics]::FromImage($bmp)`n"
    PSContent .= "$graphics.CopyFromScreen($bounds.Location, [Drawing.Point]::Empty, $bounds.Size)`n"
    PSContent .= "$bmp.Save('" . OutputFileEscaped . "', [Drawing.Imaging.ImageFormat]::Png)`n"
    PSContent .= "$graphics.Dispose()`n"
    PSContent .= "$bmp.Dispose()"
    
    FileAppend, %PSContent%, %PSFile%
    
    RunWait, powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -File "%PSFile%", , Hide
    FileDelete, %PSFile%
    
    return FileExist(OutputFile)
}

SetCaptureRegion() {
    MsgBox, 4, Set Capture Region, Do you want to select a capture region?`n`nYes: Select manually by dragging`nNo: Use default region (center of screen)
    IfMsgBox Yes
    {
        MsgBox, 64, Instructions, Click and drag to select capture region.`n`nThis will start in 2 seconds...
        Sleep, 2000
        
        ShowStatus("Click and drag to select capture region...")
        
        ; Simple approach: Wait for mouse click, track while dragging
        KeyWait, LButton, D
        MouseGetPos, StartX, StartY
        
        ; Create simple red rectangle overlay
        Gui, RegionBox:New, +AlwaysOnTop +ToolWindow -Caption +E0x20, Region Selection
        Gui, RegionBox:Color, Red
        
        ; Track mouse while button is held down
        Loop {
            ; Check if mouse button is still pressed
            if (!GetKeyState("LButton", "P")) {
                break
            }
            
            ; Get current mouse position
            MouseGetPos, CurrentX, CurrentY
            
            ; Calculate rectangle coordinates
            BoxX := Min(StartX, CurrentX)
            BoxY := Min(StartY, CurrentY) 
            BoxW := Abs(CurrentX - StartX)
            BoxH := Abs(CurrentY - StartY)
            
            ; Update rectangle (only if it has meaningful size)
            if (BoxW > 2 and BoxH > 2) {
                Gui, RegionBox:Show, x%BoxX% y%BoxY% w%BoxW% h%BoxH%
            }
            
            ; Small delay for smooth updates
            Sleep, 5
        }
        
        ; Get final mouse position
        MouseGetPos, EndX, EndY
        
        ; Clean up
        Gui, RegionBox:Destroy
        
        ; Calculate final region
        NewCaptureX := Min(StartX, EndX)
        NewCaptureY := Min(StartY, EndY)
        NewCaptureW := Abs(EndX - StartX)
        NewCaptureH := Abs(EndY - StartY)
        
        ; Validate minimum size
        if (NewCaptureW < 50 or NewCaptureH < 50) {
            MsgBox, 48, Region Too Small, Capture region is too small (minimum 50x50 pixels).`nUsing default region instead.
            SetDefaultRegion()
        } else {
            CaptureX := NewCaptureX
            CaptureY := NewCaptureY
            CaptureW := NewCaptureW
            CaptureH := NewCaptureH
        }
        
        SaveConfig()
        UpdateCaptureRegionDisplay()
        ShowStatus("Capture region set: " . CaptureW . "x" . CaptureH . " at " . CaptureX . "," . CaptureY)
        
        ; Show confirmation
        MsgBox, 64, Region Set, Capture region successfully set!`n`nPosition: %CaptureX%`, %CaptureY%`nSize: %CaptureW% x %CaptureH% pixels`n`nPress F9 to test capture.
    }
    Else
    {
        SetDefaultRegion()
        SaveConfig()
        UpdateCaptureRegionDisplay()
        ShowStatus("Using default capture region: " . CaptureW . "x" . CaptureH)
        
        MsgBox, 64, Default Region, Using default capture region:`n`nPosition: %CaptureX%`, %CaptureY%`nSize: %CaptureW% x %CaptureH% pixels`n`nThis covers the center-right portion of your screen.`nAdjust with F10 if needed.
    }
}

TestCaptureRegion() {
    if (CaptureW = 0 or CaptureH = 0) {
        MsgBox, 48, Error, Please set capture region first using F10
        return
    }
    
    ShowStatus("Testing capture region...")
    
    ; Take test screenshot and show it
    TestFile := A_ScriptDir . "\test_capture.png"
    if (CaptureScreenshot(TestFile)) {
        MsgBox, 64, Test Successful, Test capture successful!`n`nFile saved as: test_capture.png`nOpening the image now...
        
        ; Try to open the image
        Run, "%TestFile%"
        ShowStatus("Test capture successful - image opened")
    } else {
        ShowStatus("Test capture failed")
        
        ; Show debug information
        MsgBox, 16, Test Failed, Test capture failed!`n`nDebug Information:`nCapture Region: %CaptureX%`, %CaptureY% (%CaptureW%x%CaptureH%)`nOutput File: %TestFile%`n`nTroubleshooting:`nâ€¢ Try running as administrator`nâ€¢ Check PowerShell execution policy`nâ€¢ Try a smaller capture region`nâ€¢ Use Show Debug Info button for more details
    }
}

UpdateCaptureRegionDisplay() {
    if (CaptureW > 0 and CaptureH > 0) {
        RegionText := CaptureX . "," . CaptureY . " (" . CaptureW . "x" . CaptureH . ")"
    } else {
        RegionText := "Not Set"
    }
    
    ; Update the capture region text control
    GuiControl, Main:, CaptureRegionText, %RegionText%
}

UpdateTesseractStatus() {
    if (TesseractPath = "") {
        StatusText := "Not Configured - Use Auto-Detect or Browse"
    } else if (!FileExist(TesseractPath)) {
        StatusText := "Path Invalid - File not found"
    } else {
        ; Try to get Tesseract version
        RunWait, "%TesseractPath%" --version > "%A_ScriptDir%\tesseract_version.txt" 2>&1, , Hide
        if (FileExist(A_ScriptDir . "\tesseract_version.txt")) {
            FileRead, VersionText, %A_ScriptDir%\tesseract_version.txt
            FileDelete, %A_ScriptDir%\tesseract_version.txt
            if (InStr(VersionText, "tesseract")) {
                RegExMatch(VersionText, "tesseract\s+([0-9.]+)", Match)
                Version := Match1 ? Match1 : "Unknown"
                StatusText := "Ready - Enhanced Tesseract v" . Version
            } else {
                StatusText := "Ready - Enhanced Tesseract Found"
            }
        } else {
            StatusText := "Ready - Enhanced Tesseract Found"
        }
    }
    
    ; Update the Tesseract status control
    GuiControl, Main:, TesseractStatus, %StatusText%
    
    ; Also update the edit control with current path
    GuiControl, Main:, TesseractPathEdit, %TesseractPath%
}

UpdateAllDisplays() {
    UpdateMissionList()
    UpdateStats()
    UpdateCargoLayout()
    UpdateCaptureRegionDisplay()
    UpdateTesseractStatus()
}

; ===== ENHANCED TEXT PARSING =====
ParseMissionText(Text) {
    Deliveries := Object()
    DeliveryIndex := 1
    
    ; Debug: Save processed text for inspection
    DebugFile := A_ScriptDir . "\debug_ocr_output.txt"
    FileDelete, %DebugFile%
    FileAppend, ORIGINAL OCR OUTPUT:`n%Text%`n`n, %DebugFile%
    
    ; First, extract maximum container size constraint from description
    MaxContainerSize := ExtractMaxContainerSize(Text)
    
    ; Preprocess text to handle OCR spacing issues
    ProcessedText := PreprocessOCRText(Text)
    
    ; Debug: Save processed text
    FileAppend, PROCESSED TEXT:`n%ProcessedText%`n`n, %DebugFile%
    
    ; Split into lines and process each
    Loop, Parse, ProcessedText, `n, `r
    {
        Line := Trim(A_LoopField)
        if (Line = "") {
            continue
        }
        
        ; Debug: Log each line being processed
        FileAppend, PROCESSING LINE: %Line%`n, %DebugFile%
        
        ; UNIVERSAL pattern matching - works for any materials/destinations
        
        ; Pattern 1: "Deliver X/Y SCU of [ANYTHING] to [ANYTHING]" - Universal progress format
        if (RegExMatch(Line, "i)deliver\s*(\d+)\s*/\s*(\d+)\s*scu\s*of\s*([^.!?]+?)\s*to\s*([^.!?]+?)(?:\s*(?:on|in|at)\s|\.|!|\?|$)", Match)) {
            CurrentProgress := Match1
            TotalQuantity := Match2
            RawMaterial := Trim(Match3)
            RawDestination := Trim(Match4)
            Quantity := TotalQuantity - CurrentProgress
            
            ; Universal cleaning - no hardcoded items
            Material := UniversalCleanMaterial(RawMaterial)
            Destination := UniversalCleanDestination(RawDestination)
            
            FileAppend, PATTERN 1 MATCH: %Quantity% SCU of [%Material%] to [%Destination%]`n, %DebugFile%
            
            ProcessResult := ProcessDeliveryLine(Quantity, Material, Destination, MaxContainerSize, Deliveries, DeliveryIndex)
            FileAppend, PATTERN 1 PROCESS RESULT: %ProcessResult%`n, %DebugFile%
            if (ProcessResult) {
                DeliveryIndex++
            }
        }
        ; Pattern 2: "Deliver X SCU of [ANYTHING] to [ANYTHING]" - Universal simple format
        else if (RegExMatch(Line, "i)deliver\s*(\d+)\s*scu\s*of\s*([^.!?]+?)\s*to\s*([^.!?]+?)(?:\s*(?:on|in|at)\s|\.|!|\?|$)", Match)) {
            Quantity := Match1
            RawMaterial := Trim(Match2)
            RawDestination := Trim(Match3)
            
            ; Universal cleaning
            Material := UniversalCleanMaterial(RawMaterial)
            Destination := UniversalCleanDestination(RawDestination)
            
            FileAppend, PATTERN 2 MATCH: %Quantity% SCU of [%Material%] to [%Destination%]`n, %DebugFile%
            
            ProcessResult := ProcessDeliveryLine(Quantity, Material, Destination, MaxContainerSize, Deliveries, DeliveryIndex)
            FileAppend, PATTERN 2 PROCESS RESULT: %ProcessResult%`n, %DebugFile%
            if (ProcessResult) {
                DeliveryIndex++
            }
        }
        ; Pattern 3: Collect pattern - "Collect [ANYTHING] from [ANYWHERE]"
        else if (RegExMatch(Line, "i)collect\s*([^.!?]+?)\s*from\s*([^.!?]+?)(?:\s*(?:on|in|at)\s|\.|!|\?|$)", Match)) {
            RawMaterial := Trim(Match1)
            RawSource := Trim(Match2)
            
            ; For collect missions, we often need to extract quantity from the material
            if (RegExMatch(RawMaterial, "(\d+)\s*scu\s*of\s*(.+)", QtyMatch)) {
                Quantity := QtyMatch1
                Material := UniversalCleanMaterial(QtyMatch2)
            } else {
                ; Default quantity if not specified
                Quantity := 1
                Material := UniversalCleanMaterial(RawMaterial)
            }
            
            Source := UniversalCleanDestination(RawSource)
            
            FileAppend, PATTERN 3 MATCH (COLLECT): %Quantity% SCU of [%Material%] from [%Source%]`n, %DebugFile%
            
            ; Note: For collect missions, we typically deliver to unknown destination
            ProcessResult := ProcessDeliveryLine(Quantity, Material, "Unknown (Collect Mission)", MaxContainerSize, Deliveries, DeliveryIndex)
            FileAppend, PATTERN 3 PROCESS RESULT: %ProcessResult%`n, %DebugFile%
            if (ProcessResult) {
                DeliveryIndex++
            }
        }
        ; Pattern 4: Fallback - Find any number + SCU pattern
        else if (RegExMatch(Line, "i)(\d+)\s*scu\s*(?:of\s*)?([a-z][^.!?]{2,30}?)(?:\s*(?:to|from)\s*([a-z][^.!?]{2,30}?))?", Match)) {
            Quantity := Match1
            RawMaterial := Trim(Match2)
            RawDestination := Trim(Match3)
            
            Material := UniversalCleanMaterial(RawMaterial)
            Destination := RawDestination != "" ? UniversalCleanDestination(RawDestination) : "Unknown"
            
            FileAppend, PATTERN 4 MATCH (FALLBACK): %Quantity% SCU of [%Material%] to [%Destination%]`n, %DebugFile%
            
            ProcessResult := ProcessDeliveryLine(Quantity, Material, Destination, MaxContainerSize, Deliveries, DeliveryIndex)
            FileAppend, PATTERN 4 PROCESS RESULT: %ProcessResult%`n, %DebugFile%
            if (ProcessResult) {
                DeliveryIndex++
            }
        }
    }
    
    ; Debug: Final results
    DeliveryCount := Deliveries.MaxIndex()
    if (DeliveryCount = "") {
        DeliveryCount := 0
    }
    FileAppend, `nFINAL DELIVERY COUNT: %DeliveryCount%`n, %DebugFile%
    
    return Deliveries
}

; Enhanced preprocessing with SMARTER universal separation patterns
PreprocessOCRText(Text) {
    ProcessedText := Text
    
    ; CONSERVATIVE word separation - only add spaces where clearly needed
    ; Only add space when a lowercase letter is followed by uppercase AND it looks like concatenation
    ; Use negative lookahead to avoid breaking common English patterns
    ProcessedText := RegExReplace(ProcessedText, "([a-z])([A-Z])(?![a-z])", "$1 $2")
    
    ; Add space before numbers that follow letters (but not within words like "L3")
    ProcessedText := RegExReplace(ProcessedText, "([a-zA-Z]{2,})(\d)", "$1 $2")
    
    ; Add space after numbers that are followed by letters (like "4SCU" → "4 SCU")
    ProcessedText := RegExReplace(ProcessedText, "(\d)([A-Z][a-z])", "$1 $2")
    
    ; Fix specific OCR concatenations that we know are wrong
    ; Only target obvious concatenations, not break valid words
    ProcessedText := RegExReplace(ProcessedText, "\b(deliver|collect|pickup)([A-Z])", "$1 $2", "i")
    ProcessedText := RegExReplace(ProcessedText, "(\d+)(SCU)([A-Z])", "$1 $2 $3", "i")
    ProcessedText := RegExReplace(ProcessedText, "(SCU)(of)([A-Z])", "$1 $2 $3", "i")
    ProcessedText := RegExReplace(ProcessedText, "\b(to|from)([A-Z][a-z]{2,})", "$1 $2", "i")
    
    ; Fix obvious location concatenations (where we're confident)
    ProcessedText := RegExReplace(ProcessedText, "JacksonSwap", "Jackson Swap", "i")
    ProcessedText := RegExReplace(ProcessedText, "PatchCity", "Patch City", "i")
    ProcessedText := RegExReplace(ProcessedText, "SunsetMesa", "Sunset Mesa", "i")
    
    ; Clean up multiple spaces
    ProcessedText := RegExReplace(ProcessedText, "\s+", " ")
    ProcessedText := Trim(ProcessedText)
    
    return ProcessedText
}

; Extract maximum container size from mission description - UNIVERSAL approach
ExtractMaxContainerSize(Text) {
    MaxSize := 32  ; Default to largest container if no constraint found
    
    ; Debug: Log what we're searching in
    DebugFile := A_ScriptDir . "\debug_ocr_output.txt"
    FileAppend, `n=== CONTAINER SIZE DETECTION ===`n, %DebugFile%
    FileAppend, Searching for container size in: %Text%`n, %DebugFile%
    
    ; Pattern 1: "X SCU or smaller" (spaced)
    if (RegExMatch(Text, "i)(\d+)\s*scu\s+or\s+smaller", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 1: %MaxSize% SCU (or smaller)`n, %DebugFile%
    }
    ; Pattern 2: "containers will be X SCU in size" (spaced)
    else if (RegExMatch(Text, "i)containers?\s+will\s+be\s+(\d+)\s*scu\s+in\s+size", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 2: %MaxSize% SCU (will be X SCU in size)`n, %DebugFile%
    }
    ; Pattern 3: "containers up to X SCU in size" (spaced)
    else if (RegExMatch(Text, "i)containers?\s+up\s+to\s+(\d+)\s*scu\s+in\s+size", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 3: %MaxSize% SCU (up to X SCU in size)`n, %DebugFile%
    }
    ; Pattern 4: "containersupto X SCU" (concatenated - OCR artifact)
    else if (RegExMatch(Text, "i)containersupto\s*(\d+)\s*scu", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 4: %MaxSize% SCU (concatenated containersupto)`n, %DebugFile%
    }
    ; Pattern 5: "containers up to X SCU" (partial spacing)
    else if (RegExMatch(Text, "i)containers?\s*up\s*to\s*(\d+)\s*scu", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 5: %MaxSize% SCU (partial spacing)`n, %DebugFile%
    }
    ; Pattern 6: "handle containers up to X SCU"
    else if (RegExMatch(Text, "i)handle\s*containers?\s*up\s*to\s*(\d+)\s*scu", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 6: %MaxSize% SCU (handle containers up to)`n, %DebugFile%
    }
    ; Pattern 7: "canhandlecontainersupto X SCU" (fully concatenated)
    else if (RegExMatch(Text, "i)canhandlecontainersupto\s*(\d+)\s*scu", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 7: %MaxSize% SCU (fully concatenated)`n, %DebugFile%
    }
    ; Pattern 8: Any "up to X SCU" phrase
    else if (RegExMatch(Text, "i)up\s*to\s*(\d+)\s*scu", Match)) {
        MaxSize := Match1
        FileAppend, FOUND Pattern 8: %MaxSize% SCU (generic up to X SCU)`n, %DebugFile%
    }
    else {
        FileAppend, NO PATTERN MATCHED - Using default: %MaxSize% SCU`n, %DebugFile%
    }
    
    FileAppend, FINAL MAX CONTAINER SIZE: %MaxSize% SCU`n, %DebugFile%
    return MaxSize
}

; UNIVERSAL cleaning functions - work for any materials/destinations
UniversalCleanMaterial(RawMaterial) {
    Material := Trim(RawMaterial)
    
    ; Remove common prefixes that OCR adds
    Material := RegExReplace(Material, "^(of\s+|the\s+)", "", "i")
    
    ; Remove trailing punctuation and noise
    Material := RegExReplace(Material, "[.,;:!?]+$", "")
    
    ; Remove trailing location references that got mixed in
    Material := RegExReplace(Material, "\s+(on|in|at|from|to)\s+[a-z\s]+$", "", "i")
    
    ; Clean up internal spacing
    Material := RegExReplace(Material, "\s+", " ")
    Material := Trim(Material)
    
    ; Convert to title case for consistency
    StringUpper, Material, Material, T
    
    return Material
}

UniversalCleanDestination(RawDestination) {
    Destination := Trim(RawDestination)
    
    ; Universal boundary detection - stop at common sentence patterns
    ; Stop at periods followed by capital letters (new sentence)
    Destination := RegExReplace(Destination, "\.\s*[A-Z].*$", "")
    
    ; Stop at words that typically start mission descriptions
    Destination := RegExReplace(Destination, "(?i)\b(need|should|credits|just|thanks|any|this|the\s+(?:mission|contract|job)|can\s+be|drop[\s-]?off|pick[\s-]?up).*$", "")
    
    ; Stop at phrases that indicate description text
    Destination := RegExReplace(Destination, "(?i)\b(straightforward|easy\s+enough|as\s+long\s+as|pilot|haul|going|freight|elevator|containers?\s+up\s+to).*$", "")
    
    ; Remove trailing location qualifiers
    Destination := RegExReplace(Destination, "\s+(on|in|at)\s+[a-z\s]+$", "", "i")
    
    ; Remove trailing punctuation
    Destination := RegExReplace(Destination, "[.,;:!?]+$", "")
    
    ; Clean up spacing
    Destination := RegExReplace(Destination, "\s+", " ")
    Destination := Trim(Destination)
    
    ; Truncate if unreasonably long (likely description text)
    if (StrLen(Destination) > 40) {
        Destination := SubStr(Destination, 1, 40)
        Destination := Trim(Destination)
    }
    
    return Destination
}

; Process and validate a delivery line - UNIVERSAL approach
ProcessDeliveryLine(Quantity, Material, Destination, MaxContainerSize, ByRef Deliveries, Index) {
    ; Debug: Log input values
    DebugFile := A_ScriptDir . "\debug_ocr_output.txt"
    FileAppend, PROCESSING DELIVERY: Qty=%Quantity%, Mat=[%Material%], Dest=[%Destination%]`n, %DebugFile%
    
    ; Validate quantity range
    if (Quantity < 1 or Quantity > 500) {
        FileAppend, REJECTED: Invalid quantity (%Quantity%)`n, %DebugFile%
        return false
    }
    
    ; Validate material length and content
    if (StrLen(Material) < 2) {
        FileAppend, REJECTED: Material too short [%Material%]`n, %DebugFile%
        return false
    }
    
    ; Check for obviously invalid materials (description words)
    if (RegExMatch(Material, "(?i)\b(need|should|pilot|haul|freight|elevator|container|credits|easy|straightforward)\b")) {
        FileAppend, REJECTED: Material contains description words [%Material%]`n, %DebugFile%
        return false
    }
    
    ; Validate destination length and content
    if (StrLen(Destination) < 3) {
        FileAppend, REJECTED: Destination too short [%Destination%]`n, %DebugFile%
        return false
    }
    
    ; Check for obviously invalid destinations (description text)
    if (RegExMatch(Destination, "(?i)\b(need|should|pilot|haul|freight|elevator|container|credits|easy|straightforward|going|drop|pick)\b")) {
        FileAppend, REJECTED: Destination contains description words [%Destination%]`n, %DebugFile%
        return false
    }
    
    ; Create delivery object
    DeliveryObj := Object()
    DeliveryObj.Quantity := Quantity
    DeliveryObj.Material := Material
    DeliveryObj.Destination := Destination
    DeliveryObj.MaxContainerSize := MaxContainerSize
    
    Deliveries[Index] := DeliveryObj
    
    FileAppend, ACCEPTED: %Quantity% SCU of [%Material%] to [%Destination%] (Max container: %MaxContainerSize% SCU)`n, %DebugFile%
    return true
}

; ===== GUI UPDATE FUNCTIONS =====
UpdateMissionList() {
    Gui, Main:Default
    Gui, Main:ListView, MissionList
    LV_Delete()
    
    MaxIndex := Missions.MaxIndex()
    if (MaxIndex = "") {
        MaxIndex := 0
    }
    
    Loop %MaxIndex%
    {
        Mission := Missions[A_Index]
        if (IsObject(Mission)) {
            DeliveryCount := 0
            TotalSCU := 0
            
            DeliveryMax := Mission.Deliveries.MaxIndex()
            if (DeliveryMax != "") {
                DeliveryCount := DeliveryMax
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        TotalSCU += Delivery.Quantity
                    }
                }
            }
            
            LV_Add("", Mission.Name, Mission.Contractor, Mission.Pickup, DeliveryCount, TotalSCU)
        }
    }
    
    ; Auto-size columns
    Loop 5 {
        LV_ModifyCol(A_Index, "AutoHdr")
    }
}

UpdateStats() {
    TotalMissions := 0
    TotalDeliveries := 0
    TotalSCU := 0
    TotalContainers := 0
    
    MaxIndex := Missions.MaxIndex()
    if (MaxIndex = "") {
        MaxIndex := 0
    }
    
    Loop %MaxIndex%
    {
        Mission := Missions[A_Index]
        if (IsObject(Mission)) {
            TotalMissions++
            
            DeliveryMax := Mission.Deliveries.MaxIndex()
            if (DeliveryMax != "") {
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        TotalDeliveries++
                        TotalSCU += Delivery.Quantity
                        
                        ; Use delivery-specific max container size if available
                        DeliveryMaxSize := Delivery.MaxContainerSize ? Delivery.MaxContainerSize : 32
                        TotalContainers += CalculateContainerCount(Delivery.Quantity, DeliveryMaxSize)
                    }
                }
            }
        }
    }
    
    ; Update stats using control names
    GuiControl, Main:, StatsTotal, %TotalMissions%
    GuiControl, Main:, StatsDeliveries, %TotalDeliveries%
    GuiControl, Main:, StatsSCU, %TotalSCU%
    GuiControl, Main:, StatsContainers, %TotalContainers%
}

CalculateContainerCount(SCU, MaxSize := 32) {
    Containers := 0
    Remaining := SCU
    
    ; Container sizes: 32, 8, 4, 2, 1 (but respect MaxSize constraint)
    AllSizes := Object()
    AllSizes[1] := 32
    AllSizes[2] := 8
    AllSizes[3] := 4
    AllSizes[4] := 2
    AllSizes[5] := 1
    
    ; Filter sizes to only include those <= MaxSize
    ValidSizes := Object()
    ValidIndex := 1
    Loop 5 {
        Size := AllSizes[A_Index]
        if (Size <= MaxSize) {
            ValidSizes[ValidIndex] := Size
            ValidIndex++
        }
    }
    
    ; Calculate containers using valid sizes
    ValidMax := ValidSizes.MaxIndex()
    if (ValidMax != "") {
        Loop %ValidMax% {
            Size := ValidSizes[A_Index]
            Count := Floor(Remaining / Size)
            Containers += Count
            Remaining -= Count * Size
        }
    }
    
    return Containers
}

UpdateCargoLayout() {
    ; Consolidate deliveries by destination
    Consolidated := Object()
    ConsolidatedIndex := 1
    
    MaxIndex := Missions.MaxIndex()
    if (MaxIndex = "") {
        MaxIndex := 0
    }
    
    Loop %MaxIndex%
    {
        Mission := Missions[A_Index]
        if (IsObject(Mission)) {
            DeliveryMax := Mission.Deliveries.MaxIndex()
            if (DeliveryMax != "") {
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        Dest := NormalizeDestination(Delivery.Destination)
                        Key := Dest . "|" . Delivery.Material
                        DeliveryMaxSize := Delivery.MaxContainerSize ? Delivery.MaxContainerSize : 32
                        
                        ; Check if this combination already exists
                        Found := false
                        ConMax := Consolidated.MaxIndex()
                        if (ConMax != "") {
                            Loop %ConMax%
                            {
                                ExistingKey := Consolidated[A_Index].Destination . "|" . Consolidated[A_Index].Material
                                if (ExistingKey = Key) {
                                    Consolidated[A_Index].Quantity += Delivery.Quantity
                                    ; Use the most restrictive container size constraint
                                    if (DeliveryMaxSize < Consolidated[A_Index].MaxContainerSize) {
                                        Consolidated[A_Index].MaxContainerSize := DeliveryMaxSize
                                    }
                                    Found := true
                                    break
                                }
                            }
                        }
                        
                        if (!Found) {
                            NewItem := Object()
                            NewItem.Destination := Dest
                            NewItem.Material := Delivery.Material
                            NewItem.Quantity := Delivery.Quantity
                            NewItem.MaxContainerSize := DeliveryMaxSize
                            Consolidated[ConsolidatedIndex] := NewItem
                            ConsolidatedIndex++
                        }
                    }
                }
            }
        }
    }
    
    ; Group by destination
    DestGroups := Object()
    DestIndex := 1
    
    ConMax := Consolidated.MaxIndex()
    if (ConMax = "") {
        ConMax := 0
    }
    
    Loop %ConMax%
    {
        Item := Consolidated[A_Index]
        if (IsObject(Item)) {
            Dest := Item.Destination
            
            ; Find or create destination group
            FoundGroup := 0
            GroupMax := DestGroups.MaxIndex()
            if (GroupMax != "") {
                Loop %GroupMax%
                {
                    if (DestGroups[A_Index].Destination = Dest) {
                        FoundGroup := A_Index
                        break
                    }
                }
            }
            
            if (FoundGroup = 0) {
                ; Create new group
                NewGroup := Object()
                NewGroup.Destination := Dest
                NewGroup.Materials := Object()
                NewGroup.Materials[1] := Item
                DestGroups[DestIndex] := NewGroup
                DestIndex++
            } else {
                ; Add to existing group
                MatMax := DestGroups[FoundGroup].Materials.MaxIndex()
                if (MatMax = "") {
                    MatMax := 0
                }
                DestGroups[FoundGroup].Materials[MatMax + 1] := Item
            }
        }
    }
    
    ; Generate layout text
    LayoutText := "=== OPTIMIZED CARGO BAY LAYOUT ===`n`n"
    MaterialSummary := "=== MATERIAL SUMMARY ===`n`n"
    
    MaterialTotals := Object()
    MaterialIndex := 1
    
    GroupMax := DestGroups.MaxIndex()
    if (GroupMax = "") {
        LayoutText .= "No missions loaded. Press F9 to capture missions or add manual entries.`n"
    } else {
        Loop %GroupMax%
        {
            Group := DestGroups[A_Index]
            if (IsObject(Group)) {
                DestSCU := 0
                MatMax := Group.Materials.MaxIndex()
                if (MatMax != "") {
                    Loop %MatMax%
                    {
                        Material := Group.Materials[A_Index]
                        if (IsObject(Material)) {
                            DestSCU += Material.Quantity
                        }
                    }
                }
                
                LayoutText .= "[DESTINATION] " . Group.Destination . " (" . DestSCU . " SCU total)`n"
                LayoutText .= "----------------------------------------`n"
                
                if (MatMax != "") {
                    Loop %MatMax%
                    {
                        Material := Group.Materials[A_Index]
                        if (IsObject(Material)) {
                            Containers := CalculateOptimalContainers(Material.Quantity, Material.MaxContainerSize)
                            ContainerText := ""
                            
                            ContMax := Containers.MaxIndex()
                            if (ContMax != "") {
                                Loop %ContMax%
                                {
                                    Container := Containers[A_Index]
                                    if (IsObject(Container)) {
                                        if (ContainerText != "") {
                                            ContainerText .= ", "
                                        }
                                        ContainerText .= Container.Count . "x " . Container.Size . " SCU"
                                    }
                                }
                            }
                            
                            LayoutText .= Material.Material . " (" . Material.Quantity . " SCU): " . ContainerText . "`n"
                            
                            ; Add to material totals
                            Found := false
                            MatTotalMax := MaterialTotals.MaxIndex()
                            if (MatTotalMax != "") {
                                Loop %MatTotalMax%
                                {
                                    if (MaterialTotals[A_Index].Material = Material.Material) {
                                        MaterialTotals[A_Index].Quantity += Material.Quantity
                                        ; Use most restrictive container size
                                        if (Material.MaxContainerSize < MaterialTotals[A_Index].MaxContainerSize) {
                                            MaterialTotals[A_Index].MaxContainerSize := Material.MaxContainerSize
                                        }
                                        Found := true
                                        break
                                    }
                                }
                            }
                            
                            if (!Found) {
                                NewTotal := Object()
                                NewTotal.Material := Material.Material
                                NewTotal.Quantity := Material.Quantity
                                NewTotal.MaxContainerSize := Material.MaxContainerSize
                                MaterialTotals[MaterialIndex] := NewTotal
                                MaterialIndex++
                            }
                        }
                    }
                }
                LayoutText .= "`n"
            }
        }
    }
    
    ; Generate material summary
    MatTotalMax := MaterialTotals.MaxIndex()
    if (MatTotalMax != "") {
        Loop %MatTotalMax%
        {
            Total := MaterialTotals[A_Index]
            if (IsObject(Total)) {
                Containers := CalculateOptimalContainers(Total.Quantity, Total.MaxContainerSize)
                ContainerText := ""
                
                ContMax := Containers.MaxIndex()
                if (ContMax != "") {
                    Loop %ContMax%
                    {
                        Container := Containers[A_Index]
                        if (IsObject(Container)) {
                            if (ContainerText != "") {
                                ContainerText .= ", "
                            }
                            ContainerText .= Container.Count . "x " . Container.Size . " SCU"
                        }
                    }
                }
                
                MaterialSummary .= Total.Material . ": " . Total.Quantity . " SCU (" . ContainerText . ")`n"
            }
        }
    }
    
    ; Update the edit controls
    GuiControl, Main:, CargoLayout, %LayoutText%
    GuiControl, Main:, MaterialSummary, %MaterialSummary%
}

CalculateOptimalContainers(SCU, MaxSize := 32) {
    Containers := Object()
    Remaining := SCU
    
    ; All possible container sizes
    AllSizes := Object()
    AllSizes[1] := 32
    AllSizes[2] := 8
    AllSizes[3] := 4
    AllSizes[4] := 2
    AllSizes[5] := 1
    
    ; Filter to only use containers <= MaxSize
    ValidSizes := Object()
    ValidIndex := 1
    Loop 5 {
        Size := AllSizes[A_Index]
        if (Size <= MaxSize) {
            ValidSizes[ValidIndex] := Size
            ValidIndex++
        }
    }
    
    ContainerIndex := 1
    ValidMax := ValidSizes.MaxIndex()
    if (ValidMax != "") {
        Loop %ValidMax% {
            Size := ValidSizes[A_Index]
            Count := Floor(Remaining / Size)
            if (Count > 0) {
                Container := Object()
                Container.Size := Size
                Container.Count := Count
                Containers[ContainerIndex] := Container
                ContainerIndex++
                Remaining -= Count * Size
            }
        }
    }
    
    return Containers
}

NormalizeDestination(Dest) {
    Normalized := Trim(Dest)
    
    ; Remove common suffixes
    Normalized := RegExReplace(Normalized, "\s+(?:on|in|at)\s+\w+$", "")
    Normalized := RegExReplace(Normalized, "[.,;]+$", "")
    
    ; Fix OCR errors
    StringReplace, Normalized, Normalized, HOPC, HDPC, All
    StringReplace, Normalized, Normalized, CASILLO, CASSILLO, All
    StringReplace, Normalized, Normalized, TRESSIER, TRESSLER, All
    
    return Normalized
}

; ===== DATA PERSISTENCE =====
SaveMissions() {
    JSONText := "["
    
    MissionCount := 0
    MaxIndex := Missions.MaxIndex()
    if (MaxIndex = "") {
        MaxIndex := 0
    }
    
    Loop %MaxIndex%
    {
        Mission := Missions[A_Index]
        if (IsObject(Mission)) {
            MissionCount++
        }
    }
    
    CurrentIndex := 0
    Loop %MaxIndex%
    {
        Mission := Missions[A_Index]
        if (IsObject(Mission)) {
            CurrentIndex++
            if (CurrentIndex > 1) {
                JSONText .= ","
            }
            
            JSONText .= "{"
            JSONText .= """ID"":" . Mission.ID . ","
            JSONText .= """Name"":""" . EscapeJSON(Mission.Name) . ""","
            JSONText .= """Contractor"":""" . EscapeJSON(Mission.Contractor) . ""","
            JSONText .= """Pickup"":""" . EscapeJSON(Mission.Pickup) . ""","
            JSONText .= """Deliveries"":["
            
            DeliveryCount := 0
            DeliveryMax := Mission.Deliveries.MaxIndex()
            if (DeliveryMax != "") {
                DeliveryCount := DeliveryMax
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        DeliveryCount++
                    }
                }
            }
            
            CurrentDelivery := 0
            if (DeliveryMax != "") {
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        CurrentDelivery++
                        if (CurrentDelivery > 1) {
                            JSONText .= ","
                        }
                        JSONText .= "{"
                        JSONText .= """Quantity"":" . Delivery.Quantity . ","
                        JSONText .= """Material"":""" . EscapeJSON(Delivery.Material) . ""","
                        JSONText .= """Destination"":""" . EscapeJSON(Delivery.Destination) . ""","
                        MaxContainerSize := Delivery.MaxContainerSize ? Delivery.MaxContainerSize : 32
                        JSONText .= """MaxContainerSize"":" . MaxContainerSize
                        JSONText .= "}"
                    }
                }
            }
            
            JSONText .= "]"
            JSONText .= "}"
        }
    }
    
    JSONText .= "]"
    
    FileDelete, %DataFile%
    FileAppend, %JSONText%, %DataFile%
}

LoadMissions() {
    if (!FileExist(DataFile)) {
        return
    }
    
    FileRead, JSONText, %DataFile%
    if (JSONText = "" or JSONText = "[]") {
        return
    }
    
    ; Basic JSON parsing - for now just initialize empty missions
    ; This could be enhanced with proper JSON parsing in the future
    Missions := Object()
}

EscapeJSON(Text) {
    StringReplace, Text, Text, \, \\, All
    StringReplace, Text, Text, ", \", All
    StringReplace, Text, Text, `n, \n, All
    StringReplace, Text, Text, `r, \r, All
    return Text
}

; ===== MANUAL ENTRY DIALOG =====
ShowManualEntryDialog() {
    ; Declare all GUI control variables as global (required in AutoHotkey v1)
    global EntryMissionName, EntryContractor, EntryPickup, EntryMaxContainerSize
    global EntryDeliveryList, EntryQuantity, EntryMaterial, EntryDestination
    
    Gui, Entry:New, +ToolWindow, Add Mission Manually
    
    Gui, Entry:Add, Text, x10 y10 w100 h20, Mission Name:
    Gui, Entry:Add, Edit, x10 y30 w300 h20 vEntryMissionName
    
    Gui, Entry:Add, Text, x10 y60 w100 h20, Contractor:
    Gui, Entry:Add, Edit, x10 y80 w300 h20 vEntryContractor
    
    Gui, Entry:Add, Text, x10 y110 w100 h20, Pickup Location:
    Gui, Entry:Add, Edit, x10 y130 w300 h20 vEntryPickup
    
    Gui, Entry:Add, Text, x10 y160 w120 h20, Max Container Size:
    Gui, Entry:Add, DropDownList, x130 y160 w80 h20 vEntryMaxContainerSize, 1|2|4|8|32||
    Gui, Entry:Add, Text, x220 y160 w90 h20, SCU (default: 32)
    
    Gui, Entry:Add, Text, x10 y190 w100 h20, Deliveries:
    Gui, Entry:Add, ListView, x10 y210 w300 h120 Grid vEntryDeliveryList, Quantity|Material|Destination
    
    Gui, Entry:Add, Text, x10 y340 w60 h20, Quantity:
    Gui, Entry:Add, Edit, x70 y340 w60 h20 vEntryQuantity
    Gui, Entry:Add, Text, x140 y340 w60 h20, Material:
    Gui, Entry:Add, Edit, x200 y340 w110 h20 vEntryMaterial
    Gui, Entry:Add, Text, x10 y370 w60 h20, Destination:
    Gui, Entry:Add, Edit, x70 y370 w240 h20 vEntryDestination
    Gui, Entry:Add, Button, x250 y400 w60 h25 gAddEntryDelivery, Add
    
    Gui, Entry:Add, Button, x10 y430 w80 h30 gSaveEntryMission, Save Mission
    Gui, Entry:Add, Button, x100 y430 w80 h30 gCancelEntry, Cancel
    
    ; Set default max container size to 32
    GuiControl, Entry:Choose, EntryMaxContainerSize, 5
    
    Gui, Entry:Show, w320 h470
    
    CurrentDeliveries := Object()
    
    return
    
    AddEntryDelivery:
        Gui, Entry:Submit, NoHide
        
        if (EntryQuantity = "" or EntryMaterial = "" or EntryDestination = "") {
            MsgBox, 48, Error, Please fill in all fields
            return
        }
        
        if (EntryQuantity < 1 or EntryQuantity > 200) {
            MsgBox, 48, Error, Quantity must be between 1 and 200
            return
        }
        
        ; Get the selected max container size (AutoHotkey v1 compatible)
        MaxSizeOptions := Object()
        MaxSizeOptions[1] := "1"
        MaxSizeOptions[2] := "2"
        MaxSizeOptions[3] := "4"
        MaxSizeOptions[4] := "8"
        MaxSizeOptions[5] := "32"
        SelectedMaxSize := MaxSizeOptions[EntryMaxContainerSize]
        
        Delivery := Object()
        Delivery.Quantity := EntryQuantity
        Delivery.Material := EntryMaterial
        Delivery.Destination := EntryDestination
        Delivery.MaxContainerSize := SelectedMaxSize
        
        DeliveryIndex := CurrentDeliveries.MaxIndex()
        if (DeliveryIndex = "") {
            DeliveryIndex := 0
        }
        CurrentDeliveries[DeliveryIndex + 1] := Delivery
        
        Gui, Entry:Default
        Gui, Entry:ListView, EntryDeliveryList
        LV_Add("", EntryQuantity, EntryMaterial, EntryDestination)
        
        ; Clear the input fields
        GuiControl, Entry:, EntryQuantity,
        GuiControl, Entry:, EntryMaterial,
        GuiControl, Entry:, EntryDestination,
    return
    
    SaveEntryMission:
        Gui, Entry:Submit, NoHide
        
        DeliveryCount := 0
        DeliveryMax := CurrentDeliveries.MaxIndex()
        if (DeliveryMax != "") {
            DeliveryCount := DeliveryMax
        }
        
        if (EntryMissionName = "" or DeliveryCount = 0) {
            MsgBox, 48, Error, Please provide mission name and at least one delivery
            return
        }
        
        NewMission := Object()
        NewMission.ID := MissionId
        NewMission.Name := EntryMissionName
        NewMission.Contractor := EntryContractor
        NewMission.Pickup := EntryPickup
        NewMission.Deliveries := CurrentDeliveries
        MissionId++
        
        MaxIndex := Missions.MaxIndex()
        if (MaxIndex = "") {
            MaxIndex := 0
        }
        Missions[MaxIndex + 1] := NewMission
        
        UpdateAllDisplays()
        SaveMissions()
        
        Gui, Entry:Destroy
        ShowStatus("Manual mission added successfully")
    return
    
    CancelEntry:
    EntryGuiClose:
    EntryGuiEscape:
        Gui, Entry:Destroy
    return
}

; ===== IMPORT/EXPORT =====
ExportMissions() {
    FileSelectFile, ExportPath, S16, %A_ScriptDir%\export.json, Export Missions, JSON Files (*.json)
    if (ExportPath = "") {
        return
    }
    
    if (!InStr(ExportPath, ".")) {
        ExportPath .= ".json"
    }
    
    ; Check if we have missions to export
    MissionCount := 0
    MaxIndex := Missions.MaxIndex()
    if (MaxIndex != "") {
        Loop %MaxIndex% {
            Mission := Missions[A_Index]
            if (IsObject(Mission)) {
                MissionCount++
            }
        }
    }
    
    if (MissionCount = 0) {
        MsgBox, 48, No Data, No missions to export
        return
    }
    
    ; Create export data
    FormatTime, ExportTime, , yyyy-MM-dd HH:mm:ss
    ExportData := "{"
    ExportData .= """exportedAt"":""" . ExportTime . ""","
    ExportData .= """version"":""3.1"","
    ExportData .= """missions"":["
    
    CurrentIndex := 0
    Loop %MaxIndex%
    {
        Mission := Missions[A_Index]
        if (IsObject(Mission)) {
            CurrentIndex++
            if (CurrentIndex > 1) {
                ExportData .= ","
            }
            
            ExportData .= "{"
            ExportData .= """name"":""" . EscapeJSON(Mission.Name) . ""","
            ExportData .= """contractor"":""" . EscapeJSON(Mission.Contractor) . ""","
            ExportData .= """pickup"":""" . EscapeJSON(Mission.Pickup) . ""","
            ExportData .= """deliveries"":["
            
            DeliveryCount := 0
            DeliveryMax := Mission.Deliveries.MaxIndex()
            if (DeliveryMax != "") {
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        DeliveryCount++
                    }
                }
            }
            
            CurrentDelivery := 0
            if (DeliveryMax != "") {
                Loop %DeliveryMax%
                {
                    Delivery := Mission.Deliveries[A_Index]
                    if (IsObject(Delivery)) {
                        CurrentDelivery++
                        if (CurrentDelivery > 1) {
                            ExportData .= ","
                        }
                        ExportData .= "{"
                        ExportData .= """quantity"":" . Delivery.Quantity . ","
                        ExportData .= """material"":""" . EscapeJSON(Delivery.Material) . ""","
                        ExportData .= """destination"":""" . EscapeJSON(Delivery.Destination) . ""","
                        MaxContainerSize := Delivery.MaxContainerSize ? Delivery.MaxContainerSize : 32
                        ExportData .= """maxContainerSize"":" . MaxContainerSize
                        ExportData .= "}"
                    }
                }
            }
            
            ExportData .= "]"
            ExportData .= "}"
        }
    }
    
    ExportData .= "]"
    ExportData .= "}"
    
    FileDelete, %ExportPath%
    FileAppend, %ExportData%, %ExportPath%
    
    if (FileExist(ExportPath)) {
        MsgBox, 64, Export Complete, Successfully exported %MissionCount% missions to:`n%ExportPath%
    } else {
        MsgBox, 16, Export Failed, Failed to write export file:`n%ExportPath%
    }
}

ImportMissions() {
    FileSelectFile, ImportPath, 1, %A_ScriptDir%, Import Missions, JSON Files (*.json)
    if (ImportPath = "") {
        return
    }
    
    if (!FileExist(ImportPath)) {
        MsgBox, 16, Error, File not found
        return
    }
    
    MsgBox, 4, Confirm Import, This will add missions from the file to your current list.`n`nContinue?
    IfMsgBox No
        return
    
    FileRead, ImportData, %ImportPath%
    if (ImportData = "") {
        MsgBox, 16, Error, Failed to read file
        return
    }
    
    ; Basic import parsing (simplified)
    ; In a real implementation, you'd want proper JSON parsing
    MsgBox, 64, Import, Import functionality is basic in this version.`nPlease use manual entry for now.
}

; ===== UTILITY FUNCTIONS =====
ShowMainGUI() {
    Gui, Main:Show
}

ShowStatus(Message) {
    ; Update status in title bar
    WinSetTitle, Star Citizen Cargo Manager - Enhanced Tesseract OCR, , Star Citizen Cargo Manager - Enhanced Tesseract OCR - %Message%
    
    ; Reset title after 3 seconds
    SetTimer, ResetTitle, 3000
}

ResetTitle:
    SetTimer, ResetTitle, Off
    WinSetTitle, Star Citizen Cargo Manager - Enhanced Tesseract OCR, , Star Citizen Cargo Manager - Enhanced Tesseract OCR
return

ShowHelp() {
    HelpText := "Star Citizen Cargo Manager v3.1 - Enhanced Tesseract Edition`n"
    HelpText .= "====================================`n`n"
    HelpText .= "RECENT IMPROVEMENTS:`n"
    HelpText .= "â€¢ Enhanced OCR preprocessing with image scaling`n"
    HelpText .= "â€¢ Multiple PSM mode attempts for better accuracy`n"
    HelpText .= "â€¢ Aggressive text cleaning and word separation`n"
    HelpText .= "â€¢ Star Citizen specific vocabulary fixes`n"
    HelpText .= "â€¢ Debug output saved to debug_ocr_output.txt`n`n"
    HelpText .= "SETUP:`n"
    HelpText .= "1. Download and install Tesseract OCR`n"
    HelpText .= "2. Use Auto-Detect or browse to tesseract.exe in Settings`n"
    HelpText .= "3. Set capture region with F10`n`n"
    HelpText .= "TROUBLESHOOTING:`n"
    HelpText .= "â€¢ Check debug_ocr_output.txt for OCR analysis`n"
    HelpText .= "â€¢ Ensure capture region covers only mission text area`n"
    HelpText .= "â€¢ Try different capture regions if parsing fails`n"
    HelpText .= "â€¢ Ensure text is clearly visible (no overlapping UI)`n`n"
    HelpText .= "HOTKEYS:`n"
    HelpText .= "F9  - Capture mission screen`n"
    HelpText .= "F10 - Set capture region`n"
    HelpText .= "F11 - Show main window`n"
    HelpText .= "F12 - Show this help`n`n"
    
    MsgBox, 64, Help, %HelpText%
}

; Initialize
ShowMainGUI()

; Cleanup on exit
OnExit:
    SaveMissions()
    SaveConfig()
ExitApp
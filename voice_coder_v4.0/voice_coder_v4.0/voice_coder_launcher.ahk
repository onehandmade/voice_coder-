#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
SetKeyDelay(-1, -1)   ; no pause between typed characters

; ============================================================
; Voice Coder launcher (with its own window)
;   - starts voice_coder_server.py (Python, localhost only)
;   - opens voice_coder.html in its own app window (Chrome or Edge)
;   - types recognized text into whatever window has focus
;   - window: engine, language, local model, hotkeys, spoken-command list
;   - topmost click-through HUD, toggle hotkey, emergency kill switch
; Keep the three files in one folder. Settings are saved in voice_coder.ini.
; ============================================================

global PORT := 8765
global BASE := "http://127.0.0.1:" PORT
global INI := A_ScriptDir "\voice_coder.ini"
global SERVER := A_ScriptDir "\voice_coder_server.py"
global MODELS := ["tiny", "base", "small", "medium", "large-v3"]
; Languages: [Whisper code, name, Google speech code]. Managed in the Languages tab and
; stored in voice_languages.txt by the server; this is only the starting list.
global LANGS := [["en", "English", "en-US"], ["hu", "Magyar", "hu-HU"]]
; Ready-made choices for the Languages tab: [code, name, Google speech code]
global PRESETS := [["de", "Deutsch", "de-DE"], ["fr", "Français", "fr-FR"], ["es", "Español", "es-ES"]
    , ["it", "Italiano", "it-IT"], ["pt", "Português", "pt-PT"], ["nl", "Nederlands", "nl-NL"]
    , ["pl", "Polski", "pl-PL"], ["cs", "Čeština", "cs-CZ"], ["sk", "Slovenčina", "sk-SK"]
    , ["ro", "Română", "ro-RO"], ["hr", "Hrvatski", "hr-HR"], ["sl", "Slovenščina", "sl-SI"]
    , ["sr", "Српски", "sr-RS"], ["bg", "Български", "bg-BG"], ["uk", "Українська", "uk-UA"]
    , ["ru", "Русский", "ru-RU"], ["tr", "Türkçe", "tr-TR"], ["sv", "Svenska", "sv-SE"]
    , ["da", "Dansk", "da-DK"], ["no", "Norsk", "nb-NO"], ["fi", "Suomi", "fi-FI"]
    , ["el", "Ελληνικά", "el-GR"], ["he", "עברית", "he-IL"], ["ar", "العربية", "ar-SA"]
    , ["hi", "हिन्दी", "hi-IN"], ["ja", "日本語", "ja-JP"], ["ko", "한국어", "ko-KR"], ["zh", "中文", "zh-CN"]]
; Engines: [key, name]. The voice window sends the real list (including engines/*.js files).
global ENGINES := [["google", "Google (browser speech, online)"], ["local", "Local (faster-whisper)"]]
global lastEngineList := ""
global lastOptions := ""
global serverPid := 0
global browserPid := 0
global startedServer := false
global typingOn := true
global lastEngine := ""
global lastLang := ""
global activeToggle := ""
global activeKill := ""
global hud := 0
global hudText := 0

if !FileExist(INI) {
    IniWrite("F5", INI, "Hotkeys", "Toggle")
    IniWrite("^+F12", INI, "Hotkeys", "Kill")
    IniWrite("small", INI, "Model", "Name")
}
global toggleKey := IniRead(INI, "Hotkeys", "Toggle", "F5")
global killKey := IniRead(INI, "Hotkeys", "Kill", "^+F12")
global modelName := IniRead(INI, "Model", "Name", "small")

OnExit(Cleanup)
A_TrayMenu.Add()
A_TrayMenu.Add("Show window", (*) => main.Show())
A_TrayMenu.Add("Open settings file (voice_coder.ini)", (*) => Run('notepad.exe "' INI '"'))
A_TrayMenu.Default := "Show window"

; ---------------- window ----------------

main := Gui(, "Voice Coder")
main.SetFont("s10", "Segoe UI")
tabs := main.Add("Tab3", "x10 y10 w460 h400", ["Control", "Hotkeys", "Commands", "Languages", "Settings"])

tabs.UseTab(1)
main.Add("Text", "x30 y55 w90", "Engine")
engNames := []
for en in ENGINES
    engNames.Push(en[2])
ddEngine := main.Add("DropDownList", "x125 y51 w315 Choose1", engNames)
main.Add("Text", "x30 y91 w90", "Language")
langNames := []
for l in LANGS
    langNames.Push(l[2])
ddLang := main.Add("DropDownList", "x125 y87 w315 Choose1", langNames)
main.Add("Text", "x30 y127 w90", "Local model")
ddModel := main.Add("DropDownList", "x125 y123 w190", MODELS)
for i, m in MODELS {
    if (m = modelName)
        ddModel.Choose(i)
}
if (ddModel.Value = 0)
    ddModel.Choose(3)
btnModel := main.Add("Button", "x325 y121 w115", "Load model")
txtModel := main.Add("Text", "x30 y160 w410 h40", "Local model: checking...")
chkType := main.Add("Checkbox", "x30 y205 w300 Checked", "Type text into other windows")
chkHud := main.Add("Checkbox", "x30 y232 w300 Checked", "Show HUD overlay")
main.Add("Text", "x30 y267 w90", "Punctuation")
ddPunct := main.Add("DropDownList", "x125 y263 w315 Choose1", ["Keep the engine's punctuation", "Remove the final period", "Remove all engine punctuation"])
chkDictation := main.Add("Checkbox", "x30 y297 w410", "Dictation mode (spoken commands off)")
btnToggle := main.Add("Button", "x30 y326 w200 h36", "Start / stop listening")
btnOpen := main.Add("Button", "x240 y326 w200 h36", "Open voice window")
txtState := main.Add("Text", "x30 y368 w410", "Listening: no")
txtServer := main.Add("Text", "x30 y388 w420", "Helper server: starting...")

tabs.UseTab(2)
main.Add("Text", "x30 y55 w140", "Toggle listening")
hkToggle := main.Add("Hotkey", "x175 y51 w200", toggleKey)
main.Add("Text", "x30 y95 w140", "Emergency kill")
hkKill := main.Add("Hotkey", "x175 y91 w200", killKey)
btnHk := main.Add("Button", "x30 y135 w160", "Apply hotkeys")
main.Add("Text", "x30 y180 w410 h60", "The kill switch quits Voice Coder, releases any held keys and closes the voice window and the server.")

tabs.UseTab(3)
main.Add("Text", "x30 y45 w410 h34", "phrase => output | spacing (tight, open, close, punct, op, raw).  \n = Enter,  \t = Tab.")
edCmds := main.Add("Edit", "x30 y82 w410 h215 -Wrap +HScroll +VScroll")
btnLoadCmds := main.Add("Button", "x30 y308 w150", "Reload list")
btnSaveCmds := main.Add("Button", "x190 y308 w150", "Save list")

tabs.UseTab(4)
main.Add("Text", "x30 y50 w410", "Add a language from the list")
presetNames := []
for pr in PRESETS
    presetNames.Push(pr[2] " (" pr[1] ")")
ddPreset := main.Add("DropDownList", "x30 y72 w320", presetNames)
btnAddPreset := main.Add("Button", "x360 y70 w80", "Add")
main.Add("Text", "x30 y112 w410", "Or a custom one: code, name, Google speech code")
edCode := main.Add("Edit", "x30 y134 w60")
edName := main.Add("Edit", "x100 y134 w180")
edGoogle := main.Add("Edit", "x290 y134 w90")
btnAddCustom := main.Add("Button", "x390 y132 w50", "Add")
DllCall("SendMessage", "Ptr", edCode.Hwnd, "UInt", 0x1501, "Ptr", 1, "WStr", "de")
DllCall("SendMessage", "Ptr", edName.Hwnd, "UInt", 0x1501, "Ptr", 1, "WStr", "Deutsch")
DllCall("SendMessage", "Ptr", edGoogle.Hwnd, "UInt", 0x1501, "Ptr", 1, "WStr", "de-DE")
lbLangs := main.Add("ListBox", "x30 y172 w300 h125")
btnRemoveLang := main.Add("Button", "x340 y172 w100", "Remove")
main.Add("Text", "x30 y305 w410 h40", "After adding a language, add its spoken commands in the Commands tab.")

tabs.UseTab(5)
main.Add("Text", "x30 y50 w410", "Model storage folder (where downloaded models are kept)")
edModelsDir := main.Add("Edit", "x30 y72 w300")
btnBrowseModels := main.Add("Button", "x340 y70 w100", "Browse...")
btnSaveModels := main.Add("Button", "x30 y104 w200", "Save and reload model")
btnOpenModels := main.Add("Button", "x240 y104 w200", "Open this folder")
main.Add("Text", "x30 y138 w410 h34", "Empty = the default Hugging Face cache (C:\Users\<you>\.cache\huggingface\hub).")
main.Add("Text", "x30 y180 w410", "Use a model from a folder (faster-whisper / CTranslate2 format)")
edCustom := main.Add("Edit", "x30 y202 w300")
btnBrowseCustom := main.Add("Button", "x340 y200 w100", "Browse...")
btnLoadCustom := main.Add("Button", "x30 y234 w200", "Load this model")
chkLog := main.Add("Checkbox", "x30 y268 w410 Checked", "Write a server log (recommended)")
btnOpenEngines := main.Add("Button", "x30 y296 w200", "Open engines folder")
btnOpenLog := main.Add("Button", "x240 y296 w200", "Open server log")
main.Add("Text", "x30 y328 w410 h22", "Engine files: drop .js files in the engines folder, then restart.")
main.Add("Text", "x30 y358 w150", "Local model runs on")
ddDevice := main.Add("DropDownList", "x185 y354 w255 Choose1", ["CPU", "NVIDIA GPU (CUDA)"])
chkFast := main.Add("Checkbox", "x30 y384 w410 Checked", "Faster, slightly less accurate decoding (local)")

tabs.UseTab()
btnQuit := main.Add("Button", "x10 y420 w180", "Quit and stop server")
txtHint := main.Add("Text", "x200 y426 w270", "")

ddEngine.OnEvent("Change", OnEngine)
ddLang.OnEvent("Change", OnLang)
btnModel.OnEvent("Click", OnModel)
chkType.OnEvent("Click", OnType)
chkHud.OnEvent("Click", OnHud)
btnToggle.OnEvent("Click", ToggleListening)
btnOpen.OnEvent("Click", (*) => OpenUI())
btnHk.OnEvent("Click", OnApplyHotkeys)
btnLoadCmds.OnEvent("Click", LoadCommands)
btnSaveCmds.OnEvent("Click", SaveCommands)
btnQuit.OnEvent("Click", (*) => ExitApp())
btnBrowseModels.OnEvent("Click", OnBrowseModels)
btnSaveModels.OnEvent("Click", OnSaveModels)
btnOpenModels.OnEvent("Click", OnOpenModels)
btnBrowseCustom.OnEvent("Click", OnBrowseCustom)
btnLoadCustom.OnEvent("Click", OnLoadCustom)
btnOpenEngines.OnEvent("Click", OnOpenEngines)
btnOpenLog.OnEvent("Click", OnOpenLog)
chkLog.OnEvent("Click", OnLogToggle)
ddDevice.OnEvent("Change", OnDevice)
chkFast.OnEvent("Click", OnFast)
ddPunct.OnEvent("Change", OnPunct)
chkDictation.OnEvent("Click", OnDictation)
btnAddPreset.OnEvent("Click", OnAddPreset)
btnAddCustom.OnEvent("Click", OnAddCustom)
btnRemoveLang.OnEvent("Click", OnRemoveLang)
main.OnEvent("Close", (*) => main.Hide())
main.Show("w480 h462")
RefreshLangControls()

BuildHud()
txtHint.Value := "Starting server..."

if !StartServer() {
    MsgBox("Could not start the helper server.`n`nIs Python installed and available as pythonw, python or py?", "Voice Coder", 0x10)
    ExitApp
}
txtHint.Value := "Hotkeys: " toggleKey " toggle, " killKey " kill"

; tell the user a hidden background server is running
serverNote := "Using a helper server that was already running on 127.0.0.1:" PORT
if (startedServer)
    serverNote := "Helper server running in the background (hidden) on 127.0.0.1:" PORT
txtServer.Value := serverNote ". Quitting stops it."
A_IconTip := "Voice Coder - helper server running (port " PORT ")"
TrayTip(serverNote ".`nIt only accepts connections from this computer and stops when you quit Voice Coder.", "Voice Coder", "Iconi")

LoadLangs()
LoadSettings()
RegisterHotkeys()
OpenUI()
SetTimer(PollOut, 80)
SetTimer(PollState, 400)
SetTimer(PollStatus, 1500)
SetTimer(PollEngines, 2000)
SetTimer(PollOptions, 1000)
SetTimer(LoadCommands, -3000)
return

; ---------------- window events ----------------

OnEngine(*) {
    if (ddEngine.Value = 0)
        return
    Http("POST", "/cmd", "engine:" ENGINES[ddEngine.Value][1])
}

OnPunct(*) {
    keys := ["keep", "final", "all"]
    if (ddPunct.Value = 0)
        return
    Http("POST", "/cmd", "punct:" keys[ddPunct.Value])
}

OnDictation(*) {
    Http("POST", "/cmd", "dictation:" (chkDictation.Value ? "on" : "off"))
}

PollOptions() {
    global lastOptions
    s := Http("GET", "/options")
    if (s = "" || s = lastOptions)
        return
    lastOptions := s
    p := StrSplit(s, "|")
    if (p.Length < 2)
        return
    idx := 1
    if (p[1] = "final")
        idx := 2
    else if (p[1] = "all")
        idx := 3
    ddPunct.Choose(idx)
    chkDictation.Value := (p[2] = "1") ? 1 : 0
}

OnBrowseModels(*) {
    start := (edModelsDir.Value != "") ? edModelsDir.Value : A_ScriptDir
    d := DirSelect("*" start, 3, "Choose the folder for downloaded models")
    if (d != "")
        edModelsDir.Value := d
}

OnSaveModels(*) {
    SaveSettings()
    Http("POST", "/model", ddModel.Text)
    txtModel.Value := "Local model: reloading " ddModel.Text " ..."
    txtHint.Value := "Model folder saved"
}

OnOpenModels(*) {
    d := Trim(edModelsDir.Value)
    if (d = "")
        d := EnvGet("USERPROFILE") "\.cache\huggingface\hub"
    if DirExist(d) {
        Run('explorer.exe "' d '"')
    } else {
        MsgBox("This folder does not exist yet:`n" d, "Voice Coder", 0x30)
    }
}

OnBrowseCustom(*) {
    d := DirSelect("*" A_ScriptDir, 0, "Choose a faster-whisper model folder")
    if (d != "")
        edCustom.Value := d
}

OnLoadCustom(*) {
    d := Trim(edCustom.Value)
    if (d = "" || !DirExist(d)) {
        MsgBox("Choose an existing model folder first.", "Voice Coder", 0x30)
        return
    }
    IniWrite(d, INI, "Model", "Name")
    Http("POST", "/model", d)
    txtModel.Value := "Local model: loading " d " ..."
}

OnOpenEngines(*) {
    d := A_ScriptDir "\engines"
    if !DirExist(d)
        DirCreate(d)
    Run('explorer.exe "' d '"')
}

LoadSettings() {
    t := Http("GET", "/settings")
    for line in StrSplit(StrReplace(t, "`r"), "`n") {
        line := Trim(line)
        if (SubStr(line, 1, 11) = "models_dir=")
            edModelsDir.Value := Trim(SubStr(line, 12))
        if (StrLower(StrReplace(line, " ")) = "log=off")
            chkLog.Value := 0
        if (StrLower(StrReplace(line, " ")) = "device=cuda")
            ddDevice.Choose(2)
        if (StrLower(StrReplace(line, " ")) = "fast=off")
            chkFast.Value := 0
    }
}

SaveSettings() {
    text := "models_dir=" Trim(edModelsDir.Value) "`n"
    text .= "log=" (chkLog.Value ? "on" : "off") "`n"
    text .= "device=" (ddDevice.Value = 2 ? "cuda" : "cpu") "`n"
    text .= "fast=" (chkFast.Value ? "on" : "off") "`n"
    Http("POST", "/settings", text)
}

OnDevice(*) {
    if (ddDevice.Value = 2) {
        msg := "The GPU option needs an NVIDIA graphics card and extra libraries that Voice Coder does not install:`n"
        msg .= "the CUDA runtime libraries (cuBLAS) and cuDNN that faster-whisper requires. Current versions need CUDA 12 and cuDNN 9; "
        msg .= "check the faster-whisper documentation for the exact versions.`n`n"
        msg .= "If they are missing, Voice Coder uses the CPU instead and writes the reason to the server log.`n`n"
        msg .= "Switch to the GPU anyway?"
        if (MsgBox(msg, "Voice Coder", "YesNo Icon!") != "Yes") {
            ddDevice.Choose(1)
            return
        }
    }
    SaveSettings()
    Http("POST", "/model", ddModel.Text)
    txtModel.Value := "Local model: reloading " ddModel.Text " ..."
    txtHint.Value := "If the GPU cannot be used, the CPU is used instead"
}

OnFast(*) {
    SaveSettings()
    txtHint.Value := "Decoding speed saved"
}

OnLogToggle(*) {
    if (!chkLog.Value) {
        msg := "NOT RECOMMENDED.`n`nThe server log is the only place where errors are recorded. "
        msg .= "Without it, problems such as a model that fails to load are much harder to find and fix.`n`n"
        msg .= "Turn the log off anyway?"
        answer := MsgBox(msg, "Voice Coder", "YesNo Icon! Default2")
        if (answer != "Yes") {
            chkLog.Value := 1
            return
        }
    }
    SaveSettings()
    txtHint.Value := "Server log " (chkLog.Value ? "on" : "off") " - applies the next time Voice Coder starts"
}

OnOpenLog(*) {
    f := A_ScriptDir "\voice_coder_server.log"
    if FileExist(f) {
        Run('notepad.exe "' f '"')
    } else {
        MsgBox("There is no server log yet.", "Voice Coder", 0x40)
    }
}

PollEngines() {
    global ENGINES, lastEngineList, lastEngine
    s := Http("GET", "/engine-list")
    if (s = "" || s = lastEngineList)
        return
    lastEngineList := s
    found := []
    for line in StrSplit(StrReplace(s, "`r"), "`n") {
        parts := StrSplit(line, "|", " `t")
        if (parts.Length >= 2 && parts[1] != "")
            found.Push([parts[1], parts[2]])
    }
    if (found.Length = 0)
        return
    ENGINES := found
    ddEngine.Delete()
    names := []
    for en in ENGINES
        names.Push(en[2])
    ddEngine.Add(names)
    lastEngine := ""
}

OnLang(*) {
    if (ddLang.Value = 0)
        return
    Http("POST", "/cmd", "lang:" LANGS[ddLang.Value][1])
}

OnAddPreset(*) {
    i := ddPreset.Value
    if (i = 0)
        return
    AddLang(PRESETS[i][1], PRESETS[i][2], PRESETS[i][3])
}

OnAddCustom(*) {
    code := StrLower(Trim(edCode.Value))
    name := Trim(StrReplace(edName.Value, "|", " "))
    g := Trim(StrReplace(edGoogle.Value, "|", " "))
    if !RegExMatch(code, "^[a-z]{2,3}$") {
        MsgBox("The code must be 2 or 3 lowercase letters, for example de. It is also the Whisper language code.", "Voice Coder", 0x30)
        return
    }
    if (name = "") {
        MsgBox("Type a name for the language.", "Voice Coder", 0x30)
        return
    }
    if (g = "")
        g := code
    AddLang(code, name, g)
    edCode.Value := ""
    edName.Value := ""
    edGoogle.Value := ""
}

OnRemoveLang(*) {
    i := lbLangs.Value
    if (i = 0)
        return
    if (LANGS.Length <= 1) {
        MsgBox("Keep at least one language.", "Voice Coder", 0x30)
        return
    }
    LANGS.RemoveAt(i)
    SaveLangs()
}

ParseLangs(t) {
    list := []
    for line in StrSplit(StrReplace(t, "`r"), "`n") {
        line := Trim(line)
        if (line = "" || SubStr(line, 1, 1) = "#")
            continue
        parts := StrSplit(line, "|")
        if (parts.Length < 2)
            continue
        code := Trim(parts[1])
        name := Trim(parts[2])
        g := (parts.Length >= 3) ? Trim(parts[3]) : code
        if (code != "" && name != "")
            list.Push([code, name, (g != "") ? g : code])
    }
    return list
}

LoadLangs(*) {
    global LANGS
    found := ParseLangs(Http("GET", "/languages"))
    if (found.Length = 0)
        return
    LANGS := found
    RefreshLangControls()
}

RefreshLangControls() {
    ddLang.Delete()
    lbLangs.Delete()
    shortNames := []
    fullNames := []
    for l in LANGS {
        shortNames.Push(l[2])
        fullNames.Push(l[2] " (" l[1] ")")
    }
    ddLang.Add(shortNames)
    lbLangs.Add(fullNames)
    pick := 1
    for i, l in LANGS {
        if (l[1] = lastLang)
            pick := i
    }
    ddLang.Choose(pick)
}

AddLang(code, name, g) {
    global LANGS
    found := false
    for l in LANGS {
        if (l[1] = code) {
            l[2] := name
            l[3] := g
            found := true
        }
    }
    if (!found)
        LANGS.Push([code, name, g])
    SaveLangs()
}

SaveLangs() {
    text := "# code | name | Google speech code`n"
    for l in LANGS
        text .= l[1] " | " l[2] " | " l[3] "`n"
    Http("POST", "/languages", text)
    RefreshLangControls()
    txtHint.Value := "Languages saved - add spoken commands in the Commands tab"
}

OnModel(*) {
    IniWrite(ddModel.Text, INI, "Model", "Name")
    Http("POST", "/model", ddModel.Text)
    txtModel.Value := "Local model: loading " ddModel.Text "..."
}

OnType(*) {
    global typingOn
    typingOn := chkType.Value ? true : false
}

OnHud(*) {
    if (chkHud.Value) {
        hud.Show("NoActivate")
    } else {
        hud.Hide()
    }
}

OnApplyHotkeys(*) {
    global toggleKey, killKey
    t := hkToggle.Value
    k := hkKill.Value
    if (t = "" || k = "" || t = k) {
        MsgBox("Choose two different hotkeys.", "Voice Coder", 0x30)
        return
    }
    toggleKey := t
    killKey := k
    IniWrite(toggleKey, INI, "Hotkeys", "Toggle")
    IniWrite(killKey, INI, "Hotkeys", "Kill")
    RegisterHotkeys()
    txtHint.Value := "Hotkeys: " toggleKey " toggle, " killKey " kill"
}

LoadCommands(*) {
    t := Http("GET", "/commands")
    t := StrReplace(t, "`r")
    edCmds.Value := StrReplace(t, "`n", "`r`n")
}

SaveCommands(*) {
    t := StrReplace(edCmds.Value, "`r`n", "`n")
    if (Trim(t) = "") {
        MsgBox("The list is empty. Use Reset in the voice window instead.", "Voice Coder", 0x30)
        return
    }
    if !RegExMatch(t, "^# v\d+")
        t := "# v3`n" t
    Http("POST", "/commands", t)
    txtHint.Value := "Command list saved"
}

ToggleListening(*) {
    Http("POST", "/cmd", "toggle")
}

KillAll(*) {
    ExitApp
}

RegisterHotkeys() {
    global activeToggle, activeKill
    for k in [activeToggle, activeKill] {
        if (k != "") {
            try Hotkey(k, "Off")
        }
    }
    activeToggle := ""
    activeKill := ""
    try {
        Hotkey(toggleKey, ToggleListening, "On")
        activeToggle := toggleKey
        Hotkey(killKey, KillAll, "On")
        activeKill := killKey
    } catch as e {
        MsgBox("Could not register the hotkeys:`n" e.Message, "Voice Coder", 0x10)
    }
}

; ---------------- helpers ----------------

Resp(w) {
    try {
        b := w.ResponseBody
        n := b.MaxIndex() + 1
        if (n <= 0)
            return ""
        return StrGet(NumGet(ComObjValue(b), 8 + A_PtrSize, "Ptr"), n, "UTF-8")
    }
    return w.ResponseText
}

Http(method, path, body := "") {
    try {
        w := ComObject("WinHttp.WinHttpRequest.5.1")
        w.Open(method, BASE path, false)
        w.SetProxy(1)
        w.SetTimeouts(500, 500, 1500, 1500)
        w.SetRequestHeader("Content-Type", "text/plain; charset=utf-8")
        if (body = "") {
            w.Send()
        } else {
            n := StrPut(body, "UTF-8") - 1
            buf := Buffer(n + 1)
            StrPut(body, buf, "UTF-8")
            arr := ComObjArray(0x11, n)
            Loop n
                arr[A_Index - 1] := NumGet(buf, A_Index - 1, "UChar")
            w.Send(arr)
        }
        return Resp(w)
    } catch {
        return ""
    }
}

StartServer() {
    global serverPid, startedServer
    if (Http("GET", "/status") != "")
        return true
    for cmd in ["pythonw", "python", "py -3"] {
        try {
            Run(cmd ' "' SERVER '" "' modelName '"', A_ScriptDir, "Hide", &pid)
            serverPid := pid
            startedServer := true
            break
        }
    }
    Loop 60 {
        Sleep(250)
        if (Http("GET", "/status") != "")
            return true
    }
    return false
}

FindBrowser() {
    for exe in ["chrome.exe", "msedge.exe"] {
        for root in ["HKLM", "HKCU"] {
            try {
                p := RegRead(root "\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\" exe)
                if FileExist(p)
                    return p
            }
        }
    }
    x86 := EnvGet("ProgramFiles(x86)")
    for p in [A_ProgramFiles "\Google\Chrome\Application\chrome.exe"
            , x86 "\Google\Chrome\Application\chrome.exe"
            , x86 "\Microsoft\Edge\Application\msedge.exe"
            , A_ProgramFiles "\Microsoft\Edge\Application\msedge.exe"] {
        if FileExist(p)
            return p
    }
    return ""
}

OpenUI() {
    global browserPid
    if (browserPid && ProcessExist(browserPid)) {
        try {
            WinActivate("ahk_pid " browserPid)
            return
        }
    }
    b := FindBrowser()
    if (b = "") {
        Run(BASE "/voice_coder.html")
        return
    }
    Run('"' b '" --app=' BASE '/voice_coder.html --user-data-dir="' A_ScriptDir '\vc_profile" --window-size=560,880', , , &pid)
    browserPid := pid
}

BuildHud() {
    global hud, hudText
    hud := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
    hud.BackColor := "181A20"
    hud.SetFont("s11 cWhite", "Segoe UI")
    hudText := hud.Add("Text", "w420 h44", "Voice Coder starting...")
    hud.Show("NoActivate x" (A_ScreenWidth // 2 - 210) " y8")
    WinSetTransparent(225, hud)
}

PollState() {
    global lastEngine, lastLang
    s := Http("GET", "/state")
    if (s = "")
        return
    f := StrSplit(s, Chr(31))
    if (f.Length < 3)
        return
    heard := (f.Length >= 4) ? SubStr(f[4], 1, 60) : ""
    listening := (f[1] = "1")
    eng := f[2]
    lng := f[3]
    hudText.Value := (listening ? "● LISTENING" : "○ PAUSED") "  |  " eng "  " lng "`n" heard
    txtState.Value := "Listening: " (listening ? "yes" : "no") "   |   engine: " eng "   |   language: " lng
    if (eng != lastEngine) {
        lastEngine := eng
        for i, en in ENGINES {
            if (en[1] = eng) {
                ddEngine.Choose(i)
                break
            }
        }
    }
    if (lng != lastLang) {
        lastLang := lng
        for i, l in LANGS {
            if (l[1] = lng) {
                ddLang.Choose(i)
                break
            }
        }
    }
}

PollStatus() {
    s := Http("GET", "/status")
    if (s = "")
        return
    ready := InStr(s, '"ready": true')
    busy := InStr(s, '"loading": true')
    m := ""
    if RegExMatch(s, '"model": "([^"]*)"', &mm)
        m := mm[1]
    dev := ""
    if RegExMatch(s, '"device": "([^"]*)"', &dm)
        dev := (dm[1] = "gpu") ? " on GPU" : " on CPU"
    err := ""
    if RegExMatch(s, '"error": "((?:[^"\\]|\\.)*)"', &em)
        err := em[1]
    if (ready) {
        txtModel.Value := "Local model: " m " is ready" dev
    } else if (busy) {
        txtModel.Value := "Local model: loading " m " (the first time it is downloaded)..."
    } else if (err != "") {
        txtModel.Value := "Local model: not detected - " SubStr(err, 1, 180)
    } else {
        txtModel.Value := "Local model: " m " is not loaded"
    }
}

PollOut() {
    s := Http("GET", "/out")
    if (s = "" || !typingOn)
        return
    for item in StrSplit(s, Chr(31))
        TypeText(item)
}

TypeText(s) {
    ; text may contain key actions wrapped in Chr(1) ... Chr(2), e.g. ^{Backspace}
    pos := 1
    while (pos <= StrLen(s)) {
        a := InStr(s, Chr(1), , pos)
        if (!a) {
            TypePlain(SubStr(s, pos))
            break
        }
        if (a > pos)
            TypePlain(SubStr(s, pos, a - pos))
        b := InStr(s, Chr(2), , a + 1)
        if (!b)
            break
        Send(SubStr(s, a + 1, b - a - 1))
        pos := b + 1
    }
}

TypePlain(s) {
    parts := StrSplit(s, "`n")
    for i, p in parts {
        if (i > 1)
            Send("{Enter}")
        tabs := StrSplit(p, "`t")
        for j, q in tabs {
            if (j > 1)
                Send("{Tab}")
            if (q != "")
                SendText(q)
        }
    }
}

Cleanup(*) {
    ; release anything that could be stuck, then stop the page, browser and server
    Send("{Shift up}{Ctrl up}{Alt up}{LWin up}{RWin up}")
    Http("POST", "/cmd", "stop")
    Sleep(300)
    if (browserPid)
        try ProcessClose(browserPid)
    if (startedServer && serverPid)
        try ProcessClose(serverPid)
}

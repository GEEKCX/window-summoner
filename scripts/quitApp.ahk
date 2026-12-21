; ============================================================================
;  quitApp.ahk — macOS 风格的 Cmd+Q：退出 / 强杀当前前台应用
; ----------------------------------------------------------------------------
;  移植自 CmdQ（C:\Temp\CmdQ-v1.0），并入呼来唤去的热键生命周期。
;  语义（优先级：黑名单 > 白名单 > 确认名单 > 默认）：
;    黑名单    = 系统进程，永不处置
;    白名单    = 一击直接强杀（跳过优雅关闭与确认）
;    确认名单  = 第一击只提示，第二击才真正退出
;    默认      = 优雅退出（WM_CLOSE）；窗口缩进托盘后自动补刀强杀
;    快速连按两次 = 直接强杀（专治卡死）
;    按住不放 1 秒 = 倒计时后强杀，提前松手取消
;  UWP/商店应用会先剥离 ApplicationFrameHost，处置真实应用进程
; ============================================================================

; 运行时状态：连击判定与热键轮询都需要跨调用保留
quitLastPid := 0
quitLastTick := 0
quitLastStage := 0

setupQuit(quitConfig) {
  global config
  if (!quitConfig["enable"]) {
    return
  }
  key := quitConfig["hotkey"]
  if (key == "") {
    return
  }
  try {
    MyHotkey(key, quitOnHotkey)
  } catch Error {
    ; 注册失败不影响其它功能，提示用户改配置即可
    TimedTip("退出热键 " FormatHotkeyShorthand(key) " 注册失败，可能已被占用", 3000)
  }
}

stopQuit() {
  global quitLastPid, quitLastTick, quitLastStage
  quitLastPid := 0
  quitLastTick := 0
  quitLastStage := 0
}

quitOnHotkey(*) {
  hwnd := 0
  try hwnd := WinGetID("A")
  quitHandleWindow(hwnd)
}

; 处置指定窗口的前台应用。独立成函数便于测试，也让热键回调只负责取前台窗口
quitHandleWindow(hwnd) {
  global config, quitLastPid, quitLastTick, quitLastStage
  quitConfig := config["quit"]
  target := quitResolveTarget(hwnd)
  if (!target) {
    return
  }
  pid := target["pid"]
  dispName := target["name"]

  if (pid == ProcessExist()) {
    TimedTip("这是呼来唤去自己")
    return
  }
  if (quitInList(quitConfig["blackList"], dispName)) {
    TimedTip("🛡 系统进程受保护，热键已忽略")
    return
  }

  ; ---- 按住不放 = 强杀 ----
  holdMs := quitConfig["holdKillMs"]
  if (holdMs > 0 && quitPollHold(quitConfig["hotkey"], holdMs, pid, dispName, hwnd)) {
    quitFinishKill(pid, dispName, "hold-kill")
    quitReset()
    return
  }

  now := A_TickCount
  sameTarget := (pid == quitLastPid && (now - quitLastTick) < quitConfig["doubleTapMs"])

  ; 白名单：一击强杀
  if (quitInList(quitConfig["whiteList"], dispName)) {
    quitFinishKill(pid, dispName, "kill")
    quitReset()
    return
  }

  if (sameTarget) {
    if (quitInList(quitConfig["confirmList"], dispName) && quitLastStage == 1) {
      ; 确认名单的第二击：真正优雅退出（收尾仍会补刀）
      quitLastPid := pid
      quitLastTick := now
      quitLastStage := 2
      quitGracefulQuit(pid)
      quitWriteLog("graceful", dispName, pid, "wm_close-sent-confirm")
      SetTimer(quitFinishGraceful.Bind(pid, dispName), -quitConfig["hintDelayMs"])
      return
    }
    ; 普通应用的第二击 / 确认名单的第三击：强杀
    quitFinishKill(pid, dispName, "kill")
    quitReset()
    return
  }

  ; 第一击
  quitLastPid := pid
  quitLastTick := now
  quitLastStage := 1
  if (quitInList(quitConfig["confirmList"], dispName)) {
    quitFlashAt(hwnd, "再按一次热键退出 " dispName)
    quitWriteLog("confirm-hint", dispName, pid, "hint-shown")
    return
  }
  quitGracefulQuit(pid)
  quitWriteLog("graceful", dispName, pid, "wm_close-sent")
  SetTimer(quitFinishGraceful.Bind(pid, dispName), -quitConfig["hintDelayMs"])
}

quitReset() {
  global quitLastPid, quitLastTick, quitLastStage
  quitLastPid := 0
  quitLastTick := 0
  quitLastStage := 0
}

; 按住热键检测：热键线程内轮询物理按键，返回 true 表示按满时长应强杀。
; 提前松手或目标进程自行退出时返回 false，交回单击状态机处理。
quitPollHold(hotkey, holdMs, pid, dispName, hwnd) {
  baseKey := quitStripMods(hotkey)
  if (baseKey == "") {
    return false
  }
  wx := 0, wy := 0, ww := 0
  if (hwnd) {
    try WinGetPos(&wx, &wy, &ww, , "ahk_id " hwnd)
  }
  end := A_TickCount + holdMs
  while (A_TickCount < end) {
    if (!GetKeyState(baseKey, "P")) {
      ToolTip()
      return false
    }
    if (!ProcessExist(pid)) {
      ToolTip()
      return false
    }
    remain := Round((end - A_TickCount) / 1000, 1)
    if (hwnd) {
      ToolTip("按住不放 = 强杀 " dispName "（" remain "s）", wx + ww // 2 - 130, wy + 10)
    } else {
      ToolTip("按住不放 = 强杀 " dispName "（" remain "s）")
    }
    Sleep(40)
  }
  ToolTip()
  return true
}

; 解析前台窗口的真实目标（含 UWP 宿主剥离）。返回 Map("pid","name") 或 false
quitResolveTarget(hwnd) {
  if (!hwnd) {
    return false
  }
  pid := 0, procName := ""
  try pid := WinGetPID("ahk_id " hwnd)
  try procName := WinGetProcessName("ahk_id " hwnd)
  if (!pid || !procName) {
    return false
  }
  real := quitResolveRealApp(hwnd, pid, StrLower(procName))
  if (!real) {
    return false
  }
  target := Map()
  target["pid"] := real.pid
  target["name"] := real.name
  return target
}

; UWP/商店应用的可见顶层窗口宿主在 ApplicationFrameHost.exe，直接处置会团灭
; 所有 UWP 窗口。宿主窗口下类为 Windows.UI.Core.CoreWindow 的子窗口属于真实
; 应用进程，用 FindWindowEx 遍历取第一个进程异于宿主的子窗口。
quitResolveRealApp(hwnd, pid, procName) {
  if (procName != "applicationframehost.exe") {
    return { pid: pid, name: procName }
  }
  childPid := 0
  child := 0
  loop {
    ; 第 5 参必须传 0 而非空串，否则匹配不到子窗口
    child := DllCall("user32\FindWindowEx", "ptr", hwnd, "ptr", child, "ptr", 0, "ptr", 0, "ptr")
    if (!child) {
      break
    }
    cls := ""
    try cls := WinGetClass("ahk_id " child)
    if (cls != "Windows.UI.Core.CoreWindow") {
      continue
    }
    cp := 0
    DllCall("user32\GetWindowThreadProcessId", "ptr", child, "uint*", &cp)
    if (cp && cp != pid) {
      childPid := cp
      break
    }
  }
  if (!childPid) {
    return false
  }
  name := ""
  try name := StrLower(ProcessGetName(childPid))
  if (!name) {
    return false
  }
  return { pid: childPid, name: name }
}

; 优雅退出：对该进程所有可见顶层窗口发 WM_CLOSE
quitGracefulQuit(pid) {
  saved := A_DetectHiddenWindows
  DetectHiddenWindows(false)
  for wnd in WinGetList("ahk_pid " pid) {
    try WinClose("ahk_id " wnd)
  }
  DetectHiddenWindows(saved)
}

; 优雅退出的收尾：进程没了 = 收工；窗口全没了但进程还在 = 缩进托盘，补刀；
; 窗口还在 = 卡死或在等保存确认，不补刀（保数据），提示用户再按一次强杀
quitFinishGraceful(pid, dispName) {
  deadline := A_TickCount + 1500
  while (A_TickCount < deadline) {
    if (!ProcessExist(pid)) {
      return
    }
    if (!quitHasWindow(pid)) {
      quitFinishKill(pid, dispName, "tray-mop")
      return
    }
    Sleep(100)
  }
  quitWriteLog("graceful-failed", dispName, pid, "still-alive")
  TimedTip(dispName " 未退出（卡死或在等保存确认）`n再按一次热键强制结束", 2500)
}

quitFinishKill(pid, dispName, action) {
  res := quitForceKill(pid)
  if (res == "killed") {
    TimedTip(action == "tray-mop" ? "已彻底退出 " dispName : "💀 已强制结束 " dispName "（PID " pid "）", 1600)
  } else {
    TimedTip("⚠ 无法结束 " dispName "（可能是管理员权限进程）", 2200)
  }
  quitWriteLog(action, dispName, pid, res)
}

quitForceKill(pid) {
  try {
    if (ProcessClose(pid)) {
      return "killed"
    }
  }
  return "failed"
}

quitHasWindow(pid) {
  saved := A_DetectHiddenWindows
  DetectHiddenWindows(false)
  exists := false
  try exists := WinExist("ahk_pid " pid)
  DetectHiddenWindows(saved)
  return exists
}

; 热键可能带修饰符（"^q" / "#F4"），取物理键名用于 GetKeyState 轮询
quitStripMods(key) {
  stripped := ""
  for ch in StrSplit(key) {
    if (InStr("^!#+<>~*$", ch)) {
      continue
    }
    stripped .= ch
  }
  return stripped
}

; 名单统一按小写比较，避免用户写成 Chrome.exe 就失效
quitInList(list, name) {
  target := StrLower(name)
  for item in list {
    if (StrLower(item) == target) {
      return true
    }
  }
  return false
}

quitFlashAt(hwnd, text) {
  shown := false
  if (hwnd) {
    try {
      WinGetPos(&wx, &wy, &ww, , "ahk_id " hwnd)
      ToolTip(text, wx + ww // 2 - 130, wy + 10)
      shown := true
    }
  }
  if (!shown) {
    ToolTip(text)
  }
  SetTimer(() => ToolTip(), -1800)
}

quitWriteLog(action, procName, pid, result) {
  global config
  if (!config["quit"]["log"]) {
    return
  }
  try {
    FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") " [" action "] " procName " (PID " pid ") -> " result "`n",
      quitLogPath(), "UTF-8")
  }
}

quitLogPath() {
  return A_ScriptDir "\data\quit.log"
}

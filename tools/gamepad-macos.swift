// EDATOS NOVA のゲームパッド用の補助プログラム（macOS）．
// Processing のウィンドウとは別のプロセスで動き，1秒に60回，操作を1行ずつ標準出力へ送る．
//
// 機器を読む道は2つある．
//   1. GameController（GCController）：Xbox や PlayStation など，Apple が対応している機種
//   2. HID（IOHIDManager）：それ以外の一般の USB ゲームパッド（エレコムの DirectInput など）
// GameController が扱う機種は HID の側では読まない．また，GameController の機器があるときは
// そちらだけを使うので，二重に入力されることはない．
//
// ボタン番号の表と，値を操作に直す関数は gamepad-mapping.swift にある．
//
// ビルド：xcrun swiftc -O tools/gamepad-mapping.swift tools/gamepad-macos.swift -o EdatosNova/gamepad-macos
// 確認：  EdatosNova/gamepad-macos --probe [秒数]

import Foundation
import GameController
import IOKit.hid

//------------------------------------------------------------
// HID の機器
//------------------------------------------------------------
final class HidPad {
    let device: IOHIDDevice
    let name: String
    let vendorId: Int
    let productId: Int
    var buttonCount = 0
    var hatCount = 0
    var axisUsages: [Int] = []  // 軸の Usage を小さい順に並べたもの．並び順が軸の番号になる
    var raw = RawPad()
    var lastReported: [Int: Double] = [:] // --probe で最後に出した軸の値

    init(device: IOHIDDevice) {
        self.device = device
        name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "(名前なし)"
        vendorId = IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int ?? 0
        productId = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0

        var buttons = Set<Int>()
        var axes = Set<Int>()
        let elements = IOHIDDeviceCopyMatchingElements(device, nil, IOOptionBits(kIOHIDOptionsTypeNone)) as? [IOHIDElement] ?? []
        for element in elements {
            let type = IOHIDElementGetType(element)
            if type != kIOHIDElementTypeInput_Misc && type != kIOHIDElementTypeInput_Button
                && type != kIOHIDElementTypeInput_Axis { continue }
            let page = Int(IOHIDElementGetUsagePage(element))
            let usage = Int(IOHIDElementGetUsage(element))
            if page == kHIDPage_Button && usage >= 1 {
                buttons.insert(usage)
            } else if page == kHIDPage_GenericDesktop {
                if usage == kHIDUsage_GD_Hatswitch {
                    hatCount += 1
                } else if isAxisUsage(usage) {
                    axes.insert(usage)
                }
            }
        }
        buttonCount = buttons.count
        axisUsages = axes.sorted()
    }

    var summary: String {
        return "名前=\"\(name)\" VID=\(hex(vendorId)) PID=\(hex(productId))"
    }
}

// X，Y，Z，Rx，Ry，Rz，Slider，Dial，Wheel
func isAxisUsage(_ usage: Int) -> Bool {
    return usage >= kHIDUsage_GD_X && usage <= kHIDUsage_GD_Wheel
}

func axisName(_ usage: Int) -> String {
    let names = ["X", "Y", "Z", "Rx", "Ry", "Rz", "Slider", "Dial", "Wheel"]
    let index = usage - kHIDUsage_GD_X
    return index >= 0 && index < names.count ? names[index] : "?"
}

func hex(_ value: Int) -> String {
    return String(format: "0x%04x", value)
}

func out(_ line: String) {
    print(line)
    // 溜めずにすぐ出す．受け取る側がいなくなったら終わる
    if fflush(stdout) != 0 { exit(EXIT_FAILURE) }
}

//------------------------------------------------------------
// 全体の状態
//------------------------------------------------------------
var probing = false
var hidPads: [HidPad] = []              // つながっている順．先頭の1台を使う
var hidManager: IOHIDManager?
var activeController: GCController?     // GameController の側で使っている1台
var knownControllers: [GCController] = []
var gcButtons: [String: Bool] = [:]     // --probe 用．最後に出した状態
var gcAxes: [String: Double] = [:]
var lastControls: Controls?
var lastControlsShown = false

func findPad(_ device: IOHIDDevice) -> HidPad? {
    return hidPads.first { CFEqual($0.device, device) }
}

//------------------------------------------------------------
// HID の道
//------------------------------------------------------------
func hidDeviceAdded(_ device: IOHIDDevice) {
    if findPad(device) != nil { return }
    let pad = HidPad(device: device)

    // GameController が合成した HID 機器と，GameController が扱う機種は読まない
    let synthetic = IOHIDDeviceGetProperty(device, "GCSyntheticDevice" as CFString) as? Bool ?? false
    if synthetic {
        if probing { out("機器 [HID・読まない] \(pad.summary) GameControllerが合成した機器") }
        return
    }
    if GCController.supportsHIDDevice(device) {
        if probing { out("機器 [HID・読まない] \(pad.summary) GameControllerが扱う機種なので，GameControllerの側で読む") }
        return
    }

    hidPads.append(pad)
    if probing {
        let axes = pad.axisUsages.map { axisName($0) }.joined(separator: ",")
        out("機器 [HID] \(pad.summary) ボタン\(pad.buttonCount) 軸\(pad.axisUsages.count)(\(axes)) ハット\(pad.hatCount)"
            + (hidPads.count > 1 ? " ※2台目以降は操作に使わない" : ""))
    }
}

func hidDeviceRemoved(_ device: IOHIDDevice) {
    guard let pad = findPad(device) else { return }
    // 状態ごと捨てるので，押したままのボタンは残らない
    hidPads.removeAll { $0 === pad }
    if probing { out("抜けた [HID] \(pad.summary)") }
}

func hidValueChanged(_ value: IOHIDValue) {
    let element = IOHIDValueGetElement(value)
    guard let pad = findPad(IOHIDElementGetDevice(element)) else { return }
    let page = Int(IOHIDElementGetUsagePage(element))
    let usage = Int(IOHIDElementGetUsage(element))
    if page != kHIDPage_Button && page != kHIDPage_GenericDesktop { return }
    let number = IOHIDValueGetIntegerValue(value)
    let min = IOHIDElementGetLogicalMin(element)
    let max = IOHIDElementGetLogicalMax(element)

    if page == kHIDPage_Button {
        if usage < 1 { return }
        let index = usage - 1 // 0から数えた番号
        let pressed = number != 0
        if pressed == pad.raw.buttons.contains(index) { return }
        if pressed { pad.raw.buttons.insert(index) } else { pad.raw.buttons.remove(index) }
        if probing { out("ボタン \(index) \(pressed ? "押した" : "離した")") }
    } else if usage == kHIDUsage_GD_Hatswitch {
        let direction = hatDirection(value: number, min: min, max: max)
        if direction == pad.raw.hat { return }
        pad.raw.hat = direction
        if probing { out("ハット \(direction.name) (値\(number)，範囲\(min)〜\(max))") }
    } else if let index = pad.axisUsages.firstIndex(of: usage) {
        let position = normalizeAxis(value: number, min: min, max: max)
        pad.raw.axes[index] = position
        if probing {
            // 中央のわずかなずれは 0 として扱い，大きく動いたときだけ出す
            let shown = abs(position) < 0.1 ? 0 : position
            let last = pad.lastReported[index] ?? 0
            if axisWorthReporting(last: last, now: shown) {
                pad.lastReported[index] = shown
                out("軸 \(index)(\(axisName(usage))) \(String(format: "%+.2f", shown)) (値\(number)，範囲\(min)〜\(max))")
            }
        }
    }
}

func startHid() {
    let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    hidManager = manager
    // Generic Desktop の Joystick，GamePad，Multi-axis Controller
    let usages = [kHIDUsage_GD_Joystick, kHIDUsage_GD_GamePad, kHIDUsage_GD_MultiAxisController]
    let matching = usages.map {
        [kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop, kIOHIDDeviceUsageKey: $0] as [String: Any]
    }
    IOHIDManagerSetDeviceMatchingMultiple(manager, matching as CFArray)
    IOHIDManagerRegisterDeviceMatchingCallback(manager, { _, _, _, device in hidDeviceAdded(device) }, nil)
    IOHIDManagerRegisterDeviceRemovalCallback(manager, { _, _, _, device in hidDeviceRemoved(device) }, nil)
    IOHIDManagerRegisterInputValueCallback(manager, { _, _, _, value in hidValueChanged(value) }, nil)
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    if result != kIOReturnSuccess {
        let message = "HIDを開けなかった (IOReturn \(String(format: "0x%08x", UInt32(bitPattern: result))))"
        if probing { out(message) } else { FileHandle.standardError.write((message + "\n").data(using: .utf8)!) }
    }
}

//------------------------------------------------------------
// GameController の道
//------------------------------------------------------------
func readGameController() -> GCExtendedGamepad? {
    let controllers = GCController.controllers()
    if let selected = activeController, !controllers.contains(where: { $0 === selected }) {
        // 別のコントローラーに切り替える前に入力を解除する
        activeController = nil
        return nil
    }
    if activeController == nil {
        activeController = controllers.first { $0.extendedGamepad != nil }
    }
    return activeController?.extendedGamepad
}

func gameControllerControls(_ pad: GCExtendedGamepad) -> Controls {
    // 十字キーを優先する．画面の座標では下向きが正
    let dpad = pad.dpad
    let direction = dpad.xAxis.value != 0 || dpad.yAxis.value != 0 ? dpad : pad.leftThumbstick
    return Controls(
        x: Double(direction.xAxis.value), y: Double(-direction.yAxis.value),
        shot: pad.buttonA.isPressed, homing: pad.buttonX.isPressed,
        bomb: pad.buttonB.isPressed, menu: pad.buttonMenu.isPressed)
}

// --probe 用．GameController の機器の出入りと，ボタンや軸の変化を出す
func probeGameControllers() {
    let controllers = GCController.controllers()
    for controller in controllers where !knownControllers.contains(where: { $0 === controller }) {
        let profile = controller.physicalInputProfile
        out("機器 [GameController] 名前=\"\(controller.vendorName ?? "(名前なし)")\" 種類=\(controller.productCategory)"
            + " ボタン\(profile.buttons.count) 軸\(profile.axes.count) 十字キー\(profile.dpads.count)"
            + " (VID/PIDはGameControllerからは読めない)"
            + (controller.extendedGamepad == nil ? " ※Extended Gamepadではないので操作に使わない" : ""))
    }
    for controller in knownControllers where !controllers.contains(where: { $0 === controller }) {
        out("抜けた [GameController] 名前=\"\(controller.vendorName ?? "(名前なし)")\"")
        gcButtons = [:]
        gcAxes = [:]
    }
    knownControllers = controllers

    guard let profile = activeController?.physicalInputProfile else { return }
    for (name, button) in profile.buttons.sorted(by: { $0.key < $1.key }) {
        let pressed = button.isPressed
        if pressed != (gcButtons[name] ?? false) {
            gcButtons[name] = pressed
            out("ボタン \"\(name)\" \(pressed ? "押した" : "離した")")
        }
    }
    for (name, axis) in profile.axes.sorted(by: { $0.key < $1.key }) {
        let position = Double(axis.value)
        let shown = abs(position) < 0.1 ? 0 : position
        if axisWorthReporting(last: gcAxes[name] ?? 0, now: shown) {
            gcAxes[name] = shown
            out("軸 \"\(name)\" \(String(format: "%+.2f", shown))")
        }
    }
}

//------------------------------------------------------------
// 1秒に60回，操作をまとめる
//------------------------------------------------------------
func currentControls() -> Controls? {
    // GameController の機器があれば，そちらだけを使う
    if let pad = readGameController() {
        return gameControllerControls(pad)
    }
    return controls(from: hidPads.first?.raw, layout: ButtonTable.layout)
}

func tick() {
    let now = currentControls()
    if !probing {
        out(outputLine(now))
        return
    }
    probeGameControllers()
    if now != lastControls || !lastControlsShown {
        // 最初の1回は，機器があるときだけ出す
        if lastControlsShown || now != nil {
            if let c = now {
                out("  → 操作 x=\(String(format: "%+.2f", c.x)) y=\(String(format: "%+.2f", c.y))"
                    + " レーザー=\(c.shot ? 1 : 0) ホーミング=\(c.homing ? 1 : 0) ボム=\(c.bomb ? 1 : 0) メニュー=\(c.menu ? 1 : 0)")
            } else {
                out("  → 操作 なし（すべて離した扱い）")
            }
            lastControlsShown = true
        }
        lastControls = now
    }
}

func usage() -> Never {
    FileHandle.standardError.write("使い方: gamepad-macos [--probe [秒数]]\n".data(using: .utf8)!)
    exit(2)
}

@main
enum GamepadHelper {
    static func main() {
        var seconds = 60.0
        let arguments = Array(CommandLine.arguments.dropFirst())
        if !arguments.isEmpty {
            if arguments[0] != "--probe" || arguments.count > 2 { usage() }
            probing = true
            if arguments.count == 2 {
                guard let value = Double(arguments[1]), value > 0, value <= 3600 else { usage() }
                seconds = value
            }
        }

        // ゲームのウィンドウが前にあるときも読めるようにする
        GCController.shouldMonitorBackgroundEvents = true
        startHid()

        if probing {
            let layout = ButtonTable.layout
            out("probe: \(Int(seconds))秒間，ゲームパッドを調べる．ボタンの表は「\(layout.name)」"
                + "（レーザー=\(ButtonTable.shot(layout)) ホーミング=\(ButtonTable.homing(layout))"
                + " ボム=\(ButtonTable.bomb(layout)) メニュー=\(ButtonTable.menu(layout))）")
            Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { _ in
                if hidPads.isEmpty && knownControllers.isEmpty {
                    out("機器なし: ゲームパッドは見つからない（つなぐと，ここに出る）")
                }
            }
            Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
                out("probe: 終わり．HID \(hidPads.count)台，GameController \(knownControllers.count)台")
                exit(EXIT_SUCCESS)
            }
        }
        Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in tick() }
        RunLoop.main.run()
    }
}

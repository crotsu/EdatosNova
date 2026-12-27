// ボタン，軸，ハットの値を，ゲームの操作に直す．機器には触れない．
// 試験：sh tools/test-gamepad.sh

import Foundation

//------------------------------------------------------------
// ボタン番号の表（0から数えた番号）
// 実機で確かめたあとは，ここだけ直してビルドし直す．
// 番号は EdatosNova/gamepad-macos --probe で確かめられる．
// Linuxの側の EdatosNova/LinuxJoystick.java も，同じ番号（common の左，下，右，START と，
// 左スティックの軸）を持っている．片方を直したら，もう片方も直す．
//------------------------------------------------------------
struct ButtonLayout: Equatable {
    var name: String
    // 右手側の4つのボタン
    var left: Int
    var up: Int
    var down: Int
    var right: Int
    var l1: Int
    var r1: Int
    var l2: Int
    var r2: Int
    var l3: Int
    var r3: Int
    var back: Int
    var start: Int
    var guide: Int? // ない機種は nil

    // SDL_GameControllerDB にあるエレコムの多くの機種（U3613M，U3912T，U4013S など）
    static let common = ButtonLayout(
        name: "多くの機種",
        left: 0, up: 1, down: 2, right: 3,
        l1: 4, r1: 5, l2: 6, r2: 7,
        l3: 8, r3: 9, back: 10, start: 11, guide: 12)

    // U4113 だけは並びが違う．L1〜R2 は確かめていない仮の値（ゲームでは使わない）
    static let u4113 = ButtonLayout(
        name: "U4113",
        left: 0, up: 3, down: 1, right: 2,
        l1: 4, r1: 5, l2: 6, r2: 7,
        l3: 10, r3: 11, back: 8, start: 9, guide: nil)
}

enum ButtonTable {
    // いま使う並び．GP20S は，この並びで遊べることを実機で確かめた（2026-12-27）．
    static let layout = ButtonLayout.common

    // 操作の割り当て．下のボタンでレーザー，左でホーミング，右でボム，STARTでメニュー
    static func shot(_ l: ButtonLayout) -> Int { return l.down }
    static func homing(_ l: ButtonLayout) -> Int { return l.left }
    static func bomb(_ l: ButtonLayout) -> Int { return l.right }
    static func menu(_ l: ButtonLayout) -> Int { return l.start }

    // 左スティックの軸の番号（X，Y，Z，Rx，Ry，Rz…の順に0から数える）
    static let moveAxisX = 0
    static let moveAxisY = 1

    // スティックの中央のずれを無視する範囲（-1〜1のうちの長さ）
    static let deadZone = 0.20
}

//------------------------------------------------------------
// 機器から読んだままの状態と，ゲームの操作
//------------------------------------------------------------
// 向き．画面の座標に合わせて，右と下を正とする
struct Direction: Equatable {
    var x: Int
    var y: Int
    static let neutral = Direction(x: 0, y: 0)

    var name: String {
        if self == .neutral { return "中立" }
        let horizontal = x > 0 ? "右" : (x < 0 ? "左" : "")
        let vertical = y > 0 ? "下" : (y < 0 ? "上" : "")
        return horizontal + vertical
    }
}

struct RawPad {
    var buttons: Set<Int> = []       // 押されているボタンの番号
    var hat = Direction.neutral      // 十字キー
    var axes: [Int: Double] = [:]    // 軸の番号から，-1〜1にそろえた値
}

struct Controls: Equatable {
    var x = 0.0
    var y = 0.0
    var shot = false
    var homing = false
    var bomb = false
    var menu = false
}

//------------------------------------------------------------
// 値を直す関数
//------------------------------------------------------------
// ハットの値を向きに直す．最小値が上で，時計回りに進む．範囲の外の値は中立
func hatDirection(value: Int, min: Int, max: Int) -> Direction {
    if value < min || value > max { return .neutral }
    let count = max - min + 1
    var step = value - min // 8方向で数えた位置
    if count == 4 {
        step *= 2 // 4方向だけの機器
    } else if count != 8 {
        return .neutral
    }
    let table = [
        Direction(x: 0, y: -1), Direction(x: 1, y: -1), Direction(x: 1, y: 0), Direction(x: 1, y: 1),
        Direction(x: 0, y: 1), Direction(x: -1, y: 1), Direction(x: -1, y: 0), Direction(x: -1, y: -1)
    ]
    return table[step]
}

// 軸の値を -1〜1 にそろえる．範囲の外の値は端に丸める
func normalizeAxis(value: Int, min: Int, max: Int) -> Double {
    if max <= min { return 0 }
    let center = (Double(min) + Double(max)) / 2
    let half = (Double(max) - Double(min)) / 2
    return Swift.max(-1, Swift.min(1, (Double(value) - center) / half))
}

// 中央のずれを無視する．x と y を合わせた長さで決める
func applyDeadZone(x: Double, y: Double, deadZone: Double = ButtonTable.deadZone) -> (x: Double, y: Double) {
    if (x * x + y * y).squareRoot() <= deadZone { return (0, 0) }
    return (x, y)
}

// 機器の状態を操作に直す．機器がない（抜けた）ときは nil
func controls(from pad: RawPad?, layout: ButtonLayout) -> Controls? {
    guard let pad else { return nil }
    var result = Controls()
    if pad.hat != .neutral {
        // 十字キーを優先する
        result.x = Double(pad.hat.x)
        result.y = Double(pad.hat.y)
    } else {
        let stick = applyDeadZone(
            x: pad.axes[ButtonTable.moveAxisX] ?? 0,
            y: pad.axes[ButtonTable.moveAxisY] ?? 0)
        result.x = stick.x
        result.y = stick.y
    }
    result.shot = pad.buttons.contains(ButtonTable.shot(layout))
    result.homing = pad.buttons.contains(ButtonTable.homing(layout))
    result.bomb = pad.buttons.contains(ButtonTable.bomb(layout))
    result.menu = pad.buttons.contains(ButtonTable.menu(layout))
    return result
}

// スケッチ側（Gamepad.java）へ送る1行．
// 「x y レーザー ホーミング ボム メニュー」．機器がないときは「-」で，すべて離した扱いになる
func outputLine(_ controls: Controls?) -> String {
    guard let c = controls else { return "-" }
    return "\(Float(c.x)) \(Float(c.y)) \(c.shot ? 1 : 0) \(c.homing ? 1 : 0) \(c.bomb ? 1 : 0) \(c.menu ? 1 : 0)"
}

// --probe で，軸の動きを1行出すかどうか．細かい揺れでは出さない
func axisWorthReporting(last: Double, now: Double) -> Bool {
    if now == last { return false }
    if abs(now) >= 1 || now == 0 { return true } // 端に着いた，中央に戻った
    return abs(now - last) >= 0.25
}

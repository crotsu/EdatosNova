// gamepad-mapping.swift の試験．機器には触れない．
// 実行：sh tools/test-gamepad.sh

import Foundation

var failures = 0
var checks = 0

func check(_ name: String, _ condition: Bool) {
    checks += 1
    if !condition {
        failures += 1
        print("NG  \(name)")
    }
}

func near(_ a: Double, _ b: Double, _ eps: Double = 0.01) -> Bool {
    return abs(a - b) <= eps
}

// 押されているボタン，ハット，スティックから RawPad を作る
func raw(buttons: Set<Int> = [], hat: Direction = .neutral, x: Double = 0, y: Double = 0) -> RawPad {
    var pad = RawPad()
    pad.buttons = buttons
    pad.hat = hat
    pad.axes[ButtonTable.moveAxisX] = x
    pad.axes[ButtonTable.moveAxisY] = y
    return pad
}

@main
enum MappingTests {
    static func main() {
        hat()
        axis()
        deadZoneTests()
        buttons()
        movement()
        disconnect()
        probe()

        if failures == 0 {
            print("OK  \(checks) 件すべて通った")
        } else {
            print("NG  \(checks) 件のうち \(failures) 件が失敗")
            exit(EXIT_FAILURE)
        }
    }

    // ハット：0が上で，時計回りに8方向．画面の座標に合わせて下向きを正とする
    static func hat() {
        let expected: [(Int, Int)] = [
            (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)
        ]
        for (value, want) in expected.enumerated() {
            let d = hatDirection(value: value, min: 0, max: 7)
            check("ハット \(value) は (\(want.0), \(want.1))", d.x == want.0 && d.y == want.1)
        }
        check("ハット 8 は中立", hatDirection(value: 8, min: 0, max: 7) == .neutral)
        check("ハット 15 は中立", hatDirection(value: 15, min: 0, max: 7) == .neutral)
        check("ハット -1 は中立", hatDirection(value: -1, min: 0, max: 7) == .neutral)
        // 最小値が1の機器（1〜8，0が中立）
        check("ハット 1〜8 の 1 は上", hatDirection(value: 1, min: 1, max: 8) == Direction(x: 0, y: -1))
        check("ハット 1〜8 の 0 は中立", hatDirection(value: 0, min: 1, max: 8) == .neutral)
        check("ハット 1〜8 の 7 は左", hatDirection(value: 7, min: 1, max: 8) == Direction(x: -1, y: 0))
        // 4方向だけの機器（0〜3）
        check("ハット 0〜3 の 1 は右", hatDirection(value: 1, min: 0, max: 3) == Direction(x: 1, y: 0))
        check("ハット 0〜3 の 2 は下", hatDirection(value: 2, min: 0, max: 3) == Direction(x: 0, y: 1))
        check("ハット 0〜3 の 4 は中立", hatDirection(value: 4, min: 0, max: 3) == .neutral)
    }

    static func axis() {
        check("0〜255 の 0 は -1", near(normalizeAxis(value: 0, min: 0, max: 255), -1))
        check("0〜255 の 255 は 1", near(normalizeAxis(value: 255, min: 0, max: 255), 1))
        check("0〜255 の 128 はほぼ 0", near(normalizeAxis(value: 128, min: 0, max: 255), 0))
        check("0〜255 の 127 はほぼ 0", near(normalizeAxis(value: 127, min: 0, max: 255), 0))
        check("0〜255 の 191 はほぼ 0.5", near(normalizeAxis(value: 191, min: 0, max: 255), 0.5))
        check("符号つき16ビットの -32768 は -1", near(normalizeAxis(value: -32768, min: -32768, max: 32767), -1))
        check("符号つき16ビットの 32767 は 1", near(normalizeAxis(value: 32767, min: -32768, max: 32767), 1))
        check("符号つき16ビットの 0 はほぼ 0", near(normalizeAxis(value: 0, min: -32768, max: 32767), 0))
        check("符号なし16ビットの 0 は -1", near(normalizeAxis(value: 0, min: 0, max: 65535), -1))
        check("符号なし16ビットの 65535 は 1", near(normalizeAxis(value: 65535, min: 0, max: 65535), 1))
        check("符号なし16ビットの 32768 はほぼ 0", near(normalizeAxis(value: 32768, min: 0, max: 65535), 0))
        check("範囲より大きい値は 1 に丸める", normalizeAxis(value: 300, min: 0, max: 255) == 1)
        check("範囲より小さい値は -1 に丸める", normalizeAxis(value: -5, min: 0, max: 255) == -1)
        check("範囲がつぶれているときは 0", normalizeAxis(value: 5, min: 0, max: 0) == 0)
    }

    static func deadZoneTests() {
        let center = applyDeadZone(x: 0.004, y: -0.004)
        check("中央のわずかなずれは 0", center.x == 0 && center.y == 0)
        let small = applyDeadZone(x: 0.15, y: 0.1)
        check("範囲の内側（長さ0.18）は 0", small.x == 0 && small.y == 0)
        let outside = applyDeadZone(x: 0.5, y: 0)
        check("範囲の外側はそのまま", outside.x == 0.5 && outside.y == 0)
        // 片方の軸だけ見ると小さくても，合わせた長さが範囲の外なら残す
        let diagonal = applyDeadZone(x: 0.15, y: 0.15)
        check("斜めは合わせた長さで決める", diagonal.x == 0.15 && diagonal.y == 0.15)
    }

    static func buttons() {
        // 多くの機種：左0，上1，下2，右3，STARTが11
        let common = ButtonLayout.common
        check("多くの機種：下のボタン(2)でレーザー", controls(from: raw(buttons: [2]), layout: common)!.shot)
        check("多くの機種：左のボタン(0)でホーミング", controls(from: raw(buttons: [0]), layout: common)!.homing)
        check("多くの機種：右のボタン(3)でボム", controls(from: raw(buttons: [3]), layout: common)!.bomb)
        check("多くの機種：START(11)でメニュー", controls(from: raw(buttons: [11]), layout: common)!.menu)
        let up = controls(from: raw(buttons: [1]), layout: common)!
        check("多くの機種：上のボタン(1)は何もしない", !up.shot && !up.homing && !up.bomb && !up.menu)
        let back = controls(from: raw(buttons: [10]), layout: common)!
        check("多くの機種：BACK(10)は何もしない", !back.shot && !back.homing && !back.bomb && !back.menu)

        // U4113：左0，下1，右2，上3，STARTが9
        let u4113 = ButtonLayout.u4113
        check("U4113：下のボタン(1)でレーザー", controls(from: raw(buttons: [1]), layout: u4113)!.shot)
        check("U4113：左のボタン(0)でホーミング", controls(from: raw(buttons: [0]), layout: u4113)!.homing)
        check("U4113：右のボタン(2)でボム", controls(from: raw(buttons: [2]), layout: u4113)!.bomb)
        check("U4113：START(9)でメニュー", controls(from: raw(buttons: [9]), layout: u4113)!.menu)
        let up2 = controls(from: raw(buttons: [3]), layout: u4113)!
        check("U4113：上のボタン(3)は何もしない", !up2.shot && !up2.homing && !up2.bomb && !up2.menu)
        let old = controls(from: raw(buttons: [11]), layout: u4113)!
        check("U4113：11番(R3)はメニューではない", !old.menu)

        let all = controls(from: raw(buttons: [0, 2, 3, 11]), layout: common)!
        check("同時押しはすべて効く", all.shot && all.homing && all.bomb && all.menu)
        let none = controls(from: raw(), layout: common)!
        check("何も押さなければすべて離している", !none.shot && !none.homing && !none.bomb && !none.menu)
    }

    static func movement() {
        let layout = ButtonLayout.common
        let stick = controls(from: raw(x: 0.5, y: -0.75), layout: layout)!
        check("左スティックで移動", stick.x == 0.5 && stick.y == -0.75)
        let idle = controls(from: raw(x: 0.004, y: 0.004), layout: layout)!
        check("スティックの中央のずれは移動にしない", idle.x == 0 && idle.y == 0)
        let hatRight = controls(from: raw(hat: Direction(x: 1, y: 0)), layout: layout)!
        check("十字キーの右で右へ", hatRight.x == 1 && hatRight.y == 0)
        let hatDiagonal = controls(from: raw(hat: Direction(x: 1, y: -1)), layout: layout)!
        check("十字キーの右上で斜めへ", hatDiagonal.x == 1 && hatDiagonal.y == -1)
        let both = controls(from: raw(hat: Direction(x: -1, y: 0), x: 1, y: 1), layout: layout)!
        check("十字キーをスティックより優先する", both.x == -1 && both.y == 0)
        let stickDiagonal = controls(from: raw(x: 1, y: 1), layout: layout)!
        check("スティックの斜めはそのまま渡す", stickDiagonal.x == 1 && stickDiagonal.y == 1)

        // 他の軸（右スティックなど）は移動に使わない
        var other = raw()
        other.axes[2] = 1
        other.axes[3] = -1
        let ignored = controls(from: other, layout: layout)!
        check("軸2と軸3は移動に使わない", ignored.x == 0 && ignored.y == 0)
    }

    static func disconnect() {
        check("機器がないときの操作は nil", controls(from: nil, layout: .common) == nil)
        check("機器がないときの出力は -", outputLine(nil) == "-")

        // ボタンを押したまま抜けても，押した状態が残らない
        let held = controls(from: raw(buttons: [2, 3], x: 1, y: 0), layout: .common)
        check("押している間の出力", outputLine(held) == "1.0 0.0 1 0 1 0")
        check("抜けたあとの出力は -", outputLine(controls(from: nil, layout: .common)) == "-")

        // 差し直した機器は，何も押していない状態から始まる
        check("差し直したあとの出力", outputLine(controls(from: RawPad(), layout: .common)) == "0.0 0.0 0 0 0 0")

        // スケッチ側（Gamepad.java）は，空白で区切った6つの欄を読む
        let fields = outputLine(held).split(separator: " ")
        check("出力は6つの欄", fields.count == 6)
        check("x と y は数として読める", fields.count == 6 && Float(String(fields[0])) != nil && Float(String(fields[1])) != nil)
    }

    // --probe で軸の動きを出すかどうか
    static func probe() {
        check("同じ値は出さない", !axisWorthReporting(last: 0.5, now: 0.5))
        check("わずかな動きは出さない", !axisWorthReporting(last: 0.5, now: 0.55))
        check("大きな動きは出す", axisWorthReporting(last: 0, now: 0.3))
        check("端に着いたら出す", axisWorthReporting(last: 0.9, now: 1))
        check("中央に戻ったら出す", axisWorthReporting(last: 0.1, now: 0))
        check("端のままなら出さない", !axisWorthReporting(last: 1, now: 1))
        check("ハットの名前：中立", Direction.neutral.name == "中立")
        check("ハットの名前：右上", Direction(x: 1, y: -1).name == "右上")
        check("ハットの名前：左下", Direction(x: -1, y: 1).name == "左下")
    }
}

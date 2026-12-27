import Foundation
import GameController

// この補助プログラムは Processing のウィンドウとは別のプロセスで動く。
GCController.shouldMonitorBackgroundEvents = true

var activeController: GCController?

func readGamepad() -> GCExtendedGamepad? {
    let controllers = GCController.controllers()
    if let selected = activeController, !controllers.contains(where: { $0 === selected }) {
        // 別のコントローラーに切り替える前に入力を解除する。
        activeController = nil
        return nil
    }
    if activeController == nil {
        activeController = controllers.first { $0.extendedGamepad != nil }
    }
    return activeController?.extendedGamepad
}

func sendState(_ pad: GCExtendedGamepad?) {
    guard let pad else {
        print("-")
        return
    }

    // 機種に合わせて変更する割り当て。十字キーを優先する。
    let dpad = pad.dpad
    let direction = dpad.xAxis.value != 0 || dpad.yAxis.value != 0 ? dpad : pad.leftThumbstick
    let shot = pad.buttonA.isPressed
    let homing = pad.buttonX.isPressed
    let bomb = pad.buttonB.isPressed
    let menu = pad.buttonMenu.isPressed

    // x y 射撃 ホーミング ボム メニュー。画面座標では下向きが正。
    print("\(direction.xAxis.value) \(-direction.yAxis.value) \(shot ? 1 : 0) \(homing ? 1 : 0) \(bomb ? 1 : 0) \(menu ? 1 : 0)")
}

Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in
    sendState(readGamepad())
    if fflush(stdout) != 0 { exit(EXIT_FAILURE) }
}
RunLoop.main.run()

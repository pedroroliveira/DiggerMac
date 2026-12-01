import AppKit
import SpriteKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var coordinator: GameCoordinator?
    #if DEBUG
    private var autopilot: Autopilot?
    #endif

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenuBuilder.makeMainMenu(target: self)

        let gameView = GameView(frame: NSRect(x: 0, y: 0, width: 960, height: 600))
        gameView.ignoresSiblingOrder = true
        gameView.preferredFramesPerSecond = 60
        gameView.allowsTransparency = false
        gameView.shouldCullNonVisibleNodes = false

        let container = GameContainerView(gameView: gameView)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 600),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Garimpo"
        window.contentView = container
        window.contentMinSize = GridGeometry.sceneSize
        window.collectionBehavior = [.fullScreenPrimary]
        window.backgroundColor = .black
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("GarimpoMainWindow")
        if !window.setFrameUsingName("GarimpoMainWindow") {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(gameView)
        self.window = window

        #if DEBUG
        // Scripted runs use their own, muted preferences and an empty ranking.
        let autopilotPath = ProcessInfo.processInfo.environment["GARIMPO_AUTOPILOT"] ?? ""
        let defaults = autopilotPath.isEmpty ? UserDefaults.standard : Autopilot.makeIsolatedDefaults()
        #else
        let defaults = UserDefaults.standard
        #endif

        let coordinator = GameCoordinator(view: gameView, defaults: defaults)
        self.coordinator = coordinator
        coordinator.showTitle()

        NSApp.activate(ignoringOtherApps: true)

        #if DEBUG
        if !autopilotPath.isEmpty {
            let pilot = Autopilot(coordinator: coordinator, outputDirectory: URL(fileURLWithPath: autopilotPath))
            autopilot = pilot
            pilot.start()
        }
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationDidResignActive(_ notification: Notification) {
        coordinator?.handleSystemFocusLoss()
    }

    func windowDidResignKey(_ notification: Notification) {
        coordinator?.handleSystemFocusLoss()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        coordinator?.handleSystemFocusLoss()
    }

    // MARK: Menu actions

    @objc func setWindowScale(_ sender: NSMenuItem) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        let scale = CGFloat(sender.tag)
        let size = NSSize(width: GridGeometry.sceneSize.width * scale, height: GridGeometry.sceneSize.height * scale)
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = window.frame.origin
        frame.origin.y += window.frame.height - frame.height
        window.setFrame(frame, display: true, animate: true)
    }

    @objc func showRankingReset(_ sender: Any?) {
        let alert = NSAlert()
        alert.messageText = "Apagar o ranking local?"
        alert.informativeText = "As dez melhores pontuações salvas neste Mac serão removidas."
        alert.addButton(withTitle: "Apagar")
        alert.addButton(withTitle: "Cancelar")
        if alert.runModal() == .alertFirstButtonReturn {
            coordinator?.highScores.reset()
            coordinator?.showTitle()
        }
    }
}

@MainActor
enum MainMenuBuilder {
    static func makeMainMenu(target: AppDelegate) -> NSMenu {
        let main = NSMenu()

        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "Garimpo")
        appMenu.addItem(withTitle: "Sobre o Garimpo", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let reset = appMenu.addItem(withTitle: "Apagar Ranking…", action: #selector(AppDelegate.showRankingReset(_:)), keyEquivalent: "")
        reset.target = target
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Ocultar Garimpo", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Encerrar Garimpo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let windowItem = NSMenuItem()
        main.addItem(windowItem)
        let windowMenu = NSMenu(title: "Janela")
        for scale in 2...5 {
            let item = windowMenu.addItem(withTitle: "Tamanho \(scale)×", action: #selector(AppDelegate.setWindowScale(_:)),
                                          keyEquivalent: "\(scale)")
            item.tag = scale
            item.target = target
        }
        windowMenu.addItem(.separator())
        let fullScreen = windowMenu.addItem(withTitle: "Tela Cheia", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        windowMenu.addItem(withTitle: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu
        return main
    }
}

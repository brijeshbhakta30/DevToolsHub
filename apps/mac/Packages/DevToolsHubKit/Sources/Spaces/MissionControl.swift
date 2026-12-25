import AppKit
import Foundation

/// The row of Spaces along the top of one display in Mission Control. In global coordinates, with y going down.
public struct MissionControlBar: Equatable, Sendable {
    public let displayFrame: CGRect
    public let frame: CGRect
    /// Each Space as macOS reports it, in order: its picture, or only its label while the bar is small.
    public let spaces: [CGRect]

    public init(displayFrame: CGRect, frame: CGRect, spaces: [CGRect]) {
        self.displayFrame = displayFrame
        self.frame = frame
        self.spaces = spaces
    }

    /// Where a name goes so that it covers macOS's own label.
    public struct Spot: Equatable, Sendable {
        public let center: CGPoint
        public let height: CGFloat
        /// Narrower than this and macOS's label would show at the sides.
        public let minWidth: CGFloat
        /// Wider than this and it would reach the next label.
        public let maxWidth: CGFloat
    }

    /// Nil for a Space being dragged out of the bar.
    public func spot(at index: Int, isFullScreen: Bool) -> Spot? {
        let space = spaces[index]
        let nearest = spaces.indices.filter { $0 != index }.map { abs(spaces[$0].midX - space.midX) }.min()
        // Until the pointer reaches the bar, it only has labels. macOS reports those above the screen,
        // as if the bar were still hidden, so only their x is used.
        if space.height < 36 {
            let maxWidth = max((nearest ?? 244) - 4, 0)
            return Spot(center: CGPoint(x: space.midX, y: frame.midY), height: 24,
                        minWidth: min(space.width + 20, maxWidth), maxWidth: maxWidth)
        }
        guard space.midY > frame.minY, space.maxY < frame.maxY else { return nil }
        let maxWidth = max((nearest ?? 246) - 6, 0)
        // Under a full-screen app is the app's name, which can be as wide as the picture.
        return Spot(center: CGPoint(x: space.midX, y: (space.maxY + frame.maxY) / 2), height: 22,
                    minWidth: min(isFullScreen ? space.width : 80, maxWidth), maxWidth: maxWidth)
    }
}

/// Says when Mission Control opens and closes, and where its Spaces are. The Dock draws it and describes it to
/// accessibility tools, so this needs the Accessibility permission. It only reads; nothing in the Dock is changed.
@MainActor
public final class MissionControlWatcher {
    /// macOS 27 no longer says when Mission Control opens.
    public static let isSupported = ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27

    /// Called with the bars on every display whenever they change, and with none when it closes.
    public var onChange: ([MissionControlBar]) -> Void = { _ in }

    private var observer: AXObserver?
    private var dockExit: DispatchSourceProcess?
    private var follow: Task<Void, Never>?
    private static let opened = ["AXExposeShowAllWindows", "AXExposeShowFrontWindows"]
    private static let closed = ["AXExposeExit", "AXExposeShowDesktop"]

    public init() {}

    public var isRunning: Bool { observer != nil }

    /// Does nothing when already running, or without the permission.
    public func start() {
        guard Self.isSupported, observer == nil, AXIsProcessTrusted(), let dock = Self.dock else { return }
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, name, context in
            guard let context else { return }
            let watcher = Unmanaged<MissionControlWatcher>.fromOpaque(context).takeUnretainedValue()
            let name = name as String
            // Added to the main run loop below, so it's called on the main thread.
            MainActor.assumeIsolated { watcher.received(name) }
        }
        guard AXObserverCreate(dock, callback, &created) == .success, let created else { return }
        let app = AXUIElementCreateApplication(dock)
        let context = Unmanaged.passUnretained(self).toOpaque()
        for name in Self.opened + Self.closed {
            guard AXObserverAddNotification(created, app, name as CFString, context) == .success else { return }
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created

        // The Dock sometimes restarts, such as after changing some settings.
        let exit = DispatchSource.makeProcessSource(identifier: dock, eventMask: .exit, queue: .main)
        exit.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.stop()
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(2))
                    self?.start()
                }
            }
        }
        exit.resume()
        dockExit = exit
    }

    public func stop() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        dockExit?.cancel()
        dockExit = nil
        end()
    }

    private func received(_ name: String) {
        guard observer != nil else { return }
        if Self.opened.contains(name) { begin() } else { end() }
    }

    private func end() {
        guard follow != nil else { return }
        follow?.cancel()
        follow = nil
        onChange([])
    }

    /// The bar grows when the pointer reaches it, and Spaces can be added, removed and dragged. macOS doesn't
    /// say when, so this looks again and again, but only while Mission Control is open.
    private func begin() {
        guard let dock = Self.dock else { return }
        follow?.cancel()
        follow = Task { [weak self] in
            var last: [MissionControlBar] = []
            var lastSeen = Date()
            while !Task.isCancelled {
                let bars = await Task.detached(priority: .userInitiated) { Self.read(dock: dock) }.value
                guard !Task.isCancelled, let self else { return }
                if let bars {
                    lastSeen = Date()
                    if bars != last { onChange(bars) }
                    last = bars
                } else if Date().timeIntervalSince(lastSeen) > 1 {
                    return end() // Closed without saying so.
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private static var dock: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier
    }

    /// Nil when Mission Control isn't open.
    private nonisolated static func read(dock: pid_t) -> [MissionControlBar]? {
        let app = AXUIElementCreateApplication(dock)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let group = children(of: app).first(where: { identifier(of: $0) == "mc" }) else { return nil }
        return children(of: group).filter { identifier(of: $0) == "mc.display" }.compactMap { display in
            guard let bar = children(of: display).first(where: { identifier(of: $0) == "mc.spaces" }),
                  let list = children(of: bar).first(where: { identifier(of: $0) == "mc.spaces.list" }),
                  let displayFrame = frame(of: display), let barFrame = frame(of: bar) else { return nil }
            let elements = children(of: list)
            let spaces = elements.compactMap(frame(of:))
            // One missing would put the names after it on the wrong Spaces.
            guard spaces.count == elements.count else { return nil }
            return MissionControlBar(displayFrame: displayFrame, frame: barFrame, spaces: spaces)
        }
    }

    private nonisolated static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private nonisolated static func children(of element: AXUIElement) -> [AXUIElement] {
        value(kAXChildrenAttribute, of: element) as? [AXUIElement] ?? []
    }

    private nonisolated static func identifier(of element: AXUIElement) -> String? {
        value(kAXIdentifierAttribute, of: element) as? String
    }

    private nonisolated static func frame(of element: AXUIElement) -> CGRect? {
        guard let position = value(kAXPositionAttribute, of: element), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = value(kAXSizeAttribute, of: element), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var frame = CGRect.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &frame.size) else { return nil }
        return frame
    }
}

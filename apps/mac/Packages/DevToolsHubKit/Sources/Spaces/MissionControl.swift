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

/// One look at the Dock.
enum MissionControlReading: Equatable, Sendable {
    case open([MissionControlBar])
    case closed
    /// The Dock was too busy to answer, which says nothing about Mission Control.
    case unknown
}

/// Decides what to do with each look at the Dock while Mission Control is open.
struct MissionControlSession {
    enum Step: Equatable {
        case show([MissionControlBar]), wait, finish
    }

    private var last: [MissionControlBar]?
    private var lastShown = Date.distantPast
    private var lastOpen: Date
    private var lastAnswer: Date
    private var closing: Date?

    init(at now: Date) {
        lastOpen = now
        lastAnswer = now
    }

    mutating func saidClosed(at now: Date) {
        closing = now
        last = nil
    }

    mutating func reopened() { closing = nil }

    mutating func next(_ reading: MissionControlReading, at now: Date) -> Step {
        switch reading {
        case .unknown:
            return now.timeIntervalSince(lastAnswer) > 5 ? .finish : .wait
        case .closed:
            lastAnswer = now
            return now.timeIntervalSince(lastOpen) > 1 ? .finish : .wait
        case .open(let bars):
            lastAnswer = now
            lastOpen = now
            // Gives the closing animation time to finish. Still there after that means it didn't close.
            if let closing, now.timeIntervalSince(closing) < 0.6 { return .wait }
            closing = nil
            // Again now and then without a change, since the list of Spaces can be a moment behind the bar.
            guard bars != last || now.timeIntervalSince(lastShown) > 0.25 else { return .wait }
            last = bars
            lastShown = now
            return .show(bars)
        }
    }
}

/// Says when Mission Control opens and closes, and where its Spaces are. The Dock draws it and describes it to
/// accessibility tools, so this needs the Accessibility permission. It only reads; nothing in the Dock is changed.
@MainActor
public final class MissionControlWatcher {
    /// macOS 27 no longer says when Mission Control opens.
    public static let isSupported = ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27

    /// Called with the bars on every display when they change and a few times a second, and with none when
    /// it closes.
    public var onChange: ([MissionControlBar]) -> Void = { _ in }

    private var observer: AXObserver?
    private var dockExit: DispatchSourceProcess?
    private var follow: Task<Void, Never>?
    private var session = MissionControlSession(at: .distantPast)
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

    /// These only say when to start looking. Whether it's open is decided by what's there, since macOS can
    /// say it closed when it didn't, such as when a swipe is started and taken back.
    func received(_ name: String) {
        guard observer != nil else { return }
        if Self.opened.contains(name) {
            session.reopened()
            if follow == nil { begin() }
        } else if follow != nil {
            session.saidClosed(at: Date())
            onChange([])
        }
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
        session = MissionControlSession(at: Date())
        follow = Task { [weak self] in
            while !Task.isCancelled {
                let reading = await Task.detached(priority: .userInitiated) { Self.read(dock: dock) }.value
                guard !Task.isCancelled, let self else { return }
                switch session.next(reading, at: Date()) {
                case .show(let bars): onChange(bars)
                case .wait: break
                case .finish: return end()
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private static var dock: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier
    }

    private nonisolated static func read(dock: pid_t) -> MissionControlReading {
        let app = AXUIElementCreateApplication(dock)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let top = children(of: app) else { return .unknown }
        guard let group = top.first(where: { identifier(of: $0) == "mc" }) else { return .closed }
        guard let displays = children(of: group) else { return .unknown }
        var bars: [MissionControlBar] = []
        for display in displays where identifier(of: display) == "mc.display" {
            guard let parts = children(of: display) else { return .unknown }
            guard let bar = parts.first(where: { identifier(of: $0) == "mc.spaces" }) else { continue }
            guard let list = children(of: bar)?.first(where: { identifier(of: $0) == "mc.spaces.list" }),
                  let elements = children(of: list), let displayFrame = frame(of: display), let barFrame = frame(of: bar)
            else { return .unknown }
            let spaces = elements.compactMap(frame(of:))
            // One missing would put the names after it on the wrong Spaces.
            guard spaces.count == elements.count else { return .unknown }
            bars.append(MissionControlBar(displayFrame: displayFrame, frame: barFrame, spaces: spaces))
        }
        return .open(bars)
    }

    private nonisolated static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    /// Nil when it didn't answer.
    private nonisolated static func children(of element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) {
        case .success: return value as? [AXUIElement] ?? []
        case .noValue, .attributeUnsupported: return []
        default: return nil
        }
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

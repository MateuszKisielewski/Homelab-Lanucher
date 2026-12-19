import AppKit
import SwiftUI

extension View {
    func pullToRefresh(action: @escaping () async -> Void) -> some View {
        modifier(PullToRefreshModifier(action: action))
    }
}

private struct PullToRefreshModifier: ViewModifier {
    let action: () async -> Void

    private let wheelThreshold: CGFloat = 5
    private let trackpadThreshold: CGFloat = 400

    @ViewState private var isAtTop = true
    @ViewState private var progress: CGFloat = 0
    @ViewState private var phase: Phase = .idle
    @ViewState private var box = MonitorBox()

    enum Phase: Equatable {
        case idle
        case refreshing
        case done(Date)
    }

    func body(content: Content) -> some View {
        content
            .scrollBounceBehavior(.always, axes: .vertical)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top <= 0.5
            } action: { _, atTop in
                isAtTop = atTop
            }
            .overlay(alignment: .top) {
                indicator
                    .padding(.top, 6)
                    .allowsHitTesting(false)
            }
            .background(WindowAccessor { box.window = $0 })
            .onAppear(perform: installMonitor)
            .onDisappear(perform: removeMonitor)
    }

    private func trigger() {
        guard phase != .refreshing else { return }
        withAnimation(.easeOut(duration: 0.15)) {
            phase = .refreshing
            progress = 0
        }

        Task { @MainActor in
            let start = Date()
            await action()
            let elapsed = Date().timeIntervalSince(start)
            if elapsed < 0.7 {
                try? await Task.sleep(for: .seconds(0.7 - elapsed))
            }
            let finished = Date()
            withAnimation(.easeOut(duration: 0.2)) { phase = .done(finished) }
            try? await Task.sleep(for: .seconds(1.8))
            if phase == .done(finished) {
                withAnimation(.easeOut(duration: 0.3)) { phase = .idle }
            }
        }
    }

    private func installMonitor() {
        guard box.monitor == nil else { return }
        box.monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            handle(event)
            return event
        }
    }

    private func removeMonitor() {
        if let monitor = box.monitor {
            NSEvent.removeMonitor(monitor)
            box.monitor = nil
        }
        box.resetTask?.cancel()
    }

    private func handle(_ event: NSEvent) {
        let eventWindow = event.window ?? NSApp.window(withWindowNumber: event.windowNumber)
        guard let window = box.window, eventWindow === window else { return }

        let precise = event.hasPreciseScrollingDeltas

        if precise {
            if event.phase.contains(.began) {
                box.pull = 0
                box.gestureConsumed = false
            }
            if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                reset()
                return
            }
        }

        guard event.momentumPhase.isEmpty else { return }
        guard !(precise && box.gestureConsumed) else { return }

        guard isAtTop, event.scrollingDeltaY > 0 else {
            if event.scrollingDeltaY < 0 { reset() }
            return
        }

        box.pull += event.scrollingDeltaY
        let threshold = precise ? trackpadThreshold : wheelThreshold
        progress = min(1, box.pull / threshold)

        if box.pull >= threshold {
            box.pull = 0
            box.gestureConsumed = precise
            trigger()
        }

        if !precise {
            box.resetTask?.cancel()
            box.resetTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
                reset()
            }
        }
    }

    private func reset() {
        box.pull = 0
        if progress != 0 {
            withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
        }
    }

    @ViewBuilder
    private var indicator: some View {
        switch phase {
        case .refreshing:
            pill {
                ProgressView().controlSize(.small)
                Text(tr("Checking services…", "Sprawdzam usługi…"))
            }
            .transition(.opacity.combined(with: .move(edge: .top)))

        case .done(let date):
            pill {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.online)
                Text(tr("Updated at \(date.formatted(date: .omitted, time: .standard))", "Zaktualizowano o \(date.formatted(date: .omitted, time: .standard))"))
            }
            .transition(.opacity)

        case .idle:
            if progress > 0.05 {
                pill {
                    Image(systemName: "arrow.clockwise")
                        .rotationEffect(.degrees(progress * 300))
                    Text(tr("Keep scrolling up to refresh", "Przewiń dalej w górę, aby odświeżyć"))
                }
                .opacity(0.4 + 0.6 * progress)
                .transition(.opacity)
            }
        }
    }

    private func pill<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        HStack(spacing: 7) { label() }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.tileBorder, lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

private final class MonitorBox {
    weak var window: NSWindow?
    var monitor: Any?
    var resetTask: Task<Void, Never>?
    var pull: CGFloat = 0
    var gestureConsumed = false
}

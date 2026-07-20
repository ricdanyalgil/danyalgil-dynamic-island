import SwiftUI
import UniformTypeIdentifiers

/// Root view drawn inside the transparent panel.
struct NotchContentView: View {
    @EnvironmentObject var vm: NotchViewModel

    /// With a notch: notch shape (flared at the top). Without one: fully
    /// rounded pill, iPhone Dynamic Island style.
    @ViewBuilder private var islandShape: some View {
        if vm.hasNotch {
            NotchShape(
                topRadius: vm.state == .expanded ? 16 : 9,
                bottomRadius: vm.state == .expanded ? 38 : 16
            )
            .fill(Color.black)
        } else {
            RoundedRectangle(
                cornerRadius: vm.state == .expanded ? 32 : vm.shapeSize.height / 2,
                style: .continuous
            )
            .fill(Color.black)
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            islandShape
            .frame(width: vm.shapeSize.width, height: vm.shapeSize.height)
            .shadow(
                color: .black.opacity(vm.state == .expanded || vm.isShowingNotification || !vm.hasNotch ? 0.55 : 0),
                radius: 20, y: 10
            )
            .overlay(alignment: .top) {
                if vm.state == .expanded {
                    ExpandedView()
                } else {
                    ClosedWingsView()
                }
            }
            .onHover { hovering in
                if hovering {
                    vm.cancelCollapse()
                    // Keep notification cards visible and clickable. The
                    // regular island still expands immediately on hover.
                    if !vm.isShowingNotification {
                        vm.beginHoverExpansion()
                    }
                } else {
                    vm.cancelHoverExpansion()
                    vm.collapse(after: 0.4)
                }
            }
            .onDrop(of: [.fileURL], delegate: NotchDropDelegate(vm: vm))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: vm.state)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: vm.activity)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: vm.media)
    }
}

// MARK: - Closed state (side wings)

struct ClosedWingsView: View {
    @EnvironmentObject var vm: NotchViewModel

    @ViewBuilder
    var body: some View {
        if case .notification(let notification) = vm.activity {
            NotificationCard(notification: notification)
        } else if vm.hasNotch {
            // Content in the "wings" around the physical notch
            let wing = max((vm.shapeSize.width - vm.notchSize.width) / 2, 0)
            HStack(spacing: 0) {
                leftContent
                    .frame(width: wing, height: vm.shapeSize.height)
                Spacer()
                    .frame(width: vm.notchSize.width)
                rightContent
                    .frame(width: wing, height: vm.shapeSize.height)
            }
            .frame(width: vm.shapeSize.width, height: vm.shapeSize.height)
        } else {
            // Floating pill: centered content
            HStack(spacing: 8) {
                leftContent
                rightContent
            }
            .frame(width: vm.shapeSize.width, height: vm.shapeSize.height)
        }
    }

    @ViewBuilder private var leftContent: some View {
        switch vm.activity {
        case .none:
            if vm.productivityEnabled && vm.pomodoroRunning {
                Label(L10n.text("Focus"), systemImage: "timer")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.orange)
                    .padding(.leading, 10)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if vm.productivityEnabled && vm.stopwatchRunning {
                Label(L10n.text("Stopwatch"), systemImage: "stopwatch.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .padding(.leading, 10)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if vm.privacyIndicatorsEnabled && vm.cameraInUse {
                Label(L10n.text("Camera"), systemImage: "video.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.green)
                    .padding(.leading, 10)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if vm.privacyIndicatorsEnabled && vm.microphoneInUse {
                Image(systemName: "mic.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 8)
            } else if vm.media.hasContent && vm.media.isPlaying && !vm.silentMode {
                ArtworkView(image: vm.media.artwork, size: 20, corner: 5)
                    .padding(.leading, 12)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        case .hud(let kind, let value):
            Image(systemName: kind == .volume ? volumeSymbol(value) : kind.symbolBase)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 8)
        case .battery(let pluggedIn):
            Image(systemName: pluggedIn ? "bolt.fill" : "powerplug.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(pluggedIn ? .green : .gray)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 8)
        case .audioDevice:
            Image(systemName: "headphones")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.cyan)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 8)
        case .notification(let notif):
            HStack(spacing: 6) {
                Image(systemName: notif.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(notif.tint)
                Text(notif.appName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.leading, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var rightContent: some View {
        switch vm.activity {
        case .none:
            if vm.productivityEnabled && vm.pomodoroRunning {
                Text(NotchViewModel.productivityTimeString(TimeInterval(vm.pomodoroRemaining)))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if vm.productivityEnabled && vm.stopwatchRunning {
                Text(NotchViewModel.productivityTimeString(vm.stopwatchElapsed))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if vm.privacyIndicatorsEnabled && vm.microphoneInUse {
                MicrophoneActivityBars()
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if vm.privacyIndicatorsEnabled && vm.cameraInUse {
                Text(L10n.text("In use"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if vm.media.hasContent && vm.media.isPlaying && !vm.silentMode {
                AudioBarsView(playing: true)
                    .padding(.trailing, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .hud(_, let value):
            HUDBarView(value: CGFloat(value))
                .padding(.leading, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .battery:
            Text("\(vm.batteryLevel)%")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(vm.batteryLevel <= 20 ? .red : .green)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 8)
        case .audioDevice(let name):
            Text(name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 8)
        case .notification(let notif):
            Text(notif.title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .padding(.trailing, 14)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func volumeSymbol(_ value: Float) -> String {
        switch value {
        case 0: return "speaker.slash.fill"
        case ..<0.34: return "speaker.wave.1.fill"
        case ..<0.67: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }
}

/// A single, readable card below the notch. This follows the visual hierarchy
/// of macOS notifications: source, title, details and an explicit action.
struct NotificationCard: View {
    @EnvironmentObject var vm: NotchViewModel
    let notification: AppNotification

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(notification.tint.opacity(0.2))
                Image(systemName: notification.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(notification.tint)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(notification.appName.uppercased())
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(notification.tint)
                    Spacer(minLength: 4)
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(context.date, format: .dateTime.hour().minute())
                            .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(.gray)
                    }
                }
                Text(notification.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if !notification.body.isEmpty {
                    Text(notification.body)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }
            }

            if notification.actionURL != nil {
                Button {
                    vm.openNotificationAction(notification)
                } label: {
                    Label(notification.actionTitle ?? L10n.text("Open"), systemImage: "arrow.up.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .frame(height: 30)
                        .background(Capsule().fill(notification.tint.opacity(0.85)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, vm.hasNotch ? vm.notchSize.height + 8 : 14)
        .padding(.bottom, 12)
        .frame(width: vm.shapeSize.width, height: vm.shapeSize.height, alignment: .top)
    }
}

// MARK: - Small components

struct ArtworkView: View {
    var image: NSImage?
    var size: CGFloat
    var corner: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.gray.opacity(0.25)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.42))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

struct AudioBarsView: View {
    var playing: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !playing)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2.5) {
                ForEach(0..<4, id: \.self) { i in
                    let phase = t * 4.2 + Double(i) * 1.1
                    let scale = playing ? (0.35 + 0.65 * abs(sin(phase))) : 0.25
                    Capsule()
                        .fill(Color.green)
                        .frame(width: 2.5, height: 14 * scale)
                }
            }
            .frame(height: 14)
        }
    }
}

struct MicrophoneActivityBars: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { index in
                    let wave = 0.25 + 0.75 * abs(sin(t * 3.8 + Double(index) * 0.9))
                    Capsule()
                        .fill(Color.orange)
                        .frame(width: 2.5, height: 14 * wave)
                }
            }
            .frame(height: 16)
        }
        .help(L10n.text("Microphone in use — visual indicator only, no audio capture"))
    }
}

struct HUDBarView: View {
    var value: CGFloat

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.25))
                Capsule().fill(Color.white)
                    .frame(width: max(geo.size.width * min(max(value, 0), 1), 4))
            }
        }
        .frame(width: 46, height: 5)
    }
}

struct BatteryIconView: View {
    var level: Int
    var charging: Bool

    private var fillColor: Color {
        if charging { return .green }
        if level <= 20 { return .red }
        return .white
    }

    var body: some View {
        HStack(spacing: 5) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3.5)
                    .stroke(Color.white.opacity(0.5), lineWidth: 1)
                    .frame(width: 24, height: 11)
                RoundedRectangle(cornerRadius: 2)
                    .fill(fillColor)
                    .frame(width: max(20 * CGFloat(level) / 100, 2), height: 7)
                    .padding(.leading, 2)
                if charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 24)
                }
            }
            Text("\(level)%")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
        }
    }
}

// MARK: - Drag & drop

struct NotchDropDelegate: DropDelegate {
    let vm: NotchViewModel

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        Task { @MainActor in vm.setDragTargeted(true) }
    }

    func dropExited(info: DropInfo) {
        Task { @MainActor in
            vm.setDragTargeted(false)
            vm.collapse(after: 1.0)
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        let providers = info.itemProviders(for: [.fileURL])
        guard !providers.isEmpty else { return false }

        for provider in providers {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let u = item as? URL {
                    url = u
                }
                guard let url else { return }
                Task { @MainActor in
                    vm.addFiles([url])
                }
            }
        }
        Task { @MainActor in vm.setDragTargeted(false) }
        return true
    }
}

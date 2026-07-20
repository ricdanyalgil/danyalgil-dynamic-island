import SwiftUI

/// Content of the expanded island: media, tray, calendar and widgets.
struct ExpandedView: View {
    @EnvironmentObject var vm: NotchViewModel

    var body: some View {
        VStack(spacing: 8) {
            header
            if vm.privacyIndicatorsEnabled && (vm.cameraInUse || vm.microphoneInUse) {
                PrivacyActivityStrip()
            }
            Group {
                switch vm.expandedTab {
                case .media: MediaCard()
                case .tray: TrayCard()
                case .calendar: CalendarCard()
                case .widgets: WidgetsCard()
                case .productivity: ProductivityCard()
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, 26)
        .padding(.top, vm.notchSize.height + 4)
        .padding(.bottom, 14)
        .frame(width: vm.shapeSize.width, height: vm.shapeSize.height)
    }

    private var header: some View {
        HStack(spacing: 12) {
            tabButton(.media, symbol: "music.note")
            tabButton(.calendar, symbol: "calendar")
            tabButton(.widgets, symbol: "square.grid.2x2.fill")
            if vm.productivityEnabled {
                tabButton(.productivity, symbol: "checkmark.circle.fill")
            }
            tabButton(.tray, symbol: "tray.fill")
            Spacer()
            if let meeting = vm.joinableMeeting {
                Button {
                    vm.openMeeting(meeting)
                } label: {
                    Label(L10n.text("Join"), systemImage: "video.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background(Capsule().fill(Color.green.opacity(0.8)))
                }
                .buttonStyle(.plain)
                .help(L10n.format("Open the link for %@", meeting.title))
            }
            Button {
                vm.toggleSilentMode()
            } label: {
                Image(systemName: vm.silentMode ? "moon.fill" : "moon")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(vm.silentMode ? .purple : .gray)
                    .frame(width: 24, height: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.purple.opacity(vm.silentMode ? 0.25 : 0))
                    )
            }
            .buttonStyle(.plain)
            .help(L10n.text(vm.silentMode ? "Silent mode enabled" : "Enable silent mode"))
            if let weather = vm.weather {
                HStack(spacing: 4) {
                    Image(systemName: weather.symbol)
                        .font(.system(size: 11))
                        .foregroundStyle(.yellow)
                    Text(weather.display)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            BatteryIconView(level: vm.batteryLevel, charging: vm.batteryCharging)
        }
    }

    private func tabButton(_ tab: ExpandedTab, symbol: String) -> some View {
        let tint = tabTint(tab)
        return Button {
            #if DEBUG
            if vm.documentationMode { return }
            #endif
            withAnimation(.easeInOut(duration: 0.18)) { vm.expandedTab = tab }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(vm.expandedTab == tab ? tint : .gray)
                .frame(width: 31, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(vm.expandedTab == tab ? tint.opacity(0.2) : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(vm.expandedTab == tab ? tint.opacity(0.3) : Color.clear, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .help(tabTitle(tab))
    }

    private func tabTint(_ tab: ExpandedTab) -> Color {
        switch tab {
        case .media: return .pink
        case .calendar: return .red
        case .widgets: return .blue
        case .productivity: return .orange
        case .tray: return .cyan
        }
    }

    private func tabTitle(_ tab: ExpandedTab) -> String {
        switch tab {
        case .media: return L10n.text("Media")
        case .calendar: return L10n.text("Calendar")
        case .widgets: return L10n.text("Controls")
        case .productivity: return L10n.text("Productivity")
        case .tray: return L10n.text("AirDrop Tray")
        }
    }
}

struct PrivacyActivityStrip: View {
    @EnvironmentObject var vm: NotchViewModel

    var body: some View {
        HStack(spacing: 12) {
            if vm.cameraInUse {
                Label(L10n.text("Camera in use"), systemImage: "video.fill")
                    .foregroundStyle(.green)
            }
            if vm.cameraInUse && vm.microphoneInUse {
                Divider()
                    .overlay(Color.white.opacity(0.15))
                    .frame(height: 16)
            }
            if vm.microphoneInUse {
                Label(L10n.text("Microphone in use"), systemImage: "mic.fill")
                    .foregroundStyle(.orange)
                MicrophoneActivityBars()
            }
            Spacer(minLength: 0)
            Text(L10n.text("Privacy"))
                .foregroundStyle(.gray)
        }
        .font(.system(size: 10.5, weight: .semibold))
        .padding(.horizontal, 11)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.white.opacity(0.07))
        )
        .help(L10n.text("The app only detects device state; it never captures video or audio"))
    }
}

// MARK: - Media tab

struct MediaCard: View {
    @EnvironmentObject var vm: NotchViewModel

    private static func timeString(_ seconds: Double) -> String {
        let s = max(Int(seconds.rounded()), 0)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
        Group {
            if vm.media.hasContent {
                VStack(spacing: 8) {
                HStack(spacing: 14) {
                    ArtworkView(image: vm.media.artwork, size: 64, corner: 16)
                        .shadow(color: .black.opacity(0.4), radius: 8, y: 3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.media.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(vm.media.artist)
                            .font(.system(size: 12))
                            .foregroundStyle(.gray)
                            .lineLimit(1)
                    }

                    Spacer()

                    AudioBarsView(playing: vm.media.isPlaying)
                }

                // Progress bar with times
                if let duration = vm.media.duration, duration > 0 {
                    TimelineView(.periodic(from: .now, by: 0.5)) { context in
                        let elapsed = vm.media.currentElapsed(at: context.date) ?? 0
                        let progress = min(max(elapsed / duration, 0), 1)
                        HStack(spacing: 8) {
                            Text(Self.timeString(elapsed))
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundStyle(.gray)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.18))
                                    Capsule()
                                        .fill(Color.white.opacity(0.9))
                                        .frame(width: max(geo.size.width * progress, 4))
                                }
                            }
                            .frame(height: 4)
                            Text(Self.timeString(duration))
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundStyle(.gray)
                        }
                    }
                    .frame(height: 12)
                }

                HStack(spacing: 38) {
                    controlButton("backward.fill", size: 16) { vm.previousTrack() }
                    controlButton(vm.media.isPlaying ? "pause.fill" : "play.fill", size: 22) {
                        vm.togglePlayPause()
                    }
                    controlButton("forward.fill", size: 16) { vm.nextTrack() }
                }
                }
            } else {
                VStack(spacing: 7) {
                    ZStack {
                        Circle().fill(Color.pink.opacity(0.14))
                        Image(systemName: "music.note")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.pink)
                    }
                    .frame(width: 48, height: 48)
                    Text(L10n.text("Nothing playing right now"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.gray)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.pink.opacity(0.1), Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(Color.pink.opacity(0.13), lineWidth: 1)
                )
        )
    }

    private func controlButton(_ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Calendar tab (today + tomorrow; click opens Calendar)

struct CalendarCard: View {
    @EnvironmentObject var vm: NotchViewModel

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            dayColumn(title: L10n.text("Today"), events: vm.todayEvents)
            dayColumn(title: L10n.text("Tomorrow"), events: vm.tomorrowEvents)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { vm.openCalendarApp() }
        .help(L10n.text("Click to open Calendar"))
    }

    private func dayColumn(title: String, events: [CalendarEventInfo]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Image(systemName: title == L10n.text("Today") ? "calendar.circle.fill" : "calendar.badge.clock")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(title == L10n.text("Today") ? .red : .orange)
                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                if title == L10n.text("Today") {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.system(size: 9))
                        .foregroundStyle(.gray)
                }
                Spacer()
            }
            if events.isEmpty {
                Text(L10n.text("No events"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.gray)
                    .padding(.top, 2)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(events) { event in
                            HStack(spacing: 7) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(event.calendarColor)
                                    .frame(width: 3, height: 22)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(event.title)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(event.isAllDay
                                         ? L10n.text("All day")
                                         : "\(Self.timeFormatter.string(from: event.start)) – \(Self.timeFormatter.string(from: event.end))")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.gray)
                                }
                                Spacer(minLength: 0)
                                if vm.isMeetingReady(event) {
                                    Button {
                                        vm.openMeeting(event)
                                    } label: {
                                        Image(systemName: "video.fill")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(.green)
                                            .frame(width: 24, height: 22)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.text("Join meeting"))
                                }
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Color.white.opacity(0.075), lineWidth: 1)
                )
        )
    }
}

// MARK: - Productivity tab

private enum ProductivitySection: String, CaseIterable {
    case focus
    case tasks
    case stopwatch

    var title: String {
        switch self {
        case .focus: return L10n.text("Focus")
        case .tasks: return L10n.text("Tasks")
        case .stopwatch: return L10n.text("Stopwatch")
        }
    }

    var symbol: String {
        switch self {
        case .focus: return "timer"
        case .tasks: return "checklist"
        case .stopwatch: return "stopwatch.fill"
        }
    }

    var tint: Color {
        switch self {
        case .focus: return .orange
        case .tasks: return .green
        case .stopwatch: return .cyan
        }
    }
}

struct ProductivityCard: View {
    @EnvironmentObject var vm: NotchViewModel
    @State private var section: ProductivitySection = .focus
    @State private var newTaskTitle = ""

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(ProductivitySection.allCases, id: \.self) { item in
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { section = item }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: item.symbol)
                                .fixedSize()
                            Text(item.title)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                                .allowsTightening(true)
                                .layoutPriority(1)
                        }
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(section == item ? .white : .gray)
                            .symbolRenderingMode(.monochrome)
                            .frame(maxWidth: .infinity, minHeight: 31)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(
                                        section == item
                                            ? item.tint.opacity(0.3)
                                            : Color.white.opacity(0.055)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(
                                                section == item
                                                    ? item.tint.opacity(0.55)
                                                    : Color.white.opacity(0.075),
                                                lineWidth: 1
                                            )
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Group {
                switch section {
                case .focus: focusView
                case .tasks: tasksView
                case .stopwatch: stopwatchView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [section.tint.opacity(0.12), Color.white.opacity(0.045)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(section.tint.opacity(0.16), lineWidth: 1)
                    )
            )
        }
    }

    private var focusView: some View {
        HStack(spacing: 24) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: focusProgress)
                    .stroke(
                        vm.pomodoroIsBreak ? Color.purple : Color.orange,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(NotchViewModel.productivityTimeString(TimeInterval(vm.pomodoroRemaining)))
                        .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(L10n.text(vm.pomodoroIsBreak ? "Break" : "Focus"))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(vm.pomodoroIsBreak ? .purple : .orange)
                }
            }
            .frame(width: 82, height: 82)

            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.text("Pomodoro"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                    Text(L10n.text("Protect your focus, one session at a time."))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.gray)
                }
                HStack(spacing: 8) {
                    modeButton(L10n.text("25 min Focus"), selected: !vm.pomodoroIsBreak) {
                        vm.setPomodoroBreak(false)
                    }
                    modeButton(L10n.text("5 min Break"), selected: vm.pomodoroIsBreak) {
                        vm.setPomodoroBreak(true)
                    }
                }
                HStack(spacing: 10) {
                    actionButton(
                        vm.pomodoroRunning ? "pause.fill" : "play.fill",
                        title: L10n.text(vm.pomodoroRunning ? "Pause" : "Start"),
                        tint: vm.pomodoroIsBreak ? .purple : .orange
                    ) { vm.togglePomodoro() }
                    actionButton("arrow.counterclockwise", title: L10n.text("Reset"), tint: .gray) {
                        vm.resetPomodoro()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
    }

    private var tasksView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField(L10n.text("Add a task…"), text: $newTaskTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.09))
                    )
                    .onSubmit(addTask)
                Button(action: addTask) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.blue))
                }
                .buttonStyle(.plain)
            }

            if vm.productivityTasks.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "checklist")
                        .font(.system(size: 20))
                    Text(L10n.text("Your tasks will appear here"))
                        .font(.system(size: 11))
                }
                .foregroundStyle(.gray)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(vm.productivityTasks) { task in
                            HStack(spacing: 8) {
                                Button { vm.toggleProductivityTask(task) } label: {
                                    Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(task.isCompleted ? .green : .gray)
                                }
                                .buttonStyle(.plain)
                                Text(task.title)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(task.isCompleted ? .gray : .white)
                                    .strikethrough(task.isCompleted)
                                    .lineLimit(1)
                                Spacer()
                                Button { vm.removeProductivityTask(task) } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(.gray)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 9)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                            )
                        }
                    }
                }
            }
        }
    }

    private var stopwatchView: some View {
        VStack(spacing: 14) {
            Text(L10n.text("Track time without distractions"))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.gray)
            HStack(spacing: 9) {
                Image(systemName: "stopwatch.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.cyan)
                Text(NotchViewModel.productivityTimeString(vm.stopwatchElapsed, includesHours: true))
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
            }
            HStack(spacing: 10) {
                actionButton(
                    vm.stopwatchRunning ? "pause.fill" : "play.fill",
                    title: L10n.text(vm.stopwatchRunning ? "Pause" : "Start"),
                    tint: .cyan
                ) { vm.toggleStopwatch() }
                actionButton("arrow.counterclockwise", title: L10n.text("Reset"), tint: .gray) {
                    vm.resetStopwatch()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var focusProgress: CGFloat {
        let total = vm.pomodoroIsBreak ? 5 * 60 : 25 * 60
        return CGFloat(max(min(Double(total - vm.pomodoroRemaining) / Double(total), 1), 0))
    }

    private func addTask() {
        vm.addProductivityTask(newTaskTitle)
        newTaskTitle = ""
    }

    private func modeButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(selected ? .white : .gray)
                .padding(.horizontal, 9)
                .frame(height: 25)
                .background(
                    Capsule().fill(selected ? Color.white.opacity(0.16) : Color.white.opacity(0.05))
                )
        }
        .buttonStyle(.plain)
    }

    private func actionButton(
        _ symbol: String,
        title: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 29)
                .background(Capsule().fill(tint.opacity(0.8)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Widgets tab (clock, weather, Wi-Fi, sliders, shortcuts)

struct WidgetsCard: View {
    @EnvironmentObject var vm: NotchViewModel

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 9) {
                clockWidget
                weatherWidget
                wifiWidget
                bluetoothWidget
            }
            HStack(spacing: 12) {
                sliderRow(symbol: "speaker.wave.2.fill", title: L10n.text("Sound"), tint: .green, value: Binding(
                    get: { vm.volume },
                    set: { vm.setVolume($0) }
                ))
                sliderRow(symbol: "sun.max.fill", title: L10n.text("Brightness"), tint: .yellow, value: Binding(
                    get: { vm.brightness },
                    set: { vm.setBrightness($0) }
                ))
            }
            if !vm.launcherApps.isEmpty {
                launcherRow
            }
        }
    }

    private func widgetBackground(_ tint: Color) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.065))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.075), lineWidth: 1)
            )
    }

    private var clockWidget: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 1) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(context.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(widgetBackground(.purple))
        }
    }

    private var weatherWidget: some View {
        VStack(spacing: 2) {
            if let weather = vm.weather {
                HStack(spacing: 5) {
                    Image(systemName: weather.symbol)
                        .font(.system(size: 15))
                        .foregroundStyle(.yellow)
                    Text(weather.display)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Text(weather.city.isEmpty ? L10n.text("Weather") : weather.city)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(widgetBackground(.yellow))
    }

    private var wifiWidget: some View {
        Button {
            vm.toggleWifi()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: vm.wifiOn ? "wifi" : "wifi.slash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(vm.wifiOn ? .blue : .gray)
                Text(vm.wifiName ?? L10n.text(vm.wifiOn ? "Wi-Fi on" : "Wi-Fi off"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(widgetBackground(vm.wifiOn ? .blue : .gray))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var bluetoothWidget: some View {
        Button {
            vm.toggleBluetooth()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: vm.bluetoothOn
                      ? "antenna.radiowaves.left.and.right.circle.fill"
                      : "antenna.radiowaves.left.and.right.slash")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(vm.bluetoothOn ? .cyan : .gray)
                Text(L10n.text(vm.bluetoothOn ? "Bluetooth on" : "Bluetooth off"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(widgetBackground(vm.bluetoothOn ? .cyan : .gray))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sliderRow(symbol: String, title: String, tint: Color, value: Binding<Float>) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(Circle().fill(tint.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer()
                    Text("\(Int(value.wrappedValue * 100))%")
                        .font(.system(size: 9, weight: .medium).monospacedDigit())
                        .foregroundStyle(.gray)
                }
                Slider(value: value, in: 0...1)
                    .controlSize(.mini)
                    .tint(tint)
            }
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, minHeight: 42)
        .background(widgetBackground(tint))
    }

    private var launcherRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(vm.launcherApps, id: \.self) { url in
                    Button {
                        vm.openLauncherApp(url)
                    } label: {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .help(url.deletingPathExtension().lastPathComponent)
                    .contextMenu {
                        Button(L10n.text("Remove from Island")) { vm.removeLauncherApp(url) }
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
        .frame(height: 30)
    }
}

// MARK: - Tray tab (dropzone / AirDrop)

struct TrayCard: View {
    @EnvironmentObject var vm: NotchViewModel

    var body: some View {
        if vm.trayFiles.isEmpty {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                )
                .foregroundStyle(vm.isDragTargeted ? Color.blue : Color.gray.opacity(0.6))
                .overlay(
                    VStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down.on.square")
                            .font(.system(size: 20))
                        Text(L10n.text("Drop files here for AirDrop"))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(vm.isDragTargeted ? Color.blue : Color.gray)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(vm.trayFiles) { file in
                            VStack(spacing: 4) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                                    .resizable()
                                    .frame(width: 36, height: 36)
                                Text(file.name)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.white.opacity(0.85))
                                    .lineLimit(1)
                                    .frame(width: 62)
                            }
                            .onDrag { NSItemProvider(object: file.url as NSURL) }
                            .contextMenu {
                                Button(L10n.text("Remove")) { vm.removeFile(file) }
                            }
                        }
                    }
                    .padding(.horizontal, 2)
                }

                HStack(spacing: 10) {
                    Button {
                        vm.airdrop(vm.trayFiles)
                    } label: {
                        Label(L10n.text("Send via AirDrop"), systemImage: "wifi")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.blue))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.trayFiles.removeAll()
                    } label: {
                        Text(L10n.text("Clear"))
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.white.opacity(0.15)))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

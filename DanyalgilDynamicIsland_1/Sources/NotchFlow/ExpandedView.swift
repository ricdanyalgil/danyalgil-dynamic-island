import SwiftUI

/// Conteúdo da ilha expandida: mídia, bandeja, agenda e widgets.
struct ExpandedView: View {
    @EnvironmentObject var vm: NotchViewModel

    var body: some View {
        VStack(spacing: 8) {
            header
            Group {
                switch vm.expandedTab {
                case .media: MediaCard()
                case .tray: TrayCard()
                case .calendar: CalendarCard()
                case .widgets: WidgetsCard()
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
            tabButton(.tray, symbol: "tray.fill")
            Spacer()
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
            .help(vm.silentMode ? "Modo silencioso ativado" : "Ativar modo silencioso (reunião)")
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
        Button {
            vm.expandedTab = tab
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(vm.expandedTab == tab ? .white : .gray)
                .frame(width: 28, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white.opacity(vm.expandedTab == tab ? 0.15 : 0))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Aba de mídia

struct MediaCard: View {
    @EnvironmentObject var vm: NotchViewModel

    private static func timeString(_ seconds: Double) -> String {
        let s = max(Int(seconds.rounded()), 0)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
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

                // Barra de progresso com tempos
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
            VStack(spacing: 6) {
                Image(systemName: "music.note")
                    .font(.system(size: 24))
                    .foregroundStyle(.gray)
                Text("Nada tocando agora")
                    .font(.system(size: 12))
                    .foregroundStyle(.gray)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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

// MARK: - Aba da agenda (hoje + amanhã; clique abre o Calendário)

struct CalendarCard: View {
    @EnvironmentObject var vm: NotchViewModel

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            dayColumn(title: "Hoje", events: vm.todayEvents)
            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 1)
            dayColumn(title: "Amanhã", events: vm.tomorrowEvents)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { vm.openCalendarApp() }
        .help("Clique para abrir o Calendário")
    }

    private func dayColumn(title: String, events: [CalendarEventInfo]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                if title == "Hoje" {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.system(size: 9))
                        .foregroundStyle(.gray)
                }
                Spacer()
            }
            if events.isEmpty {
                Text("Sem eventos")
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
                                         ? "Dia todo"
                                         : "\(Self.timeFormatter.string(from: event.start)) – \(Self.timeFormatter.string(from: event.end))")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.gray)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Aba de widgets (relógio, clima, Wi-Fi, sliders, atalhos)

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
                sliderRow(symbol: "speaker.wave.2.fill", value: Binding(
                    get: { vm.volume },
                    set: { vm.setVolume($0) }
                ))
                sliderRow(symbol: "sun.max.fill", value: Binding(
                    get: { vm.brightness },
                    set: { vm.setBrightness($0) }
                ))
            }
            if !vm.launcherApps.isEmpty {
                launcherRow
            }
        }
    }

    private var widgetBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.08))
    }

    private var clockWidget: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 1) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(context.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.gray)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(widgetBackground)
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
                Text(weather.city.isEmpty ? "Clima" : weather.city)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(widgetBackground)
    }

    private var wifiWidget: some View {
        Button {
            vm.toggleWifi()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: vm.wifiOn ? "wifi" : "wifi.slash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(vm.wifiOn ? .blue : .gray)
                Text(vm.wifiName ?? (vm.wifiOn ? "Wi-Fi ligado" : "Wi-Fi desligado"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(widgetBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var bluetoothWidget: some View {
        Button {
            vm.toggleBluetooth()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: "bolt.horizontal.circle")
                    .symbolVariant(vm.bluetoothOn ? .fill : .none)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(vm.bluetoothOn ? .blue : .gray)
                Text(vm.bluetoothOn ? "Bluetooth on" : "Bluetooth off")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(widgetBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sliderRow(symbol: String, value: Binding<Float>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 16)
            Slider(value: value, in: 0...1)
                .controlSize(.mini)
                .tint(.white)
        }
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
                        Button("Remover da ilha") { vm.removeLauncherApp(url) }
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(height: 30)
    }
}

// MARK: - Aba da bandeja (dropzone / AirDrop)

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
                        Text("Solte arquivos aqui para AirDrop")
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
                                Button("Remover") { vm.removeFile(file) }
                            }
                        }
                    }
                    .padding(.horizontal, 2)
                }

                HStack(spacing: 10) {
                    Button {
                        vm.airdrop(vm.trayFiles)
                    } label: {
                        Label("Enviar por AirDrop", systemImage: "wifi")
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
                        Text("Limpar")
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

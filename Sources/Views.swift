import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Main window

struct ContentView: View {
    @ObservedObject var store: Store
    @AppStorage("groupedList") private var groupedList = true
    @AppStorage("language") private var language = Language.system.rawValue

    var body: some View {
        let strings = Strings(Language(rawValue: language) ?? .system)
        VStack(spacing: 0) {
            HeaderView(store: store)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)
            Divider()
            VStack(alignment: .leading, spacing: 14) {
                QuickGroupsView(store: store)
                AppListView(store: store, groupedList: $groupedList)
            }
            .padding(16)
            Divider()
            FooterView(store: store)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
        }
        .frame(width: 384)
        .environment(\.strings, strings)
        .environment(\.locale, strings.locale)
        .onAppear { store.startLive() }
        .onDisappear { store.stopLive() }
    }
}

// MARK: - Header and memory ring

struct HeaderView: View {
    @ObservedObject var store: Store
    @Environment(\.strings) private var s

    var body: some View {
        let ratio = store.memTotal > 0 ? Double(store.memUsed) / Double(store.memTotal) : 0
        let free = store.memTotal > store.memUsed ? store.memTotal - store.memUsed : 0
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text("Ebbly").font(.title3.weight(.semibold))
                Text(s.subtitle(apps: store.apps.count, free: formatBytes(free)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            MemoryRing(ratio: ratio)
                .help(s.memoryHelp(used: formatBytes(store.memUsed), total: formatBytes(store.memTotal)))
        }
    }
}

struct MemoryRing: View {
    let ratio: Double
    @Environment(\.strings) private var s

    private var color: Color { ratio > 0.85 ? .red : ratio > 0.7 ? .orange : .green }

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.1), lineWidth: 5)
            Circle()
                .trim(from: 0, to: max(0.02, min(ratio, 1)))
                .stroke(color.gradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: ratio)
            VStack(spacing: -1) {
                Text(s.percent(Int((ratio * 100).rounded())))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(s.memoryWord).font(.system(size: 7)).foregroundStyle(.secondary)
            }
        }
        .frame(width: 46, height: 46)
    }
}

// MARK: - Automatic groups

struct QuickGroupsView: View {
    @ObservedObject var store: Store
    @Environment(\.strings) private var s

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: s.quickQuit, trailing: s.exceptLocked, trailingSymbol: "lock.fill")
            LazyVGrid(columns: columns, spacing: 8) {
                GroupTile(title: s.windowless, symbol: "eye.slash.fill", color: .purple,
                          targets: store.windowlessTargets, lockedCount: 0,
                          help: s.windowlessHelp) {
                    store.quit(store.windowlessTargets)
                }
                ForEach(store.presentCategories) { category in
                    let targets = store.autoTargets(category)
                    GroupTile(title: s.title(category), symbol: category.symbol, color: category.color,
                              targets: targets,
                              lockedCount: store.apps.filter { $0.category == category }.count - targets.count,
                              help: s.groupHelp(s.title(category))) {
                        store.quit(targets)
                    }
                }
            }
        }
    }
}

struct GroupTile: View {
    let title: String
    let symbol: String
    let color: Color
    let targets: [RunningApp]
    var lockedCount = 0
    let help: String
    let action: () -> Void

    @State private var hovering = false
    @Environment(\.strings) private var s

    var body: some View {
        let empty = targets.isEmpty
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(color.gradient, in: Circle())
                    Spacer()
                    if hovering && !empty {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(color)
                            .transition(.opacity)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.callout.weight(.semibold)).lineLimit(1)
                    Text(empty ? (lockedCount > 0 ? s.allLocked : s.tileEmpty) : s.tileCount(targets.count, formatBytes(totalMemory(targets))))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(hovering && !empty ? 0.2 : 0.1)))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(color.opacity(hovering && !empty ? 0.5 : 0.2)))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(empty)
        .opacity(empty ? 0.45 : 1)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(empty ? help : s.quitPrefix + targets.map(\.name).joined(separator: ", "))
    }
}

// MARK: - App list

struct AppListView: View {
    @ObservedObject var store: Store
    @Binding var groupedList: Bool
    @Environment(\.strings) private var s

    var body: some View {
        let categories = groupedList ? store.presentCategories : []
        let height = CGFloat(store.apps.count) * 35 + CGFloat(categories.count) * 24 + 2
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle(title: s.openApps)
                Spacer()
                Picker("", selection: $groupedList) {
                    Image(systemName: "square.grid.2x2").help(s.byGroup).tag(true)
                    Image(systemName: "arrow.down.forward").help(s.byMemory).tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
            }
            if store.apps.isEmpty {
                EmptyState()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 1) {
                        if groupedList {
                            ForEach(categories) { category in
                                let members = store.apps.filter { $0.category == category }
                                CategoryHeader(category: category, memory: totalMemory(members))
                                ForEach(members) { AppRow(app: $0, store: store) }
                            }
                        } else {
                            ForEach(store.apps) { AppRow(app: $0, store: store) }
                        }
                    }
                }
                .frame(height: min(height, 330))
            }
        }
    }
}

struct CategoryHeader: View {
    let category: AutoCategory
    let memory: UInt64
    @Environment(\.strings) private var s

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: category.symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(category.color)
            Text(s.title(category).uppercased(with: s.locale))
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
            Spacer()
            Text(formatBytes(memory)).font(.system(size: 10)).monospacedDigit()
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }
}

struct AppRow: View {
    let app: RunningApp
    @ObservedObject var store: Store
    @State private var hovering = false
    @Environment(\.strings) private var s

    var body: some View {
        let selected = store.selected.contains(app.bundleID)
        let locked = store.protected.contains(app.bundleID)
        let closing = store.quitting.contains(app.pid)
        let heavy = app.memoryBytes > 1_073_741_824

        HStack(spacing: 9) {
            Button {
                store.toggleSelected(app.bundleID)
            } label: {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
                    .opacity(selected || hovering ? 1 : 0.35)
            }
            .buttonStyle(.plain)
            .help(s.select)

            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 24, height: 24)
                .opacity(app.hasWindows ? 1 : 0.6)

            VStack(alignment: .leading, spacing: 0) {
                Text(app.name).font(.callout).lineLimit(1)
                if closing {
                    Text(s.quittingNow).font(.caption2).foregroundStyle(.orange)
                } else if !app.hasWindows {
                    Label(s.noWindow, systemImage: "eye.slash")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .labelStyle(.titleAndIcon)
                }
            }

            Spacer(minLength: 4)

            Text(formatBytes(app.memoryBytes))
                .font(.caption.monospacedDigit().weight(heavy ? .semibold : .regular))
                .foregroundStyle(heavy ? .red : .secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background((heavy ? Color.red : Color.primary).opacity(heavy ? 0.12 : 0.06), in: Capsule())

            Button {
                store.toggleProtected(app.bundleID)
            } label: {
                Image(systemName: locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 11))
                    .foregroundStyle(locked ? Color.accentColor : .secondary)
                    .frame(width: 16)
            }
            .buttonStyle(.plain)
            .opacity(locked || hovering ? 1 : 0)
            .help(locked ? s.lockedHelp : s.lock)

            Button {
                store.quit([app])
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(hovering ? Color.red.opacity(0.85) : Color.secondary.opacity(0.5))
            }
            .buttonStyle(.plain)
            .help(s.quit)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.14)
                      : hovering ? Color.primary.opacity(0.06) : .clear))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { store.toggleSelected(app.bundleID) }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .opacity(closing ? 0.5 : 1)
        .contextMenu {
            Button(s.bringToFront) { app.app.activate() }
            Button(s.quit) { store.quit([app]) }
            Button(s.forceQuit) { store.quit([app], force: true) }
            Divider()
            Button(locked ? s.unlock : s.lock) { store.toggleProtected(app.bundleID) }
        }
    }
}

struct EmptyState: View {
    @Environment(\.strings) private var s

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 28))
                .foregroundStyle(.green.gradient)
            Text(s.emptyTitle).font(.callout.weight(.medium))
            Text(s.emptySubtitle).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

struct SectionTitle: View {
    let title: String
    var trailing: String?
    var trailingSymbol: String?

    var body: some View {
        HStack(spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            if let trailing {
                Spacer()
                if let trailingSymbol { Image(systemName: trailingSymbol).font(.system(size: 8)) }
                Text(trailing).font(.caption2)
            }
        }
        .foregroundStyle(trailing == nil ? .primary : .secondary)
    }
}

// MARK: - Footer

struct FooterView: View {
    @ObservedObject var store: Store
    @State private var confirmAll = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @AppStorage("language") private var language = Language.system.rawValue
    @Environment(\.strings) private var s

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Menu {
                    Picker(selection: $language) {
                        Text(s.systemLanguage).tag(Language.system.rawValue)
                        Divider()
                        ForEach([Language.tr, .en]) { Text($0.nativeName).tag($0.rawValue) }
                    } label: {
                        Label(s.language, systemImage: "globe")
                    }
                    .pickerStyle(.inline)
                    Divider()
                    Toggle(s.launchAtLogin, isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
                    Divider()
                    Button(s.quitEbbly) { NSApp.terminate(nil) }
                } label: {
                    Image(systemName: "gearshape.fill").foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(s.settings)

                Spacer()

                if !store.selected.isEmpty {
                    Button {
                        store.quitSelected()
                    } label: {
                        Label(s.selected(store.selected.count), systemImage: "checkmark.circle")
                    }
                    .buttonStyle(.bordered)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }

                let targets = store.quitAllTargets
                Button {
                    if confirmAll {
                        store.quit(targets)
                        confirmAll = false
                    } else {
                        confirmAll = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { confirmAll = false }
                    }
                } label: {
                    Label(confirmAll ? s.confirmAll(targets.count) : s.quitAll,
                          systemImage: confirmAll ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(confirmAll ? .red : .accentColor)
                .disabled(targets.isEmpty)
                .help(s.quitAllHelp)
            }
            .controlSize(.regular)
            .animation(.easeOut(duration: 0.15), value: store.selected.isEmpty)
            .animation(.easeOut(duration: 0.15), value: confirmAll)

            if let loginError {
                Text(loginError).font(.caption2).foregroundStyle(.red)
            }
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = s.loginError(error.localizedDescription)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

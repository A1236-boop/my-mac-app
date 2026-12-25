import SwiftUI
import AVKit
import AppKit

@MainActor
final class VideoPlayerStore: ObservableObject {
    @Published var player = AVPlayer()
    @Published var currentFileName: String?
    @Published var recentFiles: [URL] = []

    private let recentKey = "MyMacApp.recentVideos"

    init() {
        recentFiles = (UserDefaults.standard.stringArray(forKey: recentKey) ?? [])
            .compactMap { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func open(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        player.pause()
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.play()
        currentFileName = url.lastPathComponent
        recordRecent(url)
    }

    private func recordRecent(_ url: URL) {
        var paths = UserDefaults.standard.stringArray(forKey: recentKey) ?? []
        paths.removeAll { $0 == url.path }
        paths.insert(url.path, at: 0)
        paths = Array(paths.prefix(5))
        UserDefaults.standard.set(paths, forKey: recentKey)
        recentFiles = paths.compactMap { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }
}

struct ContentView: View {
    @StateObject private var store = VideoPlayerStore()
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    chooseFile()
                } label: {
                    Label("打开视频", systemImage: "folder")
                }
                .buttonStyle(.borderedProminent)

                Text(store.currentFileName ?? "尚未打开视频")
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer()

                if store.currentFileName != nil {
                    Button {
                        store.player.pause()
                    } label: {
                        Label("暂停", systemImage: "pause.fill")
                    }
                    Button {
                        store.player.play()
                    } label: {
                        Label("播放", systemImage: "play.fill")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)

            ZStack {
                if store.currentFileName != nil {
                    VideoPlayer(player: store.player)
                        .frame(minWidth: 720, minHeight: 440)
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "film")
                            .font(.system(size: 56))
                            .foregroundStyle(.secondary)
                        Text("把视频文件拖到这里，或点左上角「打开视频」")
                            .font(.title3.weight(.medium))
                        Text("支持 MP4 / MOV / M4V 等 macOS 可播放的格式")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if !store.recentFiles.isEmpty {
                            Divider().frame(width: 320)
                            Text("最近打开")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            ForEach(store.recentFiles, id: \.path) { url in
                                Button(url.lastPathComponent) {
                                    store.open(url)
                                }
                                .buttonStyle(.link)
                            }
                        }
                    }
                    .frame(minWidth: 720, minHeight: 440)
                }

                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.accentColor, lineWidth: 3)
                        .background(Color.accentColor.opacity(0.08))
                        .padding(12)
                        .allowsHitTesting(false)
                }
            }
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                for provider in providers {
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in
                        if let url {
                            Task { @MainActor in
                                store.open(url)
                            }
                        }
                    }
                }
                return !providers.isEmpty
            }
        }
        .frame(minWidth: 760, minHeight: 520)
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = "选择一个视频文件"
        if panel.runModal() == .OK, let url = panel.url {
            store.open(url)
        }
    }
}

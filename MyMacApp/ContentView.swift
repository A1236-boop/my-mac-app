import SwiftUI

struct ContentView: View {
    @State private var count = 0

    var body: some View {
        VStack(spacing: 16) {
            Text("MyMacApp")
                .font(.largeTitle.weight(.semibold))
            Text("GitHub Actions 云端自动打包已就绪")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("点击计数：\(count)") {
                count += 1
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(40)
        .frame(minWidth: 420, minHeight: 280)
    }
}

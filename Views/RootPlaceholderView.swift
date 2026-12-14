import SwiftUI

struct RootPlaceholderView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.path.ecg.rectangle")
                .font(.system(size: 48, weight: .light))
            Text("NetProbe")
                .font(.largeTitle.weight(.semibold))
            Text("正在准备网络诊断工作台")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
    }
}

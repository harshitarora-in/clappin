import SwiftUI

/// A short note at the top of Today, Wrap-up, Practice and Progress whenever demo sentences are in the app, so nobody
/// wonders where the numbers came from. It links to the Settings card where the demo data can be removed.
struct DemoNotice: View {
    @ObservedObject var store: SentenceStore
    @EnvironmentObject private var state: AppState

    var body: some View {
        let count = store.demoItems.count
        if count > 0 {
            HStack(spacing: 14) {
                Image(systemName: "info.circle.fill").foregroundStyle(Theme.markInk)
                (Text("Right now, this contains demo data. ").font(.inter(13.5, .bold))
                 + Text("\(count) sample \(count == 1 ? "entry" : "entries"), not your voice.").font(.inter(13.5)))
                    .foregroundStyle(Theme.markInk)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 12)
                Button("Remove or reset in Settings") {
                    state.focusDemoCard = true
                    state.screen = .settings
                }
                .buttonStyle(.plain).font(.inter(13.5, .semibold)).foregroundStyle(Theme.markInk).underline()
            }
            .padding(.horizontal, 18).padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.peach))
            .accessibilityElement(children: .combine)
        }
    }
}

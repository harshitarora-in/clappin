import SwiftUI

/// Four choices for when the user wants their session. Used in onboarding (dark) and in Settings (light).
struct SessionTimePicker: View {
    @Binding var selection: SessionTime?
    var onDark = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !onDark {
                Text("WHEN DO YOU WANT YOUR SESSION?")
                    .font(.inter(10.5, .bold)).tracking(1.1).foregroundStyle(Theme.primary)
            }
            HStack(spacing: 12) {
                ForEach(SessionTime.allCases) { t in card(t, on: selection == t) }
            }
            .frame(maxWidth: onDark ? 760 : 560)
        }
    }

    private func card(_ t: SessionTime, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return Button { selection = t } label: {
            VStack(spacing: 10) {
                Image(systemName: t.symbol).font(.system(size: 22, weight: .medium))
                VStack(spacing: 3) {
                    Text(t.label).font(.inter(15, .semibold))
                    Text(t.detail).font(.inter(12)).opacity(0.72)
                }
            }
            .foregroundStyle(foreground(on))
            .frame(maxWidth: .infinity).frame(height: onDark ? 124 : 100)
            .background(shape.fill(background(on)))
            .overlay(shape.strokeBorder(stroke(on), lineWidth: on ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func foreground(_ on: Bool) -> Color {
        if onDark { return on ? Color(hex: 0x1E2A24) : Theme.cream }
        return on ? Theme.cream : Theme.deep
    }

    private func background(_ on: Bool) -> Color {
        if onDark { return on ? Theme.mark : Theme.cream.opacity(0.12) }
        return on ? Theme.deep : Theme.panel
    }

    private func stroke(_ on: Bool) -> Color {
        if onDark { return on ? Theme.mark : Theme.cream.opacity(0.25) }
        return on ? Theme.mark : Theme.line
    }
}

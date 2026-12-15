import SwiftUI

#if os(macOS)
/// Tabs at the top of the window: a Liquid Glass capsule with the selected tab sliding inside it.
struct ScreenTabs: View {
    @Binding var selection: Screen
    @Environment(\.colorScheme) private var scheme
    @Namespace private var tabs

    var body: some View {
        let theme = KeyTheme.of(scheme)
        HStack(spacing: 0) {
            ForEach(Screen.allCases) { screen in
                let selected = screen == selection
                Button { selection = screen } label: {
                    Text(screen.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        .foregroundStyle(theme.tabText.opacity(selected ? 1 : theme.tabIdleOpacity))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(theme.tabSelected)
                                    .shadow(color: theme.tabSelectedShadow, radius: 1.5, y: 1)
                                    .matchedGeometryEffect(id: "selected", in: tabs)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        // Same gap around the selected tab on every side of the glass capsule.
        .padding(4)
        // A faint track over the glass, so the capsule reads the same on any background.
        .background(Capsule().fill(theme.tabTrack))
        .modifier(TabsGlass())
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selection)
    }
}

/// Liquid Glass on macOS 26; a plain material capsule before it.
private struct TabsGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content.background(.regularMaterial, in: .capsule)
        }
    }
}
#endif

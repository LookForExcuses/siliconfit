import AppKit
import Observation
import SwiftUI

enum MotionSpec {
    static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    static var snappy: Animation {
        reduceMotion
            ? .linear(duration: 0.01)
            : .spring(response: 0.28, dampingFraction: 0.86)
    }

    static var smooth: Animation {
        reduceMotion
            ? .linear(duration: 0.01)
            : .spring(response: 0.36, dampingFraction: 0.88)
    }

    static var micro: Animation {
        reduceMotion
            ? .linear(duration: 0.01)
            : .spring(response: 0.15, dampingFraction: 0.84)
    }

    static func staggerDelay(index: Int) -> Double {
        reduceMotion ? 0 : Double(min(index, 6)) * 0.022
    }
}

struct TactileButtonStyle: ButtonStyle {
    var scaleAmount: CGFloat = 0.98

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !MotionSpec.reduceMotion ? scaleAmount : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(MotionSpec.micro, value: configuration.isPressed)
    }
}

/// Primary high-contrast CTA button (dark ink on Amber #F5A623 >= 8:1 contrast).
struct AmberPrimaryButtonStyle: ButtonStyle {
    var isDisabled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color(red: 0.051, green: 0.055, blue: 0.071))
            .background(
                Color(red: 0.96, green: 0.65, blue: 0.14)
                    .opacity(isDisabled ? 0.45 : (configuration.isPressed ? 0.84 : 1.0)),
                in: RoundedRectangle(cornerRadius: 7)
            )
            .scaleEffect(configuration.isPressed && !MotionSpec.reduceMotion ? 0.98 : 1.0)
            .animation(MotionSpec.micro, value: configuration.isPressed)
    }
}

/// Secondary hairline button for obsidian instrument controls.
struct HairlineButtonStyle: ButtonStyle {
    var isActive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isActive ? Color(red: 0.96, green: 0.65, blue: 0.14) : Color.white.opacity(0.90))
            .background(
                isActive ? Color(red: 0.96, green: 0.65, blue: 0.14).opacity(0.14) : Color(red: 0.114, green: 0.124, blue: 0.152),
                in: RoundedRectangle(cornerRadius: 7)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(
                        isActive
                            ? Color(red: 0.96, green: 0.65, blue: 0.14).opacity(0.55)
                            : Color.white.opacity(configuration.isPressed ? 0.22 : 0.11),
                        lineWidth: 1
                    )
            )
            .scaleEffect(configuration.isPressed && !MotionSpec.reduceMotion ? 0.98 : 1.0)
            .animation(MotionSpec.micro, value: configuration.isPressed)
    }
}

/// Clean obsidian instrument container with 1px top catchlight (used selectively, never nested).
struct InstrumentSurfaceModifier: ViewModifier {
    var isHighlighted: Bool = false
    var cornerRadius: CGFloat = 10

    func body(content: Content) -> some View {
        content
            .background(
                Color(red: 0.082, green: 0.088, blue: 0.110),
                in: RoundedRectangle(cornerRadius: cornerRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                isHighlighted
                                    ? Color(red: 0.96, green: 0.65, blue: 0.14).opacity(0.42)
                                    : Color.white.opacity(0.14),
                                Color.white.opacity(0.05)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
    }
}

extension View {
    func instrumentSurface(isHighlighted: Bool = false, cornerRadius: CGFloat = 10) -> some View {
        modifier(InstrumentSurfaceModifier(isHighlighted: isHighlighted, cornerRadius: cornerRadius))
    }

    func choreographed(index: Int, triggerKey: Int) -> some View {
        modifier(ChoreographyModifier(index: index, triggerKey: triggerKey))
    }
}

@MainActor
@Observable
final class EntranceState {
    var visible: Bool = false
}

/// One-shot staggered entry choreography respecting Reduce Motion (no loops).
struct ChoreographyModifier: ViewModifier {
    let index: Int
    let triggerKey: Int
    let entrance = EntranceState()

    func body(content: Content) -> some View {
        content
            .opacity(entrance.visible || MotionSpec.reduceMotion ? 1 : 0)
            .offset(y: entrance.visible || MotionSpec.reduceMotion ? 0 : 6)
            .onAppear {
                animateIn()
            }
            .onChange(of: triggerKey) { _, _ in
                entrance.visible = false
                animateIn()
            }
    }

    private func animateIn() {
        withAnimation(MotionSpec.snappy.delay(MotionSpec.staggerDelay(index: index))) {
            entrance.visible = true
        }
    }
}

import AppKit
import Observation
import SwiftUI

/// Fluid motion & tactile surface primitives following Apple Designing Fluid Interfaces & Emil Kowalski motion rules.
enum MotionSpec {
    static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    static var snappy: Animation {
        reduceMotion
            ? .linear(duration: 0.01)
            : .spring(response: 0.30, dampingFraction: 0.86)
    }

    static var smooth: Animation {
        reduceMotion
            ? .linear(duration: 0.01)
            : .spring(response: 0.38, dampingFraction: 0.88)
    }

    static var micro: Animation {
        reduceMotion
            ? .linear(duration: 0.01)
            : .spring(response: 0.16, dampingFraction: 0.82)
    }

    static func staggerDelay(index: Int) -> Double {
        reduceMotion ? 0 : Double(min(index, 6)) * 0.025
    }
}

/// Tactile press scale + opacity feedback without decorative glow.
struct TactileButtonStyle: ButtonStyle {
    var scaleAmount: CGFloat = 0.975

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !MotionSpec.reduceMotion ? scaleAmount : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(MotionSpec.micro, value: configuration.isPressed)
    }
}

/// Obsidian surface with subtle 1px top specular catchlight and clean hover elevation.
struct PrecisionCardModifier: ViewModifier {
    var isFeatured: Bool = false
    var isHovered: Bool = false
    var cornerRadius: CGFloat = 11

    func body(content: Content) -> some View {
        let topColor = isFeatured
            ? Color(red: 0.142, green: 0.154, blue: 0.188)
            : (isHovered ? Color(red: 0.132, green: 0.143, blue: 0.175) : Color(red: 0.114, green: 0.124, blue: 0.152))
        let bottomColor = isFeatured
            ? Color(red: 0.104, green: 0.114, blue: 0.140)
            : Color(red: 0.095, green: 0.103, blue: 0.126)

        content
            .background(
                LinearGradient(colors: [topColor, bottomColor], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: cornerRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isFeatured ? 0.18 : (isHovered ? 0.15 : 0.10)),
                                Color.white.opacity(0.04)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .animation(MotionSpec.micro, value: isHovered)
    }
}

extension View {
    func precisionCard(isFeatured: Bool = false, isHovered: Bool = false, cornerRadius: CGFloat = 11) -> some View {
        modifier(PrecisionCardModifier(isFeatured: isFeatured, isHovered: isHovered, cornerRadius: cornerRadius))
    }
}

@MainActor
@Observable
final class EntranceState {
    var visible: Bool = false
}

/// One-shot staggered row choreography that respects Reduce Motion (no endless loops).
struct ChoreographyModifier: ViewModifier {
    let index: Int
    let triggerKey: Int
    let entrance = EntranceState()

    func body(content: Content) -> some View {
        content
            .opacity(entrance.visible || MotionSpec.reduceMotion ? 1 : 0)
            .offset(y: entrance.visible || MotionSpec.reduceMotion ? 0 : 7)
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

extension View {
    func choreographed(index: Int, triggerKey: Int) -> some View {
        modifier(ChoreographyModifier(index: index, triggerKey: triggerKey))
    }
}

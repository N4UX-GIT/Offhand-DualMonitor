import AppKit
import SwiftUI

/// N4UX's Offhand Companion look (Companion/Source/Program.cs, CompanionForm and CompanionUi):
/// obsidian black, forged-iron cards, burnished gold borders and Warcraft gold headings.
enum Theme {
    static let background = rgb(12, 12, 14)      // obsidian black canvas
    static let header = rgb(15, 15, 18)
    static let card = rgb(20, 20, 24)            // dark forged iron card
    static let field = rgb(28, 28, 34)
    static let border = rgb(145, 115, 55)        // burnished gold border
    static let borderDim = rgb(65, 52, 28)       // antique bronze divider
    static let text = rgb(235, 230, 215)         // warm parchment white
    static let muted = rgb(155, 145, 130)        // weathered silver-grey
    static let gold = rgb(240, 184, 54)          // Warcraft gold
    static let goldBright = rgb(255, 215, 80)    // luminous gold highlight
    static let brass = rgb(185, 145, 60)         // warm brass trim
    static let green = rgb(72, 204, 120)         // active emerald green
    static let amber = rgb(240, 185, 55)         // warning amber
    static let buttonBg = rgb(28, 28, 34)        // dark iron button
    static let primaryBg = rgb(36, 30, 20)       // dark bronze primary button
    static let dangerBg = rgb(44, 16, 16)        // dark ruby danger button
    static let dangerText = rgb(235, 130, 130)
    static let dangerBorder = rgb(140, 45, 45)
    static let pressed = rgb(69, 57, 32)
    static let logBg = rgb(8, 8, 10)             // deepest obsidian log
    static let logText = rgb(195, 190, 175)      // parchment log text
    static let gameArea = rgb(55, 105, 74)       // the game in N4UX's layout diagrams
    static let workspaceArea = rgb(175, 130, 44) // the workspace in N4UX's layout diagrams

    static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    /// Georgia Bold, as the Windows Companion's title and display identifier use
    static func georgia(_ size: CGFloat) -> Font { .custom("Georgia-Bold", size: size) }

    /// Offhand's logo, put into the app by build-app.sh
    static let logo: NSImage? = {
        guard let url = Bundle.main.url(forResource: "offhand-logo", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    /// the logo at menu-bar size
    static let menuBarIcon: NSImage? = {
        guard let logo = logo, let copy = logo.copy() as? NSImage else { return nil }
        copy.size = NSSize(width: 18, height: 18)
        return copy
    }()
}

/// The Windows Companion's flat buttons: square, a one-pixel border, gold for the main action.
struct OffhandButtonStyle: ButtonStyle {
    enum Kind { case normal, primary, quiet, danger }
    var kind: Kind = .normal
    var height: CGFloat = 30
    var fontSize: CGFloat = 12
    var fill = false

    func makeBody(configuration: Configuration) -> some View {
        let colors = palette
        return configuration.label
            .font(.system(size: fontSize, weight: kind == .primary ? .bold : .semibold))
            .foregroundColor(colors.fg)
            .padding(.horizontal, 12)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: height)
            .background(configuration.isPressed ? Theme.pressed : colors.bg)
            .overlay(Rectangle().stroke(colors.border, lineWidth: kind == .primary ? 2 : 1))
            .contentShape(Rectangle())
    }

    private var palette: (bg: Color, fg: Color, border: Color) {
        switch kind {
        case .primary: return (Theme.primaryBg, Theme.goldBright, Theme.gold)
        case .quiet: return (Theme.buttonBg, Theme.muted, Theme.borderDim)
        case .danger: return (Theme.dangerBg, Theme.dangerText, Theme.dangerBorder)
        case .normal: return (Theme.buttonBg, Theme.text, Theme.border)
        }
    }
}

/// A dashboard card: gold capitals for the heading, an optional control on its right.
struct Card<Trailing: View, Content: View>: View {
    let title: String
    let trailing: Trailing
    let content: Content

    init(_ title: String, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(title.uppercased())
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Theme.gold)
                trailing
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .overlay(Rectangle().stroke(Theme.borderDim, lineWidth: 1))
    }
}

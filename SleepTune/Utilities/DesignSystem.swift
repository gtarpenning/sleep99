import SwiftUI

// MARK: - Hex helper (private to this module)

private func hex(_ value: String) -> Color {
    var h = value.trimmingCharacters(in: .whitespacesAndNewlines)
    h = h.hasPrefix("#") ? String(h.dropFirst()) : h
    let scanner = Scanner(string: h)
    var rgb: UInt64 = 0
    scanner.scanHexInt64(&rgb)
    return Color(
        red:   Double((rgb >> 16) & 0xFF) / 255,
        green: Double((rgb >> 8)  & 0xFF) / 255,
        blue:  Double(rgb         & 0xFF) / 255
    )
}

// MARK: - Design System

enum DS {
    // MARK: Backgrounds
    static let bg          = hex("#0D0D12")
    static let surface     = hex("#13131A")
    static let surfaceHigh = hex("#1C1C28")

    // MARK: Borders
    static let border      = hex("#252535")
    static let borderFaint = hex("#1A1A28")

    // MARK: Text
    static let textPrimary   = hex("#EEEEFF")
    static let textSecondary = hex("#9A9ABA")
    static let textTertiary  = hex("#484860")

    // MARK: Accents
    static let purple    = hex("#7B5CF6")
    static let purpleDim = hex("#3B2C80")
    static let green     = hex("#39FF6A")
    static let greenDim  = hex("#0D4020")
    static let orange    = hex("#FF9F0A")
    /// Purple light enough for thin lines and small text.
    static let lavender  = hex("#A892FF")

    // MARK: Arc / Category Colors
    static let sleepArc       = hex("#5B9BFF")
    static let recoveryArc    = hex("#C084FC")
    static let consistencyArc = hex("#39FF6A")

    // MARK: Heart rate, from low to high
    static let pulse  = hex("#FF7A6B")

    // MARK: Breathing, light enough to stand out from the blue sleep stages
    static let breath = hex("#7CC4FF")

    // MARK: Chart parts that aren't data
    static let track      = hex("#2A2A3C")
    static let usualRange = hex("#4A4A68")
    static let scoreBar   = hex("#54498F")
    static let connector  = hex("#3A3A52")
    static let quietLine  = hex("#5A5A80")
    static let quietBar   = hex("#8C8CB0")

    // MARK: Score Colors
    static func scoreColor(for score: Double) -> Color {
        switch score {
        case 85...:   return green
        case 70..<85: return hex("#9478FF")
        case 55..<70: return hex("#FF9F0A")
        default:      return hex("#FF453A")
        }
    }

    static func scoreLabel(for score: Double) -> String {
        switch score {
        case 85...:   return "Excellent"
        case 70..<85: return "Good"
        case 55..<70: return "Fair"
        default:      return "Poor"
        }
    }

    /// What points off a score look like: green for none, over yellow, to red for many.
    static func impact(_ points: Int) -> Color {
        let (none, most) = (136.0, 3.0)
        return Color(hue: (none + (most - none) * ImpactScale.share(points)) / 360, saturation: 0.75, brightness: 1)
    }

    // MARK: Sleep Stage Colors
    static func stageColor(for stage: SleepStage) -> Color {
        switch stage {
        case .inBed:      return hex("#252535")
        case .awake:      return hex("#D9D9EA")
        case .asleep:     return hex("#4478E8")
        case .asleepCore: return hex("#4478E8")
        case .asleepDeep: return hex("#7A52F0")
        case .asleepREM:  return hex("#53CDE8")
        }
    }
}

// MARK: - View Extensions

extension View {
    func dsCard(_ radius: CGFloat = 18) -> some View {
        self
            .background(DS.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(DS.border, lineWidth: 0.5))
    }
}

// MARK: - Section Header

struct DSSectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.footnote.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(DS.textTertiary)
                .textCase(.uppercase)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(DS.textTertiary)
                    .textCase(.uppercase)
            }
        }
        .padding(.horizontal, 4)
    }
}

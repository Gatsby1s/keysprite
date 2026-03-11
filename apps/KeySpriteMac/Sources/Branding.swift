import SwiftUI

enum Brand {
    static let shortName = "麻豆Hub"
    static let productName = "麻豆Hub按键精灵"
    static let accentRed = Color(red: 0.98, green: 0.08, blue: 0.08)
    static let badgeWhite = Color(red: 0.92, green: 0.92, blue: 0.92)
}

struct BrandWordmark: View {
    var height: CGFloat = 76
    var showCaption: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: showCaption ? 10 : 0) {
            HStack(spacing: height * 0.10) {
                Text("麻豆")
                    .font(.system(size: height * 0.68, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .tracking(-1.5)

                Text("Hub")
                    .font(.system(size: height * 0.64, weight: .black, design: .rounded))
                    .foregroundStyle(Brand.accentRed)
                    .padding(.horizontal, height * 0.18)
                    .padding(.vertical, height * 0.12)
                    .background(
                        RoundedRectangle(cornerRadius: height * 0.24, style: .continuous)
                            .fill(Brand.badgeWhite)
                    )
            }

            if showCaption {
                Text("本地桌面自动化工作台")
                    .font(.system(size: max(14, height * 0.18), weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.88))
            }
        }
        .padding(.horizontal, height * 0.20)
        .padding(.vertical, height * 0.16)
        .background(
            RoundedRectangle(cornerRadius: height * 0.30, style: .continuous)
                .fill(Brand.accentRed)
        )
        .compositingGroup()
        .shadow(color: Brand.accentRed.opacity(0.20), radius: 18, y: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Brand.productName)
    }
}

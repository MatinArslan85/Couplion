import SwiftUI

/// Long nardy board. Top row (left to right) = points 13...24, bottom row = 12...1, so both sides travel
/// counter-clockwise: White starts on the head at 24 (top right), Black on the head at 12 (bottom left).
/// White's home is 6...1 (bottom right); Black's home is 18...13 (top left).
struct LongNardBoardView: View {
    let game: LongNardGame
    let selected: Int?
    let onTapPoint: (Int) -> Void

    private static let unitsW: CGFloat = 13.2
    private static let unitsH: CGFloat = 12.2

    static func homeSide(of p: Int) -> NardSide? {
        if (1...6).contains(p) { return .white }
        if (13...18).contains(p) { return .black }
        return nil
    }

    var body: some View {
        GeometryReader { geo in
            let u = geo.size.width / Self.unitsW
            let pad = u * 0.4
            let ph = u * 4.9
            ZStack {
                RoundedRectangle(cornerRadius: u * 0.5, style: .continuous).fill(AppColor.softBeige)
                RoundedRectangle(cornerRadius: u * 0.5, style: .continuous).stroke(AppColor.primaryContainer, lineWidth: max(2, u * 0.18))
                VStack(spacing: 0) {
                    row(Array(13...24), isTop: true, u: u, ph: ph)
                    flowStrip(u: u)
                    row(Array((1...12).reversed()), isTop: false, u: u, ph: ph)
                }
                .padding(.horizontal, pad)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(Self.unitsW / Self.unitsH, contentMode: .fit)
        .accessibilityElement(children: .contain)
    }

    private func row(_ pts: [Int], isTop: Bool, u: CGFloat, ph: CGFloat) -> some View {
        HStack(spacing: 0) { ForEach(pts, id: \.self) { point($0, isTop: isTop, u: u, ph: ph) } }
    }

    /// Centre strip with arrows showing the direction of travel (not colour-only).
    private func flowStrip(u: CGFloat) -> some View {
        HStack {
            Image(systemName: "arrow.left").accessibilityHidden(true)
            Text("Top row flows right to left").accessibilityHidden(true)
            Spacer(minLength: 0)
            Text("Bottom row flows left to right").accessibilityHidden(true)
            Image(systemName: "arrow.right").accessibilityHidden(true)
        }
        .font(.system(size: max(8, u * 0.36), weight: .semibold))
        .foregroundStyle(AppColor.onSurfaceVariant)
        .lineLimit(1).minimumScaleFactor(0.5)
        .frame(height: u * 0.9)
        .padding(.horizontal, u * 0.2)
    }

    private func point(_ p: Int, isTop: Bool, u: CGFloat, ph: CGFloat) -> some View {
        let white = game.checkerCount(.white, at: p), black = game.checkerCount(.black, at: p)
        let side: NardSide = white > 0 ? .white : .black
        let n = max(white, black)
        let isSelected = selected == p
        let dest = destination(to: p)
        let movable = selected == nil && game.hasRolled && !game.legalMoves(from: .point(p)).isEmpty
        let headOf: NardSide? = p == game.headPoint(for: .white) ? .white : (p == game.headPoint(for: .black) ? .black : nil)
        let home = Self.homeSide(of: p)
        let d = u * 0.84
        let step = n > 1 ? min(d, (ph - d - u * 0.5) / CGFloat(n - 1)) : d
        let dark = p % 2 == 0

        return Button { onTapPoint(p) } label: {
            ZStack(alignment: isTop ? .top : .bottom) {
                NardTriangle(pointsDown: isTop)
                    .fill(dark ? AppColor.deepBurgundy.opacity(0.88) : AppColor.softBlush)
                    .overlay(NardTriangle(pointsDown: isTop).stroke(dark ? AppColor.primary : AppColor.outlineVariant, lineWidth: 1))
                    .frame(width: u * 0.94, height: ph - u * 0.9)
                    .frame(maxHeight: .infinity, alignment: isTop ? .top : .bottom)
                if dest != nil {
                    NardTriangle(pointsDown: isTop)
                        .stroke(AppColor.softGold, style: StrokeStyle(lineWidth: max(2, u * 0.1), dash: [4, 3]))
                        .frame(width: u * 0.94, height: ph - u * 0.9)
                        .frame(maxHeight: .infinity, alignment: isTop ? .top : .bottom)
                    Circle().stroke(AppColor.softGold, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                        .background(Circle().fill(AppColor.surfaceLowest.opacity(0.55)))
                        .frame(width: d, height: d)
                        .overlay(Image(systemName: "arrow.down.to.line")
                            .font(.system(size: d * 0.45, weight: .bold)).foregroundStyle(AppColor.deepBurgundy))
                        .offset(y: (isTop ? 1 : -1) * step * CGFloat(min(n, 5)))
                }
                ForEach(0..<n, id: \.self) { i in
                    let isTopChecker = i == n - 1
                    NardCheckerView(side: side, size: d,
                                    highlight: isTopChecker ? (isSelected ? .selected : (movable ? .movable : .none)) : .none,
                                    badge: isTopChecker && n > 4 ? n : nil)
                        .offset(y: (isTop ? 1 : -1) * step * CGFloat(i))
                }
            }
            .padding(isTop ? .top : .bottom, u * 0.42)
            .frame(width: u, height: ph)
            .contentShape(Rectangle())
            .overlay(alignment: isTop ? .top : .bottom) {
                // base strip on the outer edge: home-zone bar + head marker
                ZStack {
                    Rectangle().fill(home == nil ? Color.clear : (home == .white ? AppColor.warmIvory : AppColor.charcoal))
                    if let h = headOf {
                        Text("H").font(.system(size: u * 0.34, weight: .heavy, design: .rounded))
                            .foregroundStyle(h == .white ? AppColor.deepBurgundy : AppColor.warmIvory)
                            .padding(.horizontal, u * 0.12)
                            .background(h == .white ? AppColor.warmIvory : AppColor.charcoal, in: Capsule())
                            .overlay(Capsule().stroke(AppColor.outline, lineWidth: 0.5))
                    }
                }
                .frame(width: u * 0.94, height: u * 0.4)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label(p, white: white, black: black, head: headOf, home: home, selected: isSelected, dest: dest != nil, movable: movable))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func label(_ p: Int, white: Int, black: Int, head: NardSide?, home: NardSide?, selected: Bool, dest: Bool, movable: Bool) -> String {
        var parts = [L("Point %lld", p)]
        if white > 0 { parts.append(NardSide.white.checkersLabel(white)) }
        else if black > 0 { parts.append(NardSide.black.checkersLabel(black)) }
        else { parts.append(L("empty")) }
        if let head { parts.append(head.headLabel) }
        if let home { parts.append(home.homeLabel) }
        if selected { parts.append(L("selected")) }
        if dest { parts.append(L("legal destination")) }
        if movable { parts.append(L("can move")) }
        return parts.joined(separator: ", ")
    }

    private func destination(to p: Int) -> LongNardMove? {
        guard let selected, game.hasRolled else { return nil }
        return game.legalMoves(from: .point(selected)).filter { $0.to == .point(p) }.min { $0.die < $1.die }
    }
}

// MARK: - Off trays

struct LongNardTrayRow: View {
    let game: LongNardGame
    let selected: Int?
    let onTap: (NardSide) -> Void

    var body: some View {
        HStack(spacing: AppSpacing.sm) { tray(.white); tray(.black) }
    }

    private func tray(_ side: NardSide) -> some View {
        let n = game.borneOff[side, default: 0]
        let canDrop = side == game.turn && selected != nil
            && game.legalMoves(from: .point(selected!)).contains { $0.to == .off }
        return Button { onTap(side) } label: {
            HStack(spacing: AppSpacing.sm) {
                NardCheckerView(side: side, size: 22)
                VStack(alignment: .leading, spacing: 0) {
                    Text(side.playerName).appText(.labelSm, color: AppColor.onSurfaceVariant)
                    Text("\(n) of 15 off").appText(.labelLg)
                }
                Spacer(minLength: 0)
                if canDrop { Image(systemName: "tray.and.arrow.down.fill").foregroundStyle(AppColor.deepBurgundy).accessibilityHidden(true) }
            }
            .padding(AppSpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(canDrop ? AppColor.softBlush : AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous)
                .stroke(canDrop ? AppColor.softGold : AppColor.ghostBorder, style: StrokeStyle(lineWidth: canDrop ? 2 : 1, dash: canDrop ? [4, 3] : [])))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(canDrop ? L("%@ off tray, %lld of 15 borne off, legal destination", side.playerName, n) : L("%@ off tray, %lld of 15 borne off", side.playerName, n))
    }
}

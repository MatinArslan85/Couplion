import SwiftUI

// MARK: - Helpers

extension NardSide {
    /// Pass-and-play labels until accounts exist. TODO(backend): partner names.
    var playerName: String { self == .white ? L("Player 1") : L("Player 2") }
    var colorName: String { self == .white ? L("white") : L("black") }
    var headLabel: String { self == .white ? L("white head") : L("black head") }
    var homeLabel: String { self == .white ? L("white home") : L("black home") }
    func checkersLabel(_ n: Int) -> String {
        switch (self, n) {
        case (.white, 1): L("1 white checker")
        case (.white, _): L("%lld white checkers", n)
        case (.black, 1): L("1 black checker")
        case (.black, _): L("%lld black checkers", n)
        }
    }
}

// MARK: - Checker

struct NardCheckerView: View {
    let side: NardSide
    let size: CGFloat
    var highlight: Highlight = .none
    var badge: Int? = nil

    enum Highlight { case none, movable, selected }

    var body: some View {
        ZStack {
            Circle().fill(side == .white ? AppColor.warmIvory : AppColor.charcoal)
            Circle().stroke(side == .white ? AppColor.outline : AppColor.mutedRose, lineWidth: max(1, size * 0.06))
            Circle().stroke(side == .white ? AppColor.outlineVariant : AppColor.mutedRose.opacity(0.5), lineWidth: 1)
                .padding(size * 0.2)
            if let badge {
                Text("\(badge)").font(.system(size: size * 0.5, weight: .bold, design: .rounded))
                    .foregroundStyle(side == .white ? AppColor.deepBurgundy : AppColor.warmIvory)
            }
            if highlight != .none {
                Circle().stroke(AppColor.softGold, lineWidth: highlight == .selected ? max(3, size * 0.16) : max(1.5, size * 0.08))
                    .padding(-size * 0.04)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.18), radius: 1, x: 0, y: 1)
    }
}

// MARK: - Die

struct NardDieView: View {
    let value: Int
    var used = false
    @ScaledMetric(relativeTo: .body) private var base: CGFloat = 46

    private static let pips: [Int: [Int]] = [
        1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]
    ]

    var body: some View {
        let size = min(base, 64)
        let on = Set(Self.pips[value] ?? [])
        VStack(spacing: size * 0.08) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: size * 0.08) {
                    ForEach(0..<3, id: \.self) { c in
                        Circle().fill(on.contains(r * 3 + c) ? AppColor.deepBurgundy : .clear)
                            .frame(width: size * 0.17, height: size * 0.17)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous).stroke(AppColor.inputBorder, lineWidth: 1))
        .overlay {
            if used { // not colour-only: used dice get a strike line as well as dimming
                Rectangle().fill(AppColor.outline).frame(width: size * 0.8, height: 2).rotationEffect(.degrees(-35))
            }
        }
        .opacity(used ? 0.4 : 1)
        .shadowLevel1()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(used ? L("Die showing %lld, used", value) : L("Die showing %lld, available", value))
    }
}

// MARK: - Board

struct NardBoardView: View {
    let game: NardGame
    let selected: NardLocation?
    let onTapPoint: (Int) -> Void
    let onTapBar: () -> Void
    let onTapTray: (NardSide) -> Void

    // Layout units are multiples of one point width, so the whole board scales with its container.
    private static let unitsW: CGFloat = 13.9
    private static let unitsH: CGFloat = 11.4

    var body: some View {
        GeometryReader { geo in
            let u = geo.size.width / Self.unitsW
            let pad = u * 0.4
            let barW = u * 1.1
            let ph = u * 5.0
            ZStack {
                RoundedRectangle(cornerRadius: u * 0.5, style: .continuous).fill(AppColor.softBeige)
                RoundedRectangle(cornerRadius: u * 0.5, style: .continuous).stroke(AppColor.primaryContainer, lineWidth: max(2, u * 0.18))
                HStack(spacing: 0) {
                    half(top: Array(13...18), bottom: Array((7...12).reversed()), u: u, ph: ph)
                    barColumn(width: barW, height: ph * 2 + u * 0.6, u: u)
                    half(top: Array(19...24), bottom: Array((1...6).reversed()), u: u, ph: ph)
                }
                .padding(.horizontal, pad)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(Self.unitsW / Self.unitsH, contentMode: .fit)
        .accessibilityElement(children: .contain)
    }

    private func half(top: [Int], bottom: [Int], u: CGFloat, ph: CGFloat) -> some View {
        VStack(spacing: u * 0.6) {
            HStack(spacing: 0) { ForEach(top, id: \.self) { point($0, isTop: true, u: u, ph: ph) } }
            HStack(spacing: 0) { ForEach(bottom, id: \.self) { point($0, isTop: false, u: u, ph: ph) } }
        }
    }

    // MARK: Point

    private func point(_ p: Int, isTop: Bool, u: CGFloat, ph: CGFloat) -> some View {
        let white = game.checkerCount(.white, at: p), black = game.checkerCount(.black, at: p)
        let side: NardSide = white > 0 ? .white : .black
        let n = max(white, black)
        let isSelected = selected == .point(p)
        let dest = destination(to: .point(p))
        let movable = selected == nil && !game.legalMoves(from: .point(p)).isEmpty
        let d = u * 0.9
        let step = n > 1 ? min(d, (ph - d) / CGFloat(n - 1)) : d
        let dark = p % 2 == 0

        return Button { onTapPoint(p) } label: {
            ZStack(alignment: isTop ? .top : .bottom) {
                NardTriangle(pointsDown: isTop)
                    .fill(dark ? AppColor.deepBurgundy.opacity(0.88) : AppColor.softBlush)
                    .overlay(NardTriangle(pointsDown: isTop).stroke(dark ? AppColor.primary : AppColor.outlineVariant, lineWidth: 1))
                    .frame(width: u * 0.96, height: ph - 2)
                if let dest {
                    NardTriangle(pointsDown: isTop)
                        .stroke(AppColor.softGold, style: StrokeStyle(lineWidth: max(2, u * 0.1), dash: [4, 3]))
                        .frame(width: u * 0.96, height: ph - 2)
                    Circle().stroke(AppColor.softGold, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                        .background(Circle().fill(AppColor.surfaceLowest.opacity(0.55)))
                        .frame(width: d, height: d)
                        .overlay(Image(systemName: dest.isHit ? "burst.fill" : "arrow.down.to.line")
                            .font(.system(size: d * 0.45, weight: .bold)).foregroundStyle(AppColor.deepBurgundy))
                        .offset(y: (isTop ? 1 : -1) * step * CGFloat(min(n, 5)))
                }
                ForEach(0..<n, id: \.self) { i in
                    let isTopChecker = i == n - 1
                    NardCheckerView(side: side, size: d,
                                    highlight: isTopChecker ? (isSelected ? .selected : (movable ? .movable : .none)) : .none,
                                    badge: isTopChecker && n > 5 ? n : nil)
                        .offset(y: (isTop ? 1 : -1) * step * CGFloat(i))
                }
            }
            .frame(width: u, height: ph, alignment: isTop ? .top : .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pointLabel(p, white: white, black: black, selected: isSelected, dest: dest != nil, movable: movable))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func pointLabel(_ p: Int, white: Int, black: Int, selected: Bool, dest: Bool, movable: Bool) -> String {
        var parts = [L("Point %lld", p)]
        if white > 0 { parts.append(NardSide.white.checkersLabel(white)) }
        else if black > 0 { parts.append(NardSide.black.checkersLabel(black)) }
        else { parts.append(L("empty")) }
        if selected { parts.append(L("selected")) }
        if dest { parts.append(L("legal destination")) }
        if movable { parts.append(L("can move")) }
        return parts.joined(separator: ", ")
    }

    // MARK: Bar

    private func barColumn(width: CGFloat, height: CGFloat, u: CGFloat) -> some View {
        VStack(spacing: 0) {
            barHalf(.black, u: u)
            barHalf(.white, u: u)
        }
        .frame(width: width, height: height)
        .background(AppColor.primaryContainer.opacity(0.18))
    }

    private func barHalf(_ side: NardSide, u: CGFloat) -> some View {
        let n = game.bar[side, default: 0]
        let mine = game.turn == side && game.hasRolled
        let isSelected = selected == .bar && mine
        let movable = mine && selected == nil && !game.legalMoves(from: .bar).isEmpty
        let d = u * 0.9
        let label = [L("Bar"), side.checkersLabel(n)] + (isSelected ? [L("selected")] : []) + (movable ? [L("must enter first")] : [])
        let barLabel = label.joined(separator: ", ")
        return Button { if mine { onTapBar() } } label: {
            VStack(spacing: -d * 0.55) {
                ForEach(0..<min(n, 4), id: \.self) { i in
                    NardCheckerView(side: side, size: d,
                                    highlight: i == min(n, 4) - 1 ? (isSelected ? .selected : (movable ? .movable : .none)) : .none,
                                    badge: i == min(n, 4) - 1 && n > 4 ? n : nil)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: side == .black ? .bottom : .top)
            .padding(.vertical, u * 0.3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(n == 0)
        .accessibilityLabel(barLabel)
    }

    // MARK: Helpers

    private func destination(to loc: NardLocation) -> NardMove? {
        guard let selected, game.hasRolled else { return nil }
        return game.legalMoves(from: selected).filter { $0.to == loc }.min { $0.die < $1.die }
    }
}

// MARK: - Off trays

struct NardTrayRow: View {
    let game: NardGame
    let selected: NardLocation?
    let onTap: (NardSide) -> Void

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            tray(.white)
            tray(.black)
        }
    }

    private func tray(_ side: NardSide) -> some View {
        let n = game.borneOff[side, default: 0]
        let canDrop = side == game.turn && selected != nil
            && game.legalMoves(from: selected!).contains { $0.to == .off }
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

// MARK: - Shapes

struct NardTriangle: Shape {
    let pointsDown: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        if pointsDown {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        } else {
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        }
        p.closeSubpath()
        return p
    }
}

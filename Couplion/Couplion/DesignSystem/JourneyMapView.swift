import SwiftUI
import Observation

// MARK: - Route style

enum JourneyRouteStyle {
    case journey   // winding garden path to a destination
    case road      // switchback road trail

    /// Normalised control points (0...1) of the route, start to end.
    fileprivate var points: [CGPoint] {
        switch self {
        case .journey:
            [CGPoint(x: 0.07, y: 0.80), CGPoint(x: 0.30, y: 0.80), CGPoint(x: 0.34, y: 0.45), CGPoint(x: 0.52, y: 0.40),
             CGPoint(x: 0.66, y: 0.38), CGPoint(x: 0.66, y: 0.70), CGPoint(x: 0.80, y: 0.72),
             CGPoint(x: 0.95, y: 0.74), CGPoint(x: 0.95, y: 0.40), CGPoint(x: 0.88, y: 0.25)]
        case .road:
            [CGPoint(x: 0.07, y: 0.82), CGPoint(x: 0.40, y: 0.92), CGPoint(x: 0.66, y: 0.70), CGPoint(x: 0.55, y: 0.60),
             CGPoint(x: 0.28, y: 0.55), CGPoint(x: 0.10, y: 0.46), CGPoint(x: 0.20, y: 0.30),
             CGPoint(x: 0.30, y: 0.12), CGPoint(x: 0.70, y: 0.30), CGPoint(x: 0.92, y: 0.20)]
        }
    }
}

/// The winding route as a reusable Shape (start to end). Trim it to show completed / remaining parts.
struct JourneyRouteShape: Shape {
    var style: JourneyRouteStyle

    func path(in rect: CGRect) -> Path {
        let p = style.points.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) }
        var path = Path()
        path.move(to: p[0])
        var i = 1
        while i + 2 < p.count {
            path.addCurve(to: p[i + 2], control1: p[i], control2: p[i + 1])
            i += 3
        }
        return path
    }
}

// MARK: - Playback (animation driver shared by both features)

/// Drives the displayed progress. Respects Reduce Motion: no gliding, state changes are instant.
@Observable
final class JourneyPlayback {
    struct Step { var target: Double; var caption: String }

    var progress: Double = 0
    var caption: String? = nil
    var isReplaying = false
    private var task: Task<Void, Never>?

    func show(_ target: Double, animated: Bool, reduceMotion: Bool) {
        cancel()
        let t = min(max(target, 0), 1)
        if animated && !reduceMotion {
            withAnimation(.easeInOut(duration: 1.1)) { progress = t }
        } else {
            progress = t
        }
    }

    /// Replays from the start through each step; ends at `final`.
    func replay(steps: [Step], final: Double, reduceMotion: Bool) {
        cancel()
        guard !steps.isEmpty else { show(final, animated: true, reduceMotion: reduceMotion); return }
        isReplaying = true
        task = Task { [weak self] in
            guard let self else { return }
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { self.progress = 0 }
            try? await Task.sleep(for: .milliseconds(300))
            for step in steps {
                if Task.isCancelled { return }
                self.caption = step.caption
                let target = min(max(step.target, 0), 1)
                if reduceMotion { self.progress = target } else {
                    withAnimation(.easeInOut(duration: 0.9)) { self.progress = target }
                }
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 1400 : 1300))
            }
            if Task.isCancelled { return }
            self.caption = nil
            self.progress = min(max(final, 0), 1)
            self.isReplaying = false
        }
    }

    func cancel() {
        task?.cancel(); task = nil
        isReplaying = false; caption = nil
    }
}

// MARK: - Map view

struct JourneyMapView: View {
    /// Displayed progress 0...1 (animate it from outside, e.g. via `JourneyPlayback`).
    var progress: Double
    var milestones: [Double] = [0.25, 0.5, 0.75, 1]
    var style: JourneyRouteStyle = .journey
    var startLabel: String? = nil
    var endLabel: String? = nil
    var endIcon: String = "flag.fill"
    var caption: String? = nil
    var accessibilitySummary: String
    /// When true and progress reaches 1, shows a subtle completion glow.
    var celebratesCompletion = true
    /// Colour shift for near/over-limit states (budget). Never the only signal; callers also show text.
    var routeTint: Color = AppColor.deepBurgundy

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            GeometryReader { geo in
                let rect = CGRect(origin: .zero, size: geo.size)
                let route = JourneyRouteShape(style: style).path(in: rect)
                ZStack {
                    // Remaining: dashed
                    route.stroke(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [2, 8]))
                    // Completed: highlighted
                    JourneyRouteShape(style: style)
                        .trim(from: 0, to: clamped)
                        .stroke(routeTint, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

                    // Start
                    Circle().fill(AppColor.softGold).frame(width: 12, height: 12)
                        .position(point(on: route, at: 0.0001))

                    // Waypoints
                    ForEach(milestones.filter { $0 < 1 }, id: \.self) { m in
                        let reached = clamped >= m
                        Circle()
                            .fill(reached ? AppColor.softGold : AppColor.surfaceLowest)
                            .overlay(Circle().stroke(reached ? AppColor.softGold : AppColor.outline, lineWidth: 2))
                            .frame(width: 16, height: 16)
                            .scaleEffect(reached ? 1.0 : 0.85)
                            .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.5), value: reached)
                            .position(point(on: route, at: m))
                    }

                    // Destination
                    let end = point(on: route, at: 1)
                    ZStack {
                        if celebratesCompletion && clamped >= 1 {
                            Circle().stroke(AppColor.softGold.opacity(0.6), lineWidth: 3)
                                .frame(width: 44, height: 44)
                                .scaleEffect(pulse && !reduceMotion ? 1.35 : 1)
                                .opacity(pulse && !reduceMotion ? 0 : 1)
                        }
                        Image(systemName: endIcon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(clamped >= 1 ? AppColor.primary : AppColor.warmGray)
                            .frame(width: 36, height: 36)
                            .background(clamped >= 1 ? AppColor.softGold.opacity(0.35) : AppColor.surfaceLow, in: Circle())
                    }
                    .position(end)

                    // Travelling marker
                    RouteMarker(progress: clamped, style: style, size: geo.size)
                }
            }
            .frame(height: 190)

            HStack {
                Text(startLabel ?? L("Start")).appText(.labelMd, color: AppColor.onSurfaceVariant).lineLimit(1)
                Spacer(minLength: AppSpacing.sm)
                Text(endLabel ?? L("Goal")).appText(.labelMd, color: AppColor.onSurfaceVariant).lineLimit(1)
            }
            // Reserve space so the layout does not jump while replaying.
            Text(caption ?? " ")
                .appText(.labelLg, color: AppColor.primary)
                .frame(maxWidth: .infinity, minHeight: 24)
                .background(caption == nil ? Color.clear : AppColor.softBlush, in: Capsule())
                .opacity(caption == nil ? 0 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: caption)
        }
        .onChange(of: clamped >= 1) { _, done in
            guard done, !reduceMotion else { return }
            pulse = false
            withAnimation(.easeOut(duration: 1.4).repeatCount(2, autoreverses: false)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private func point(on route: Path, at t: Double) -> CGPoint {
        route.trimmedPath(from: 0, to: max(t, 0.0001)).currentPoint ?? .zero
    }
}

/// Two overlapping avatar dots that glide along the route. `progress` is animatable so the
/// position is recomputed on every animation frame from `Path.trimmedPath(...).currentPoint`.
private struct RouteMarker: View, Animatable {
    var progress: Double
    var style: JourneyRouteStyle
    var size: CGSize

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let route = JourneyRouteShape(style: style).path(in: CGRect(origin: .zero, size: size))
        let pt = route.trimmedPath(from: 0, to: max(progress, 0.0001)).currentPoint ?? .zero
        ZStack {
            Circle().fill(AppColor.mutedRose).frame(width: 20, height: 20).offset(x: -6)
            Circle().fill(AppColor.softGold).frame(width: 20, height: 20).offset(x: 6)
        }
        .overlay(Circle().stroke(AppColor.surfaceLowest, lineWidth: 0))
        .shadow(color: AppColor.deepBurgundy.opacity(0.25), radius: 3, y: 1)
        .position(pt)
    }
}

#Preview("Journey") {
    VStack {
        JourneyMapView(progress: 0.62, endIcon: "house.fill", caption: "Mar 3 · +$200", accessibilitySummary: "62% of goal")
        JourneyMapView(progress: 1, style: .road, accessibilitySummary: "Complete")
    }
    .padding().background(AmbientBackground())
}

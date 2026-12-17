import SwiftUI

// MARK: - 手绘饮品图标（有插画用插画，无插画回退到几何图形）

struct DrinksIconView: View {
    let type: DrinkType
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            if UIImage(named: "icon_\(type.id)") != nil {
                Image("icon_\(type.id)")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } else {
                switch type.icon {
                case .llama:
                    Text("🦙").font(.system(size: size * 0.82))
                case .glass:
                    GlassIcon(color: type.color, size: size)
                case .cup:
                    CupIcon(color: type.color, size: size)
                case .mug:
                    MugIcon(color: type.color, size: size)
                case .bottle:
                    BottleIcon(color: type.color, size: size)
                case .can:
                    CanIcon(color: type.color, size: size)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 杯子外形（上宽下窄、底部圆角）

struct Trapezoid: Shape {
    var topRatio: CGFloat = 1.0
    var bottomRatio: CGFloat = 0.72
    var corner: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        let bw = w * bottomRatio
        let tw = w * topRatio
        let x0 = rect.minX + (w - tw) / 2
        let x1 = rect.minX + (w + tw) / 2
        let b0 = rect.minX + (w - bw) / 2
        let b1 = rect.minX + (w + bw) / 2
        let cr = min(corner, bw / 2, h / 2)

        p.move(to: CGPoint(x: x0, y: rect.minY))
        p.addLine(to: CGPoint(x: x1, y: rect.minY))
        p.addLine(to: CGPoint(x: b1, y: rect.maxY - cr))
        p.addQuadCurve(to: CGPoint(x: b1 - cr, y: rect.maxY),
                       control: CGPoint(x: b1, y: rect.maxY))
        p.addLine(to: CGPoint(x: b0 + cr, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: b0, y: rect.maxY - cr),
                       control: CGPoint(x: b0, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct GlassIcon: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            Trapezoid(topRatio: 1.0, bottomRatio: 0.7, corner: size * 0.09)
                .fill(color)
                .frame(width: size * 0.6, height: size * 0.84)
            Capsule()
                .fill(Color.white.opacity(0.28))
                .frame(width: size * 0.06, height: size * 0.52)
                .offset(x: -size * 0.15, y: -size * 0.04)
        }
    }
}

struct CupBody: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        let cr = w * 0.22
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cr))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - cr, y: rect.maxY),
                       control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + cr, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - cr),
                       control: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct CupIcon: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(color, lineWidth: size * 0.09)
                .frame(width: size * 0.32, height: size * 0.32)
                .offset(x: size * 0.2, y: size * 0.06)
            CupBody()
                .fill(color)
                .frame(width: size * 0.5, height: size * 0.48)
                .offset(x: -size * 0.08, y: size * 0.06)
            Capsule()
                .fill(Color.white.opacity(0.28))
                .frame(width: size * 0.05, height: size * 0.3)
                .offset(x: -size * 0.17, y: size * 0.04)
        }
    }
}

struct MugIcon: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(color, lineWidth: size * 0.09)
                .frame(width: size * 0.3, height: size * 0.3)
                .offset(x: size * 0.21, y: size * 0.08)
            RoundedRectangle(cornerRadius: size * 0.07)
                .fill(color)
                .frame(width: size * 0.46, height: size * 0.52)
                .offset(x: -size * 0.06, y: size * 0.06)
            Capsule()
                .fill(Color.white.opacity(0.28))
                .frame(width: size * 0.05, height: size * 0.34)
                .offset(x: -size * 0.15, y: size * 0.04)
        }
    }
}

struct BottleIcon: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: size * 0.04)
                .fill(color.opacity(0.8))
                .frame(width: size * 0.2, height: size * 0.14)
            RoundedRectangle(cornerRadius: size * 0.13)
                .fill(color)
                .frame(width: size * 0.46, height: size * 0.62)
        }
    }
}

struct CanIcon: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: size * 0.09)
                .fill(color)
                .frame(width: size * 0.46, height: size * 0.78)
            Capsule()
                .fill(Color.white.opacity(0.35))
                .frame(width: size * 0.34, height: size * 0.06)
                .padding(.top, size * 0.07)
        }
        .frame(height: size * 0.84)
    }
}

import Foundation

/// The companion as plain shapes on a 200 x 200 board, with the ground at y = 172.
struct ArtPiece {
    enum Op {
        case move(CGPoint), line(CGPoint), quad(CGPoint, CGPoint), cubic(CGPoint, CGPoint, CGPoint)
        case ellipse(CGRect), rect(CGRect, Double), close
    }
    var ops: [Op]
    var fill: UInt32?
    var stroke: UInt32?
    var width = 0.0
}

enum SnailArt {
    static let size = 200.0

    /// `stride` runs 0...1 and back while it walks: the body stretches and the home bobs.
    static func pieces(home: Home, mood: Mood, stride: Double = 0) -> [ArtPiece] {
        let reach = 5 * stride
        return body(reach)
            + house(home).map { shifted($0, 0, -3 * stride) }
            + face(mood).map { shifted($0, reach, 0) }
            + extras(mood)
    }

    /// A home without the snail.
    static func pieces(homeOnly home: Home) -> [ArtPiece] { house(home) }

    /// A chibi pig holding an apple, for the nutrition project.
    static let pig: [ArtPiece] = [
        ArtPiece(ops: [.move(p(142, 166)), .cubic(p(158, 172), p(166, 156), p(154, 153)), .cubic(p(144, 151), p(146, 168), p(164, 163))], stroke: 0x7A3247, width: 10),
        ArtPiece(ops: [.move(p(142, 166)), .cubic(p(158, 172), p(166, 156), p(154, 153)), .cubic(p(144, 151), p(146, 168), p(164, 163))], stroke: 0xFF9DB5, width: 5),
        ArtPiece(ops: [.move(p(68, 122)), .cubic(p(56, 142), p(54, 172), p(70, 184)), .cubic(p(86, 190), p(114, 190), p(130, 184)), .cubic(p(146, 172), p(144, 142), p(132, 122)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5),
        oval(100, 170, 23, 16, 0xFFDCE4),
        oval(74, 184, 17.5, 11.5, 0x7A3247),
        oval(74, 184, 15, 9, 0xFF9DB5),
        oval(126, 184, 17.5, 11.5, 0x7A3247),
        oval(126, 184, 15, 9, 0xFF9DB5),
        ArtPiece(ops: [.move(p(34, 66)), .cubic(p(18, 46), p(18, 20), p(38, 16)), .cubic(p(58, 13), p(76, 26), p(84, 40)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5),
        ArtPiece(ops: [.move(p(166, 66)), .cubic(p(182, 46), p(182, 20), p(162, 16)), .cubic(p(142, 13), p(124, 26), p(116, 40)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5),
        ArtPiece(ops: [.move(p(40, 56)), .cubic(p(29, 44), p(29, 29), p(41, 26)), .cubic(p(53, 24), p(64, 31), p(70, 40)), .close], fill: 0xFF9DB5),
        ArtPiece(ops: [.move(p(160, 56)), .cubic(p(171, 44), p(171, 29), p(159, 26)), .cubic(p(147, 24), p(136, 31), p(130, 40)), .close], fill: 0xFF9DB5),
        ArtPiece(ops: [.move(p(100, 30)), .cubic(p(142, 30), p(174, 54), p(178, 88)), .cubic(p(181, 118), p(152, 134), p(100, 134)), .cubic(p(48, 134), p(19, 118), p(22, 88)), .cubic(p(26, 54), p(58, 30), p(100, 30)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5),
        oval(70, 46, 15, 6, 0xFFDCE4),
        oval(41, 113, 13, 8, 0xFF8FA9),
        oval(159, 113, 13, 8, 0xFF8FA9),
        oval(62, 91, 13.5, 16.5, 0x3A1C2A),
        oval(138, 91, 13.5, 16.5, 0x3A1C2A),
        oval(62, 99, 9, 7, 0x8A4A5E),
        oval(138, 99, 9, 7, 0x8A4A5E),
        oval(57.5, 84, 5.8, 6.6, 0xFFFFFF),
        oval(66.5, 98, 2.8, 3.1, 0xFFFFFF),
        oval(133.5, 84, 5.8, 6.6, 0xFFFFFF),
        oval(142.5, 98, 2.8, 3.1, 0xFFFFFF),
        oval(100, 101, 15, 10.5, 0xFF9DB5),
        oval(94.5, 101, 2.4, 3.8, 0xA8435F),
        oval(105.5, 101, 2.4, 3.8, 0xA8435F),
        ArtPiece(ops: [.move(p(92, 117)), .cubic(p(95, 123), p(105, 123), p(108, 117))], stroke: 0x7A3247, width: 4),
        oval(93, 156, 15.5, 16.5, 0x7A3247),
        oval(93, 156, 13, 14, 0xE5484D),
        oval(107, 156, 15.5, 16.5, 0x7A3247),
        oval(107, 156, 13, 14, 0xE5484D),
        oval(93, 156, 13, 14, 0xE5484D),
        oval(100, 157, 14, 13, 0xE5484D),
        oval(90, 150, 3.5, 4.5, 0xFF9A94),
        ArtPiece(ops: [.move(p(100, 145)), .cubic(p(100, 140), p(101, 137), p(104, 134))], stroke: 0x6B4226, width: 4),
        ArtPiece(ops: [.move(p(104, 139)), .cubic(p(108, 130), p(118, 130), p(122, 133)), .cubic(p(119, 142), p(110, 144), p(104, 139)), .close], fill: 0x6CC070, stroke: 0x7A3247, width: 2.5),
        ArtPiece(ops: [.move(p(68, 143)), .cubic(p(72, 150), p(76, 153), p(82, 155))], stroke: 0x7A3247, width: 19),
        ArtPiece(ops: [.move(p(132, 143)), .cubic(p(128, 150), p(124, 153), p(118, 155))], stroke: 0x7A3247, width: 19),
        ArtPiece(ops: [.move(p(68, 143)), .cubic(p(72, 150), p(76, 153), p(82, 155))], stroke: 0xFFC2D1, width: 14),
        ArtPiece(ops: [.move(p(132, 143)), .cubic(p(128, 150), p(124, 153), p(118, 155))], stroke: 0xFFC2D1, width: 14),
    ]

    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: UInt32) -> ArtPiece {
        ArtPiece(ops: [.ellipse(CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))], fill: color)
    }

    // MARK: Snail

    private static let skin: UInt32 = 0xE9A66B, skinDark: UInt32 = 0xC47C42, ink: UInt32 = 0x3A2A25

    private static func body(_ reach: Double) -> [ArtPiece] {
        [ArtPiece(ops: [
            .move(p(12 + 2 * reach, 172)), .quad(p(36 + reach, 150), p(62, 148)), .line(p(116, 148)),
            .cubic(p(138, 146), p(134 + reach, 116), p(142 + reach, 104)), .line(p(176 + reach, 104)),
            .cubic(p(182 + reach, 132), p(184 + reach, 172), p(164 + reach, 172)), .close,
         ], fill: skin),
         ArtPiece(ops: [.move(p(24 + 2 * reach, 169)), .line(p(166 + reach, 169))], stroke: skinDark, width: 5)]
    }

    private static func face(_ mood: Mood) -> [ArtPiece] {
        var out = [
            line(151, 90, 147, 66, skin, 6), line(167, 90, 173, 66, skin, 6),
            circle(159, 100, 21, skin),
        ]
        if mood == .asleep {
            out += [circle(146, 63, 8, skin), circle(174, 63, 8, skin)]
            for x in [146.0, 174.0] {
                out.append(ArtPiece(ops: [.move(p(x - 5, 63)), .quad(p(x, 68), p(x + 5, 63))], stroke: ink, width: 2.5))
            }
            out.append(line(162, 109, 170, 109, ink, 2.5))
        } else {
            for x in [146.0, 174.0] {
                out += [circle(x, 62, 11.5, skin), circle(x, 62, 9, 0xFFFFFF), circle(x + 2.5, 62, 4.5, ink), circle(x + 4, 60, 1.5, 0xFFFFFF)]
            }
            if mood == .celebrating {
                out.append(ArtPiece(ops: [.move(p(155, 104)), .quad(p(165, 120), p(175, 104)), .close], fill: ink))
            } else {
                let dip = mood == .walking ? 114.0 : 110.0
                out.append(ArtPiece(ops: [.move(p(157, 106)), .quad(p(165, dip), p(173, 106))], stroke: ink, width: 2.5))
            }
        }
        out.append(circle(148, 106, 4, 0xE77F67))
        return out
    }

    private static func extras(_ mood: Mood) -> [ArtPiece] {
        switch mood {
        case .asleep:
            return [zed(175, 35, 10), zed(185, 17, 7)]
        case .celebrating:
            let dots: [(Double, Double, UInt32)] = [
                (18, 40, 0xE4572E), (30, 84, 0x2E86AB), (16, 118, 0xF2B134), (134, 22, 0x3FA796),
                (156, 36, 0xF2B134), (186, 32, 0xE4572E), (192, 88, 0x2E86AB), (128, 52, 0xE4572E),
            ]
            return dots.map { circle($0.0, $0.1, 3.5, $0.2) }
        default:
            return []
        }
    }

    private static func zed(_ x: Double, _ y: Double, _ size: Double) -> ArtPiece {
        let right = x + size, bottom = y + size
        return ArtPiece(ops: [.move(p(x, y)), .line(p(right, y)), .line(p(x, bottom)), .line(p(right, bottom))],
                        stroke: 0x8A93A6, width: 2.5)
    }

    // MARK: Homes, standing on the snail's back at y = 152

    private static func house(_ home: Home) -> [ArtPiece] {
        let glass: UInt32 = 0xFFE08A, door: UInt32 = 0x6B4430
        switch home {
        case .shell:
            var spiral: [ArtPiece.Op] = []
            for i in 0...60 {
                let turn = Double(i) / 60 * 4.6 * .pi, r = 4 + 27 * Double(i) / 60
                let at = p(82 + r * cos(turn), 112 + r * sin(turn))
                spiral.append(i == 0 ? .move(at) : .line(at))
            }
            return [circle(82, 112, 41, 0x8C5A3C), circle(82, 112, 36, 0xB9784F),
                    ArtPiece(ops: spiral, stroke: 0x8C5A3C, width: 5)]
        case .tent:
            return [
                line(82, 84, 82, 62, door, 3), poly([(82, 62), (102, 68), (82, 75)], 0xF2B134),
                poly([(32, 152), (82, 80), (132, 152)], 0x3FA796), poly([(82, 80), (132, 152), (104, 152)], 0x2F8576),
                poly([(66, 152), (82, 106), (98, 152)], 0x1F4F49),
            ]
        case .cottage:
            return [
                box(98, 66, 12, 28, 0x9A5B48), box(48, 100, 68, 52, 0xF5E3C8), poly([(36, 104), (82, 62), (128, 104)], 0xC9402F),
                box(58, 118, 18, 34, door, 3), circle(72, 136, 1.8, glass), box(86, 114, 20, 18, glass, 2),
                line(96, 114, 96, 132, door, 2), line(86, 123, 106, 123, door, 2),
            ]
        case .townhouse:
            var out = [box(98, 30, 11, 26, 0x7A4A3C), box(50, 56, 64, 96, 0xC96F53), poly([(42, 58), (56, 34), (108, 34), (122, 58)], 0x3D4A66)]
            for y in [66.0, 94.0] { for x in [58.0, 90.0] { out += [box(x, y, 16, 19, 0xF5E3C8, 2), box(x + 2.5, y + 2.5, 11, 14, glass, 1)] } }
            return out + [box(73, 122, 18, 30, 0x2B4C6F, 3), circle(87, 138, 1.8, glass), box(68, 118, 28, 5, 0xF5E3C8)]
        case .lighthouse:
            func edge(_ y: Double) -> (Double, Double) { let t = (y - 58) / 94; return (66 - 12 * t, 98 + 12 * t) }
            func band(_ top: Double, _ bottom: Double, _ color: UInt32) -> ArtPiece {
                let a = edge(top), b = edge(bottom)
                return poly([(a.0, top), (a.1, top), (b.1, bottom), (b.0, bottom)], color)
            }
            return [
                poly([(82, 44), (10, 26), (10, 58)], 0xFFE9A8), poly([(82, 44), (138, 32), (138, 54)], 0xFFE9A8),
                band(58, 152, 0xF7F1E6), band(74, 92, 0xD2452F), band(110, 128, 0xD2452F),
                box(70, 34, 24, 21, glass), line(82, 34, 82, 55, 0x3D4A66, 2), box(60, 54, 44, 6, 0x3D4A66, 2),
                poly([(64, 35), (82, 16), (100, 35)], 0xD2452F), box(74, 132, 16, 20, 0x3D4A66, 3),
            ]
        case .castle:
            let stone: UInt32 = 0xA9B0C3, shade: UInt32 = 0x858DA3
            var out: [ArtPiece] = [box(44, 92, 76, 60, stone)]
            for x in [56.0, 72.0, 88.0, 104.0] { out.append(box(x - 4, 84, 9, 10, stone)) }
            for x in [32.0, 108.0] {
                out += [box(x, 66, 24, 86, shade), poly([(x - 5, 68), (x + 12, 36), (x + 29, 68)], 0x7A4FA3),
                        box(x + 8, 80, 8, 14, glass, 4), line(x + 12, 38, x + 12, 20, ink, 2),
                        poly([(x + 12, 20), (x + 26, 25), (x + 12, 30)], 0xF2B134)]
            }
            return out + [box(70, 118, 24, 34, door, 11), line(82, 119, 82, 152, ink, 1.5), circle(82, 105, 5, glass)]
        case .earth:
            let land: UInt32 = 0x5DB565, cloud: UInt32 = 0xFFFFFF
            func rounded(_ points: [(Double, Double)]) -> ArtPiece {
                var out = poly(points, land)
                out.stroke = land
                out.width = 4
                return out
            }
            return [
                circle(82, 110, 43, 0x1D5C94), circle(82, 110, 39, 0x3A8FD6),
                // North America, Greenland, South America and the edge of Africa.
                rounded([(50, 96), (56, 86), (68, 78), (80, 77), (88, 84), (84, 89), (90, 94), (81, 99), (77, 106), (70, 103), (77, 113), (70, 110), (60, 100)]),
                rounded([(94, 76), (102, 79), (98, 85)]),
                rounded([(82, 114), (93, 115), (104, 123), (99, 132), (92, 139), (89, 144), (86, 134), (80, 123)]),
                rounded([(113, 97), (117, 102), (118, 112), (112, 107)]),
                line(52, 118, 64, 118, cloud, 5), line(58, 123, 69, 123, cloud, 5),
                line(96, 100, 107, 100, cloud, 5), line(66, 88, 74, 88, cloud, 4),
            ]
        }
    }

    // MARK: Building blocks

    private static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private static func circle(_ x: Double, _ y: Double, _ r: Double, _ color: UInt32) -> ArtPiece {
        ArtPiece(ops: [.ellipse(CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))], fill: color)
    }
    private static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: UInt32, _ corner: Double = 0) -> ArtPiece {
        ArtPiece(ops: [.rect(CGRect(x: x, y: y, width: w, height: h), corner)], fill: color)
    }
    private static func poly(_ points: [(Double, Double)], _ color: UInt32) -> ArtPiece {
        ArtPiece(ops: points.enumerated().map { $0 == 0 ? .move(p($1.0, $1.1)) : .line(p($1.0, $1.1)) } + [.close], fill: color)
    }
    private static func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ color: UInt32, _ width: Double) -> ArtPiece {
        ArtPiece(ops: [.move(p(x1, y1)), .line(p(x2, y2))], stroke: color, width: width)
    }

    private static func shifted(_ piece: ArtPiece, _ dx: Double, _ dy: Double) -> ArtPiece {
        func m(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x + dx, y: q.y + dy) }
        var out = piece
        out.ops = piece.ops.map {
            switch $0 {
            case .move(let a): return .move(m(a))
            case .line(let a): return .line(m(a))
            case .quad(let c, let a): return .quad(m(c), m(a))
            case .cubic(let c, let d, let a): return .cubic(m(c), m(d), m(a))
            case .ellipse(let r): return .ellipse(CGRect(origin: m(r.origin), size: r.size))
            case .rect(let r, let k): return .rect(CGRect(origin: m(r.origin), size: r.size), k)
            case .close: return .close
            }
        }
        return out
    }
}

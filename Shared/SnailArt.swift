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

    /// A chibi pig's face with an apple on top, for the nutrition project.
    static let pig: [ArtPiece] = [
        ArtPiece(ops: [.move(p(28.7, 95.3)), .cubic(p(11.4, 73.7), p(11.4, 45.6), p(33, 41.3)), .cubic(p(54.6, 38), p(74.1, 52.1), p(82.7, 67.2)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5.4),
        ArtPiece(ops: [.move(p(171.3, 95.3)), .cubic(p(188.6, 73.7), p(188.6, 45.6), p(167, 41.3)), .cubic(p(145.4, 38), p(125.9, 52.1), p(117.3, 67.2)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5.4),
        ArtPiece(ops: [.move(p(35.2, 84.5)), .cubic(p(23.3, 71.5), p(23.3, 55.3), p(36.3, 52.1)), .cubic(p(49.2, 49.9), p(61.1, 57.5), p(67.6, 67.2)), .close], fill: 0xFF9DB5),
        ArtPiece(ops: [.move(p(164.8, 84.5)), .cubic(p(176.7, 71.5), p(176.7, 55.3), p(163.7, 52.1)), .cubic(p(150.8, 49.9), p(138.9, 57.5), p(132.4, 67.2)), .close], fill: 0xFF9DB5),
        ArtPiece(ops: [.move(p(100, 54.2)), .cubic(p(147.5, 54.2), p(182.1, 82.3), p(184.2, 123.4)), .cubic(p(186.4, 164.4), p(149.7, 183.8), p(100, 183.8)), .cubic(p(50.3, 183.8), p(13.6, 164.4), p(15.8, 123.4)), .cubic(p(17.9, 82.3), p(52.5, 54.2), p(100, 54.2)), .close], fill: 0xFFC2D1, stroke: 0x7A3247, width: 5.4),
        oval(56.8, 80.2, 13, 5.9, 0xFFDCE4),
        oval(42.8, 151.4, 14, 8.6, 0xFF8FA9),
        oval(157.2, 151.4, 14, 8.6, 0xFF8FA9),
        oval(61.1, 125.5, 15.7, 18.9, 0x3A1C2A),
        oval(138.9, 125.5, 15.7, 18.9, 0x3A1C2A),
        oval(61.1, 134.7, 10.3, 8.1, 0x8A4A5E),
        oval(138.9, 134.7, 10.3, 8.1, 0x8A4A5E),
        oval(55.7, 117.4, 6.8, 7.8, 0xFFFFFF),
        oval(66.5, 133.6, 3.2, 3.6, 0xFFFFFF),
        oval(133.5, 117.4, 6.8, 7.8, 0xFFFFFF),
        oval(144.3, 133.6, 3.2, 3.6, 0xFFFFFF),
        oval(100, 138.5, 16.2, 11.3, 0xFF9DB5),
        oval(94.1, 138.5, 2.6, 4.1, 0xA8435F),
        oval(105.9, 138.5, 2.6, 4.1, 0xA8435F),
        ArtPiece(ops: [.move(p(91.4, 156.8)), .cubic(p(94.6, 163.9), p(105.4, 163.9), p(108.6, 156.8))], stroke: 0x7A3247, width: 4.3),
        ArtPiece(ops: [.move(p(100, 25.1)), .cubic(p(91.4, 18.6), p(74.1, 20.8), p(74.1, 38)), .cubic(p(74.1, 53.2), p(84.9, 62.9), p(92.4, 62.9)), .cubic(p(96.8, 62.9), p(96.8, 60.7), p(100, 60.7)), .cubic(p(103.2, 60.7), p(103.2, 62.9), p(107.6, 62.9)), .cubic(p(115.1, 62.9), p(125.9, 53.2), p(125.9, 38)), .cubic(p(125.9, 20.8), p(108.6, 18.6), p(100, 25.1)), .close], fill: 0xE5484D, stroke: 0x7A3247, width: 5.4),
        oval(84.9, 33.7, 4.3, 5.9, 0xFF9A94),
        ArtPiece(ops: [.move(p(100, 27.2)), .cubic(p(98.9, 20.8), p(100, 16.4), p(103.2, 12.1))], stroke: 0x7A3247, width: 5.4),
        ArtPiece(ops: [.move(p(103.2, 19.7)), .cubic(p(107.6, 7.8), p(120.5, 5.6), p(128.1, 10)), .cubic(p(124.8, 20.8), p(113, 25.1), p(103.2, 19.7)), .close], fill: 0x6CC070, stroke: 0x7A3247, width: 3.8),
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

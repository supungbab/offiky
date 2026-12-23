import AppKit
import SpriteKit

/// 모든 피어가 같은 값을 계산해야 하므로 Swift 의 hashValue 를 쓸 수 없다.
/// 그쪽은 프로세스마다 시드가 바뀐다.
func stableHash(_ s: String) -> UInt64 {
    var h: UInt64 = 0xcbf29ce484222325
    for byte in s.utf8 {
        h ^= UInt64(byte)
        h = h &* 0x100000001b3
    }
    return h
}

/// 값은 스프라이트 시트의 행 번호다
enum Animation: Int, CaseIterable {
    case idle = 0, walk = 1, hurt = 2, jump = 3, bow = 4, dash = 5

    var frameCount: Int {
        switch self {
        case .idle: 4
        case .walk: 6
        case .hurt: 4
        case .jump: 3
        case .bow: 1
        case .dash: 6
        }
    }

    var fps: Double {
        switch self {
        case .idle: 5
        case .walk: 12
        case .hurt: 14
        case .jump: 11
        case .bow: 1
        case .dash: 18
        }
    }
}

/// 에셋의 스프라이트 시트를 잘라 색을 입힌 텍스처로 만든다
enum Characters {
    /// 번호가 그대로 오가므로 순서를 바꾸거나 중간에 끼워 넣을 수 없다.
    /// 새 프리셋은 끝에 붙이고, groups 가 이름 앞자리로 제 모양에 묶어 준다
    static let names = [
        "goat_white", "goat_brown", "goat_black", "goat_gold", "goat_red", "goat_demon",
        "sheep_grey", "sheep_suffolk", "sheep_ink", "sheep_candy", "sheep_fleece", "sheep_night",
        "birb_blue", "birb_penguin", "birb_magpie", "birb_parrot", "birb_flamingo", "birb_kingfisher",
        "frog_green", "frog_fire", "frog_dart", "frog_tree", "frog_azure", "frog_violet",
        "pig_red", "pig_pink", "pig_black", "pig_ivory", "pig_royal", "pig_carrot",
        "birb_scarlet", "cat_cheese", "cat_tuxedo", "human_skin", "human_jeans",
        "ghost_white", "ghost_mint", "ghost_pumpkin", "ghost_night", "ghost_ice", "ghost_sakura",
        "human_tan", "human_brown", "human_deep", "slime_green",
        "slime_water", "slime_berry", "slime_lava", "slime_metal", "slime_grape", "lion_gold", "lion_white", "lion_black",
        "dino_green", "dino_mint"]
    static var count: Int { names.count }

    static func shape(_ design: Int) -> String {
        String(names[design].prefix { $0 != "_" })
    }

    static func preset(_ design: Int) -> String {
        String(names[design].drop { $0 != "_" }.dropFirst())
    }

    /// 모양마다 프리셋 번호를 모은 것. 모양이 처음 나온 차례를 따른다
    static let groups: [(shape: String, designs: [Int])] = {
        var order: [String] = []
        var designs: [String: [Int]] = [:]
        for design in 0..<names.count {
            let shape = shape(design)
            if designs[shape] == nil { order.append(shape) }
            designs[shape, default: []].append(design)
        }
        return order.map { ($0, designs[$0]!) }
    }()

    private static let labels = ["goat": "염소", "sheep": "양", "birb": "새",
                                 "frog": "개구리", "pig": "돼지",
                                 "cat": "고양이",
                                 "human": "사람",
                                 "ghost": "유령",
                                 "slime": "슬라임",
                                 "lion": "사자",
                                 "dino": "공룡"]

    static func label(_ shape: String) -> String { labels[shape] ?? shape }

    /// 시트는 24x24 칸이 6열 6행이다
    static let columns = 6
    static let rows = 6

    struct Sheet {
        let size: CGSize
        /// 대기 자세의 실제 몸 너비(픽셀). 프레임 폭에는 대시 자세의 여백이 들어 있다
        let bodyWidth: CGFloat
        /// 칸 아래쪽 빈 줄 수(픽셀). 이만큼 내려 놓아야 발이 바닥에 닿는다
        let footPadding: CGFloat
        let frames: [Animation: [SKTexture]]
    }

    private static var cache: [Int: Sheet] = [:]

    static func sheet(_ look: Look) -> Sheet {
        let design = look.sanitized.design
        if let hit = cache[design] { return hit }
        let made = build(design)
        cache[design] = made
        return made
    }

    private static func build(_ design: Int) -> Sheet {
        guard let image = NSImage(named: design < names.count ? names[design] : "update"),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else {
            return Sheet(size: CGSize(width: 16, height: 16), bodyWidth: 16,
                         footPadding: 0, frames: [:])
        }

        let sheetW = cg.width, sheetH = cg.height
        var pixels = [UInt8](repeating: 0, count: sheetW * sheetH * 4)
        pixels.withUnsafeMutableBytes { raw in
            let context = CGContext(
                data: raw.baseAddress, width: sheetW, height: sheetH,
                bitsPerComponent: 8, bytesPerRow: sheetW * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(cg, in: CGRect(x: 0, y: 0, width: sheetW, height: sheetH))
        }

        let frameW = sheetW / columns, frameH = sheetH / rows
        var frames: [Animation: [SKTexture]] = [:]
        for animation in Animation.allCases {
            frames[animation] = (0..<animation.frameCount).compactMap {
                texture(from: pixels, sheetW: sheetW,
                        x: $0 * frameW, y: animation.rawValue * frameH,
                        width: frameW, height: frameH)
            }
        }
        let measured = body(pixels, sheetW: sheetW, width: frameW, height: frameH)
        return Sheet(size: CGSize(width: frameW, height: frameH),
                     bodyWidth: measured.width, footPadding: measured.foot, frames: frames)
    }

    /// 대기 첫 프레임에서 불투명한 픽셀의 가로 범위와 발밑 빈 줄 수를 잰다
    private static func body(_ pixels: [UInt8], sheetW: Int,
                             width: Int, height: Int) -> (width: CGFloat, foot: CGFloat) {
        var first = width, last = -1, bottom = -1
        for y in 0..<height {
            for x in 0..<width where pixels[(y * sheetW + x) * 4 + 3] > 0 {
                first = min(first, x)
                last = max(last, x)
                bottom = max(bottom, y)
            }
        }
        guard last >= first else { return (CGFloat(width), 0) }
        return (CGFloat(last - first + 1), CGFloat(height - 1 - bottom))
    }

    /// 높은 데서 떨어진 캐릭터가 1분 동안 서 있는 묘비. 모든 모양이 같이 쓴다
    static let tombstoneRows = risingRows("tombstone")

    /// W 를 누르면 캐릭터 대신 올라오는 물건. 0 은 노트북이다. 동료에게 번호로 보내므로 순서를 바꾸지 않고 뒤에만 추가한다
    static let propGroups: [(title: String, names: [String])] = [
        ("일상", ["work", "meeting", "coffee", "ramen", "toilet", "bed", "arcade", "tv",
                 "dumbbell", "books", "beer", "cake", "firstaid", "house", "car"]),
        ("할로윈", ["pumpkin", "ghost", "zombie", "cauldron", "bat", "witchhat", "mummy",
                  "coffin", "bucket", "spider", "crystal"]),
        ("크리스마스", ["tree", "gift", "snowman", "santa", "rudolph", "stocking", "candycane",
                    "gingerbread", "fireplace", "chimney", "sleigh", "santahat"]),
        ("자연", ["bamboo"]),
    ]
    static let propNames = propGroups.flatMap(\.names)
    static let props = propNames.map { risingRows($0) }

    /// 새 버전이 더한 물건 대신 올라온다. 팻말 시트 첫 칸에서 다리 아래 빈 두 줄을 잘라 땅에 붙인다
    static let unknownProp: [SKTexture] = {
        guard let cell = NSImage(named: "update")?.cgImage(forProposedRect: nil, context: nil, hints: nil)?
            .cropping(to: CGRect(x: 0, y: 0, width: 24, height: 22))
        else { return [SKTexture()] }
        return risingRows(cell)
    }()

    private static func risingRows(_ name: String) -> [SKTexture] {
        guard let cg = NSImage(named: name)?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return [SKTexture()] }
        return risingRows(cg)
    }

    /// n 번째는 윗부분 n 줄이다. 땅에서 올라오는 동안 차례로 쓴다
    private static func risingRows(_ cg: CGImage) -> [SKTexture] {
        let whole = SKTexture(cgImage: cg)
        let rows = cg.height
        return (0...rows).map { n in
            let texture = SKTexture(rect: CGRect(x: 0, y: CGFloat(rows - n) / CGFloat(rows),
                                                 width: 1, height: CGFloat(n) / CGFloat(rows)),
                                    in: whole)
            texture.filteringMode = .nearest
            return texture
        }
    }

    /// 웅크린 채 버티면 바닥에 남는 똥. 모든 모양이 같이 쓴다
    static let poop: SKTexture = {
        guard let cg = NSImage(named: "poop")?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return SKTexture() }
        let texture = SKTexture(cgImage: cg)
        texture.filteringMode = .nearest
        return texture
    }()

    /// 분사하는 동안 등에 보이는 제트팩
    static let jetpack: SKTexture = {
        guard let cg = NSImage(named: "jetpack")?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return SKTexture() }
        let texture = SKTexture(cgImage: cg)
        texture.filteringMode = .nearest
        return texture
    }()

    /// 자리를 비운 동안 캐릭터 대신 서 있는 "자리 비움" 팻말. 다리 끝이 칸 맨 아랫줄에 닿는다
    static let awaySign: SKTexture = {
        guard let cg = NSImage(named: "away")?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return SKTexture() }
        let texture = SKTexture(cgImage: cg)
        texture.filteringMode = .nearest
        return texture
    }()

    /// 캐릭터를 숨긴 동안 팻말 대신 서 있는 꺼진 스위치
    static let offSwitch: SKTexture = {
        guard let cg = NSImage(named: "off")?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return SKTexture() }
        let texture = SKTexture(cgImage: cg)
        texture.filteringMode = .nearest
        return texture
    }()

    /// 떨어지는 중에 펴는 낙하산
    static let parachute: SKTexture = {
        guard let cg = NSImage(named: "parachute")?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return SKTexture() }
        let texture = SKTexture(cgImage: cg)
        texture.filteringMode = .nearest
        return texture
    }()

    /// 제트팩 불꽃 두 장. 번갈아 그린다
    static let flames = strip("flame", count: 2)
    /// 오토바이가 달리는 동안 머플러 끝에서 나는 연기 두 장. 불꽃처럼 번갈아 그린다
    static let exhaust = strip("exhaust", count: 2)
    /// 몽둥이 다섯 장. 휘두르는 네 장 뒤에 든 채 앞으로 겨눈 한 장이 있다. 칸마다 손잡이 끝이 (15, 15) 에 있다
    static let club = strip("club", count: 5)
    /// 광선검 다섯 장. 몽둥이와 같은 순서이고 칸이 더 크다. 칸마다 손(22, 34)이 같다
    static let lightsaber = strip("lightsaber", count: 5)
    /// 파리채 다섯 장. 몽둥이와 같은 순서이고 칸마다 손(20, 26)이 같다
    static let swatter = strip("swatter", count: 5)
    /// 물총 두 장(대기·발사), 날아가는 물총알 두 장, 맞은 자리에 튀는 물 세 장
    static let waterGun = strip("watergun", count: 2)
    static let bullet = strip("bullet", count: 2)
    static let splash = strip("splash", count: 3)
    /// 춤추는 동안 몸 옆에서 떠오르는 음표
    static let note = strip("note", count: 1)[0]
    /// 모여 춤추면 매다는 미러볼 네 장. 줄과 바닥까지 비추는 조명을 함께 그렸고, 맨 아랫줄이 바닥선에 닿는다
    static let discoLamp = strip("discolamp", count: 4)
    /// 발밑에 이어 까는 무대 네 장
    static let danceFloor = strip("dancefloor", count: 4)
    /// 낚싯대 한 장(손 (3, 17), 끝 (18, 4)), 찌 한 장, 연못 물결 네 장
    static let rod = strip("rod", count: 1)[0]
    static let bobber = strip("bobber", count: 1)
    static let pond = strip("pond", count: 4)
    /// `scripts/make_fishing.py` 의 FISH 순서. 번호로 전송되므로 뒤에만 더한다
    static let fishes = strip("fish", count: 26)
    /// `fishes` 순서로 잡았을 때 하는 말
    static let catchLines = [
        "붕어다! 팥은 안 들었네", "잉어 한 마리! 잉여로운 오후다", "금붕어…? 방금 뭐 했더라?",
        "복어가 빵빵해! 왜 화났어?", "가오리 낚았다! 가오 좀 살았다", "문어다! 너도 머리숱 고민 있구나",
        "게다! 어딜 옆으로 도망가!", "장화네… 한 짝은 어디 갔지?", "고등어! 오늘 저녁은 구이다",
        "연어구나, 퇴근하던 길이었어?", "흰동가리! 아빠가 찾을 텐데", "메기 수염 관리 잘했네",
        "오징어다! 이거 누구 닮은 것 같은데?", "새우야, 허리 좀 펴고 살자", "불가사리! 별 볼 일 있네",
        "사, 상어?! 이거 실화야?!", "깡통이네… 분리수거는 내가 할게", "광어 왔다! 초장 어디 있어?",
        "우럭이다! 매운탕 끓이자", "농어 낚음. 농담 아니고 진짜임", "삼치 한 마리면 밥 삼 공기",
        "붉바리다! 이거 귀한 몸이야!", "쥐노래미인데 노래는 안 하네", "해초네… 샐러드라고 치자",
        "당근?! 왜 물에서 당근이 나와?", "으아악! 해, 해골이다!!"]

    /// 헛챔질 때 하는 말. id 와 횟수로 골라 매번 바뀌면서도 모든 화면에 같은 말이 뜬다
    static let missLines = ["까비…", "아깝다!", "어라?", "허탕…", "에잇!", "쳇…", "빈 바늘…", "다음엔 꼭!"]

    static func missText(id: String, misses: Int) -> String {
        missLines[Int(stableHash("\(id)#\(misses)") % UInt64(missLines.count))]
    }

    /// 새 버전이 더한 번호는 마지막 장으로 본다
    static func caughtText(_ fish: Int) -> String {
        catchLines[min(max(fish, 1), catchLines.count) - 1]
    }
    /// 낚시꾼이 올라서는 나무 발판. 윗면이 바닥선보다 `CharacterNode.dockLift` 위에 온다
    static let dock = strip("dock", count: 1)[0]
    /// `fishes` 순서로 바늘이 걸리는 자리(칸의 px)와 매달린 각도. 입·다리·집게·입구에 걸려 무게중심이 바늘 아래로 온다
    static let hooks: [(anchor: CGPoint, rotation: CGFloat)] = [
        (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2),
        (CGPoint(x: 2.5, y: 6.5), -.pi / 2), (CGPoint(x: 7.5, y: 6.5), 0),
        (CGPoint(x: 8, y: 11.5), .pi), (CGPoint(x: 1.5, y: 2.5), -0.9), (CGPoint(x: 7, y: 0.5), 0),
        (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2),
        (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 3.5, y: 3.5), -.pi / 2),
        (CGPoint(x: 7.5, y: 0.5), 0), (CGPoint(x: 1.5, y: 7.5), -.pi / 2), (CGPoint(x: 5.5, y: 2.5), -0.5),
        (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 7.5), -.pi / 2),
        (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 0.5, y: 6.5), -.pi / 2),
        (CGPoint(x: 8, y: 0.5), 0), (CGPoint(x: 0.5, y: 6.5), -.pi / 2), (CGPoint(x: 8, y: 0.5), 0)]

    /// 가로로 붙은 같은 폭의 그림을 자른다
    private static func strip(_ name: String, count: Int) -> [SKTexture] {
        guard let cg = NSImage(named: name)?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return Array(repeating: SKTexture(), count: count) }
        let whole = SKTexture(cgImage: cg)
        return (0..<count).map { n in
            let texture = SKTexture(rect: CGRect(x: CGFloat(n) / CGFloat(count), y: 0,
                                                 width: 1 / CGFloat(count), height: 1), in: whole)
            texture.filteringMode = .nearest
            return texture
        }
    }

    /// B 로 타는 오토바이. 탈 때마다 색을 무작위로 고른다. 동료에게 번호로 보내므로 순서를 바꾸지 않고 뒤에만 추가한다
    static let motorcycles = ["red", "orange", "yellow", "green", "mint", "sky", "blue",
                              "purple", "pink", "black", "white"].map { strip("motorcycle_\($0)", count: 1)[0] }

    private static var thumbCache: [Int: NSImage] = [:]

    /// 메뉴바 아이콘. 개구리 머리를 스프라이트에서 잘라 쓴다 — 그림을 고치면 같이 바뀐다.
    /// 색을 살려야 하므로 template 가 아니다. 밝기 반전은 포기한다
    static func menuBarIcon(hasUpdate: Bool) -> NSImage? {
        guard let frame = thumbnail(Look(design: 18))?
            .cgImage(forProposedRect: nil, context: nil, hints: nil),
              let head = frame.cropping(to: CGRect(x: 7, y: 4, width: 10, height: 9))
        else { return nil }
        let height: CGFloat = 16
        let width = (height * CGFloat(head.width) / CGFloat(head.height)).rounded()
        let dot: CGFloat = 8
        /// 점이 개구리 밖으로 나가는 정도. 모서리에 걸치되 멀리 떨어지지 않게 한다
        let overhang: CGFloat = 2
        // 칸은 점이 있든 없든 같은 크기라 새 버전이 생겨도 아이콘이 옆으로 밀리지 않는다
        let size = NSSize(width: width + overhang, height: height + overhang)
        return NSImage(size: size, flipped: false) { _ in
            NSGraphicsContext.current?.imageInterpolation = .none
            NSGraphicsContext.current?.cgContext.draw(
                head, in: CGRect(x: 0, y: overhang, width: width, height: height))
            if hasUpdate {
                let spot = CGRect(x: width - dot + overhang, y: 0, width: dot, height: dot)
                // 점 둘레를 파내 개구리와 떨어뜨린다. 겹쳐 놓기만 하면 한 덩어리로 보인다
                NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
                NSBezierPath(ovalIn: spot.insetBy(dx: -1.5, dy: -1.5)).fill()
                NSGraphicsContext.current?.cgContext.setBlendMode(.normal)
                NSColor.systemRed.setFill()
                NSBezierPath(ovalIn: spot).fill()
            }
            return true
        }
    }

    /// 목록에 쓰는 대기 첫 장. SKTexture.cgImage() 는 부를 때마다 GPU 에서 읽어 오므로
    /// 캐시가 없으면 화면을 다시 그릴 때마다 전부 새로 만든다 — 실측 192ms
    static func thumbnail(_ look: Look) -> NSImage? {
        let design = look.sanitized.design
        if let hit = thumbCache[design] { return hit }
        let sheet = sheet(look)
        guard let cg = sheet.frames[.idle]?.first?.cgImage() as CGImage? else { return nil }
        let made = NSImage(cgImage: cg, size: sheet.size)
        thumbCache[design] = made
        return made
    }

    // MARK: 그림자

    private static var shadowCache: [String: SKTexture] = [:]

    static func shadowSize(bodyWidth: CGFloat) -> (width: Int, height: Int) {
        // 몸 너비보다 좌우 1픽셀씩 넓게 깔린다
        let w = max(4, Int(bodyWidth)) + 2
        return (w, max(3, Int((bodyWidth * 0.37).rounded())))
    }

    /// 필요한 픽셀 수만큼의 타원을 만든다. 고정 텍스처를 늘리면 배율이 정수가 아니어서
    /// 픽셀 크기가 들쭉날쭉해지고 캐릭터의 격자와 어긋난다.
    static func shadowTexture(_ size: (width: Int, height: Int)) -> SKTexture {
        let key = "\(size.width)x\(size.height)"
        if let hit = shadowCache[key] { return hit }

        var pixels = [UInt8](repeating: 0, count: size.width * size.height * 4)
        let cx = Double(size.width - 1) / 2, cy = Double(size.height - 1) / 2
        let rx = Double(size.width) / 2, ry = Double(size.height) / 2
        for y in 0..<size.height {
            for x in 0..<size.width {
                let dx = (Double(x) - cx) / rx, dy = (Double(y) - cy) / ry
                if dx * dx + dy * dy <= 1 { pixels[(y * size.width + x) * 4 + 3] = 255 }
            }
        }
        let made = texture(from: pixels, sheetW: size.width,
                           x: 0, y: 0, width: size.width, height: size.height)
            ?? SKTexture()
        shadowCache[key] = made
        return made
    }

    private static func texture(from pixels: [UInt8], sheetW: Int,
                                x: Int, y: Int, width: Int, height: Int) -> SKTexture? {
        var cut = [UInt8](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            let from = ((y + row) * sheetW + x) * 4
            cut.replaceSubrange(row * width * 4 ..< (row + 1) * width * 4,
                                with: pixels[from ..< from + width * 4])
        }
        guard let provider = CGDataProvider(data: Data(cut) as CFData),
              let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        let texture = SKTexture(cgImage: image)
        texture.filteringMode = .nearest
        return texture
    }
}

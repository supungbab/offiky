import AppKit
import CoreGraphics
import SpriteKit
import Foundation
import Testing
@testable import Offiky

struct CharacterTests {

    @Test func 모양_열에_프리셋이_모양마다_묶인다() {
        #expect(Characters.count == 55)
        #expect(Set(Characters.names).count == Characters.count)
        #expect(Characters.groups.map(\.shape) == ["goat", "sheep", "birb", "frog", "pig", "cat", "human", "ghost", "slime", "lion", "dino"])
        // 모든 번호가 제 모양에 한 번씩만 들어간다
        #expect(Characters.groups.flatMap(\.designs).sorted() == Array(0..<Characters.count))
        for group in Characters.groups {
            #expect(group.designs.allSatisfy { Characters.shape($0) == group.shape },
                    "\(group.shape) 묶음에 다른 모양이 있다")
        }
        // 모양마다 개수가 달라도 된다 — 새만 일곱이다
        #expect(Characters.groups.first { $0.shape == "birb" }?.designs.count == 7)
    }

    /// 번호는 그대로 오간다. 중간에 끼워 넣으면 쓰던 사람의 캐릭터가 딴것으로 바뀐다
    @Test func 쓰던_번호는_자리를_지키고_새것은_끝에_붙는다() {
        #expect(Characters.names[0] == "goat_white")
        #expect(Characters.names[12] == "birb_blue")
        #expect(Characters.names[29] == "pig_carrot")
        #expect(Characters.names[30] == "birb_scarlet")
        #expect(Characters.shape(30) == "birb")
        #expect(Characters.preset(30) == "scarlet")
        #expect(Characters.names[31] == "cat_cheese")
        #expect(Characters.names[32] == "cat_tuxedo")
        #expect(Characters.names[33] == "human_skin")
        #expect(Characters.names[34] == "human_jeans")
        #expect(Characters.names[35] == "ghost_white")
        #expect(Characters.names[40] == "ghost_sakura")
        #expect(Characters.names[43] == "human_deep")
        #expect(Characters.names[44] == "slime_green")
        #expect(Characters.names[49] == "slime_grape")
        #expect(Characters.names[50] == "lion_gold")
        #expect(Characters.names[51] == "lion_white")
        #expect(Characters.names[52] == "lion_black")
        #expect(Characters.names[53] == "dino_green")
        #expect(Characters.names[54] == "dino_mint")
    }

    @Test func 애니메이션_프레임_수() {
        #expect(Animation.allCases.count == 6)
        #expect(Animation.bow.frameCount == 1)
        #expect(Animation.idle.frameCount == 4)
        #expect(Animation.walk.frameCount == 6)
        #expect(Animation.hurt.frameCount == 4)
        #expect(Animation.jump.frameCount == 3)
        #expect(Animation.dash.frameCount == 6)
    }

    @Test func 대시가_가장_빠르게_재생된다() {
        #expect(Animation.dash.fps > Animation.walk.fps)
        #expect(Animation.walk.fps > Animation.idle.fps)
    }

    @Test func 모든_캐릭터의_모든_애니메이션이_로드된다() {
        for index in 0..<Characters.count {
            let sheet = Characters.sheet(Look(design: index))
            #expect(sheet.size.width > 0, "\(Characters.names[index]) 크기 0")
            for animation in Animation.allCases {
                let textures = sheet.frames[animation] ?? []
                #expect(textures.count == animation.frameCount,
                        "\(Characters.names[index]) \(animation) 프레임 \(textures.count)개")
            }
        }
    }

    @Test func 고정_해시는_실행과_무관하게_같다() {
        #expect(stableHash("") == 0xcbf29ce484222325)
        #expect(stableHash("a") == 0xaf63dc4c8601ec8c)
    }

    @Test func 모르는_번호는_업데이트_팻말로_표시된다() {
        #expect(Look(design: 999).sanitized.design == Characters.count)
        #expect(Look(design: -1).sanitized.design == Characters.count)
        #expect(Characters.sheet(Look(design: 999)).frames[.walk]?.count == Animation.walk.frameCount)
    }

    @Test func 기본_외형은_id_로_결정되고_결정적이다() {
        #expect(Look.fallback(for: "peer-1") == Look.fallback(for: "peer-1"))
        let spread = Set((0..<40).map { Look.fallback(for: "peer-\($0)").design })
        #expect(spread.count > 1)
    }

    @Test func 외형은_주고받을_수_있다() throws {
        let look = Look(design: 27)
        let data = try JSONEncoder().encode(look)
        #expect(try JSONDecoder().decode(Look.self, from: data) == look)
        #expect(data.count < 24)
    }
}

struct PeerTimeoutTests {

    @MainActor @Test func 좌표를_받으면_생존_시각이_갱신된다() {
        let node = CharacterNode(id: "x", name: "x", isLocal: false)
        node.setRemoteTarget(x: 10, y: 0, at: 500)
        #expect(node.lastSeen == 500)
        node.setRemoteTarget(x: 20, y: 0, at: 500.1)
        #expect(node.lastSeen == 500.1)
    }
}

struct RemoteTests {

    @MainActor @Test func 보간_지연은_도착_간격을_따라간다() {
        let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                               main: nil)
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0
        var walked: CGFloat = 100
        func run(seconds: TimeInterval, gap: TimeInterval) {
            let end = now + seconds
            var nextSample = now
            while now < end {
                if now >= nextSample {
                    // 서 있으면 간격을 재지 않는다. 걷는 동안의 도착만 지연에 반영된다
                    walked += 7
                    node.setRemoteTarget(x: walked, y: 0, at: now)
                    nextSample += gap
                }
                node.update(dt: 1.0 / 30, now: now, strip: strip)
                now += 1.0 / 30
            }
        }
        run(seconds: 6, gap: 0.1)                       // 고른 망
        #expect(abs(node.renderDelay - CharacterNode.delayRange.lowerBound) < 0.01)

        run(seconds: 3, gap: 0.3)                       // 흔들리는 망
        #expect(node.renderDelay > 0.3)
        #expect(node.renderDelay <= CharacterNode.delayRange.upperBound)

        run(seconds: 10, gap: 0.1)                      // 다시 고른 망
        #expect(abs(node.renderDelay - CharacterNode.delayRange.lowerBound) < 0.01)
    }

    @MainActor @Test func 공중에서도_움직이는_쪽을_본다() {
        let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                               main: nil)
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        #expect(node.facing == -1)
        node.setRemoteTarget(x: 100, y: 50, at: 0)
        node.setRemoteTarget(x: 120, y: 50, at: 0.1)
        node.setRemoteTarget(x: 140, y: 50, at: 0.2)
        node.update(dt: 1.0 / 30, now: 0.30, strip: strip)
        node.update(dt: 1.0 / 30, now: 0.35, strip: strip)
        #expect(node.y > 0)
        #expect(node.facing == 1)
    }
}

struct BubbleTests {

    @MainActor @Test func 새_버전이_있으면_업데이트_말풍선이_채팅이_끝난_뒤_다시_나타난다() {
        let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                               main: nil)
        let node = CharacterNode(id: "me", name: "me", isLocal: true)
        func label() -> SKLabelNode? { node["//bubble"].first?.children.first as? SKLabelNode }
        node.update(dt: 1.0 / 30, now: 0, strip: strip)
        #expect(label() == nil)

        node.pleadsUpdate = true
        node.update(dt: 1.0 / 30, now: 1, strip: strip)
        node.update(dt: 1.0 / 30, now: 100, strip: strip)
        #expect(label()?.text == "Plz Update!")

        node.showBubble(text: "hi", now: 100)
        node.update(dt: 1.0 / 30, now: 104, strip: strip)
        #expect(label()?.text == "hi")
        node.update(dt: 1.0 / 30, now: 106, strip: strip)
        #expect(label()?.text == "Plz Update!")

        node.showTyping(now: 106)
        #expect(label()?.children.count == 3)
        node.update(dt: 1.0 / 30, now: 110, strip: strip)
        #expect(label()?.text == "Plz Update!")
    }
}

struct ControlTests {

    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: CGRect(x: 0, y: 0, width: 1800, height: 1000))

    private func node() -> CharacterNode {
        let node = CharacterNode(id: "me", name: "me", isLocal: true)
        node.teleport(to: 900)
        return node
    }

    @MainActor @Test func 다섯_번_맞으면_죽고_살아나면_다시_센다() {
        let node = node()
        for n in 1..<CharacterNode.hitsToDie {
            node.takeHit(now: Double(n))
            node.update(dt: 1.0 / 60, now: Double(n), strip: strip)
        }
        #expect(!node.isDead)
        node.takeHit(now: 10)
        node.update(dt: 1.0 / 60, now: 10, strip: strip)
        #expect(node.isDead)
        #expect(node.hits == CharacterNode.hitsToDie)
        node.update(dt: 1.0 / 60, now: 13, strip: strip)
        node.jump()
        #expect(!node.isDead)
        #expect(node.hits == 0)
    }

    @MainActor @Test func 튕겨_오르다_다섯_번째로_맞으면_내려온_뒤에_죽는다() {
        let runner = node()
        for n in 1..<CharacterNode.hitsToDie { runner.takeHit(now: Double(n)) }
        runner.takeHit(now: 10, by: .club, toward: -1)
        var t = 10.0
        runner.update(dt: 1.0 / 60, now: t, strip: strip)
        #expect(runner.y > 0)
        #expect(!runner.isDead)
        while runner.y > 0, t < 12 { t += 1.0 / 60; runner.update(dt: 1.0 / 60, now: t, strip: strip) }
        #expect(runner.y == 0)
        #expect(runner.isDead)
    }

    @MainActor @Test func 똥은_몸과_겹치지_않게_등_뒤에_떨어진다() {
        let node = node()
        node.apply(Look(design: 0))
        let gap = Characters.sheet(Look(design: 0)).bodyWidth + Characters.poop.size().width
        node.hold(1, dash: false)
        #expect(node.poopX <= node.x - gap)
        node.hold(-1, dash: false)
        #expect(node.poopX >= node.x + gap)
    }

    @MainActor @Test func Shift_를_누른_채_웅크려_1초를_버티면_한_번만_싼다() {
        let node = node()
        node.isBowing = true
        #expect(!node.poopIfReady(now: 10, straining: false))
        #expect(!node.poopIfReady(now: 20, straining: false))
        #expect(!node.poopIfReady(now: 20, straining: true))
        #expect(!node.poopIfReady(now: 20.9, straining: true))
        #expect(node.poopIfReady(now: 21, straining: true))
        #expect(!node.poopIfReady(now: 30, straining: true))
        #expect(!node.poopIfReady(now: 31, straining: false))
        #expect(!node.poopIfReady(now: 32, straining: true))
        #expect(node.poopIfReady(now: 33, straining: true))
    }

    @MainActor @Test func 제트팩은_누르는_동안_계속_날고_화면_꼭대기에서_멈춘다() {
        let node = node()
        let dt = 1.0 / 60
        var t = 0.0
        func run(_ seconds: Double) {
            for _ in 0..<Int(seconds / dt) { t += dt; node.update(dt: dt, now: t, strip: strip) }
        }
        node.isThrusting = true
        run(10)
        #expect(node.isJetting)
        #expect(node.y == strip.ceiling(x: node.x))
        // 떼도 바닥에 닿을 때까지 메고 있다
        node.isThrusting = false
        run(0.1)
        #expect(node.y < strip.ceiling(x: node.x))
        #expect(node.wearsJetpack)
        run(3)
        #expect(node.y == 0)
        #expect(!node.wearsJetpack)
        // 꼭대기에서 떨어졌다
        #expect(node.isDead)
    }

    @MainActor @Test func 제트팩_낙하_피해는_분사를_멈춘_높이부터_잰다() {
        let node = node()
        let dt = 1.0 / 60
        var t = 0.0
        node.isThrusting = true
        while node.y < CharacterNode.hurtDropHeight + 20 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        node.isThrusting = false
        while node.y > 0 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        t += dt; node.update(dt: dt, now: t, strip: strip)
        #expect(node.hurtUntil > t)
        #expect(!node.isDead)
    }

    @MainActor @Test func 떨어지다_낙하산을_펴면_천천히_내려와_다치지_않는다() {
        let dt = 1.0 / 60
        func drop(opening: Bool) -> CharacterNode {
            let node = node()
            var t = 0.0
            node.beginDrag(); node.y = 900; node.endDrag()
            for _ in 0..<10 { t += dt; node.update(dt: dt, now: t, strip: strip) }
            node.isBowing = opening
            for _ in 0..<5 { t += dt; node.update(dt: dt, now: t, strip: strip) }
            #expect(node.isParachuting == opening)
            // 펴는 순간에는 서서히 감속한다. 다 줄어든 뒤의 속도를 잰다
            let settled = t + 1
            var fastest: CGFloat = 0
            var last = node.y
            while node.y > 0, t < 60 {
                t += dt; node.update(dt: dt, now: t, strip: strip)
                if t > settled { fastest = max(fastest, (last - node.y) / CGFloat(dt)) }
                last = node.y
            }
            t += dt; node.update(dt: dt, now: t, strip: strip)
            if opening {
                #expect(fastest <= CharacterNode.parachuteFallSpeed + CharacterNode.parachuteBob + 1)
            }
            #expect(!node.isParachuting)
            return node
        }
        let safe = drop(opening: true)
        #expect(!safe.isDead)
        #expect(safe.hurtUntil == 0)
        #expect(drop(opening: false).isDead)
    }

    @MainActor @Test func 낙하산은_아래를_누르는_동안만_펴고_떼면_접혀_떨어진다() {
        let node = node()
        let dt = 1.0 / 60
        var t = 0.0
        node.beginDrag(); node.y = 900; node.endDrag()
        node.isBowing = true
        for _ in 0..<60 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        #expect(node.isParachuting)
        node.isBowing = false
        t += dt; node.update(dt: dt, now: t, strip: strip)
        #expect(!node.isParachuting)
        let closedAt = node.y
        while node.y > 0 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        t += dt; node.update(dt: dt, now: t, strip: strip)
        // 접은 높이부터 떨어진 것으로 잰다
        #expect(closedAt > CharacterNode.deathDropHeight)
        #expect(node.isDead)
    }

    @MainActor @Test func 낙하산은_관성이_있어_방향키를_떼도_조금_더_흘러간다() {
        let node = node()
        let dt = 1.0 / 60
        var t = 0.0
        node.beginDrag(); node.y = 900; node.endDrag()
        node.isBowing = true
        for _ in 0..<10 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        node.hold(1, dash: false)
        let start = node.x
        t += dt; node.update(dt: dt, now: t, strip: strip)
        // 걷기처럼 바로 최고 속도로 가지 않는다
        #expect(node.x - start < CharacterNode.walkSpeed * CGFloat(dt))
        for _ in 0..<120 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        node.hold(0, dash: false)
        let released = node.x
        for _ in 0..<30 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        #expect(node.x > released + 5)
    }

    @MainActor @Test func 동료가_자리를_비우면_받은_값을_따르고_돌아오면_풀린다() {
        let peer = CharacterNode(id: "you", name: "you", isLocal: false)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, away: true,
                                 hiding: true, facing: 1, sent: 1, at: 1)
        #expect(peer.isAway && peer.isHiding)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false,
                                 facing: 1, sent: 2, at: 2)
        #expect(!peer.isAway && !peer.isHiding)
    }

    @MainActor @Test func 제트팩을_켜면_낙하산을_접는다() {
        let node = node()
        let dt = 1.0 / 60
        var t = 0.0
        node.beginDrag(); node.y = 500; node.endDrag()
        node.isBowing = true
        for _ in 0..<10 { t += dt; node.update(dt: dt, now: t, strip: strip) }
        #expect(node.isParachuting)
        node.isThrusting = true
        t += dt; node.update(dt: dt, now: t, strip: strip)
        #expect(!node.isParachuting)
    }

    @MainActor @Test func 기어가는_중에는_싸지_않고_멈춘_뒤부터_센다() {
        let node = node()
        node.isBowing = true
        node.hold(1, dash: false)
        #expect(!node.poopIfReady(now: 10, straining: true))
        #expect(!node.poopIfReady(now: 12, straining: true))
        node.hold(0, dash: false)
        #expect(!node.poopIfReady(now: 12, straining: true))
        #expect(node.poopIfReady(now: 13, straining: true))
    }

    @MainActor @Test func 입력이_없으면_제자리에_선다() {
        let node = node()
        for _ in 0..<60 { node.update(dt: 1.0 / 60, now: 0, strip: strip) }
        #expect(node.x == 900)
        #expect(node.y == 0)
    }

    @MainActor @Test func 자리를_비운_팻말은_묘비처럼_들거나_뛸_수_없다() {
        let node = node()
        node.isAway = true
        node.beginDrag()
        #expect(!node.isDragging)
        node.jump()
        node.update(dt: 1.0 / 60, now: 1, strip: strip)
        #expect(node.y == 0)
    }

    @MainActor @Test func 겹치면_물건이_묘비보다_앞이다() {
        let worker = CharacterNode(id: "worker", name: "w", isLocal: true)
        worker.teleport(to: 900)
        worker.startWorking()
        worker.update(dt: 1.0 / 60, now: 1, strip: strip)
        worker.render(placement: strip.place(x: worker.x, y: 0)!)
        // 사람마다 다른 깊이 보정보다 앞서는지 여러 사람으로 확인한다
        for id in ["a", "b", "c", "d", "e", "f"] {
            let dead = CharacterNode(id: id, name: id, isLocal: true)
            dead.teleport(to: 900)
            for n in 1...CharacterNode.hitsToDie {
                dead.takeHit(now: Double(n))
                dead.update(dt: 1.0 / 60, now: Double(n), strip: strip)
            }
            dead.update(dt: 1.0 / 60, now: 30, strip: strip)
            dead.render(placement: strip.place(x: dead.x, y: dead.y)!)
            #expect(dead.tombstoneRows != nil)
            #expect(worker.zPosition > dead.zPosition)
        }
    }

    @MainActor @Test func 노트북은_아파하지_않고_바로_올라오고_다_올라온_뒤_위_키로_돌아온다() {
        let node = node()
        node.startWorking()
        node.update(dt: 1.0 / 60, now: 1, strip: strip)
        #expect(node.workRows == 1)
        node.jump()
        #expect(node.isWorking)                        // 다 올라오기 전에는 돌아오지 않는다

        node.update(dt: 1.0 / 60, now: 1 + CharacterNode.tombstoneRiseDuration, strip: strip)
        #expect(node.workRows == Characters.props[0].count - 1)
        node.jump()
        #expect(!node.isWorking)
        node.update(dt: 1.0 / 60, now: 2, strip: strip)
        #expect(node.y > 0)
    }

    @MainActor @Test func 고른_물건으로_올라오고_물건인_채로_고르면_바로_바뀐다() {
        let node = node()
        node.hold(1, dash: false)
        node.startWorking(as: 3)
        #expect(!node.isWorking && node.prop == 0)     // 걷는 중에는 고르지 못한다
        node.hold(0, dash: false)
        node.startWorking(as: 3)
        #expect(node.isWorking && node.prop == 3)
        node.startWorking(as: 5)
        #expect(node.isWorking && node.prop == 5)
    }

    @Test func 선택_창은_묶음마다_새_줄에서_시작하고_방향키로_칸을_옮긴다() {
        #expect(PropPicker.rows.flatMap { $0 } == Array(Characters.props.indices))
        #expect(PropPicker.rows.allSatisfy { $0.count <= PropPicker.columns })
        let halloween = PropPicker.rows.firstIndex { $0.first == 15 }!
        #expect(PropPicker.rows[halloween - 1].last == 14)          // 일상의 마지막 줄 다음에 할로윈이 새 줄에서 시작한다
        #expect(PropPicker.move(14, dx: 1) == 15)                    // 좌우는 줄을 넘어간다
        #expect(PropPicker.move(0, dx: -1) == 0)
        #expect(PropPicker.move(Characters.props.count - 1, dx: 1) == Characters.props.count - 1)
        #expect(PropPicker.move(11, dy: 1) == 14)                    // 아랫줄이 짧으면 그 줄의 끝으로 간다
        #expect(PropPicker.move(0, dy: -1) == 0)
        #expect(PropPicker.move(15, dy: -1) == 12)                   // 위로 가면 같은 칸
    }

    @MainActor @Test func 동료가_보낸_물건이_없는_번호면_업데이트_팻말로_그린다() {
        let peer = CharacterNode(id: "you", name: "you", isLocal: false)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, working: true,
                                 prop: 2, facing: 1, sent: 1, at: 1)
        #expect(peer.propRows == Characters.props[2])
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, working: true,
                                 prop: Characters.props.count, facing: 1, sent: 2, at: 2)
        #expect(peer.propRows == Characters.unknownProp)
        #expect(Characters.unknownProp.last?.size() == CGSize(width: 24, height: 22))
    }

    @MainActor @Test func 걷는_중에는_노트북으로_바꾸지_않는다() {
        let node = node()
        node.hold(1, dash: false)
        node.startWorking()
        #expect(!node.isWorking)
        node.hold(0, dash: false)
        node.startWorking()
        #expect(node.isWorking)
    }

    @MainActor @Test func 화면이_꺼진_사이_update_가_없어도_켜지면_노트북이_다시_올라온다() {
        let node = node()
        node.startWorking()
        node.update(dt: 1.0 / 60, now: 1, strip: strip)
        node.update(dt: 1.0 / 60, now: 2, strip: strip)
        node.isAway = true
        node.isAway = false
        node.update(dt: 1.0 / 60, now: 3, strip: strip)
        #expect(node.workRows == 1)
    }

    @MainActor @Test func 노트북은_걷지_않고_들_수_없다() {
        let node = node()
        node.startWorking()
        node.hold(1, dash: true)
        for i in 1...30 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }
        #expect(node.x == 900)
        node.beginDrag()
        #expect(!node.isDragging)
    }

    @MainActor @Test func 화면이_잠기면_자리_비움이_우선하고_풀리면_노트북이_다시_올라온다() {
        let node = node()
        node.startWorking()
        node.update(dt: 1.0 / 60, now: 1, strip: strip)
        node.isAway = true
        node.update(dt: 1.0 / 60, now: 2, strip: strip)
        #expect(node.workRows == nil)
        node.isAway = false
        node.update(dt: 1.0 / 60, now: 3, strip: strip)
        #expect(node.workRows == 1)
    }

    @MainActor @Test func 캐릭터를_숨긴_동안_동료에게_꺼진_스위치를_보낸다() {
        OverlayController.shared.toggleHidden()
        #expect(World.shared.me.isAway && World.shared.me.isHiding)
        OverlayController.shared.toggleHidden()
        #expect(!World.shared.me.isAway && !World.shared.me.isHiding)
    }

    @MainActor @Test func 화면_구성이_같아도_밀려난_오버레이_창은_제자리로_돌아간다() throws {
        let overlay = OverlayController.shared
        let frames = NSScreen.screens.map(\.visibleFrame)
        overlay.rebuild(frames: frames)
        let window = try #require(overlay.windows.first)
        let placed = window.frame
        window.setFrameOrigin(CGPoint(x: placed.minX - 19, y: placed.minY))
        overlay.rebuild(frames: frames)
        #expect(window.frame == placed)
    }

    @MainActor @Test func 오토바이는_바닥에서_타고_대시보다_빠르게_달리며_다시_누르면_내린다() {
        let node = node()
        node.jump()
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        node.toggleRide()
        #expect(!node.isRiding)
        for i in 1...60 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }

        node.toggleRide()
        #expect(node.isRiding)
        node.isThrusting = true
        #expect(!node.isJetting)
        node.isThrusting = false
        let start = node.x
        node.hold(1, dash: false)
        for i in 1...30 { node.update(dt: 1.0 / 60, now: 1 + Double(i) / 60, strip: strip) }
        #expect(node.x == start + CharacterNode.rideSpeed / 2)
        node.hold(1, dash: true)
        for i in 31...60 { node.update(dt: 1.0 / 60, now: 1 + Double(i) / 60, strip: strip) }
        #expect(node.x == start + (CharacterNode.rideSpeed + CharacterNode.rideDashSpeed) / 2)
        node.toggleRide()
        #expect(!node.isRiding)
    }

    @MainActor @Test func 오토바이는_달리는_동안만_머플러에서_연기가_난다() {
        #expect(Characters.motorcycles.allSatisfy { $0.size() == CGSize(width: 32, height: 18) })
        #expect(Characters.exhaust.allSatisfy { $0.size() == CGSize(width: 10, height: 6) })
        let node = node()
        node.toggleRide()
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(!node.isExhausting)
        node.hold(1, dash: false)
        node.update(dt: 1.0 / 60, now: 1.0 / 60, strip: strip)
        #expect(node.isExhausting)
        node.hold(0, dash: false)
        node.update(dt: 1.0 / 60, now: 2.0 / 60, strip: strip)
        #expect(!node.isExhausting)
    }

    @MainActor @Test func 무기는_누를_때마다_몽둥이_물총_광선검_낚싯대_파리채_똥_순으로_바꿔_들고_마지막에_내려놓는다() {
        let me = node()
        #expect(me.wielding == nil)
        me.cycleWeapon()
        #expect(me.wielding == .club)
        me.cycleWeapon()
        #expect(me.wielding == .waterGun)
        me.cycleWeapon()
        #expect(me.wielding == .lightsaber)
        me.cycleWeapon()
        #expect(me.wielding == .rod)
        #expect(Weapon.rod.rawValue == 4)                           // 번호로 전송되므로 뒤에 더한다
        me.cycleWeapon()
        #expect(me.wielding == .swatter)
        #expect(Weapon.swatter.rawValue == 5)
        me.cycleWeapon()
        #expect(me.wielding == .poop)
        #expect(Weapon.poop.rawValue == 6)
        me.cycleWeapon()
        #expect(me.wielding == nil)
    }

    @MainActor @Test func 낚싯대는_가장_멀리_닿고_맞은_상대를_휘두른_쪽으로_끌어온다() {
        let me = node()
        let far = CharacterNode(id: "far", name: "far", isLocal: false)
        far.teleport(to: 820)
        #expect(me.canReach(far, with: .rod))
        #expect(!me.canReach(far, with: .lightsaber))

        // 오른쪽을 보고 휘두른 사람에게 맞았으니 왼쪽으로 끌려간다
        let hooked = node()
        hooked.takeHit(now: 0, by: .rod, toward: 1)
        var now = 0.0
        for _ in 0..<60 {
            hooked.update(dt: 1.0 / 60, now: now, strip: strip)
            now += 1.0 / 60
        }
        #expect(hooked.hits == 1)
        #expect(hooked.x < 900 && hooked.y == 0)
    }

    @MainActor @Test func 몽둥이는_보는_쪽에서_닿는_거리_안의_상대만_맞힌다() {
        let me = node()
        func other(at x: CGFloat) -> CharacterNode {
            let other = CharacterNode(id: "o\(x)", name: "o", isLocal: false)
            other.teleport(to: x)
            return other
        }
        #expect(me.facing == -1)
        #expect(me.canReach(other(at: 880), with: .club))
        #expect(!me.canReach(other(at: 920), with: .club))          // 등 뒤
        #expect(!me.canReach(other(at: 840), with: .club))          // 몽둥이는 짧다
        #expect(me.canReach(other(at: 840), with: .lightsaber))   // 광선검은 길다
    }

    @MainActor @Test func 물총알은_몸에_닿아야_맞고_뛰어서_피할_수_있다() {
        let shooter = node()
        let target = CharacterNode(id: "t", name: "t", isLocal: false)
        target.teleport(to: 600)
        let muzzle = shooter.muzzleOffset
        #expect(muzzle.dx < 0)                                       // 보는 쪽 앞에서 나간다
        #expect(target.isHit(byBulletAlong: 600...600, y: muzzle.dy))
        #expect(!target.isHit(byBulletAlong: 640...640, y: muzzle.dy))
        #expect(target.isHit(byBulletAlong: 560...640, y: muzzle.dy))         // 한 프레임에 지나쳐도 맞는다
        #expect(!target.isHit(byBulletAlong: 600...600, y: muzzle.dy + 60))   // 점프하면 아래로 지나간다
    }

    @MainActor @Test func 몽둥이와_물총알에_맞으면_다치고_밀린다() {
        let clubbed = node()
        clubbed.takeHit(now: 0, by: .club, toward: 1)
        #expect(clubbed.hits == 1)

        let soaked = node()
        soaked.takeHit(now: 0, by: .waterGun, toward: 1)
        var now = 0.0
        for _ in 0..<60 {
            clubbed.update(dt: 1.0 / 60, now: now, strip: strip)
            soaked.update(dt: 1.0 / 60, now: now, strip: strip)
            now += 1.0 / 60
        }
        #expect(soaked.hits == 1)
        #expect(soaked.x > 900)                                    // 총알이 날던 쪽으로 밀렸다
        #expect(soaked.x < clubbed.x)                              // 몽둥이보다 덜 밀린다
        #expect(soaked.y == 0)
    }

    @MainActor @Test func 무기는_쓰는_동안_다시_쓰지_않는다() {
        let me = node()
        #expect(me.startAttack(.club, now: 0))
        #expect(!me.startAttack(.club, now: 0.1))
        me.update(dt: 1.0 / 60, now: Weapon.club.duration, strip: strip)
        #expect(me.attack == nil)
        #expect(me.startAttack(.waterGun, now: 1))

        let rider = node()
        rider.toggleRide()
        #expect(!rider.startAttack(.club, now: 0))                  // 탄 동안은 쓰지 않는다
    }

    @MainActor @Test func 춤은_누를_때마다_추고_멈추며_움직이거나_맞으면_멈춘다() {
        let dancer = node()
        dancer.toggleDance()
        dancer.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(dancer.isDancing)
        dancer.toggleDance()
        #expect(!dancer.isDancing)

        dancer.toggleDance()
        dancer.hold(1, dash: false)
        dancer.update(dt: 1.0 / 60, now: 1.0 / 60, strip: strip)
        #expect(!dancer.isDancing)

        dancer.hold(0, dash: false)
        dancer.toggleDance()
        dancer.takeHit(now: 1)
        dancer.update(dt: 1.0 / 60, now: 1, strip: strip)
        #expect(!dancer.isDancing)

        let rider = node()
        rider.toggleRide()
        rider.toggleDance()
        #expect(!rider.isDancing)                                   // 탄 동안은 추지 않는다
    }

    @MainActor @Test func 낚시는_F_로_펴고_접으며_움직이면_접힌다() {
        let me = node()
        me.toggleFishing(now: 0)
        #expect(me.isFishing)
        me.toggleFishing(now: 0)
        #expect(!me.isFishing)
        me.toggleFishing(now: 0)
        me.hold(1, dash: false)
        me.update(dt: 1.0 / 60, now: 1.0 / 60, strip: strip)
        #expect(!me.isFishing)
        let rider = node(); rider.toggleRide(); rider.toggleFishing(now: 0)
        #expect(!rider.isFishing)                                   // 탄 동안은 펴지 않는다
    }

    @MainActor @Test func 자리를_비우면_낚시도_접히고_입질과_물고기가_남지_않는다() {
        let me = node(); me.biteDelay = 1...1
        me.toggleFishing(now: 0)
        #expect(!me.strike(now: 0, fish: 1))                                // 던진다
        me.update(dt: 1.1, now: 1.1, strip: strip)
        #expect(me.isBiting)
        me.isAway = true                                                    // 화면이 꺼지면 update 가 실행되지 않는다
        #expect(!me.isFishing && !me.isBiting && me.caught == nil && !me.isCast)
    }

    @MainActor @Test func 낚싯대를_펴면_발판으로_뛰어오르고_뛰는_동안에도_접히지_않는다() {
        let me = node()
        me.toggleFishing(now: 0)
        me.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(me.hop?.from == 0 && me.hop?.to == CharacterNode.dockLift)
        me.update(dt: 1.0 / 60, now: CharacterNode.hopDuration / 2, strip: strip)
        #expect(me.isFishing)
        me.update(dt: 1.0 / 60, now: CharacterNode.hopDuration, strip: strip)
        #expect(me.hop == nil && me.isFishing)
        me.toggleFishing(now: 1)
        me.update(dt: 1.0 / 60, now: 1, strip: strip)
        #expect(me.hop?.from == CharacterNode.dockLift && me.hop?.to == 0)    // 접으면 뛰어내린다
    }

    @MainActor @Test func 춤도_한_번_뛰어오른_뒤에_추기_시작한다() {
        let me = node()
        me.toggleDance()
        me.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(me.hop?.from == 0 && me.hop?.to == 0)
        #expect(me.isDancing && !me.isShowingDance)
        me.update(dt: 1.0 / 60, now: CharacterNode.hopDuration, strip: strip)
        me.update(dt: 1.0 / 60, now: CharacterNode.hopDuration + 0.01, strip: strip)
        #expect(me.isDancing && me.isShowingDance)
    }

    @MainActor @Test func 잡은_말풍선은_3초_뒤_사라지고_물고기는_놓아줄_때까지_든다() {
        let me = node(); me.biteDelay = 1...1
        func label() -> String? { (me["//bubble"].first?.children.first as? SKLabelNode)?.text }
        me.toggleFishing(now: 0)
        #expect(!me.strike(now: 0, fish: 1))                                // 던진다
        me.update(dt: 1.1, now: 1.1, strip: strip)
        #expect(me.strike(now: 1.2, fish: 1))
        me.update(dt: 0.1, now: 1.2, strip: strip)
        #expect(label() == Characters.caughtText(1))
        me.update(dt: 0.1, now: 4.3, strip: strip)
        #expect(me.caught == 1 && label() == nil)
        me.update(dt: 0.1, now: 60, strip: strip)
        #expect(me.caught == 1)                                              // 저절로 내려놓지 않는다

        // 말풍선이 떠 있는 동안 놓아주면 말풍선도 같이 사라진다
        let quick = node(); quick.biteDelay = 1...1
        func quickLabel() -> String? { (quick["//bubble"].first?.children.first as? SKLabelNode)?.text }
        quick.toggleFishing(now: 0)
        #expect(!quick.strike(now: 0, fish: 1))
        quick.update(dt: 1.1, now: 1.1, strip: strip)
        #expect(quick.strike(now: 1.2, fish: 1))
        quick.update(dt: 0.1, now: 1.2, strip: strip)
        #expect(!quick.strike(now: 2.1, fish: 2))
        quick.update(dt: 0.1, now: 2.1, strip: strip)
        #expect(quick.caught == nil && quickLabel() == nil)
    }

    @MainActor @Test func 입질을_그냥_보내면_느낌표만_사라지고_말풍선을_더_띄우지_않는다() {
        let me = node(); me.biteDelay = 1...1
        func label() -> String? { (me["//bubble"].first?.children.first as? SKLabelNode)?.text }
        me.toggleFishing(now: 0)
        #expect(!me.strike(now: 0, fish: 1))                                // 던진다
        me.update(dt: 1.1, now: 1.1, strip: strip)
        #expect(label() == "!")
        me.update(dt: 1.5, now: 2.7, strip: strip)
        #expect(!me.isBiting && label() == nil)                              // 켜 두고 일하면 대부분 놓치므로 알리지 않는다

        let quitter = node(); quitter.biteDelay = 1...1
        func quitterLabel() -> String? { (quitter["//bubble"].first?.children.first as? SKLabelNode)?.text }
        quitter.toggleFishing(now: 0)
        #expect(!quitter.strike(now: 0, fish: 1))
        quitter.update(dt: 1.1, now: 1.1, strip: strip)
        quitter.toggleFishing(now: 1.2)
        quitter.update(dt: 0.1, now: 1.2, strip: strip)
        #expect(quitterLabel() != "놓쳤다…")
    }

    @MainActor @Test func 헛챔질하면_아쉬운_말을_돌려_가며_띄우고_동료_화면에도_같은_말이_뜬다() {
        let me = node(); me.biteDelay = 10...10
        func label(_ n: CharacterNode) -> String? { (n["//bubble"].first?.children.first as? SKLabelNode)?.text }
        me.toggleFishing(now: 0)
        #expect(!me.strike(now: 0, fish: 1))                                // 던진다
        me.update(dt: 0.1, now: 0.5, strip: strip)
        #expect(!me.strike(now: 1, fish: 1))
        me.update(dt: 0.1, now: 1, strip: strip)
        #expect(me.misses == 1 && label(me) == Characters.missText(id: "me", misses: 1))

        // 동료 화면의 내 캐릭터도 같은 id 라 같은 말이 뜬다
        let mirror = CharacterNode(id: "me", name: "me", isLocal: false)
        mirror.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: true, facing: 1, sent: nil, at: 0)
        mirror.update(dt: 0.1, now: 0, strip: strip)
        #expect(label(mirror) == nil)
        mirror.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: true, misses: 1, facing: 1, sent: nil, at: 0.1)
        mirror.update(dt: 0.1, now: 0.1, strip: strip)
        #expect(label(mirror) == label(me))

        #expect(Characters.missLines.count >= 6)
        #expect(Set((1...12).map { Characters.missText(id: "me", misses: $0) }).count >= 4)   // 매번 같은 말이 아니다
    }

    @MainActor @Test func 낚싯대를_접었다_다시_펴도_동료_화면에_지난_헛챔질_말풍선이_뜨지_않는다() {
        let me = node(); me.biteDelay = 10...10
        func label(_ n: CharacterNode) -> String? { (n["//bubble"].first?.children.first as? SKLabelNode)?.text }
        let mirror = CharacterNode(id: "me", name: "me", isLocal: false)
        func relay(at now: TimeInterval) {
            let msg = Session.shared.snapshot(of: me)
            mirror.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: msg.g == true,
                                       misses: msg.v ?? 0, facing: 1, sent: nil, at: now)
            mirror.update(dt: 0.1, now: now, strip: strip)
        }
        me.toggleFishing(now: 0)
        #expect(!me.strike(now: 0, fish: 1))                                // 던진다
        relay(at: 0)
        #expect(!me.strike(now: 1, fish: 1))
        relay(at: 1)
        #expect(label(mirror) == Characters.missText(id: "me", misses: 1))
        me.toggleFishing(now: 5)
        relay(at: 5)
        #expect(label(mirror) == nil)
        me.toggleFishing(now: 6)
        relay(at: 6)
        #expect(label(mirror) == nil)
    }

    @MainActor @Test func 낚시하던_동료가_새로_보이면_지난_헛챔질과_잡은_말풍선을_띄우지_않는다() {
        let peer = CharacterNode(id: "p", name: "p", isLocal: false)
        func label() -> String? { (peer["//bubble"].first?.children.first as? SKLabelNode)?.text }
        peer.update(dt: 0.1, now: 0, strip: strip)                          // 좌표를 받기 전에도 그린다
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: true, caught: 3, misses: 2,
                                 facing: 1, sent: nil, at: 0.1)
        peer.update(dt: 0.1, now: 0.1, strip: strip)
        #expect(label() == nil)
        // 그 뒤에 일어난 헛챔질은 띄운다
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: true, misses: 3,
                                 facing: 1, sent: nil, at: 0.2)
        peer.update(dt: 0.1, now: 0.2, strip: strip)
        #expect(label() == Characters.missText(id: "p", misses: 3))
    }

    @MainActor @Test func 낚시와_춤은_서로를_멈춘다() {
        let me = node()
        me.toggleDance(); me.toggleFishing(now: 0)
        #expect(me.isFishing && !me.isDancing)
        me.toggleDance()
        #expect(me.isDancing && !me.isFishing)
    }

    @MainActor @Test func 입질은_대기_뒤에_와서_잠깐_이어지고_놓치면_처음부터_다시_기다린다() {
        let me = node(); me.biteDelay = 1...1
        me.toggleFishing(now: 0)
        #expect(!me.strike(now: 0, fish: 1))                                // 던진다
        me.update(dt: 0.5, now: 0.5, strip: strip); #expect(!me.isBiting)
        me.update(dt: 0.6, now: 1.1, strip: strip); #expect(me.isBiting)
        me.update(dt: 1.5, now: 2.7, strip: strip); #expect(!me.isBiting)   // 입질 시간이 지나 놓쳤다
        me.update(dt: 0.5, now: 3.2, strip: strip); #expect(!me.isBiting)   // 다시 1초를 채워야 한다
        me.update(dt: 0.6, now: 3.8, strip: strip); #expect(me.isBiting)
    }

    @MainActor @Test func X_는_찌를_던지고_입질_중이면_잡고_아니면_헛챔질로_찌가_올라오며_놓아주면_들고만_있다() {
        let me = node(); me.biteDelay = 1...1
        me.toggleFishing(now: 0)
        #expect(me.isFishing && !me.isCast)                                  // 펴면 찌를 들고만 있다
        me.update(dt: 2, now: 2, strip: strip); #expect(!me.isBiting)
        #expect(!me.strike(now: 2, fish: 3))                                 // 던진다
        #expect(me.isCast && me.misses == 0)
        #expect(!me.strike(now: 2.3, fish: 3))                               // 찌가 날아가는 동안 누른 X 는 무시한다
        #expect(me.isCast && me.misses == 0)
        #expect(!me.strike(now: 2.6, fish: 3))                               // 헛챔질
        #expect(!me.isCast && me.misses == 1 && me.missedAt == 2.6)
        me.update(dt: 2, now: 4.6, strip: strip); #expect(!me.isBiting)      // 찌가 올라온 동안은 입질이 없다
        #expect(!me.strike(now: 4.6, fish: 3))                               // 다시 던진다
        me.update(dt: 1.1, now: 5.7, strip: strip); #expect(me.isBiting)      // 던진 때부터 1초
        #expect(me.strike(now: 5.7, fish: 3))
        #expect(me.caught == 3 && !me.isBiting && !me.isCast)
        #expect(!me.strike(now: 5.8, fish: 4))                               // 챔질하며 연타한 X 는 무시한다
        #expect(me.caught == 3)
        #expect(!me.strike(now: 6.6, fish: 4))                               // 놓아준다
        #expect(me.caught == nil && me.isFishing && !me.isCast && me.misses == 1)
        me.update(dt: 2, now: 8.6, strip: strip); #expect(!me.isBiting)      // 놓아주면 다시 들고만 있다
    }

    @MainActor @Test func 찌를_던졌는지_동료에게_보내고_옛_버전이_보낸_낚시는_던진_것으로_본다() {
        let me = node()
        me.toggleFishing(now: 0)
        #expect(Session.shared.snapshot(of: me).l == true)
        #expect(!me.strike(now: 0, fish: 1))
        #expect(Session.shared.snapshot(of: me).l == nil)
        let peer = CharacterNode(id: "p", name: "p", isLocal: false)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: true, cast: false,
                                 facing: 1, sent: nil, at: 0)
        #expect(peer.isFishing && !peer.isCast)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, fishing: true, facing: 1, sent: nil, at: 0.1)
        #expect(peer.isCast)
    }

    @Test func 똥을_던지는_힘은_누른_동안_최소와_최대를_오간다() {
        let me = CharacterNode(id: "me", name: "me", isLocal: true)
        me.startAim(now: 0)
        #expect(me.aimingSince == nil)
        for _ in 1...Weapon.poop.rawValue { me.cycleWeapon() }
        #expect(me.wielding == .poop)
        me.startAim(now: 0)
        let weak = me.aimVelocity(now: 0)!
        let charge = CharacterNode.throwCharge
        let strong = me.aimVelocity(now: charge)!
        let back = me.aimVelocity(now: charge * 2)!
        #expect(abs(hypot(back.dx, back.dy) - CharacterNode.throwSpeed.lowerBound) < 0.01)
        #expect(me.aimVelocity(now: charge * 1.5) == me.aimVelocity(now: charge * 0.5))
        #expect(abs(hypot(weak.dx, weak.dy) - CharacterNode.throwSpeed.lowerBound) < 0.01)
        #expect(abs(hypot(strong.dx, strong.dy) - CharacterNode.throwSpeed.upperBound) < 0.01)
        #expect(abs(abs(strong.dx) - strong.dy) < 0.01)
        #expect(me.releaseAim(now: charge) == strong)
        #expect(me.aimingSince == nil)
        #expect(me.attack?.weapon == .poop)
        #expect(me.releaseAim(now: charge + 1) == nil)
    }

    @Test func 던진_똥은_포물선으로_날아_같은_높이로_돌아온다() {
        let velocity = CGVector(dx: 300, dy: 550)
        let flight = Double(2 * velocity.dy / CharacterNode.gravity)
        let top = CharacterNode.thrownPoint(from: CGPoint(x: 10, y: 20), velocity: velocity, after: flight / 2)
        let end = CharacterNode.thrownPoint(from: CGPoint(x: 10, y: 20), velocity: velocity, after: flight)
        #expect(abs(top.y - (20 + velocity.dy * velocity.dy / (2 * CharacterNode.gravity))) < 0.01)
        #expect(abs(end.y - 20) < 0.01)
        #expect(abs(end.x - (10 + 300 * CGFloat(flight))) < 0.01)
    }

    @Test func 똥에_맞으면_날아온_쪽으로_밀려난다() {
        let me = CharacterNode(id: "me", name: "me", isLocal: true)
        me.takeHit(now: 0, by: .poop, toward: -1)
        #expect(me.hits == 1)
        #expect(!me.canBeStruck(now: 0.1))
    }

    @Test func 연못은_혼자여도_생기고_가까운_낚시꾼과_찌를_모두_덮는다() {
        #expect(World.crowds(of: [100], minimum: 1) == [100...100])
        // 물가에 선 것처럼 캐릭터 자리까지 덮는다
        #expect(World.pondRanges(fishers: [(x: 100, bobberX: 144)]) == [76...168])
        #expect(World.pondRanges(fishers: [(x: 100, bobberX: 144), (x: 200, bobberX: 156)]) == [76...224])
        #expect(World.pondRanges(fishers: [(x: 100, bobberX: 144), (x: 500, bobberX: 456)]) == [76...168, 432...524])
    }

    @Test func 물고기는_그린_종_안에서_뽑고_종마다_확률과_바늘_자리가_있다() {
        for _ in 0..<500 { #expect((1...Characters.fishes.count).contains(World.pickFish())) }
        #expect(World.fishWeights.count == Characters.fishes.count)
        #expect(Characters.hooks.count == Characters.fishes.count)
    }

    @Test func 잡은_말풍선은_종마다_다른_말을_한다() {
        #expect(Characters.catchLines.count == Characters.fishes.count)
        #expect(Set(Characters.catchLines).count == Characters.catchLines.count)
        #expect(Characters.caughtText(1) == Characters.catchLines[0])
        #expect(Characters.caughtText(999) == Characters.catchLines.last)              // 새 버전이 더한 물고기는 마지막 장으로 그린다
    }

    @Test func 낚시_에셋은_장수와_크기가_맞다() {
        #expect(Characters.bobber.count == 1)
        #expect(Characters.pond.count == 4)
        #expect(Characters.fishes.count == 26)
        #expect(Characters.rod.size().width > 0)
        #expect(Characters.pond[0].size() == Characters.danceFloor[0].size())
        #expect(Set(Characters.fishes.map { $0.size() }).count == 1)
    }

    @Test func 춤추는_사람끼리_가까우면_한_무리로_묶고_2명_이상일_때만_무대를_깐다() {
        #expect(World.crowds(of: [1000, 100, 220, 500]) == [100...220])
        #expect(World.crowds(of: [100, 221]).isEmpty)                 // 무리 간격보다 멀다
        #expect(World.crowds(of: [100, 200, 300, 900, 950]) == [100...300, 900...950])
        #expect(World.crowds(of: [100]).isEmpty)
    }

    @Test func 춤_동작은_시트에_있는_장만_쓰고_2pt_격자에서_움직인다() {
        #expect(CharacterNode.danceMoves.count % 8 == 0)
        for move in CharacterNode.danceMoves {
            #expect(move.frame < move.animation.frameCount)
            #expect(move.animation != .hurt)
            #expect(move.lift.truncatingRemainder(dividingBy: 2) == 0 && move.shift.truncatingRemainder(dividingBy: 2) == 0)
        }
    }

    @MainActor @Test func 오토바이에_탈_때와_내릴_때_뛰어오르고_뛰어내린다() {
        let node = node()
        node.toggleRide()
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(node.hop?.to == CharacterNode.seatHeight && node.hop?.progress == 0)
        node.update(dt: 1.0 / 60, now: CharacterNode.hopDuration / 2, strip: strip)
        #expect(node.hop?.progress == 0.5)
        node.update(dt: 1.0 / 60, now: CharacterNode.hopDuration, strip: strip)
        #expect(node.hop == nil)

        node.toggleRide()
        node.update(dt: 1.0 / 60, now: 2, strip: strip)
        #expect(node.hop?.from == CharacterNode.seatHeight && node.hop?.to == 0)
        #expect(node.y == 0)                                 // 겉모습만 뛴다
    }

    @MainActor @Test func 물건으로_바꾸면_오토바이에서_내린다() {
        let node = node()
        node.toggleRide()
        node.startWorking()
        #expect(node.isWorking && !node.isRiding)
        node.toggleRide()
        #expect(!node.isRiding)
    }

    @MainActor @Test func 동료가_보낸_오토바이가_없는_번호면_첫_색으로_그린다() {
        let peer = CharacterNode(id: "you", name: "you", isLocal: false)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, riding: 3,
                                 facing: 1, sent: 1, at: 1)
        #expect(peer.ride == 3)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false,
                                 riding: Characters.motorcycles.count, facing: 1, sent: 2, at: 2)
        #expect(peer.ride == 0)
        peer.applyRemoteSnapshot(x: 100, y: 0, bowing: false, dragging: false, facing: 1, sent: 3, at: 3)
        #expect(!peer.isRiding)
    }

    @MainActor @Test func 방향키를_누르는_동안_걷는다() {
        let node = node()
        node.hold(1, dash: false)
        for i in 0..<60 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }
        #expect(abs(node.x - (900 + CharacterNode.walkSpeed)) < 2)
        #expect(node.facing == 1)

        node.hold(0, dash: false)
        let stopped = node.x
        for i in 0..<60 { node.update(dt: 1.0 / 60, now: 1 + Double(i) / 60, strip: strip) }
        #expect(node.x == stopped)
    }

    @MainActor @Test func 대시가_걷기보다_빠르다() {
        #expect(CharacterNode.dashSpeed > CharacterNode.dashAnimationThreshold)
        #expect(CharacterNode.dashAnimationThreshold > CharacterNode.walkSpeed)
    }

    /// 화면을 꽂았다 빼면 자리를 다시 잡는데, 그때 누르고 있던 방향이 사라지면
    /// 키를 뗐다 다시 누르기 전까지 서 있는다
    @MainActor @Test func 자리를_옮겨도_누르던_방향을_지킨다() {
        let node = node()
        node.hold(1, dash: false)
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(node.x > 900)

        node.teleport(to: 500)
        node.update(dt: 1.0 / 60, now: 1.0 / 60, strip: strip)
        #expect(node.x > 500)
    }

    /// 들고 다니는 동안 지나간 높이로 충격을 계산하면, 바닥에 놓아도 아파한다
    @MainActor @Test func 높이_들었다_바닥에_놓으면_아프지_않다() {
        let node = node()
        node.beginDrag()
        node.y = 400                                  // 마우스로 높이 들어 올린다
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        node.y = 4                                    // 바닥 가까이 내린다
        node.update(dt: 1.0 / 60, now: 1.0 / 60, strip: strip)
        node.endDrag()

        var now = 2.0 / 60
        while node.y > 0, now < 2 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        #expect(node.hurtUntil == 0)
    }

    @MainActor @Test func 높은_곳에서_놓으면_아파한다() {
        let node = node()
        node.beginDrag()
        node.y = 400
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        node.endDrag()

        var now = 1.0 / 60
        while node.y > 0, now < 2 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        #expect(node.hurtUntil > 0)
    }

    /// 묘비가 될 때까지 떨어뜨리고 착지한 시각을 돌려준다
    @MainActor private func dropToDeath(_ node: CharacterNode) -> TimeInterval {
        node.beginDrag()
        node.y = CharacterNode.deathDropHeight + 10
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        node.endDrag()
        var now = 1.0 / 60
        while node.y > 0, now < 3 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        return now
    }

    @MainActor @Test func 아주_높은_곳에서_놓으면_묘비가_되어_움직이지_못한다() {
        let node = node()
        var now = dropToDeath(node)
        #expect(node.isDead)
        #expect(node.hurtUntil == 0)

        node.hold(1, dash: true)
        node.jump()
        node.beginDrag()
        #expect(!node.isDragging)
        let x = node.x
        for _ in 0..<60 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        #expect(node.x == x)
        #expect(node.y == 0)
    }

    @MainActor @Test func 아파한_뒤에_묘비가_땅에서_올라온다() {
        let node = node()
        let landed = dropToDeath(node)
        node.update(dt: 1.0 / 60, now: landed + 0.5, strip: strip)
        #expect(node.tombstoneRows == nil)               // 아직 아파하는 중이다

        let start = landed + CharacterNode.deathHurtDuration
        node.update(dt: 1.0 / 60, now: start + CharacterNode.tombstoneRiseDuration / 2, strip: strip)
        let half = node.tombstoneRows ?? 0
        #expect(half > 1 && half < 24)

        node.update(dt: 1.0 / 60, now: start + CharacterNode.tombstoneRiseDuration, strip: strip)
        #expect(node.tombstoneRows == 24)
    }

    @MainActor @Test func 묘비는_다른_캐릭터_뒤에_선다() {
        let dead = node()
        let landed = dropToDeath(dead)
        dead.update(dt: 1.0 / 60, now: landed + 2, strip: strip)
        dead.render(placement: strip.place(x: dead.x, y: dead.y)!)

        let other = CharacterNode(id: "other", name: "other", isLocal: false)
        other.x = -10                                  // 띠 왼쪽 밖에 걸친 원격 캐릭터
        other.render(placement: strip.place(x: other.x, y: 0)!)
        #expect(dead.zPosition < other.zPosition)
    }

    @MainActor @Test func 묘비가_다_올라온_뒤_위_키를_누르면_튀어_올라_살아난다() {
        let node = node()
        let landed = dropToDeath(node)
        let risen = landed + CharacterNode.deathHurtDuration + CharacterNode.tombstoneRiseDuration
        node.update(dt: 1.0 / 60, now: risen - 0.1, strip: strip)
        node.jump()
        #expect(node.isDead)                           // 묘비가 올라오는 중에는 살아나지 않는다

        var now = risen + 3600
        node.update(dt: 1.0 / 60, now: now, strip: strip)
        #expect(node.isDead)                           // 시간이 지나도 그대로다

        node.jump()
        #expect(!node.isDead)
        var highest: CGFloat = 0
        repeat {
            now += 1.0 / 60
            node.update(dt: 1.0 / 60, now: now, strip: strip)
            highest = max(highest, node.y)
        } while node.y > 0 && now < risen + 3600 + 3
        #expect(highest > CharacterNode.jumpApex)
        #expect(node.hurtUntil == 0)                   // 부활 점프 착지는 아프지 않다
    }

    @MainActor @Test func 집었다_놓아도_누르던_방향을_지킨다() {
        let node = node()
        node.hold(1, dash: false)
        node.beginDrag()
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(node.x == 900)              // 들려 있는 동안은 움직이지 않는다

        node.isDragging = false
        node.update(dt: 1.0 / 60, now: 1.0 / 60, strip: strip)
        #expect(node.x > 900)
    }

    /// 맞은 동안 중력까지 멈추면 공중에 뜬 채로 0.6초를 보내고 원래 궤적을 이어간다
    @MainActor @Test func 공중에서_맞으면_떨어진다() {
        let node = node()
        node.jump()
        for i in 0..<6 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }
        #expect(node.y > 0)

        let hitAt = 6.0 / 60
        node.takeHit(now: hitAt)
        var highest = node.y
        var now = hitAt
        while node.y > 0, now < hitAt + 2 {
            now += 1.0 / 60
            node.update(dt: 1.0 / 60, now: now, strip: strip)
            #expect(node.y <= highest)          // 맞은 뒤에 다시 올라가지 않는다
            highest = node.y
        }
        #expect(node.y == 0)
        #expect(now < hitAt + 0.6)              // 피격이 끝나기 전에 바닥에 닿는다
    }

    @MainActor @Test func 뛰면_올라갔다_바닥으로_돌아온다() {
        let node = node()
        node.jump()
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(node.y > 0)

        var now = 1.0 / 60
        while node.y > 0, now < 3 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        #expect(node.y == 0)
    }

    @MainActor @Test func 띠_밖으로는_나가지_않는다() {
        let node = node()
        node.hold(-1, dash: true)
        for i in 0..<1200 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }
        #expect(node.x == strip.clamp(0))
    }
}

struct ScreenChangeTests {

    /// 노트북(주)이 오른쪽, 보조 모니터가 왼쪽
    private let laptop = CGRect(x: 0, y: 0, width: 1800, height: 1000)
    private let external = CGRect(x: -2560, y: 0, width: 2560, height: 1440)

    @MainActor private func attach(_ frames: [CGRect]) {
        World.shared.attach(scenes: [],
                            strip: FloorStrip(visibleFrames: frames, main: frames.isEmpty ? nil : laptop))
    }

    /// 띠는 [보조 0~2560][노트북 2560~4360] 이다.
    /// 노트북 위 300 지점은 띠 좌표 2860 이고, 보조를 빼면 300 이 되어야 한다.
    @MainActor @Test func 보조_화면을_빼도_주_화면의_자리를_지킨다() {
        attach([external, laptop])
        World.shared.me.teleport(to: 2860)
        attach([laptop])
        #expect(World.shared.me.x == 300)
    }

    @MainActor @Test func 화면이_잠깐_0개로_보고돼도_자리를_지킨다() {
        attach([external, laptop])
        World.shared.me.teleport(to: 2860)
        attach([])                               // 전환 중 한 번 비어서 온다
        attach([laptop])
        #expect(World.shared.me.x == 300)
    }

    @MainActor @Test func 없던_화면이_같은_구성으로_돌아오면_그대로다() {
        attach([external, laptop])
        World.shared.me.teleport(to: 2860)
        attach([])
        attach([external, laptop])
        #expect(World.shared.me.x == 2860)
    }

    @MainActor @Test func 화면_없는_상태가_이어져도_유지된다() {
        attach([external, laptop])
        World.shared.me.teleport(to: 2860)
        for _ in 0..<5 { attach([]) }            // 잠자기처럼 한동안 없을 수 있다
        attach([external, laptop])
        #expect(World.shared.me.x == 2860)
    }

    @MainActor @Test func 자는_사이에_모니터를_꽂아도_자리를_지킨다() {
        attach([laptop])
        World.shared.me.teleport(to: 300)
        attach([])
        attach([external, laptop])               // 자는 사이에 모니터를 꽂았다
        #expect(World.shared.me.x == 2860)
    }

    @MainActor @Test func 뺐다_꽂으면_제자리로_돌아온다() {
        attach([external, laptop])
        World.shared.me.teleport(to: 2860)
        attach([laptop])
        #expect(World.shared.me.x == 300)
        attach([external, laptop])
        #expect(World.shared.me.x == 2860)
    }

    /// 띠는 [먼 모니터 0~2560][보조 2560~5120][노트북 5120~6920] 이다
    @MainActor @Test func 깨어나며_화면이_하나씩_돌아와도_있던_모니터로_돌아간다() {
        let far = CGRect(x: -5120, y: 0, width: 2560, height: 1440)
        attach([far, external, laptop])
        World.shared.me.teleport(to: 1000)
        attach([])
        attach([laptop])
        #expect(World.shared.me.x == 1000)       // 없는 동안은 주 화면의 같은 가로 위치에 있는다
        attach([external, laptop])
        attach([far, external, laptop])
        #expect(World.shared.me.x == 1000)
    }

    @MainActor @Test func 옮겨진_뒤에_움직였으면_움직인_자리를_지킨다() {
        attach([external, laptop])
        World.shared.me.teleport(to: 1000)       // 보조 모니터 위
        attach([laptop])
        World.shared.me.teleport(to: 500)        // 노트북에서 옮겼다
        attach([external, laptop])
        #expect(World.shared.me.x == 3060)       // 노트북 500 지점
    }
}

struct DoubleJumpTests {

    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: nil)

    /// 뜬 뒤 0.2초에 한 프레임마다 한 번씩, 최대 `jumps` 번까지 누른다
    @MainActor private func peak(pressing jumps: Int) -> CGFloat {
        let node = CharacterNode(id: "me", name: "me", isLocal: true)
        node.teleport(to: 900)
        node.jump()
        var used = 1
        var best: CGFloat = 0
        var now: TimeInterval = 0
        while now < 2 {
            node.update(dt: 1.0 / 60, now: now, strip: strip)
            best = max(best, node.y)
            if used < jumps, node.y > 0, now > 0.2 { node.jump(); used += 1 }
            now += 1.0 / 60
        }
        return best
    }

    @MainActor @Test func 공중에서_한_번_더_뛰면_더_높이_간다() {
        #expect(peak(pressing: 2) > peak(pressing: 1))
    }

    @MainActor @Test func 세_번째는_듣지_않는다() {
        #expect(peak(pressing: 3) == peak(pressing: 2))
    }

    @MainActor @Test func 착지하면_다시_두_번_쓸_수_있다() {
        let node = CharacterNode(id: "me", name: "me", isLocal: true)
        node.teleport(to: 900)
        node.jump(); node.jump()
        var now: TimeInterval = 0
        while now < 3 {                          // 떨어질 때까지 둔다
            node.update(dt: 1.0 / 60, now: now, strip: strip)
            now += 1.0 / 60
        }
        #expect(node.y == 0)
        node.jump()
        node.update(dt: 1.0 / 60, now: now, strip: strip)
        #expect(node.y > 0)
    }
}

struct BowTests {

    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: nil)

    @MainActor private func node() -> CharacterNode {
        let node = CharacterNode(id: "me", name: "me", isLocal: true)
        node.teleport(to: 900)
        return node
    }

    @MainActor @Test func 웅크리면_걷기보다_느리게_간다() {
        func travel(bowing: Bool) -> CGFloat {
            let node = node()
            node.isBowing = bowing
            node.hold(1, dash: false)
            for i in 0..<60 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }
            return node.x - 900
        }
        #expect(abs(travel(bowing: true) - CharacterNode.crawlSpeed) < 2)
        #expect(travel(bowing: true) < travel(bowing: false))
    }

    @MainActor @Test func 방향키를_놓으면_웅크린_채_멈춘다() {
        let node = node()
        node.isBowing = true
        for i in 0..<60 { node.update(dt: 1.0 / 60, now: Double(i) / 60, strip: strip) }
        #expect(node.x == 900)
    }

    @MainActor @Test func 공중에서는_인사가_걸리지_않는다() {
        let node = node()
        node.jump()
        node.isBowing = true
        node.update(dt: 1.0 / 60, now: 0, strip: strip)
        #expect(node.y > 0)                       // 인사해도 물리는 그대로 돈다
    }

    @Test func 인사는_인사할_때만_실린다() throws {
        let quiet = try JSONEncoder().encode(PosMsg(x: 1, y: nil))
        let bowing = try JSONEncoder().encode(PosMsg(x: 1, y: nil, b: true))
        #expect(!String(decoding: quiet, as: UTF8.self).contains("b"))
        #expect(try JSONDecoder().decode(PosMsg.self, from: bowing).b == true)
        // 옛 메시지에는 값이 없다. 서 있는 것으로 본다
        let old = #"{"t":"pos","x":1}"#
        #expect(try JSONDecoder().decode(PosMsg.self, from: Data(old.utf8)).b == nil)
    }
}

@Suite("들고 다니기")
struct RemoteDragTests {
    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: CGRect(x: 0, y: 0, width: 1800, height: 1000))

    /// 상대가 캐릭터를 높이 들었다 바닥에 내려놓는 동안 받은 좌표를 그대로 재생해도,
    /// 원격 좌표 자체로는 피격을 판정하지 않는다.
    @MainActor @Test func 상대가_들고_내려놓으면_아프지_않다() {
        let node = CharacterNode(id: "peer", name: "peer", isLocal: false)
        var now: TimeInterval = 0
        func feed(_ y: CGFloat) {
            node.setRemoteTarget(x: 900, y: y, at: now)
            for _ in 0..<6 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        }
        node.isDragging = true
        for y in stride(from: CGFloat(0), through: 400, by: 40) { feed(y) }
        for y in stride(from: CGFloat(400), through: 0, by: -40) { feed(y) }
        node.endDrag()
        for _ in 0..<40 { feed(0) }
        #expect(node.hurtUntil == 0)
    }

    @MainActor @Test func 상대의_낙하는_보간_좌표로_판정하지_않는다() {
        let node = CharacterNode(id: "peer", name: "peer", isLocal: false)
        var now: TimeInterval = 0
        func feed(_ y: CGFloat) {
            node.setRemoteTarget(x: 900, y: y, at: now)
            for _ in 0..<6 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        }
        node.isDragging = true
        feed(300)
        node.endDrag()
        for y in stride(from: CGFloat(300), through: 0, by: -100) { feed(y) }
        for _ in 0..<10 { feed(0) }
        #expect(node.hurtUntil == 0)
    }

    @MainActor @Test func 받은_피격은_원격_캐릭터에_적용한다() {
        let id = "hit-test-\(UUID().uuidString)"
        let world = World.shared
        world.addPeer(id: id, name: "peer", look: .neutral)
        defer { world.removePeer(id: id) }

        let before = world.peers[id]?.hurtUntil ?? 0
        world.peerWasHit(id: id)
        #expect((world.peers[id]?.hurtUntil ?? 0) > before)
    }

}

@Suite("서 있을 때")
struct StillTests {
    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: nil)

    private func pos(_ x: Double, b: Bool? = nil) -> PosMsg {
        PosMsg(x: x, y: nil, b: b)
    }

    @Test func 바뀐_것이_없으면_보내지_않는다() {
        #expect(!shouldSend(pos(100), last: pos(100)))
    }

    @Test func 처음에는_보낸다() {
        #expect(shouldSend(pos(100), last: nil))
    }

    @Test func 한_칸이라도_움직이면_보낸다() {
        #expect(shouldSend(pos(100.5), last: pos(100)))
    }

    /// 자세만 바뀌어도 알려야 상대 화면에서 같이 웅크린다
    @Test func 자리가_같아도_자세가_바뀌면_보낸다() {
        #expect(shouldSend(pos(100, b: true), last: pos(100)))
    }

    @Test func 생존_주기가_제한시간보다_넉넉하다() {
        #expect(keepaliveInterval * 3 < World.peerTimeout)
    }

    /// 서 있던 몇 초가 도착 간격으로 들어가면 움직이기 시작할 때 반 초 늦게 보인다
    @MainActor @Test func 서_있던_구간은_보간_지연을_늘리지_않는다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0
        var walked: CGFloat = 100

        func step(moving: Bool, gap: TimeInterval, seconds: TimeInterval) {
            let end = now + seconds
            var next = now
            while now < end {
                if now >= next {
                    if moving { walked += 7 }
                    node.setRemoteTarget(x: walked, y: 0, at: now)
                    next += gap
                }
                node.update(dt: 1.0 / 30, now: now, strip: strip)
                now += 1.0 / 30
            }
        }

        step(moving: true, gap: 0.1, seconds: 6)          // 걸어온다
        let walking = node.renderDelay
        #expect(abs(walking - CharacterNode.delayRange.lowerBound) < 0.01)

        step(moving: false, gap: keepaliveInterval, seconds: 12)   // 서 있는다
        step(moving: true, gap: 0.1, seconds: 3)          // 다시 걷는다
        #expect(abs(node.renderDelay - CharacterNode.delayRange.lowerBound) < 0.01)
    }

    /// 흔들림은 걷는 동안의 도착으로만 잰다. 건수로 기억하면 띄엄띄엄 걷는 사람은
    /// 한참 전 흔들림이 창에 남아, 망이 멀쩡해진 뒤에도 계속 늦게 보인다
    @MainActor @Test func 옛_흔들림은_시간이_지나면_잊는다() {
        let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 4000, height: 1000)],
                               main: nil)
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0
        var walked: CGFloat = 100

        func step(moving: Bool, gap: TimeInterval, seconds: TimeInterval) {
            let end = now + seconds
            var next = now
            while now < end {
                if now >= next {
                    if moving { walked += 7 }
                    node.setRemoteTarget(x: walked, y: 0, at: now)
                    next += gap
                }
                node.update(dt: 1.0 / 30, now: now, strip: strip)
                now += 1.0 / 30
            }
        }

        step(moving: true, gap: 0.3, seconds: 3)                  // 걷는 중 망이 흔들린다
        #expect(node.renderDelay > 0.3)
        step(moving: false, gap: keepaliveInterval, seconds: 60)  // 1분 서 있는다
        step(moving: true, gap: 0.1, seconds: 2)                  // 다시 두 걸음 걷는다
        // 건수로 기억하던 때는 여기서 0.367 이 그대로 남았다
        #expect(node.renderDelay <= CharacterNode.delayRange.lowerBound + positionInterval)
    }

    @MainActor @Test func 같은_자리를_받아도_살아_있는_것으로_센다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        node.setRemoteTarget(x: 100, y: 0, at: 0)
        node.setRemoteTarget(x: 100, y: 0, at: 5)
        #expect(node.lastSeen == 5)
    }
}

@Suite("얼굴 방향")
struct FacingTests {
    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: CGRect(x: 0, y: 0, width: 1800, height: 1000))

    /// 내 캐릭터를 오른쪽으로 끌었다 놓는 동안, 상대가 받는 것을 그대로 재생한다.
    /// 방향을 같이 보내지 않으면 상대 쪽만 놓은 뒤에 혼자 돌아선다
    @MainActor @Test func 끌었다_놓아도_양쪽_방향이_같다() {
        let mine = CharacterNode(id: "me", name: "me", isLocal: true)
        let theirs = CharacterNode(id: "me", name: "me", isLocal: false)
        var now: TimeInterval = 0
        var sent: TimeInterval = -1

        func relay() {
            guard now - sent >= positionInterval else { return }
            sent = now
            if mine.isDragging { theirs.isDragging = true }
            else if theirs.isDragging { theirs.endDrag() }
            theirs.faceAsTold(mine.facing)
            theirs.setRemoteTarget(x: mine.x, y: mine.y, at: now)
        }

        mine.teleport(to: 100)
        mine.beginDrag()
        for step in 0...40 {
            mine.x = 100 + CGFloat(step) * 10        // 오른쪽으로 400pt 끈다
            mine.update(dt: 1.0 / 60, now: now, strip: strip)
            relay()
            theirs.update(dt: 1.0 / 60, now: now, strip: strip)
            now += 1.0 / 60
        }
        #expect(mine.facing == theirs.facing)

        mine.endDrag()
        var everMatched = true
        for _ in 0..<120 {                           // 놓은 뒤 2초
            mine.update(dt: 1.0 / 60, now: now, strip: strip)
            relay()
            theirs.update(dt: 1.0 / 60, now: now, strip: strip)
            // 한 프레임이라도 갈리면 깜박인다. 0.1초 뒤 바로잡혀도 보인다
            if mine.facing != theirs.facing { everMatched = false }
            now += 1.0 / 60
        }
        #expect(everMatched)
    }

    /// 띠 끝에서는 눌러도 움직이지 않는다. 움직임으로 읽으면 상대는 돌아선 것을 모른다
    @MainActor @Test func 벽에_붙어_돌아서도_상대가_안다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        node.faceAsTold(1)
        for i in 0..<30 { node.setRemoteTarget(x: 100, y: 0, at: Double(i) / 10) }
        #expect(node.facing == 1)
    }

    /// 옛 버전은 방향을 싣지 않는다. 그때는 예전처럼 움직임으로 읽는다
    @MainActor @Test func 방향을_안_보내는_상대는_움직임으로_읽는다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        #expect(node.facing == -1)
        var now: TimeInterval = 0
        var walked: CGFloat = 100
        for _ in 0..<40 {
            walked += 7
            node.setRemoteTarget(x: walked, y: 0, at: now)
            for _ in 0..<6 { node.update(dt: 1.0 / 60, now: now, strip: strip); now += 1.0 / 60 }
        }
        #expect(node.facing == 1)
    }
}

@Suite("앱 자원")
struct AppResourceTests {
    /// 정보 창이 이 이름으로 읽는다. 시스템이 주는 아이콘은 캐시가 낡으면 옛것이 나온다
    @MainActor @Test func 아이콘을_에셋_이름으로_읽을_수_있다() {
        #expect(NSImage(named: "AppIcon") != nil)
        #expect(NSImage(named: "MenuBarIcon") != nil)
    }
}

@Suite("낙하 피격")
struct FallDamageTests {
    /// 기준이 최고점 바로 위에 있으면, 점프 높이를 조금만 올려도
    /// 2단 점프 착지가 아파진다. 그 관계를 여기서 고정한다
    @Test func 뛰어서_닿는_높이보다_확실히_높다() {
        #expect(CharacterNode.hurtDropHeight > CharacterNode.maxJumpHeight * 1.3)
    }

    @Test func 최고점은_대시_점프에_2단을_더한_것이다() {
        #expect(CharacterNode.maxJumpHeight
                == CharacterNode.dashJumpApex + CharacterNode.airJumpApex)
        #expect(CharacterNode.dashJumpApex > CharacterNode.walkJumpApex)
        #expect(CharacterNode.walkJumpApex > CharacterNode.jumpApex)
    }

    /// 가장 높이 뛰는 방법으로 뛰어도 착지가 아프지 않아야 한다
    @MainActor @Test func 가장_높이_뛰어도_아프지_않다() {
        let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                               main: nil)
        let node = CharacterNode(id: "me", name: "me", isLocal: true)
        node.teleport(to: 900)
        node.hold(1, dash: true)                       // 대시 점프가 제일 높다
        node.jump()
        var now: TimeInterval = 0
        var used = 1
        var best: CGFloat = 0
        var previous: CGFloat = 0
        while now < 3 {
            node.update(dt: 1.0 / 60, now: now, strip: strip)
            best = max(best, node.y)
            // 더 오르지 않으면 정점이다. 거기서 한 번 더 차야 제일 높이 간다
            if used < 2, node.y > 0, node.y <= previous { node.jump(); used = 2 }
            previous = node.y
            now += 1.0 / 60
        }
        #expect(node.y == 0)
        #expect(best > CharacterNode.maxJumpHeight - 1)   // 실제로 최고점까지 갔다
        #expect(node.hurtUntil == 0)
    }
}

@Suite("다시 걷기")
struct ResumeTests {
    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: nil)

    /// 상대가 쉬었다 다시 걸을 때 프레임당 이동량. 30fps 에 70pt/s 면 2.33pt 가 고르다
    @MainActor private func deltas(pause: TimeInterval) -> [CGFloat] {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0
        var x: CGFloat = 500
        var next = now

        while now < 1 {                                   // 걸어온다
            if now >= next { next += positionInterval; x += 7
                             node.setRemoteTarget(x: x, y: 0, at: now) }
            node.update(dt: 1.0 / 30, now: now, strip: strip)
            now += 1.0 / 30
        }
        let resumeAt = now + pause                        // 멈춰 선다
        var keepalive = now
        var repeats = Session.settleRepeats               // 멈춘 자리를 몇 번 더 보낸다
        while now < resumeAt {
            if repeats > 0, now >= next {
                repeats -= 1
                next += positionInterval
                node.setRemoteTarget(x: x, y: 0, at: now)
            }
            if now - keepalive >= keepaliveInterval {
                keepalive = now
                node.setRemoteTarget(x: x, y: 0, at: now)
            }
            node.update(dt: 1.0 / 30, now: now, strip: strip)
            now += 1.0 / 30
        }
        var out: [CGFloat] = []                           // 다시 걷는다
        var previous = node.x
        next = now
        let end = now + 1
        while now < end {
            if now >= next { next += positionInterval; x += 7
                             node.setRemoteTarget(x: x, y: 0, at: now) }
            node.update(dt: 1.0 / 30, now: now, strip: strip)
            out.append(node.x - previous)
            previous = node.x
            now += 1.0 / 30
        }
        return out
    }

    /// 쉰 시간을 한 구간으로 이으면 재생 시각이 그 안에 갇혀,
    /// 한 번 크게 튀었다가 여섯 프레임쯤 멈춘 것처럼 보인다
    @MainActor @Test func 쉬었다_걸어도_고르게_움직인다() {
        for pause in [0.5, 2.0, 5.0] {
            let d = deltas(pause: pause)
            #expect((d.max() ?? 0) < 3)                          // 고른 걸음은 2.33pt
            #expect(d.prefix(20).filter { abs($0) < 0.3 }.count < 5)
        }
    }

    /// 생존 신호가 한 번도 안 나가는 짧은 쉼에서도 같아야 한다
    @MainActor @Test func 생존_신호보다_짧게_쉬어도_같다() {
        let d = deltas(pause: keepaliveInterval / 2)
        #expect((d.max() ?? 0) < 3)
    }

    /// 멈춘 뒤 같은 자리를 다시 받으면 멈춘 자리에 선다. 직전 속도로 지나쳐 가지 않는다
    @MainActor @Test func 멈추면_지나치지_않는다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0, next: TimeInterval = 0, x: CGFloat = 500
        var repeats = Session.settleRepeats, farthest: CGFloat = 0
        while now < 3 {
            if now >= next {
                next += positionInterval
                if now < 1 { x += 7; node.setRemoteTarget(x: x, y: 0, sent: now, at: now) }
                else if repeats > 0 { repeats -= 1; node.setRemoteTarget(x: x, y: 0, sent: now, at: now) }
            }
            node.update(dt: 1.0 / 30, now: now, strip: strip)
            farthest = max(farthest, node.x)
            now += 1.0 / 30
        }
        #expect(farthest <= x + 0.5)
        #expect(abs(node.x - x) < 0.5)
    }

    /// 걷는 중에 좌표 몇 건을 잃어도 남은 거리를 한 번에 건너뛰지 않는다
    @MainActor @Test func 걷다가_좌표를_잃어도_튀지_않는다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0, next: TimeInterval = 0, x: CGFloat = 500, tick = 0
        var previous = node.x, worst: CGFloat = 0
        while now < 3 {
            if now >= next {
                next += positionInterval; x += 7; tick += 1
                // 1.5초 무렵 다섯 건이 사라진다
                if !(15..<20).contains(tick) { node.setRemoteTarget(x: x, y: 0, sent: next, at: now) }
            }
            node.update(dt: 1.0 / 30, now: now, strip: strip)
            if now > 0.5 { worst = max(worst, node.x - previous) }
            previous = node.x
            now += 1.0 / 30
        }
        #expect(worst < 3)
    }
}

@Suite("보낸 시각")
struct SendTimeTests {
    private let strip = FloorStrip(visibleFrames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)],
                                   main: nil)

    /// 상대가 고르게 걸어오는데 망이 흔들린다. 도착 시각으로 표본을 놓으면
    /// 흔들림이 재생에 그대로 실려 걸음이 들쭉날쭉해진다
    @MainActor private func walk(jitter: TimeInterval, useSendTime: Bool) -> [CGFloat] {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        var now: TimeInterval = 0
        var x: CGFloat = 500
        var sendAt: TimeInterval = 0
        var seed: UInt64 = 987654321
        func rnd() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 33) / Double(UInt32.max)
        }
        // 상대 시계는 우리와 원점이 다르다
        let theirClock: TimeInterval = 9_999
        var inflight: [(arrive: TimeInterval, sent: TimeInterval, x: CGFloat)] = []
        var out: [CGFloat] = []
        var previous: CGFloat = 0

        while now < 5 {
            if now >= sendAt {
                sendAt += positionInterval
                x += 7
                inflight.append((now + jitter * rnd(), now + theirClock, x))
            }
            for item in inflight where item.arrive <= now {
                node.setRemoteTarget(x: item.x, y: 0,
                                     sent: useSendTime ? item.sent : nil, at: now)
            }
            inflight.removeAll { $0.arrive <= now }
            node.update(dt: 1.0 / 30, now: now, strip: strip)
            if now > 1 { out.append(node.x - previous) }   // 초반 적응 구간은 뺀다
            previous = node.x
            now += 1.0 / 30
        }
        return out
    }

    private func spread(_ d: [CGFloat]) -> CGFloat {
        let mean = d.reduce(0, +) / CGFloat(max(1, d.count))
        return (d.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / CGFloat(max(1, d.count))).squareRoot()
    }

    /// 30fps 에 70pt/s 면 프레임당 2.33pt 가 고르다
    @MainActor @Test func 망이_흔들려도_고르게_걷는다() {
        let d = walk(jitter: 0.15, useSendTime: true)
        #expect(spread(d) < 0.3)
        #expect((d.max() ?? 0) < 3)
    }

    /// 옛 버전은 보낸 시각을 싣지 않는다. 그때는 예전처럼 도착 시각으로 놓는다
    @MainActor @Test func 시각을_안_보내는_상대도_걷는다() {
        let d = walk(jitter: 0.15, useSendTime: false)
        #expect(d.reduce(0, +) > 200)          // 어쨌든 걸어오기는 한다
    }

    @MainActor @Test func 순서가_뒤바뀐_옛_좌표는_버린다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        node.setRemoteTarget(x: 100, y: 0, sent: 50.0, at: 0)
        node.setRemoteTarget(x: 200, y: 0, sent: 50.2, at: 0.2)
        let seen = node.lastSeen
        node.setRemoteTarget(x: 150, y: 0, sent: 50.1, at: 0.3)   // 늦게 온 옛것
        #expect(node.lastSeen == seen)                            // 아예 없던 일로 친다
    }

    @MainActor @Test func 옛_좌표에_실린_자세도_함께_버린다() {
        let node = CharacterNode(id: "p", name: "p", isLocal: false)
        node.applyRemoteSnapshot(x: 200, y: 0, bowing: false, dragging: false,
                                 facing: 1, sent: 50.2, at: 0.2)
        node.applyRemoteSnapshot(x: 150, y: 0, bowing: true, dragging: true,
                                 facing: -1, sent: 50.1, at: 0.3)

        #expect(!node.isBowing)
        #expect(!node.isDragging)
        #expect(node.facing == 1)
        #expect(node.lastSeen == 0.2)
    }

    @Test func 보낸_시각은_견주지_않는다() {
        let a = PosMsg(x: 100, y: nil, m: 1000)
        let b = PosMsg(x: 100, y: nil, m: 2000)
        // 시각만 다른 것은 안 보낸다. 견주면 서 있어도 초당 열 번 나간다
        #expect(!shouldSend(a, last: b))
        #expect(shouldSend(PosMsg(x: 101, y: nil, m: 2000), last: b))
    }
}

struct OverlayWindowTests {

    /// 창이 사라지면 그릴 것도 World.tick 도 같이 멈춘다
    @MainActor @Test func 화면이_0개로_보고돼도_창을_지우지_않는다() {
        let overlay = OverlayController.shared
        overlay.rebuild(frames: [CGRect(x: 0, y: 0, width: 1800, height: 1000)])
        #expect(overlay.windows.count == 1)
        overlay.rebuild(frames: [])
        #expect(overlay.windows.count == 1)
        #expect(overlay.scenes.count == 1)
    }

    @MainActor @Test func 화면_구성이_같으면_창을_다시_만들지_않는다() {
        let overlay = OverlayController.shared
        let frames = [CGRect(x: 0, y: 0, width: 1600, height: 900)]
        overlay.rebuild(frames: frames)
        let first = overlay.windows.first
        overlay.rebuild(frames: frames)
        #expect(overlay.windows.first === first)
    }

    @MainActor @Test func 화면_구성이_바뀌어도_만든_창을_재사용한다() {
        let overlay = OverlayController.shared
        let two = [CGRect(x: 0, y: 0, width: 1500, height: 900), CGRect(x: 1500, y: 0, width: 1200, height: 800)]
        overlay.rebuild(frames: two)
        let before = overlay.windows
        overlay.rebuild(frames: [CGRect(x: 0, y: 0, width: 1400, height: 900)])
        #expect(overlay.windows.count == 1)
        #expect(overlay.windows[0] === before[0])
        overlay.rebuild(frames: two)
        #expect(overlay.windows.elementsEqual(before, by: ===))
        #expect(overlay.scenes.count == 2)
    }
}

struct ChatFrameTests {

    @Test func 저장된_문자열에서_창_frame_만_읽는다() {
        #expect(savedChatFrame("1512 1771 300 400 -407 1169 2560 1410 ") == CGRect(x: 1512, y: 1771, width: 300, height: 400))
        #expect(savedChatFrame(nil) == nil)
        #expect(savedChatFrame("1 2 3") == nil)
    }

    /// 주 화면 1800×1100 오른쪽에 모니터가 위쪽을 맞춰 붙어 있다. 창 목록은 y 가 아래로 커진다
    @Test func 창_목록_좌표로_창이_있는_화면을_찾는다() {
        let frames = [CGRect(x: 0, y: 0, width: 1800, height: 1100), CGRect(x: 1800, y: -300, width: 2560, height: 1400)]
        #expect(screen(containingWindowBounds: CGRect(x: 100, y: 100, width: 800, height: 600), in: frames) == 0)
        #expect(screen(containingWindowBounds: CGRect(x: 2000, y: 900, width: 800, height: 600), in: frames) == 1)
        #expect(screen(containingWindowBounds: CGRect(x: 9000, y: 0, width: 10, height: 10), in: frames) == nil)
    }

    @Test func 다른_화면으로_옮길_때_화면_안_자리를_지킨다() {
        let laptop = CGRect(x: 0, y: 0, width: 1800, height: 1100)
        let monitor = CGRect(x: 1800, y: 0, width: 2560, height: 1400)
        // 노트북 오른쪽 아래에 있던 창은 모니터에서도 같은 거리에 놓인다
        #expect(chatOrigin(CGRect(x: 1400, y: 50, width: 300, height: 400), from: laptop, to: monitor) == CGPoint(x: 3200, y: 50))
        // 좁은 화면으로 옮기면 넘치지 않게 안으로 당긴다
        #expect(chatOrigin(CGRect(x: 3900, y: 1000, width: 300, height: 400), from: monitor, to: laptop) == CGPoint(x: 1500, y: 700))
    }
}

/// 다른 테스트가 같은 기록을 쓰므로 이름으로 가려 확인한다
struct ChatLogTests {

    @MainActor @Test func 잠깐_끊겼다_돌아오면_나갔다는_줄이_사라진다() {
        let log = ChatLog.shared
        log.clear()
        log.gone("누구씨")
        #expect(log.entries.contains { $0.text.contains("누구씨") })
        log.joined("누구씨")
        #expect(!log.entries.contains { $0.text.contains("누구씨") })
    }

    @MainActor @Test func 기록은_상한을_넘지_않고_최신이_앞이다() {
        let log = ChatLog.shared
        log.clear()
        for index in 0..<(Limits.maxChatLog + 50) {
            log.add(name: "나", text: "말 \(index)", isMe: true)
        }
        #expect(log.entries.count == Limits.maxChatLog)
        #expect(log.entries.first?.text == "말 \(Limits.maxChatLog + 49)")
    }
}

struct SceneRebuildTests {

    /// 화면이 붙거나 빠지면 씬이 새로 만들어진다. 노드를 다시 붙이는 곳은 tick 뿐이라,
    /// tick 이 멈추면 화면이 통째로 빈다
    @MainActor @Test func 씬이_새로_만들어지면_캐릭터가_다시_붙는다() {
        let world = World.shared
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let strip = FloorStrip(visibleFrames: [frame], main: frame)
        // 테스트를 띄운 앱도 World.tick 을 부른다. 그 시각보다 뒤에서 시작해야 무시되지 않는다
        let now = max(ProcessInfo.processInfo.systemUptime, world.lastTick) + 1

        let before = SKScene(size: frame.size)
        world.attach(scenes: [before], strip: strip)
        world.tick(now: now + 1)
        #expect(world.me.parent === before)

        let after = SKScene(size: frame.size)
        world.attach(scenes: [after], strip: strip)
        world.tick(now: now + 2)
        #expect(world.me.parent === after)
    }
}

struct PeerSweepTests {

    /// 화면이 꺼져 tick 이 멈춘 동안에도 끊긴 사람은 퇴장 처리되고 참가자 수가 바뀐다
    @MainActor @Test func tick_없이도_끊긴_피어를_제거한다() {
        let world = World.shared
        let now = ProcessInfo.processInfo.systemUptime
        world.addPeer(id: "sweep-test", name: "끊긴씨", look: Look(design: 0))
        #expect(Presence.shared.count == 1 + world.peers.count)
        world.peers["sweep-test"]?.lastSeen = now - World.peerTimeout - 1
        // 앞선 판정과 간격이 벌어져 있으면 내가 멈춘 것으로 보고 건너뛴다
        world.sweepPeers(now: now)
        world.sweepPeers(now: now + 0.25)
        #expect(world.peers["sweep-test"] == nil)
        #expect(Presence.shared.count == 1 + world.peers.count)
    }

    /// 멈췄던 쪽이 돌아오자마자 그동안 못 받은 좌표를 끊김으로 판정하면 살아 있는 사람을 모두 끊는다
    @MainActor @Test func 내가_멈췄다_돌아오면_끊김으로_판정하지_않는다() {
        let world = World.shared
        let now = ProcessInfo.processInfo.systemUptime
        world.addPeer(id: "stall-test", name: "기다린씨", look: Look(design: 0))
        world.sweepPeers(now: now)
        world.sweepPeers(now: now + 30)
        #expect(world.peers["stall-test"] != nil)
        world.removePeer(id: "stall-test")
    }
}

import Testing
import Foundation
@testable import EveryDoMath

/// 평점 요청 조건을 고정한다.
///
/// `GameGrade` 의 `Comparable` 은 `minScore` 기준이라 S > A > B > C > D 다.
/// 처음 구현에서 "A 이상"을 `<= .A` 로 써서 B·C·D 에서 묻게 돼 있었다.
/// 부등호 방향은 읽어서는 틀린 줄 모른다 — 그래서 테스트로 건다.
struct ReviewRequestPolicyTests {

    /// 각 테스트가 서로의 "이미 물었다" 기록을 보지 않도록 격리한다.
    private func freshDefaults() -> UserDefaults {
        let suite = "review-policy-test-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        d.removePersistentDomain(forName: suite)
        return d
    }

    private func shouldAsk(_ grade: GameGrade, games: Int = 5, best: Bool = false,
                           defaults: UserDefaults? = nil) -> Bool {
        ReviewRequestPolicy.shouldAsk(
            gameGrade: grade, totalGamesPlayed: games, isNewBestScore: best,
            defaults: defaults ?? freshDefaults(), currentVersion: "1.0.3")
    }

    @Test("A 이상에서만 묻는다 — 잘 못한 직후에 물으면 그 기분이 별점이 된다")
    func asksOnlyOnGoodGrades() {
        #expect(shouldAsk(.S) == true)
        #expect(shouldAsk(.A) == true)
        #expect(shouldAsk(.B) == false)
        #expect(shouldAsk(.C) == false)
        #expect(shouldAsk(.D) == false)
    }

    @Test("등급이 낮아도 최고 기록을 깼으면 묻는다")
    func asksOnNewBestScore() {
        #expect(shouldAsk(.D, best: true) == true)
        #expect(shouldAsk(.C, best: true) == true)
    }

    @Test("세 판 미만이면 묻지 않는다 — 한 판 해보고는 할 말이 없다")
    func requiresMinimumPlays() {
        #expect(shouldAsk(.S, games: 0) == false)
        #expect(shouldAsk(.S, games: 2) == false)
        #expect(shouldAsk(.S, games: 3) == true)
        // 최고 기록이어도 판 수 조건이 우선한다
        #expect(shouldAsk(.D, games: 1, best: true) == false)
    }

    @Test("한 버전에서 한 번만 묻는다")
    func asksOncePerVersion() {
        let d = freshDefaults()
        #expect(shouldAsk(.S, defaults: d) == true)
        ReviewRequestPolicy.markAsked(defaults: d, currentVersion: "1.0.3")
        #expect(shouldAsk(.S, defaults: d) == false, "같은 버전에서 두 번 물었다")
    }

    @Test("버전이 올라가면 다시 묻는다")
    func asksAgainOnNewVersion() {
        let d = freshDefaults()
        ReviewRequestPolicy.markAsked(defaults: d, currentVersion: "1.0.3")
        let askOnNext = ReviewRequestPolicy.shouldAsk(
            gameGrade: .S, totalGamesPlayed: 5, isNewBestScore: false,
            defaults: d, currentVersion: "1.0.4")
        #expect(askOnNext == true)
    }

    /// 버전을 못 읽으면 묻지 않는다. 읽지 못한 채로 물으면 기록을 남길 수
    /// 없어 매 판 묻게 된다.
    @Test("버전을 알 수 없으면 묻지 않는다")
    func skipsWhenVersionUnknown() {
        let asked = ReviewRequestPolicy.shouldAsk(
            gameGrade: .S, totalGamesPlayed: 5, isNewBestScore: true,
            defaults: freshDefaults(), currentVersion: nil)
        #expect(asked == false)
    }
}

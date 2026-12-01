import Foundation

/// 평점 요청을 언제 띄울지 정한다.
///
/// 출시 후 9주 동안 평점이 0건이었던 이유는 사용자가 적어서가 아니라
/// **앱이 한 번도 묻지 않았기 때문**이다. StoreKit 호출이 코드에 없었다.
///
/// 다만 아무 때나 묻으면 낮은 평점을 모은다. Apple 이 표시 여부를 최종
/// 결정하고 연 3회로 제한하므로, 우리가 고를 수 있는 기회는 많지 않다.
/// 그 기회를 **잘한 판 직후**에 쓴다.
///
/// 2일차 복귀가 0 인 상황에서는 "7일 연속" 같은 시점이 오지 않는다.
/// 그래서 조건을 첫 세션 안에서 충족될 수 있게 잡는다.
struct ReviewRequestPolicy {

    /// 요청을 띄운 앱 버전. 한 버전에서 한 번만 묻는다.
    private static let askedVersionKey = "review_asked_version"

    /// 이 판 직후에 평점을 물어도 되는가.
    ///
    /// - Parameters:
    ///   - gameGrade: 이번 판 등급. A 이상일 때만 묻는다 — 잘 못한 직후에
    ///     물으면 그 기분이 그대로 별점이 된다.
    ///   - totalGamesPlayed: 누적 판 수. 한 판만 해보고는 할 말이 없다.
    ///   - isNewBestScore: 최고 기록을 갱신했는가. 등급이 낮아도 자기 기록을
    ///     깬 순간은 기분이 좋다.
    static func shouldAsk(gameGrade: GameGrade,
                          totalGamesPlayed: Int,
                          isNewBestScore: Bool,
                          defaults: UserDefaults = .standard,
                          currentVersion: String? = Bundle.main
                              .infoDictionary?["CFBundleShortVersionString"] as? String) -> Bool {
        guard let currentVersion else { return false }
        guard defaults.string(forKey: askedVersionKey) != currentVersion else { return false }
        guard totalGamesPlayed >= 3 else { return false }
        // GameGrade 의 Comparable 은 minScore 기준이므로 S > A > B > C > D 다.
        // "A 이상" 은 >= .A 이고, <= .A 로 쓰면 B·C·D 가 걸린다.
        return gameGrade >= .A || isNewBestScore
    }

    /// 요청을 띄웠다고 기록한다. 띄운 뒤에 반드시 부른다 — 부르지 않으면
    /// 다음 판에서 또 묻게 되고, Apple 이 가려줘도 우리 의도가 아니다.
    static func markAsked(defaults: UserDefaults = .standard,
                          currentVersion: String? = Bundle.main
                              .infoDictionary?["CFBundleShortVersionString"] as? String) {
        guard let currentVersion else { return }
        defaults.set(currentVersion, forKey: askedVersionKey)
    }
}

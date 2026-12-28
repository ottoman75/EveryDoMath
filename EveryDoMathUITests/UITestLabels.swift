import Foundation

/// 스크린샷 테스트가 화면을 찾을 때 쓰는 **현지화된 라벨**.
///
/// `ScreenshotTests` 는 한국어 라벨을 코드에 박아두고 있었고, `setUp` 에서
/// `-AppleLanguages (ko)` 까지 넘겨 앱을 항상 한국어로 띄웠다. 그래서
/// `xcodebuild -testLanguage en` 으로 돌려도 **한국어 스크린샷이 나왔다** —
/// 영어·일본어 스토어 페이지에 한국어 화면을 올릴 뻔했다.
///
/// 값은 `EveryDoMath/<loc>.lproj/Localizable.strings` 에서 그대로 가져왔다.
/// 앱 문구를 바꾸면 여기도 바꿔야 한다 — 어긋나면 요소를 못 찾아 테스트가
/// 실패하므로 조용히 틀리지는 않는다.
enum UITestLabels {

    /// `xcodebuild -testLanguage <lang>` 이 테스트 런너의 언어를 바꾸므로
    /// `Locale.preferredLanguages` 에서 그대로 읽는다.
    ///
    /// 환경변수(`TEST_RUNNER_UITEST_LANG`)로 넘기는 방법은 쓰지 않는다 —
    /// 실측 결과 런너 프로세스에 도달하지 않았다(`environment["UITEST_LANG"]`
    /// 가 비어 있었다). `Locale.preferredLanguages` 는 `["en"]` 으로 정확히 왔다.
    static let language: String = {
        let code = Locale.preferredLanguages.first?
            .split(separator: "-").first.map(String.init) ?? "ko"
        return ["ko", "en", "ja"].contains(code) ? code : "ko"
    }()

    static var appleLocale: String {
        switch language {
        case "en": return "en_US"
        case "ja": return "ja_JP"
        default:   return "ko_KR"
        }
    }

    private static func pick(_ ko: String, _ en: String, _ ja: String) -> String {
        switch language {
        case "en": return en
        case "ja": return ja
        default:   return ko
        }
    }

    /// 스크린샷 첫 화면에서 입력하는 별명. 앱의 `UITestSeed.showcaseNickname` 과
    /// 같아야 한다 — 다르면 프로필 설정 화면과 홈 화면의 이름이 어긋난다.
    /// UI 테스트 타깃은 앱 모듈을 import 하지 못해 값을 여기 한 번 더 둔다.
    static var showcaseNickname: String { pick("수학왕", "MathStar", "さんすう王") }

    static var setupStart:      String { pick("시작하기 →", "Get Started →", "はじめる →") }
    static var homeStart:       String { pick("시작하기", "Start", "スタート") }
    static var familyBoard:     String { pick("가족 리더보드", "Family Leaderboard", "家族リーダーボード") }
    static var leaderboard:     String { pick("리더보드", "Leaderboard", "リーダーボード") }
    static var parentDashboard: String { pick("부모 대시보드", "Parent Dashboard", "保護者ダッシュボード") }
    static var gateTitle:       String { pick("보호자 확인", "Parent Check", "保護者の確認") }
    static var gateConfirm:     String { pick("확인", "Continue", "確認") }
    static var quit:            String { pick("포기", "Quit", "諦める") }
    static var playAgain:       String { pick("다시 하기", "Play Again", "もう一度") }

    /// 게이트 질문의 연산자. `gate.question` 이 `"%@ <연산자> %@"` 꼴이므로
    /// 가운데 토막으로 문자열을 가른다.
    static var gateOperator: String { pick(" 곱하기 ", " times ", " かける ") }

    /// 11~19 를 그 언어의 글자로. 앱의 `gate.numbers_11_19` 와 같은 순서다.
    static var gateNumbers: [String: Int] {
        let words = pick(
            "십일,십이,십삼,십사,십오,십육,십칠,십팔,십구",
            "eleven,twelve,thirteen,fourteen,fifteen,sixteen,seventeen,eighteen,nineteen",
            "じゅういち,じゅうに,じゅうさん,じゅうよん,じゅうご,じゅうろく,じゅうなな,じゅうはち,じゅうきゅう"
        ).split(separator: ",").map(String.init)
        return Dictionary(uniqueKeysWithValues: words.enumerated().map { ($1, $0 + 11) })
    }
}

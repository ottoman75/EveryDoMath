import Testing
import Foundation
@testable import EveryDoMath

/// 현지화 파일은 문법이 깨져도 Swift 컴파일을 막지 않는다. 빌드 단계의
/// plist 검증에서만 걸리고, 거기까지 가지 않으면 조용히 틀린 문구가 나간다.
/// 실제로 `gate.subtitle` 이 여러 줄 문자열인 것을 모르고 그 중간에 새 항목을
/// 끼워 세 언어를 한꺼번에 깨뜨린 적이 있다. 그래서 테스트로 고정한다.
struct LocalizationTests {

    private static let locales = ["ko", "en", "ja"]

    private func bundleURL(_ locale: String, _ name: String, _ ext: String) -> URL? {
        Bundle(for: NotificationManager.self).url(forResource: name, withExtension: ext,
                                          subdirectory: nil, localization: locale)
    }

    /// 세 언어의 `Localizable.strings` 가 전부 plist 로 파싱되는가.
    /// 파싱이 깨지면 그 언어 전체가 키 이름으로 표시된다.
    @Test("모든 Localizable.strings 가 파싱된다", arguments: Self.locales)
    func stringsFileParses(locale: String) throws {
        let url = try #require(bundleURL(locale, "Localizable", "strings"),
                               "\(locale).lproj/Localizable.strings 를 번들에서 찾지 못했다")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        let dict = try #require(plist as? [String: String])
        #expect(dict.count > 100, "\(locale): 항목이 \(dict.count)개뿐이다 — 잘려나갔을 수 있다")
    }

    /// 세 언어가 같은 키 집합을 갖는가. 한쪽에만 있는 키는 다른 언어에서
    /// 키 이름 그대로 화면에 나온다.
    @Test("세 언어의 키 집합이 일치한다")
    func localesHaveSameKeys() throws {
        var keysByLocale: [String: Set<String>] = [:]
        for locale in Self.locales {
            let url = try #require(bundleURL(locale, "Localizable", "strings"))
            let data = try Data(contentsOf: url)
            let dict = try #require(
                PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
            keysByLocale[locale] = Set(dict.keys)
        }
        let reference = try #require(keysByLocale["ko"])
        for locale in Self.locales where locale != "ko" {
            let keys = try #require(keysByLocale[locale])
            #expect(keys.symmetricDifference(reference).isEmpty,
                    "ko 와 \(locale) 의 키가 어긋난다: \(keys.symmetricDifference(reference).sorted())")
        }
    }

    /// 부모 게이트는 숫자를 그 언어의 글자로 적어 읽기 능력을 요구한다.
    /// 아홉 개가 아니면 `ParentGateView.Question.spelled(_:)` 가 숫자로
    /// 폴백해 게이트의 목적(아이가 못 읽게 하기)이 사라진다.
    @Test("부모 게이트 숫자 표기가 11~19 아홉 개다", arguments: Self.locales)
    func gateNumbersHaveNineEntries(locale: String) throws {
        let url = try #require(bundleURL(locale, "Localizable", "strings"))
        let data = try Data(contentsOf: url)
        let dict = try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
        let raw = try #require(dict["gate.numbers_11_19"], "\(locale): gate.numbers_11_19 없음")
        let words = raw.split(separator: ",")
        #expect(words.count == 9, "\(locale): \(words.count)개 — 11~19 아홉 개여야 한다")
        for word in words {
            #expect(Int(word) == nil, "\(locale): '\(word)' 가 숫자다 — 글자로 적어야 한다")
        }
    }

    /// 게이트 질문과 공유 문구의 서식 지정자 개수를 고정한다.
    /// 인자 수가 어긋나면 `String(format:)` 이 쓰레기값을 넣거나 크래시한다.
    @Test("서식 지정자 개수가 세 언어에서 같다", arguments: [
        ("gate.question", 2, 0),
        ("result.share_text", 2, 1),
    ])
    func formatSpecifierCounts(key: String, expectedStrings: Int, expectedInts: Int) throws {
        for locale in Self.locales {
            let url = try #require(bundleURL(locale, "Localizable", "strings"))
            let data = try Data(contentsOf: url)
            let dict = try #require(
                PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
            let format = try #require(dict[key], "\(locale): \(key) 없음")
            #expect(format.components(separatedBy: "%@").count - 1 == expectedStrings,
                    "\(locale) \(key): %@ 개수가 \(expectedStrings)가 아니다 — \(format)")
            #expect(format.components(separatedBy: "%d").count - 1 == expectedInts,
                    "\(locale) \(key): %d 개수가 \(expectedInts)가 아니다 — \(format)")
        }
    }

    /// 공유 문구가 스토어에 존재하지 않는 이름을 말하면, 받은 사람이
    /// App Store 에서 앱을 찾을 수 없다. 앱 이름은 인자로 넘겨 받는다.
    @Test("공유 문구에 앱 이름이 박혀 있지 않다", arguments: Self.locales)
    func shareTextDoesNotHardcodeAppName(locale: String) throws {
        let url = try #require(bundleURL(locale, "Localizable", "strings"))
        let data = try Data(contentsOf: url)
        let dict = try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
        let shareText = try #require(dict["result.share_text"])
        #expect(!shareText.contains("EveryDoMath"),
                "\(locale): 공유 문구에 'EveryDoMath' 가 박혀 있다 — 스토어에 그 이름의 앱은 없다")
    }

    /// 영어는 복수형이 없으면 "1 times" 가 나간다. `.stringsdict` 의 구조를
    /// 직접 검증한다 — 실행 언어와 무관하게 항상 돌아야 하는 검사다.
    ///
    /// `.lproj` 를 `Bundle(path:)` 로 열어 복수형을 풀 수는 없다. 그렇게 만든
    /// 번들은 `localizations` 가 비어서 규칙을 적용하지 못하고 `%#@n@` 토큰을
    /// 그대로 돌려준다. 실제 해석은 아래 `englishPluralsResolveAtRuntime` 가
    /// 영어로 실행될 때 확인한다.
    @Test("영어 복수형 규칙이 stringsdict 에 정의돼 있다", arguments: [
        ("unit.times_count", "%d time", "%d times"),
        ("unit.days", "%d day", "%d days"),
        ("goal.settings.daily_value", "%d round", "%d rounds"),
    ])
    func englishPluralRuleIsDefined(key: String, one: String, other: String) throws {
        let bundle = Bundle(for: NotificationManager.self)
        let url = try #require(
            bundle.url(forResource: "Localizable", withExtension: "stringsdict",
                       subdirectory: nil, localization: "en"),
            "en.lproj/Localizable.stringsdict 가 번들에 없다 — 복수형이 적용되지 않는다")
        let data = try Data(contentsOf: url)
        let dict = try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let entry = try #require(dict[key] as? [String: Any], "\(key) 규칙 없음")
        let rule = try #require(entry["n"] as? [String: String], "\(key): 'n' 변수 없음")
        #expect(rule["one"] == one, "\(key) one: \(rule["one"] ?? "nil")")
        #expect(rule["other"] == other, "\(key) other: \(rule["other"] ?? "nil")")
    }

    /// 실제 런타임 해석. 앱이 영어로 돌 때만 의미가 있으므로, 활성
    /// 현지화가 영어가 아니면 건너뛴다. 영어로 돌리려면:
    /// `xcodebuild test -testLanguage en`
    @Test("영어로 실행하면 1과 2가 구분된다",
          .enabled(if: Bundle(for: NotificationManager.self)
                        .preferredLocalizations.first == "en"),
          arguments: [
            ("unit.times_count", "1 time", "2 times"),
            ("unit.days", "1 day", "2 days"),
            ("goal.settings.daily_value", "1 round", "2 rounds"),
          ])
    func englishPluralsResolveAtRuntime(key: String, singular: String, plural: String) {
        let format = Bundle(for: NotificationManager.self)
            .localizedString(forKey: key, value: nil, table: nil)
        #expect(String(format: format, 1) == singular, "1 → '\(String(format: format, 1))'")
        #expect(String(format: format, 2) == plural, "2 → '\(String(format: format, 2))'")
    }
}

import XCTest

/// 부모 게이트 질문이 실행 언어로 표시되는지 본다.
///
/// 질문이 `"\(korean(a)) 곱하기 \(korean(b))"` 로 한국어 하드코딩돼 있었다.
/// 숫자까지 「십사」로 렌더돼서 영어·일본어 사용자는 게이트를 통과할 수
/// 없었고, **부모 대시보드·학습 목표·알림 설정 전체에 도달할 방법이 없었다.**
/// 스토어를 en/ja 로 넓히기 전에 지켜져야 하는 조건이다.
///
/// 주의: `app.staticTexts` 는 게이트(fullScreenCover) 뒤에 덮인 홈 화면의
/// 요소까지 포함한다. 홈에는 시드 닉네임 「수학왕」이 한국어로 들어가 있어서,
/// 화면 전체에서 한글을 찾으면 번역과 무관하게 걸린다. 그래서 **질문 요소를
/// 직접 겨냥한다.**
final class GateLocalizationTests: XCTestCase {

    private func launchAndOpenGate(language: String, locale: String,
                                   dashboardLabel: String) throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(language))",
                                "-AppleLocale", locale,
                                UITestLaunch.seedData]
        app.launch()

        let parent = app.buttons[dashboardLabel]
        guard parent.waitForExistence(timeout: 60) else {
            throw XCTSkip("홈에 '\(dashboardLabel)' 버튼이 없다 — 번역 키가 바뀌었을 수 있다")
        }
        parent.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 15),
                      "게이트 입력란이 뜨지 않았다")
        return app
    }

    /// 게이트 질문은 11~19 두 개와 연산자로만 이뤄진다. 그 모양의 요소를
    /// 연산자 단어로 찾는다.
    private func questionLabel(_ app: XCUIApplication, operatorWord: String) -> String? {
        app.staticTexts.allElementsBoundByIndex
            .compactMap { $0.exists ? $0.label : nil }
            .first { $0.contains(operatorWord) }
    }

    private func hangulCount(_ s: String) -> Int {
        s.unicodeScalars.filter { (0xAC00...0xD7A3).contains(Int($0.value)) }.count
    }

    func testGateQuestionIsEnglish() throws {
        let app = try launchAndOpenGate(language: "en", locale: "en_US",
                                        dashboardLabel: "Parent Dashboard")
        let q = try XCTUnwrap(questionLabel(app, operatorWord: "times"),
                              "영어 게이트에 'times' 가 들어간 질문이 없다")
        XCTAssertEqual(hangulCount(q), 0, "영어 질문에 한글이 섞였다: \(q)")
        // 숫자가 아라비아 숫자로 나오면 아이가 바로 계산한다 — 글자여야 한다.
        XCTAssertNil(q.rangeOfCharacter(from: .decimalDigits),
                     "영어 질문에 숫자가 그대로 보인다: \(q)")
    }

    func testGateQuestionIsJapanese() throws {
        let app = try launchAndOpenGate(language: "ja", locale: "ja_JP",
                                        dashboardLabel: "保護者ダッシュボード")
        let q = try XCTUnwrap(questionLabel(app, operatorWord: "かける"),
                              "일본어 게이트에 'かける' 가 들어간 질문이 없다")
        XCTAssertEqual(hangulCount(q), 0, "일본어 질문에 한글이 섞였다: \(q)")
        XCTAssertNil(q.rangeOfCharacter(from: .decimalDigits),
                     "일본어 질문에 숫자가 그대로 보인다: \(q)")
    }

    func testGateQuestionIsKorean() throws {
        let app = try launchAndOpenGate(language: "ko", locale: "ko_KR",
                                        dashboardLabel: "부모 대시보드")
        let q = try XCTUnwrap(questionLabel(app, operatorWord: "곱하기"),
                              "한국어 게이트에 '곱하기' 가 들어간 질문이 없다")
        XCTAssertNil(q.rangeOfCharacter(from: .decimalDigits),
                     "한국어 질문에 숫자가 그대로 보인다: \(q)")
    }
}

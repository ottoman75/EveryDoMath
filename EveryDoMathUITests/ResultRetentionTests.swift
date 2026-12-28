import XCTest

/// 결과 화면이 "내일"을 말하는지 본다.
///
/// 고치기 전 결과 화면의 다음 행동은 네 개 모두 "지금"(한 판 더·공유·
/// 리더보드·홈)이었다. 스트릭은 `ResultViewModel` 이 계산해 놓고 화면에
/// 넘기지 않았고, 일일 도전은 달성해도 알려주지 않았다. 퍼널에서 값이
/// 가장 높은 지점이 세션 안쪽만 가리키고 있었던 셈이다.
final class ResultRetentionTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // 20문제를 실제로 풀면 TimerRingView 갱신 때문에 XCUITest 가 앱을
        // idle 로 보지 못해 타임아웃이 난다. 시드 세션을 직접 올린다.
        app.launchArguments += ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR",
                                UITestLaunch.seedData, UITestLaunch.showResult]
        app.launch()
        XCTAssertTrue(app.buttons["다시 하기"].waitForExistence(timeout: 60),
                      "결과 화면 진입 실패")
    }

    func testResultScreenShowsStreak() throws {
        // 스트릭은 홈에만 있었다. 여기서 처음 보여줘야 사용자가 이어갈 것이
        // 생겼다는 사실을 이 자리에서 안다.
        let streak = app.staticTexts.allElementsBoundByIndex
            .compactMap { $0.exists ? $0.label : nil }
            .first { $0.contains("일 연속") }
        XCTAssertNotNil(streak, "결과 화면에 스트릭이 없다")
    }

    func testResultScreenPointsAtTomorrow() throws {
        let hint = app.staticTexts.allElementsBoundByIndex
            .compactMap { $0.exists ? $0.label : nil }
            .first { $0.contains("내일") }
        XCTAssertNotNil(hint, "결과 화면에 내일을 가리키는 문구가 없다")
    }

    /// **스토어 설명이 약속한 것을 지키는지 본다.**
    ///
    /// 설명에 "알림 권한도 먼저 묻지 않습니다. 부모가 학습 알림을 켤 때만
    /// 물어봅니다" 와 "켜고 시각을 정하는 것은 이 부모 화면에서만 됩니다" 가
    /// 적혀 있다. 그래서 이 버튼은 OS 권한 창을 직접 띄우면 안 되고,
    /// **부모 게이트를 거쳐야** 한다. 약속이 코드보다 앞서면 거짓을 제출하는
    /// 것이 된다.
    func testReminderButtonGoesThroughParentGate() throws {
        let button = app.buttons["부모님께: 내일 알림 켜기"]
        guard button.waitForExistence(timeout: 10) else {
            throw XCTSkip("시드 상태에서 알림이 이미 켜져 있어 버튼이 없다")
        }
        button.tap()
        XCTAssertTrue(app.staticTexts["보호자 확인"].waitForExistence(timeout: 10),
                      "알림 버튼이 부모 게이트를 거치지 않는다 — 스토어 설명과 어긋난다")
        // 게이트 질문이 떠 있어야 한다. 권한 창이 바로 떴다면 실패다.
        XCTAssertTrue(app.textFields.firstMatch.exists, "게이트 입력란이 없다")
    }
}

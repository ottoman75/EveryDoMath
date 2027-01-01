import Testing
import Foundation
@testable import EveryDoMath

/// 앱 개인정보 매니페스트의 구조를 고정한다.
///
/// 1.0.1 에서 Analytics·Crashlytics 항목을 붙일 때 닫는 태그가 한 칸 어긋나,
/// 데이터 유형 4개가 UserID 항목의 Purposes 배열 안에 들어가 있었다.
/// `plutil -lint` 는 문법만 보므로 통과했다. 1.0.1~1.0.4 가 그 상태로 나갔다.
struct PrivacyManifestTests {

    private func collectedDataTypes() throws -> [[String: Any]] {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let data = try Data(contentsOf: url)
        let plist = try #require(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        return try #require(plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
    }

    @Test("목적(Purposes)에는 문자열만 있다 — 데이터 유형이 목적 배열 안에 갇히지 않는다")
    func purposesAreStringsOnly() throws {
        for entry in try collectedDataTypes() {
            let purposes = try #require(entry["NSPrivacyCollectedDataTypePurposes"] as? [Any])
            #expect(!purposes.isEmpty)
            #expect(purposes.allSatisfy { $0 is String },
                    "\(entry["NSPrivacyCollectedDataType"] ?? "?") 의 목적 배열에 문자열이 아닌 값이 있다")
        }
    }

    /// 종류를 늘리거나 줄이는 것은 처리방침·App Privacy 응답과 함께 바꿔야 한다.
    /// 그때 이 목록도 같이 고친다.
    @Test("선언한 데이터 유형은 처리방침과 맞춘 7개다")
    func declaredTypes() throws {
        let types = try collectedDataTypes().compactMap { $0["NSPrivacyCollectedDataType"] as? String }
        #expect(Set(types) == [
            "NSPrivacyCollectedDataTypeUserID",
            "NSPrivacyCollectedDataTypeOtherUserContent",
            "NSPrivacyCollectedDataTypeGameplayContent",
            "NSPrivacyCollectedDataTypeProductInteraction",
            "NSPrivacyCollectedDataTypeDeviceID",
            "NSPrivacyCollectedDataTypeCrashData",
            "NSPrivacyCollectedDataTypePerformanceData",
        ])
        #expect(types.count == 7)
    }
}

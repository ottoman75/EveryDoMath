import Foundation

/// 운영 Firestore 에 점수를 올려도 되는 실행인지 정한다.
///
/// UI 테스트와 스토어 스크린샷은 `UITestSeed` 로 보여주기용 세션을 만들어
/// 결과 화면을 바로 띄운다. 결과 화면은 뜨자마자 점수를 올리므로, 막지 않으면
/// 테스트 기록이 실제 아이들이 보는 전체 리더보드에 섞인다.
/// 2026-12 한 달 동안 갱신된 리더보드 문서 42건 중 28건이 보여주기용 별명
/// (수학왕·MathStar·さんすう王)이었고, 스크린샷을 찍은 날에 몰려 있었다.
///
/// 실행 인자와 환경만 보고 판단하는 순수 함수로 둔다. 출시 빌드에서는
/// 사용자가 실행 인자를 넘길 수 없으므로 실사용 경로는 항상 허용된다.
enum RemoteUploadPolicy {

    /// `UITestSeed` 의 실행 인자는 모두 이 접두사로 시작한다
    /// (`-UITestSeedData`, `-UITestShowResult`). 인자가 새로 생겨도 같이 막히도록
    /// 목록 대신 접두사로 본다.
    static let uiTestArgumentPrefix = "-UITest"

    /// 단위 테스트가 앱을 호스트로 띄울 때 XCTest 가 넣는 환경 변수.
    static let xcTestEnvironmentKey = "XCTestConfigurationFilePath"

    static func allowsUpload(arguments: [String], environment: [String: String]) -> Bool {
        if arguments.contains(where: { $0.hasPrefix(uiTestArgumentPrefix) }) { return false }
        if environment[xcTestEnvironmentKey] != nil { return false }
        return true
    }

    /// 지금 실행 중인 프로세스에서 업로드해도 되는가.
    static var allowsUploadInCurrentProcess: Bool {
        let info = ProcessInfo.processInfo
        return allowsUpload(arguments: info.arguments, environment: info.environment)
    }
}

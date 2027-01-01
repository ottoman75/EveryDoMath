import Testing
import Foundation
@testable import EveryDoMath

/// 테스트 실행이 운영 리더보드에 점수를 올리지 않는지 고정한다.
///
/// 2026-12 에 스크린샷 촬영이 보여주기용 기록 28건을 운영 리더보드에 올렸다.
/// 막는 조건이 조용히 풀리면 다음 촬영에서 같은 일이 반복된다.
struct RemoteUploadPolicyTests {

    /// 실사용 실행에서 보이는 형태. 언어 인자는 사용자 설정으로도 들어올 수 있다.
    private let normalArguments = ["/path/EveryDoMath", "-AppleLanguages", "(ko)"]

    @Test("실사용 실행은 업로드한다")
    func allowsNormalLaunch() {
        #expect(RemoteUploadPolicy.allowsUpload(arguments: normalArguments, environment: [:]))
    }

    @Test("시드 데이터를 넣은 UI 테스트·스크린샷 실행은 업로드하지 않는다")
    func blocksSeededLaunch() {
        #expect(!RemoteUploadPolicy.allowsUpload(
            arguments: normalArguments + [UITestSeed.launchArgument], environment: [:]))
    }

    @Test("결과 화면을 바로 띄우는 실행은 업로드하지 않는다 — 28건이 이 경로로 올라갔다")
    func blocksShowResultLaunch() {
        #expect(!RemoteUploadPolicy.allowsUpload(
            arguments: normalArguments + [UITestSeed.launchArgument, UITestSeed.showResultArgument],
            environment: [:]))
        #expect(!RemoteUploadPolicy.allowsUpload(
            arguments: normalArguments + [UITestSeed.showResultArgument], environment: [:]))
    }

    @Test("UITestSeed 의 실행 인자는 모두 막는 접두사로 시작한다 — 이름을 바꾸면 여기서 걸린다")
    func seedArgumentsShareBlockedPrefix() {
        #expect(UITestSeed.launchArgument.hasPrefix(RemoteUploadPolicy.uiTestArgumentPrefix))
        #expect(UITestSeed.showResultArgument.hasPrefix(RemoteUploadPolicy.uiTestArgumentPrefix))
    }

    @Test("단위 테스트 호스트 실행은 업로드하지 않는다")
    func blocksXCTestHost() {
        #expect(!RemoteUploadPolicy.allowsUpload(
            arguments: normalArguments,
            environment: [RemoteUploadPolicy.xcTestEnvironmentKey: "/tmp/x.xctestconfiguration"]))
    }

    @Test("배선: 테스트 프로세스에서 uploadScore 는 Firestore 를 건드리기 전에 돌아온다")
    func uploadScoreSkipsInTestProcess() throws {
        // 판별이 틀리면 아래 호출이 운영 DB 에 실제로 쓴다. 그래서 먼저 멈춘다.
        try #require(!RemoteUploadPolicy.allowsUploadInCurrentProcess)
        let attempted = RemoteLeaderboardRepository.shared.uploadScore(
            nickname: "테스트", grade: .grade1, score: 999, gameGrade: .S, correctCount: 20)
        #expect(attempted == false)
    }
}

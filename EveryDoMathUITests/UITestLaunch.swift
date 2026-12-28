import Foundation

/// UI 테스트가 앱에 넘기는 실행 인자.
///
/// 문자열을 테스트마다 따로 적으면 앱 쪽(`UITestSeed`)의 이름이 바뀔 때
/// 조용히 어긋난다. 어긋나도 테스트는 실패하지 않고 **시드 없이 그냥
/// 돌아서**, 시뮬레이터에 데이터가 남아 있을 때만 통과하는 테스트가 된다.
/// 실제로 `OrientationCheckTests` 가 그 상태였다.
enum UITestLaunch {
    /// 앱: `UITestSeed.launchArgument`
    static let seedData = "-UITestSeedData"
    /// 앱: `UITestSeed.showResultArgument`
    static let showResult = "-UITestShowResult"
}

import Foundation
import SwiftUI

@Observable
final class ResultViewModel {
    var session: GameSession
    var finalScore: Int = 0
    var gameGrade: GameGrade = .D
    var correctCount: Int = 0
    var totalTime: TimeInterval = 0
    var newAchievements: [Achievement] = []
    var isNewBestScore: Bool = false
    var earnedXP: Int = 0
    var didLevelUp: Bool = false
    var levelBefore: Int = 1
    var levelAfter: Int = 1
    var currentTotalXP: Int = 0

    /// 이번 판을 포함한 연속 일수. `processResult()` 가 계산해 놓고 화면에
    /// 넘기지 않아, 사용자는 지킬 것이 생겼다는 사실을 결과 화면에서
    /// 알 수 없었다. 리텐션에서 가장 값이 높은 지점이 비어 있었던 셈이다.
    var currentStreak: Int = 0

    /// 오늘의 도전을 이번 판에서 달성했는가. 달성해도 알려주지 않으면
    /// 도전이 있다는 사실 자체가 전달되지 않는다.
    var didCompleteChallenge: Bool = false

    /// 알림이 이미 켜져 있는가. 꺼져 있을 때만 결과 화면에서 권한을 묻는다.
    var isReminderEnabled: Bool = false

    private let gameRepo = GameRepository()
    private let profileRepo = ProfileRepository()
    private let challengeRepo = DailyChallengeRepository()
    private let familyRepo = FamilyGroupRepository()
    private let userIdentityRepo = UserIdentityRepository.shared
    private let goalRepo = LearningGoalRepository()

    init(session: GameSession) {
        self.session = session
    }

    func processResult() {
        finalScore = session.score
        gameGrade = session.gameGrade
        correctCount = session.correctCount
        totalTime = session.timeTaken

        // 세션 저장
        gameRepo.saveSession(session)

        // 리더보드 갱신
        if let profile = profileRepo.loadProfile() {
            let entry = LeaderboardEntry(
                playerName: profile.nickname,
                score: finalScore,
                grade: session.grade,
                gameGrade: gameGrade
            )
            gameRepo.updateLeaderboard(with: entry)

            // 서버 리더보드 업로드 (비동기, 실패해도 무관)
            RemoteLeaderboardRepository.shared.uploadScore(
                nickname: profile.nickname,
                grade: session.grade,
                score: finalScore,
                gameGrade: gameGrade,
                correctCount: session.correctCount
            )

            // 프로필 업데이트
            var updatedProfile = profile
            updatedProfile.totalGamesPlayed += 1
            if finalScore > updatedProfile.bestScore {
                updatedProfile.bestScore = finalScore
                isNewBestScore = true
            }
            profileRepo.saveProfile(updatedProfile)

            // 스트릭 갱신
            let streak = profileRepo.updateStreak()
            currentStreak = streak
            profileRepo.updateDailyBestScore(finalScore)

            // 업적 체크
            let existingAchievements = profileRepo.loadAchievements()
            let newOnes = RewardManager.checkNewAchievements(
                session: session,
                profile: updatedProfile,
                currentStreak: streak,
                existingAchievements: existingAchievements
            )
            if !newOnes.isEmpty {
                profileRepo.saveAchievements(existingAchievements + newOnes)
                newAchievements = newOnes
            }

            // XP 계산 및 저장
            let xp = XPSystem.xpEarned(
                correctCount: session.correctCount,
                maxCombo: session.maxCombo,
                gameGrade: gameGrade
            )
            earnedXP = xp
            levelBefore = XPSystem.level(for: updatedProfile.totalXP)
            updatedProfile.totalXP += xp
            levelAfter = XPSystem.level(for: updatedProfile.totalXP)
            currentTotalXP = updatedProfile.totalXP
            didLevelUp = levelAfter > levelBefore

            // 스트릭 알림 업데이트.
            //
            // 설정을 확인하고 예약한다. 예전에는 게임이 끝날 때마다 조건 없이
            // 예약해서, 부모가 알림을 켠 적이 없어도 매일 19시 알림이 등록됐다.
            // isReminderEnabled 는 목표 알림 한 곳만 감싸고 있었고 이쪽은 비어 있었다.
            let goal = goalRepo.load()
            isReminderEnabled = goal.isReminderEnabled
            if goal.isReminderEnabled {
                NotificationManager.shared.scheduleStreakReminder(
                    streak: streak, hour: goal.reminderHour, minute: goal.reminderMinute)
            } else {
                // 켰다가 껐다면 이미 등록된 예약을 거둬들인다.
                NotificationManager.shared.cancelStreakReminder()
            }

            // 오늘의 도전 달성 체크
            checkDailyChallenge()

            // 가족 그룹 점수 업데이트 (비동기)
            if let groupId = familyRepo.savedGroupId,
               let uid = userIdentityRepo.userId {
                Task {
                    try? await familyRepo.updateScore(
                        groupId: groupId,
                        uid: uid,
                        score: finalScore
                    )
                }
            }
        }
    }

    private func checkDailyChallenge() {
        let challenge = challengeRepo.loadChallenge()
        guard !challenge.isCompleted else { return }
        let records = profileRepo.loadDailyRecords()
        let todaySessions = records.first(where: { $0.dateString == DailyRecord.todayString })?.sessionsPlayed ?? 0
        if challenge.isAchieved(by: session, totalTodaySessions: todaySessions) {
            challengeRepo.markCompleted()
            didCompleteChallenge = true
        }
    }

    @MainActor
    func shareResult(nickname: String) {
        let card = ShareCardView(session: session, grade: gameGrade, nickname: nickname)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0
        guard let image = renderer.uiImage else { return }
        // 앱 이름을 현지화해 넘긴다. 문구에 "EveryDoMath" 를 박아두면
        // 받은 사람이 App Store 에서 그 이름으로 찾을 수 없다.
        let text = L("result.share_text", L("app.title"), gameGrade.rawValue, finalScore)
        presentShareSheet(items: [image, text])
    }
}

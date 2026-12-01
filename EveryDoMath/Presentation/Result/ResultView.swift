import SwiftUI
import StoreKit

struct ResultView: View {
    let session: GameSession
    @State private var viewModel: ResultViewModel
    @Environment(AppState.self) private var appState

    @State private var displayedScore: Int = 0
    @State private var showContent = false
    @State private var showParentGate = false

    @Environment(\.requestReview) private var requestReview

    init(session: GameSession) {
        self.session = session
        _viewModel = State(initialValue: ResultViewModel(session: session))
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.appPrimaryStart, .appPrimaryEnd, .appBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    Spacer().frame(height: 20)

                    gradeBadge

                    scoreSection

                    statsSection

                    xpSection

                    if !viewModel.newAchievements.isEmpty {
                        newAchievementsSection
                    }

                    tomorrowSection

                    actionButtons
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
                .readableWidth()
            }
        }
        .navigationBarBackButtonHidden(true)
        .fullScreenCover(isPresented: $showParentGate) {
            ParentGateView {
                appState.navigationPath.append(AppDestination.parentDashboard)
            }
        }
        .onAppear {
            viewModel.processResult()
            withAnimation(.easeOut(duration: 0.6).delay(0.2)) {
                showContent = true
            }
            animateScore()
            askForReviewIfEarned()
        }
    }

    // MARK: - Grade Badge

    private var gradeBadge: some View {
        ZStack {
            Circle()
                .fill(gradeColor.opacity(0.2))
                .frame(width: 120, height: 120)

            Circle()
                .stroke(gradeColor, lineWidth: 4)
                .frame(width: 120, height: 120)

            Text(viewModel.gameGrade.rawValue)
                .font(.system(size: 56, weight: .black, design: .rounded))
                .foregroundColor(gradeColor)
        }
        .scaleEffect(showContent ? 1.0 : 0.3)
        .opacity(showContent ? 1.0 : 0.0)
    }

    private var gradeColor: Color {
        switch viewModel.gameGrade {
        case .S: return .appWarning
        case .A: return .appSuccess
        case .B: return .appPrimaryStart
        case .C: return .appSubtext
        case .D: return .appDanger
        }
    }

    // MARK: - Score

    private var scoreSection: some View {
        VStack(spacing: 8) {
            Text(verbatim: "\(displayedScore)")
                .font(.system(size: 64, weight: .black, design: .rounded))
                .foregroundColor(.white)

            Text("result.points_unit")
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .foregroundColor(.appSubtext)

            if viewModel.isNewBestScore {
                Text("result.new_best")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.appWarning)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(Color.appWarning.opacity(0.2))
                    )
            }
        }
    }

    // MARK: - Stats

    private var statsSection: some View {
        HStack(spacing: 12) {
            resultStatView(title: L("result.stat_correct"), value: "\(viewModel.correctCount)/\(GameSession.problemCount)", color: .appSuccess)
            resultStatView(title: L("result.stat_time"), value: String(format: "%.1fs", viewModel.totalTime), color: .appPrimaryStart)
            // 정답 개수가 아니라 최대 콤보다. 점수의 콤보 보너스가 session.maxCombo 로
            // 계산되므로, 여기서 correctCount 를 보여주면 같은 화면에서 점수와 콤보가
            // 서로 다른 값을 말하게 된다(18문제 정답 · 최대 콤보 11 → "x18" 로 표시됐다).
            resultStatView(title: L("result.stat_combo"), value: session.maxCombo > 0 ? "x\(session.maxCombo)" : "-", color: .appWarning)
        }
    }

    private func resultStatView(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(verbatim: value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.appText)

            Text(verbatim: title)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.appSubtext)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.appCard.opacity(0.8))
        )
    }

    // MARK: - XP Section

    private var xpSection: some View {
        VStack(spacing: 10) {
            // 레벨업 배너
            if viewModel.didLevelUp {
                HStack(spacing: 8) {
                    Text("🎉")
                        .font(.system(size: 20))
                    Text(verbatim: L("result.level_up", viewModel.levelAfter))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.appWarning)
                }
                .padding(.vertical, 6)
            }

            HStack {
                Text(verbatim: L("result.xp_earned", viewModel.earnedXP))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.appWarning)
                Spacer()
                Text(verbatim: L("result.level_label", viewModel.levelAfter))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.appSubtext)
            }

            // XP 진행 바
            let totalXP = viewModel.currentTotalXP
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.appCardBorder)
                        .frame(height: 10)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(LinearGradient(
                            colors: [.appPrimaryStart, .appWarning],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: geo.size.width * CGFloat(XPSystem.progress(for: totalXP)), height: 10)
                        .animation(.easeOut(duration: 0.8), value: viewModel.earnedXP)
                }
            }
            .frame(height: 10)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.appCard.opacity(0.8)))
    }

    // MARK: - New Achievements

    private var newAchievementsSection: some View {
        VStack(spacing: 12) {
            Text("result.new_achievements")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.appWarning)

            HStack(spacing: 16) {
                ForEach(viewModel.newAchievements) { achievement in
                    AchievementBadgeView(
                        title: achievement.type.title,
                        iconName: achievement.type.iconName,
                        isUnlocked: true,
                        size: 56
                    )
                }
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.appCard.opacity(0.8))
        )
    }

    // MARK: - Tomorrow

    /// 결과 화면의 다음 행동 네 개가 전부 "지금"(한 판 더·공유·리더보드·홈)
    /// 이었다. 퍼널에서 가치가 가장 높은 지점이 세션 안쪽만 가리키고 있었고,
    /// 그것이 2일차 복귀 0 의 구조적 원인이다. 여기서 "내일"을 만든다.
    private var tomorrowSection: some View {
        VStack(spacing: 14) {
            if viewModel.didCompleteChallenge {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(.appSuccess)
                    Text("result.challenge_done")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.appText)
                }
            }

            // 스트릭을 여기서 처음 보여준다. 홈에서만 보여주면 사용자는
            // 이어갈 것이 생겼다는 사실을 다음 실행에서야 알게 된다.
            StreakFlameView(streak: viewModel.currentStreak)

            Text(verbatim: L("result.streak_hint", viewModel.currentStreak + 1))
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(.appSubtext)
                .multilineTextAlignment(.center)

            if !viewModel.isReminderEnabled {
                // 여기서 알림 권한을 직접 묻지 않는다. 스토어 설명이
                // "부모가 학습 알림을 켤 때만 물어봅니다" 와 "켜고 시각을
                // 정하는 것은 부모 화면에서만 됩니다" 를 약속하고 있다.
                // 그래서 권한 요청 대신 부모 화면으로 가는 길을 열어준다 —
                // 고쳐야 했던 것은 요청 위치가 아니라 **도달 불가능성**이다.
                // 전에는 홈에서 상호작용 9회를 거쳐야 닿았다.
                Button {
                    showParentGate = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "bell.badge.fill")
                        Text("result.enable_reminder")
                    }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.appWarning)
                    )
                }
            }
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.appCard.opacity(0.8))
        )
    }

    /// 잘한 판 직후에만 평점을 묻는다. 9주 동안 평점이 0건이었던 것은
    /// 사용자가 적어서가 아니라 앱이 한 번도 묻지 않았기 때문이다.
    private func askForReviewIfEarned() {
        guard ReviewRequestPolicy.shouldAsk(
            gameGrade: viewModel.gameGrade,
            totalGamesPlayed: appState.profile?.totalGamesPlayed ?? 0,
            isNewBestScore: viewModel.isNewBestScore
        ) else { return }
        ReviewRequestPolicy.markAsked()
        // 점수 애니메이션이 끝난 뒤에 띄운다. 숫자가 올라가는 중에 겹치면
        // 사용자가 결과를 보기 전에 시트를 닫게 된다.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            requestReview()
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                viewModel.shareResult(nickname: appState.profile?.nickname ?? L("profile.default_player"))
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("result.share")
                }
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(.appText)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.appCard)
                )
            }

            Button {
                appState.navigationPath.append(AppDestination.leaderboard)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chart.bar.fill")
                    Text("result.leaderboard")
                }
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(.appText)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.appCard)
                )
            }

            Button {
                appState.navigationPath.removeLast()
                let newSession = GameSession.createNew(grade: session.grade)
                appState.navigationPath.append(AppDestination.game(newSession))
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.counterclockwise")
                    Text("result.play_again")
                }
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    LinearGradient(
                        colors: [.appPrimaryStart, .appPrimaryEnd],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            Button {
                appState.navigationPath.removeLast(appState.navigationPath.count)
            } label: {
                Text("result.go_home")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.appSubtext)
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Score Animation

    private func animateScore() {
        let target = viewModel.finalScore
        guard target > 0 else { return }

        let steps = 30
        let interval = 1.0 / Double(steps)

        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) {
                displayedScore = Int(Double(target) * (Double(i) / Double(steps)))
            }
        }
    }
}

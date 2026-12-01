import SwiftUI

struct StreakFlameView: View {
    let streak: Int

    @State private var flicker = false

    /// 스트릭이 0 일 때도 보여준다. 숨기면 신규 사용자가 "이어갈 것이
    /// 있다"는 사실을 가장 늦게 알게 되고, 그때는 이미 돌아오지 않는다.
    private var isEmpty: Bool { streak <= 0 }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "flame.fill")
                .font(.system(size: 28))
                .foregroundStyle(flameStyle)
                .scaleEffect(flicker && !isEmpty ? 1.1 : 1.0)
                .animation(
                    .easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                    value: flicker
                )

            Text(verbatim: isEmpty ? L("streak.start") : L("streak.label", streak))
                .font(.system(size: isEmpty ? 16 : 20, weight: .bold, design: .rounded))
                .foregroundColor(isEmpty ? .appSubtext : .appText)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.appCard)
        )
        .onAppear {
            flicker = true
        }
    }

    /// 불이 붙지 않은 상태는 회색으로 둔다. 0 일에 타오르는 불꽃을
    /// 보여주면 다음 날 1 일이 됐을 때 달라진 것이 없어 보인다.
    private var flameStyle: LinearGradient {
        LinearGradient(
            colors: isEmpty ? [.appSubtext.opacity(0.45), .appSubtext.opacity(0.3)]
                            : [.appWarning, .appDanger],
            startPoint: .bottom,
            endPoint: .top
        )
    }
}

#Preview {
    VStack(spacing: 12) {
        StreakFlameView(streak: 7)
        StreakFlameView(streak: 0)
    }
    .padding()
    .background(Color.appBackground)
}

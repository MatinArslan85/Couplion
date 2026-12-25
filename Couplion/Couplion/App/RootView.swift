import SwiftUI

struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(CoupleEntitlement.self) private var entitlement

    var body: some View {
        ZStack {
            switch session.phase {
            case .splash: SplashView()
            case .onboarding: OnboardingView()
            case .signUp: SignUpView()
            case .login: LoginView()
            case .profileSetup: ProfileSetupView()
            case .invitePartner: PartnerInvitationView()
            case .pairingConfirmation: PairingConfirmationView()
            case .main: MainTabView()
            }
        }
        .transition(.opacity)
        .task(id: session.coupleID) { await entitlement.refresh(session: session) }
    }
}

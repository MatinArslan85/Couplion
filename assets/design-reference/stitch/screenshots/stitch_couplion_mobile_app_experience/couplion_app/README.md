# Couplion Mobile App — Flutter Experience

> **Couplion** is an intimate, quiet digital sanctuary for two. Built with Flutter using a bespoke luxury editorial design system with deep burgundy accents, warm parchment hues, sacred geometry interlocking ring marks, and soft ambient light.

---

## 📱 Implemented Screens Architecture

All 12 numbered screens from the Couplion specification have been implemented with pixel-level fidelity to the design system:

| # | Screen | Dart Implementation | Description & Highlights |
|---|---|---|---|
| **01** | **Splash Screen** | [`lib/screens/01_splash_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/01_splash_screen.dart) | Sacred interlocking rings mark, gentle pulsing ambient glow, luxury editorial typography. |
| **02** | **Onboarding** | [`lib/screens/02_onboarding_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/02_onboarding_screen.dart) | 3-step value proposition carousel, custom page indicator pills, feature cards with soft gold badges. |
| **03** | **Sign Up** | [`lib/screens/03_signup_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/03_signup_screen.dart) | Editorial header, secure inputs, privacy pledge badge, smooth validation. |
| **04** | **Login** | [`lib/screens/04_login_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/04_login_screen.dart) | Minimal luxury sign-in, email/password fields, biometrics placeholder, persistent session. |
| **05** | **Profile Setup** | [`lib/screens/05_profile_setup_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/05_profile_setup_screen.dart) | Avatar upload ring, relationship date picker, anniversary badge, intimate personalization. |
| **06** | **Partner Invitation**| [`lib/screens/06_partner_invitation_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/06_partner_invitation_screen.dart) | Unique pairing code generator, copyable deep link, waiting resonance animation. |
| **07** | **Pairing Confirmation**| [`lib/screens/07_pairing_confirmation_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/07_pairing_confirmation_screen.dart) | Intertwined rings resonance, dual avatar connection, celebratory transition into sanctuary. |
| **08** | **Home Dashboard** | [`lib/screens/08_home_dashboard_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/08_home_dashboard_screen.dart) | Daily intimacy question, live partner presence bubble, heart poke action, timeline memory cards. |
| **09** | **Chat** | [`lib/screens/09_chat_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/09_chat_screen.dart) | Private two-person messaging, voice note waveform player, shared photo bubbles, typing heartbeat. |
| **10** | **Together** | [`lib/screens/10_together_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/10_together_screen.dart) | Synchronized breathing sanctuary, haptic presence ping, live mutual heartbeat pulse. |
| **11** | **Memories** | [`lib/screens/11_memories_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/11_memories_screen.dart) | Memory scrapbook grid, month filters, anniversary counter, milestone cards with tags. |
| **12** | **Profile** | [`lib/screens/12_profile_screen.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/screens/12_profile_screen.dart) | Partner relationship card, privacy controls, biometric security lock, shared space settings. |

---

## 🎨 Design System Components

The design system implementation is organized cleanly under [`lib/theme/`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/theme) and [`lib/widgets/`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/widgets):

- **Colors** ([`app_colors.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/theme/app_colors.dart)): Deep Burgundy (`#5B1425`), Soft Gold (`#C89D5C`), Warm Cream / Parchment surfaces (`#FAF8F5`), Charcoal text (`#1C1B1F`).
- **Typography** ([`app_typography.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/theme/app_typography.dart)): High-contrast serif headlines with clean, readable sans-serif body styles.
- **Tokens** ([`app_tokens.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/theme/app_tokens.dart)): Precise spacing scale, border radiuses, and multi-elevation soft shadows.
- **Custom Brand Geometry** ([`couplion_mark.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/widgets/couplion_mark.dart)): Mathematical canvas implementation of the interlocking Vesica Piscis rings mark with smooth tween interpolation.
- **Micro-interactions** ([`ambient_glow.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/widgets/ambient_glow.dart), [`presence_indicators.dart`](file:///Users/matinarslan/Downloads/stitch_couplion_mobile_app_experience/couplion_app/lib/widgets/presence_indicators.dart)): Breathing ambient glow effects and pulsing presence dots.

---

## 🚀 How to Run the App

### 1. Run in iOS Simulator
```bash
# List available simulators
xcrun simctl list devices available

# Boot an iOS Simulator (e.g. iPhone 15 Pro)
open -a Simulator

# Run Couplion on the simulator
flutter run -d ios
```

### 2. Run on macOS Desktop
```bash
flutter run -d macos
```

### 3. Run in Chrome (Web)
```bash
flutter run -d chrome
```

### 4. Run on Android Emulator or Device
```bash
flutter run -d android
```

---

## 🧭 Interactive Flow & Screen Switcher

The app includes both the standard natural user flow (Splash ➡️ Onboarding ➡️ Auth ➡️ Pairing ➡️ Sanctuary Tab Shell) as well as an instant **Screen Navigator Floating Pill** (`Screens` button at the bottom right) allowing immediate preview and navigation to any of the 12 screens during design reviews.

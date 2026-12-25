# App Store and Play Store Release Checklist

## Product readiness
- [ ] Core journeys complete: onboarding, auth, pairing, Home, chat, daily question, milestones and approved Together scope.
- [ ] No placeholder/demo data in production.
- [ ] Support/contact route available.
- [ ] Account deletion accessible in-app where required.
- [ ] Restore purchases works.

## iOS
- [ ] Bundle ID, signing, provisioning and capabilities verified.
- [ ] Sign in with Apple implemented if third-party sign-in options trigger requirement.
- [ ] APNs configured per environment.
- [ ] Privacy manifest and required-reason API declarations reviewed.
- [ ] App privacy nutrition labels accurate.
- [ ] Screenshots, app icon, subtitle, description and age rating ready.
- [ ] TestFlight device testing and review notes prepared.

## Android
- [ ] Application ID, signing and Play App Signing configured.
- [ ] FCM configured.
- [ ] Data Safety form accurate.
- [ ] Target SDK and permission declarations current.
- [ ] Internal/closed testing completed.
- [ ] Store listing, screenshots, icon and content rating ready.

## Billing
- [ ] Products/prices localized and approved.
- [ ] Store purchase, cancellation, expiry, refund and restore tested.
- [ ] Subscription terms and renewal disclosure visible.
- [ ] Backend webhook validation and idempotency tested.

## Release operations
- [ ] Production environment secrets secured.
- [ ] Monitoring and crash alerts active.
- [ ] Database backups and restore procedure tested.
- [ ] Rollback/kill-switch plan documented.
- [ ] Support and incident owner assigned.

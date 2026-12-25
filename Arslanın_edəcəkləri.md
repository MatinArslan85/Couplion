# Arslanın edəcəkləri

Bu fayl yalnız **sənin** edə biləcəyin işlərdir (hesablar, parollar, dashboard). Mən bunları edə bilmirəm, çünki açarlar sənindir və Git-ə/koda düşməməlidir.

Hər mərhələni sıra ilə et. Bitirdikdə qutunu `[x]` et.

**Layihə:** Supabase "Couplion-dev" (ref: `mzfzlulzutxwzlhgohbq`). Digər layihə "Finovo" ayrıdır, ona toxunma.

> Vacib: Heç bir açarı, şifrəni, `.p8` faylını mənə çatda, Git-ə və ya kodun içinə yazma. Yalnız Supabase Secrets-ə və ya Vault-a yaz.

---

## Mərhələ 1 — Supabase giriş (Auth) ayarları (~15 dəq)

Supabase Dashboard → Couplion-dev → **Authentication**.

- [ ] **1.1 Sızmış parol qoruması.** Authentication → Sign In / Providers (və ya Policies) → "Leaked password protection" → **Aç**. Bu, internetdə sızmış parolların istifadəsini qadağan edir.
- [ ] **1.2 Email təsdiqi.** Authentication → Sign In / Providers → Email → "Confirm email".
  - İndi sınaq üçün **söndürülü** ola bilər. App Store-a çıxmazdan əvvəl **aç**.
- [ ] **1.3 Öz SMTP-n.** Authentication → Emails → SMTP Settings → öz email xidmətini qoş (məs. Resend, Postmark, SendGrid). Daxili Supabase email-i yalnız sınaq üçündür, saatda çox az məktub göndərir.
- [ ] **1.4 Apple ilə giriş.** Authentication → Sign In / Providers → **Apple** → Enable.
  - "Client IDs" xanasına yaz: `com.arslab.Couplion`
  - Yalnız iOS tətbiqi üçün Services ID və ya gizli açar lazım deyil.
- [ ] **1.5 Yoxlama.** Dashboard → Advisors → Security. "Leaked password" xəbərdarlığı yox olmalıdır.

---

## Mərhələ 2 — Apple Developer hesabı (~20 dəq)

developer.apple.com → Certificates, Identifiers & Profiles.

- [ ] **2.1** Identifiers → `com.arslab.Couplion` → **Push Notifications** və **Sign in with Apple** capability-lərini işarələ → Save.
- [ ] **2.2 Push açarı (.p8).** Keys → "+" → ad ver → **Apple Push Notifications service (APNs)** işarələ → Continue → Register → **Download**.
  - `.p8` faylı **yalnız bir dəfə** yüklənir. Təhlükəsiz yerdə saxla (parol meneceri). Git-ə qoyma.
  - **Key ID**-ni (10 simvol) yaz.
- [ ] **2.3 Team ID.** Hesab səhifəsində (Membership details) **Team ID**-ni yaz.

---

## Mərhələ 3 — Push bildirişləri üçün Supabase secrets (~15 dəq)

Əvvəlcə təsadüfi uzun bir şifrə düzəlt. Terminalda:

```
openssl rand -hex 32
```

Çıxan sətri kopyala. Bu **PUSH_SHARED_SECRET**-dir.

- [ ] **3.1** Supabase Dashboard → **Edge Functions → Secrets** → bu açarları əlavə et:

| Ad | Dəyər |
|---|---|
| `PUSH_SHARED_SECRET` | yuxarıdakı təsadüfi sətir |
| `APNS_KEY_ID` | 2.2-dəki Key ID |
| `APNS_TEAM_ID` | 2.3-dəki Team ID |
| `APNS_PRIVATE_KEY` | `.p8` faylının **bütün** məzmunu (`-----BEGIN PRIVATE KEY-----` ilə başlayıb `END`-ə qədər) |
| `APNS_BUNDLE_ID` | `com.arslab.Couplion` |
| `APNS_ENV` | `sandbox` (sınaq), sonra `production` |

- [ ] **3.2 Vault-a eyni şifrəni yaz.** Dashboard → SQL Editor → bunu işlət (`<...>` yerinə **eyni** `PUSH_SHARED_SECRET`):

```sql
select vault.create_secret('<PUSH_SHARED_SECRET-in dəyəri>', 'push_shared_secret');
```

- [ ] **3.3 Qeyd.** Bu mərhələ bitəndə server tərəfdə push hazır olur. Tətbiqdə push icazəsi və cihaz tokeni hələ yazılmayıb. Bunu mən edəcəm (Mərhələ 8-ə bax).

---

## Mərhələ 4 — Yetim fayl təmizləyicisi (~5 dəq)

Hər gecə istifadə olunmayan şəkil/video fayllarını silir.

- [ ] **4.1** Başqa təsadüfi sətir düzəlt: `openssl rand -hex 32`
- [ ] **4.2** Edge Functions → Secrets → `JANITOR_SECRET` = bu sətir.
- [ ] **4.3** SQL Editor:

```sql
select vault.create_secret('<JANITOR_SECRET-in dəyəri>', 'janitor_secret');
```

---

## Mərhələ 5 — App Store Connect: abunə (~40 dəq)

appstoreconnect.com → My Apps → Couplion (yoxdursa, əvvəlcə "+" ilə tətbiqi yarat, bundle id `com.arslab.Couplion`).

- [ ] **5.1 Banking/Tax.** Agreements, Tax, and Banking bölməsində ödəniş müqaviləsini və bank məlumatlarını doldur (bu olmasa abunə satmaq olmur).
- [ ] **5.2 Abunə qrupu.** Monetization → Subscriptions → "Create Subscription Group" (məs. "Couplion Premium").
- [ ] **5.3 Məhsullar.** Qrupun içində aylıq və illik abunə yarat. Hər birinin **Product ID**-sini yaz (məs. `couplion.premium.monthly`, `couplion.premium.yearly`). Qiymət, ad və təsviri doldur.
- [ ] **5.4 Server bildirişləri URL.** App Information → **App Store Server Notifications** → URL (Version 2) → həm Production, həm Sandbox üçün bunu yaz:

```
https://mzfzlulzutxwzlhgohbq.supabase.co/functions/v1/app-store-notifications
```

- [ ] **5.5 Apple ID.** App Information-da tətbiqin rəqəmli **Apple ID**-sini yaz.
- [ ] **5.6 Supabase secrets** (Edge Functions → Secrets):

| Ad | Dəyər |
|---|---|
| `PREMIUM_PRODUCT_IDS` | `couplion.premium.monthly,couplion.premium.yearly` (öz Product ID-lərin, vergüllə) |
| `APPLE_BUNDLE_ID` | `com.arslab.Couplion` |
| `APPLE_ENVIRONMENT` | sınaq üçün `sandbox`; canlıya çıxanda `production,sandbox` |
| `APPLE_APP_ID` | 5.5-dəki rəqəm (`production` üçün mütləqdir) |

- [ ] **5.7 Sandbox sınaq hesabı.** App Store Connect → Users and Access → Sandbox → yeni test istifadəçisi yarat. Real alış sınağı üçün lazım olacaq (Mərhələ 9).

---

## Mərhələ 6 — Canlı (production) üçün ayrı layihə (~30 dəq)

İndi yalnız **Couplion-dev** var. Real istifadəçilərə çıxmazdan əvvəl:

- [ ] **6.1** Supabase-də yeni layihə yarat: **Couplion-prod** (eyni region, eu-central-1 məsləhətdir).
- [ ] **6.2** Yeni layihəyə `supabase/migrations/` qovluğundakı faylları **nömrə sırası ilə** (0001 → 0017) tətbiq et. İstəsən bunu mən edərəm, sadəcə de.
- [ ] **6.3** Mərhələ 1, 3, 4, 5-i prod layihə üçün **təkrar et** (yeni təsadüfi şifrələrlə, dev ilə eyni şifrə işlətmə).
- [ ] **6.4** Settings → Database → **Backups**: ödənişli planda **Point-in-Time Recovery** aç. Geri qaytarma imkanı olmadan canlıya çıxma.
- [ ] **6.5** Tətbiqdə `AppConfig.swift`-dəki URL və publishable açar prod layihəyə keçirilməlidir (mən edərəm, prod layihə hazır olanda xəbər ver).

---

## Mərhələ 7 — Hüquqi sənədlər (~bir neçə gün)

Mən bunları yazmıram, çünki hüquqi mətn peşəkar baxış tələb edir.

- [ ] **7.1** Hüquqşünasla **Privacy Policy** (Məxfilik Siyasəti) və **Terms of Use** hazırla. Mütləq daxil olmalıdır:
  - Mesajlar və fotolar serverdə saxlanılır və **end-to-end şifrəli deyil**.
  - Hesab silinəndə 30 gün möhlət, sonra şəxsi məlumat silinir. Paylaşılan mesajlar partnyorda "Deleted user" adı ilə qalır.
  - İstifadəçi öz məlumatını JSON olaraq ixrac edə bilər.
  - Şikayət (report) necə baxılır.
  - 18+ məzmun və yaş siyasəti.
- [ ] **7.2** Hazır sənədləri veb ünvanında yerləşdir (App Store Connect üçün URL tələb olunur).
- [ ] **7.3** App Store Connect → App Privacy bölməsində hansı məlumatı topladığını düzgün doldur (email, ad, mesajlar, şəkillər, istifadə məlumatı).

---

## Mərhələ 8 — Mənə de ki, davam edim (tətbiq kodu)

Server hazırdır. Bu işləri mən edirəm, sənin icazəni gözləyirəm:

- [ ] Push icazəsi və cihaz tokeninin qeydiyyatı (Xcode-da Push capability).
- [ ] StoreKit ilə alış axını (Premium satın alma düyməsi) və `verify-purchase` ilə birləşməsi.
- [ ] Nərd gedişlərinin server doğrulaması.
- [ ] Info.plist mikrofon mətninin tərcüməsi.

Hazır olanda sadəcə yaz: "Mərhələ 8-ə başla".

---

## Mərhələ 9 — Son sınaqlar (iki iPhone ilə)

Bunlar mən real cihazda edə bilmədiyim sınaqlardır.

- [ ] **9.1** İki telefonda iki ayrı hesabla qoşul (cütlük yarat). Mesaj, şəkil, səsli mesaj, oyun göndər.
- [ ] **9.2** Push: bir telefon fon rejimində olanda digərindən mesaj yaz. Bildiriş gəlməlidir, **mətn görünməməlidir**.
- [ ] **9.3** Sandbox hesabı ilə Premium al. İkinci telefonda da Premium açılmalıdır.
- [ ] **9.4** Hesab silmə: Profile → Delete account → tarix görünür → "Cancel deletion" işləyir.
- [ ] **9.5** Məlumat ixracı: Privacy & security → Prepare my data → fayl paylaş.
- [ ] **9.6** Dil dəyişmə: Profile → Language → 7 dilin hamısını bax, mətnlər düzgün görünürmü (tərcümələri bilən biri oxusun).
- [ ] **9.7** TestFlight-a yüklə, 2–3 yaxın adama ver.

---

## Əgər nəsə səhv getsə

- Edge Function işləmir → Dashboard → Edge Functions → həmin funksiya → **Logs**.
- Secret yazdın, amma funksiya "SERVER_NOT_CONFIGURED" deyir → ad səhvdir və ya boşluq qalıb; adı dəqiq yoxla.
- Başqa sual olsa: bu faylın hansı bəndində ilişdiyini yaz, mən kömək edərəm.

## Əsas qayda

Gizli açarları (`.p8`, `PUSH_SHARED_SECRET`, `JANITOR_SECRET`, service_role) **heç vaxt** çata, Git-ə, ekran görüntüsünə və koda qoyma.

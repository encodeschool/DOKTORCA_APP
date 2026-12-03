# Google Play Console – every field, ready to paste

Replace the `TODO` values before submitting.

## Main store listing
| Field | Value |
|---|---|
| App name (max 30) | `Salomat – Family Health` (uz: `Salomat – Oila salomatligi`, ru: `Salomat – здоровье семьи`) |
| Short description (max 80) | `listing/en-US/short_description.txt` |
| Full description (max 4000) | `listing/en-US/full_description.txt` |
| App icon (512×512 PNG) | `graphics/icon_512.png` |
| Feature graphic (1024×500) | `graphics/feature_graphic_1024x500.png` |
| Phone screenshots (2–8) | `graphics/screenshots/01…06_*.png` (1080×1920) |
| Promo banner (extra marketing) | `graphics/promo_banner_1920x1080.png` |
| Default language | English (United States) – `en-US`; add Russian `ru-RU` and Uzbek `uz` |

## App details
| Field | Value |
|---|---|
| App or game | App |
| Free or paid | Free |
| Category | **Medical** (alternative: Health & Fitness) |
| Tags | Medical, Health & Fitness, Parenting (choose up to 5 offered by the console) |
| Contact email | TODO (public) |
| Website | TODO |
| Phone | optional |
| Privacy policy URL | TODO – host `docs/PRIVACY_POLICY.md` as a web page |
| Package name | `uz.salomat.health` |

## App content declarations
| Declaration | Suggested answer |
|---|---|
| Ads | No ads |
| In-app purchases | None. Doctor, lab and pharmacy payments are for real-world services |
| Target audience | 18 and over (children's profiles are created and managed by an adult) |
| Content rating (IARC) | Category "Utility/Reference". No violence, sexual content, gambling or user-to-user public content. Expect rating for Everyone |
| Health apps declaration | Required. Select "Medical" and "Health and Fitness (medical records)". State that the app is not a diagnostic device |
| Data safety | See table below |
| News app / COVID-19 / Government | No |
| Financial features | No (payments are provider-hosted, added in phase 3) |

### Data safety (collected, encrypted in transit, deletable on request)
| Data | Purpose | Shared with third parties |
|---|---|---|
| Name, email, phone | Account | No |
| Approximate and precise location | Find nearby doctors (optional) | No |
| Health info and medical records | App functionality | Only with doctors/labs the user authorises |
| Photos / files (medical documents) | App functionality | Only with authorised providers |
| Messages (doctor chat) | App functionality | Only with the doctor in the conversation |
| App activity, crash logs | Analytics, stability | No |

## Permissions to justify
`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` (nearest doctors, runtime prompt with explanation), `INTERNET`. Phone calls to the emergency number use the system dialer (no CALL_PHONE permission). Add `POST_NOTIFICATIONS` when push is added; `CAMERA` and `RECORD_AUDIO` arrive with video consultations.

## App access (for reviewers)
Create a reviewer account on your production server (register in the app) and enter its email and password here. In development the seeded account is `demo@salomat.dev` (password from `DEV_SEED_PASSWORD`). Do not enable the `dev` profile in production.

## Release
- Release name: `0.1.0 (1)`
- Release notes (en-US): `First release: find doctors near you on a map and book appointments.`
- Countries: Uzbekistan first, then add others.

## Before you publish
1. Replace the mock-up screenshots with real device screenshots once the screens exist. Play requires screenshots to show the real app.
2. Remove any feature from the description that is not in the build you upload (see roadmap in README).
3. Complete the Health apps declaration and publish a privacy policy URL.

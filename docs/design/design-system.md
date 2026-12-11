# Design system — Payım

Source: the design canvas "Payım – Uygulama Tasarımı".
Screen HTML references are in `docs/design/screens/` — they are the exact layout
reference (sizes, paddings, radii, colors). They are HTML mockups, NOT code to copy:
rebuild each one as Flutter widgets.

## Colors
| Token | Hex | Use |
|---|---|---|
| primary | #0E7A5F | buttons, income, active nav, balance card |
| primaryDark | #0A5C47 | pressed state, text on light green |
| primarySoft | #E3F2EC | chips, highlighted backgrounds |
| warning | #E8772E | spending alerts (fills only) |
| warningText | #B85410 | warning text on white |
| warningSoft | #FCEBDD | warning banner background |
| danger | #C2362B | limit exceeded, debts |
| dangerSoft | #FBE4E2 | background of a "you owe" pill (Ortak Ev: "-₺120"; text #A12A20) |
| background | #F6F7F5 | screen background |
| surface | #FFFFFF | cards |
| border | #E3E8E5 | card borders |
| inputBorder | #D5DDD9 | input borders |
| divider | #EEF1EF | list dividers |
| textPrimary | #12201B | headings, numbers |
| textSecondary | #5B6B65 | labels, secondary text |
| scanBackground | #0F1714 | Fiş tara (camera) page |
| scanSurface | #1B2621 | Fiş tara preview area |
| scanAccent | #3DDC97 | Fiş tara corner brackets, scan line |
| scanHint | #C9D3CF | Fiş tara hint text |
| scanButton | #FFFFFF at 12 % | Fiş tara buttons |
| scanDim | #000000 at 40 % | over the photo being read |

### Category colors (background / text)
| Category | Background | Text |
|---|---|---|
| Market | #E3F2EC | #0A5C47 |
| Fatura | #E4ECF7 | #1F4F8A |
| Kira | #F3E8DA | #7A4A12 |
| Yeme-İçme | #FCEBDD | #9A4A12 |
| Ulaşım / Kişisel bakım | #ECE7F6 | #4B3A8A |
| Temizlik | #E2F1F4 | #1D5C66 |
| Eğlence | #FBE7EF | #8A2E5C |

## Typography (Google Fonts)
- **Space Grotesk** (500/600/700): headings, all money amounts
- **Inter** (400/500/600/700): body text, labels, buttons
- Sizes: big amount 40, screen title 26, section title 16–18, body 15, label 13, small 11–12

## Shape and spacing
- Screen padding: 20 horizontal, 56 top
- Card radius 18–20, button radius 16, chip radius 999 (pill), icon tile radius 12
- Primary button height 54; inputs 48–52; minimum touch target 44
- Cards: white, 1px border #E3E8E5, no heavy shadows
- Merchant logo tile (known chains): same size and radius 12 as the icon tile, white with the 1px card border; the text badge replaces it while loading or offline

## Navigation
Bottom bar with 5 items: Ana Sayfa · Geçmiş · (+ center button: Gider ekle) · Ortak Ev · Rapor

## Screens (file → route)
| File | Screen |
|---|---|
| Onboarding.dc.html | Karşılama |
| Login.dc.html | Giriş |
| Home.dc.html | Ana Sayfa |
| AddExpense.dc.html | Gider Ekle |
| Scan.dc.html | Fiş Tarama (camera) |
| ScanResult.dc.html | Tarama Sonucu (items, category, mine/shared) |
| History.dc.html | Harcama Geçmişi |
| Bills.dc.html | Faturalar ve Sabit Giderler |
| Budget.dc.html | Bütçe Limitleri |
| Groups.dc.html | Ortak Ev – Gruplar |
| GroupDetail.dc.html | Grup Detayı ve Hesaplaşma |
| BankAlert.dc.html | Banka Mesajı / Duplicate detection sheet |
| Report.dc.html | Aylık Rapor (AI) |
| Profile.dc.html | Profil ve Ayarlar |
| Main.dc.html | Design system overview |

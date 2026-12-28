# Mousumi HRM Android App: সম্পূর্ণ প্ল্যান (UI/UX সহ)

তারিখ: ২৮ ডিসেম্বর ২০২৬ · ভিত্তি: `main` branch, commit `e366404`

এই ফাইল একাই পড়ে পুরো ছবি পাওয়া যাবে। বিস্তারিত task-এর status আগের মতোই [05-TASK-CHECKLIST.md](05-TASK-CHECKLIST.md)-এ থাকবে।

---

## ১. উত্তর: সম্ভব কি?

**হ্যাঁ, সম্ভব। শূন্য থেকে শুরু করতে হবে না।** Project-এ ইতোমধ্যে আছে:

- `mobile/`: Flutter app (version 1.0.6+7)
- `routes/api_v1.php`: ৫৩টি mobile API route
- `app/Services/Mobile/`: ১১টি mobile service

Website-এর `routes/web/`-এ প্রায় ৯৩৭টি route declaration আছে। তাই app-এ এখন website-এর একটি ছোট অংশ আছে, মূলত কর্মীর নিজের কাজ ও কিছু approval।

| প্রশ্ন | উত্তর |
| --- | --- |
| Branch login? | হ্যাঁ। API ও login screen আছে (branch + PIN) |
| যার যে role, সেই permission? | হ্যাঁ। Server থেকে permission আসে, কিন্তু app-এর menu এখনো তা ব্যবহার করে না |
| সব approval? | হ্যাঁ। এখন ৪ ধরনের আছে, তার মধ্যে কয়েকটি অসম্পূর্ণ (অংশ ২) |
| Website-এর সব module? | হ্যাঁ, **Report module ছাড়া**, ধাপে ধাপে। Training ও Store website-এই তৈরি নেই, তাই app-এও আসবে না |
| Offline approval বা টাকা posting? | না। ইচ্ছাকৃতভাবে শুধু online, যাতে double entry না হয় |

**মূল নিয়ম:** হিসাব, permission ও workflow সবসময় Laravel server-এ চলবে। App শুধু দেখাবে ও অনুরোধ পাঠাবে।

---

## ২. বর্তমান অবস্থা: যা আগে ঠিক করতে হবে

Code পড়ে পাওয়া। Server চালিয়ে যাচাই করা হয়নি (`.env`, `vendor/` নেই)।

### ২.১ জরুরি (নতুন feature-এর আগে)

| ID | সমস্যা | কোথায় | সমাধান |
| --- | --- | --- | --- |
| G1 | **Leave approval-এ app website-এর চেয়ে শিথিল।** Website শুধু নির্ধারিত tier-এর approver-কে দেয়। App-এ `leave-applications.approve` আছে ও কর্মী নিজের scope-এ, এমন যে কেউ approve করতে পারে | `MobileLeaveService::canReview` বনাম `LeaveApplicationController::canApproveApplication` | Tier logic একটি shared service-এ নিয়ে দুই জায়গায় ব্যবহার |
| G2 | **Movement complete করলে** log book তৈরি হয় না, official movement-এর attendance update হয় না, notification যায় না | `MobileMovementService::complete` | Website-এর complete logic shared service-এ আনা, meter reading form যোগ |
| G3 | **Motorcycle loan approve হবে না।** Accounts ধাপে অনুমোদিত amount ও disbursement date লাগে, app পাঠায় না। BM/RM/ZM/HR/ED ধাপের recommendation-ও app-এ আসে না | `MobileApprovalsService::actLoan`, `reviewTasks` | আলাদা recommendation API + form |
| G4 | **Loan action-এ নিজের আবেদন আটকানো নেই।** List থেকে লুকানো হয়, কিন্তু সরাসরি API call-এ check নেই | `MobileApprovalsService::actLoan` | Action-এও self-approval বন্ধ |
| G5 | `employees.view` থাকলে **যেকোনো কর্মীর detail** দেখা যায়, branch scope check নেই। Movement detail-ও একই | `MobileEmployeeService::show`, `MobileMovementService::canView` | `OrganogramAccessService` দিয়ে scope check |
| G6 | **Fine lock দুই জায়গায় মেলে না।** API `rejected` payment-এ lock করে, bootstrap করে না। Absent resolution ধাপও app-এ নেই | `EnsureApiMovementFinePaid`, `User::activeMovementPenalty` | দুটোই `MovementFineGate` ব্যবহার করবে |
| G7 | Release build **debug key** দিয়ে sign হয়, cleartext HTTP চালু, আর **staging flavor production URL-এ যায়** | `build.gradle`, `AndroidManifest.xml`, `app_environment.dart` | Release keystore, HTTPS only, আলাদা staging URL |

### ২.২ Build সমস্যা (test করে নিশ্চিত)

এই PC-র Flutter 3.50.4-এ app **compile হয় না**। কারণ `mousumi_theme.dart`-এ ২টি error:

1. `CardTheme` → `CardThemeData` করতে হবে
2. `CupertinoPageTransitionsBuilder`-এর জন্য `cupertino.dart` import লাগবে

আলাদা copy-তে এই ২টি বদলে `flutter test` pass করেছে (test মাত্র ১টি)। **Android build এখনো পরীক্ষা হয়নি**, কারণ Android SDK নেই। Gradle 8.3, Android plugin 8.1.0 ও Kotlin 1.8.22 পুরোনো, এগুলোও সম্ভবত upgrade লাগবে।

### ২.৩ অসম্পূর্ণ অংশ

- Appraisal: forward ও ED decision আছে; **send back** ও **HR verify** নেই
- Resignation, final clearance, HR approval, asset disposal ও penalty verification app-এ নেই
- Document শুধু তালিকা (সর্বশেষ ৫০টি), খোলা বা download করা যায় না
- Push notification নেই
- Work menu সবার জন্য একই; HR, admin, report ও inventory app-এ block করা
- `Mousumi-HRM-release.apk` (২৫ MB) git-এ আছে, সরানো উচিত

---

## ৩. Login ও role

### ৩.১ দুই ধরনের login

| | Staff | Branch |
| --- | --- | --- |
| পরিচয় | Username বা email + password | Branch নির্বাচন + PIN |
| কার জন্য | সব কর্মী ও কর্মকর্তা | শাখার shared device |
| নিজের হাজিরা/movement | পারবে | পারবে না (ব্যক্তিগত নয়) |
| Password বদল | App থেকে | Admin PIN বদলাবে |
| Session | ৩০ দিন, এরপর আবার login | একই; app বন্ধ হলে PIN lock (নতুন) |

### ৩.২ Permission যেভাবে কাজ করবে

```text
Login → server: role + permission + blocked section + scope
          │
          ├─ Menu:   শুধু অনুমোদিত module
          ├─ List:   শুধু নিজের scope-এর data
          ├─ Button: শুধু allowed_actions-এ যা আছে
          └─ Submit: server আবার check করে (চূড়ান্ত)
```

- Button লুকানো নিরাপত্তা নয়। প্রতিটি request-এ server check করবে।
- Role-এর নাম দেখে app সিদ্ধান্ত নেবে না। Admin panel-এ role বদলালে app নিজে থেকে মিলবে।
- একাধিক role থাকলে permission যোগ হবে, তবে blocked section ও payroll block বহাল থাকবে।

### ৩.৩ কোন role কী পাবে

`config/default_roles.php` অনুযায়ী। Admin panel-এ বদলানো থাকলে সেটিই কার্যকর।

| Role | Data scope | App-এ মূল কাজ |
| --- | --- | --- |
| Employee | নিজের | হাজিরা, ছুটি, movement, log book, payslip, loan, PF |
| Branch Account | নিজের শাখা | হাজিরা দেখা, stock, asset, ছুটির তালিকা |
| Team Leader | নিজের দল | ছুটি ও movement |
| Branch Manager | নিজের শাখা | ছুটি, হাজিরা, appraisal শুরু, clearance শুরু, asset, inventory |
| Regional Manager | অঞ্চলের শাখা | ছুটি, log book, appraisal review |
| Zonal Manager | জোনের শাখা | ছুটি, log book, appraisal review |
| Assistant Director / Director (MF) | Microfinance শাখা | Log book, transfer, appraisal, resignation |
| Department Head | নিজের বিভাগ (HO) | ছুটি, movement, document; payroll/loan/fund বন্ধ |
| Executive Director | সব | চূড়ান্ত অনুমোদন |
| HR Admin / HR Manager | সব কর্মী | HR lifecycle, verify, ছুটি balance |
| HR Assistant | সব কর্মী | Data entry, approval নয় |
| Leave / Attendance Manager | অনুমোদিত কর্মী | নিজ নিজ desk |
| Accountant | হিসাব module | Loan, staff fund, asset, inventory, clearance হিসাব |
| Administrator | তদারকি | প্রধানত read-only |
| Visitor | সব | শুধু দেখা, কোনো পরিবর্তন নয় |
| Super Admin | সব | সবকিছু + user ও role |

---

## ৪. সব approval এক জায়গায়

Website-এর workflow code থেকে নেওয়া। App এই ক্রম hardcode করবে না, server যা বলবে তাই দেখাবে।

| Approval | ধাপ | App-এ এখন |
| --- | --- | --- |
| Leave | Configured tier-এর approver → সিদ্ধান্ত। ED নিজের visibility-তে যেকোনো pending অনুমোদন করতে পারেন | আছে, G1 ঠিক করতে হবে |
| Movement | নতুন movement সরাসরি active হয়। Approve/reject শুধু `pending` record-এর জন্য | তালিকা আছে |
| Log book payment | Recommend → approve। Staff: RM (accountant হলে ZM); BM: Assistant Director; RM/ZM: Director; HO ও director স্তর: ED | আছে |
| Promotion, confirmation, probation increment, trainee appraisal | BM → RM → ZM → Director (accountant হলে Director F&A) → HR verify → ED | আংশিক |
| Resignation (field) | Supervisor → RM → ZM → Director → HR → ED | নেই |
| Resignation (head office) | Department Head → HR → ED | নেই |
| Motorcycle loan (field) | BM → RM → ZM → HR → ED → Accounts | নেই (G3) |
| Motorcycle loan (head office) | Department Head → HR → ED → Accounts | নেই (G3) |
| PF loan | HR review → approved → disburse | আংশিক |
| Final clearance | Field → HR → Accounts → Director F&A → ED → Disbursement | নেই |
| Transfer, confirmation, promotion, demotion, separation | Approve/reject | নেই |
| Movement penalty | Payment যাচাই → approve/reject | নেই |
| Asset disposal | Request → approve/reject | নেই |

আবেদনকারীর পদ অনুযায়ী শুরুর কিছু ধাপ বাদ যায়। যেমন RM-এর motorcycle loan ZM থেকে শুরু হয়।

**সব approval-এর সাধারণ নিয়ম**

1. নিজের আবেদন নিজে approve করা যাবে না। ED-র log book-এর মতো website-এ থাকা ব্যতিক্রম বহাল থাকবে।
2. Reject ও send back-এ কারণ বাধ্যতামূলক।
3. যেখানে signature লাগে, না থাকলে app থেকেই upload করা যাবে।
4. অন্য কেউ আগে সিদ্ধান্ত দিলে app জানাবে ও নতুন অবস্থা দেখাবে।
5. একই button দুবার চাপলেও একবারই কাজ হবে (idempotency key)।

---

## ৫. Module coverage

**Full** = website-এর সব কাজ · **Phone-first** = সব কাজ, ছোট screen-এর জন্য নতুন করে সাজানো

| Module | App-এ যা থাকবে | ধরন | Phase |
| --- | --- | --- | --- |
| Attendance (নিজের) | GPS check-in/out, ইতিহাস, মাসিক সারাংশ | Full | 1 |
| Leave | আবেদন, attachment, balance, approval, PDF | Full | 1 |
| Movement ও log book | তৈরি, complete, meter, payment, voucher | Full | 1 |
| Penalty | Payment reference, absent resolution | Full | 1 |
| Approval inbox | অংশ ৪-এর সব approval | Full | 2 |
| Notice, notification, push | তালিকা, attachment, সরাসরি screen খোলা | Full | 2 |
| Employee directory | Search, filter, profile, document | Full | 3 |
| Team attendance | দৈনিক/মাসিক, সংশোধন, branch summary | Full | 3 |
| HR lifecycle | Transfer, promotion, demotion, redesignation, separation, increment | Phone-first | 3 |
| Appraisal form | ৪ ধরনের form, score, draft, print | Phone-first | 3 |
| Resignation, final clearance | আবেদন থেকে disbursement | Phone-first | 3 |
| Organization, holiday | Branch, zone, region, department, holiday | Phone-first | 3 |
| Loan | নিজের loan, আবেদন, ledger, collection, rebate, disburse | Phone-first | 4 |
| Payroll | Payslip PDF, setup, process, post, bonus, bank advice | Phone-first | 4 |
| Staff fund | PF, gratuity, security fund, final payment | Phone-first | 4 |
| Fixed asset | Register, assign, transfer, maintenance, depreciation, disposal | Phone-first | 5 |
| Inventory | Stock in, disburse, ledger, recipient | Phone-first | 5 |
| Document center | Preview, download, upload | Full | 5 |
| Administration | User, role, session, activity log | Phone-first | 5 |
| Office map | শাখার map ও দিকনির্দেশনা | Full | 5 |

**Excel import** (কর্মী, security fund, asset): ফাইল upload ও preview app-এ হবে, তবে শত শত row সংশোধন computer-এ সুবিধাজনক।

**App-এ আসবে না:** Report module (২৮ ডিসেম্বর ২০২৬-এর সিদ্ধান্ত: payroll, PF, gratuity, loan, asset, HR, attendance, leave, movement-এর report website-এই থাকবে), Training ও Store (website-এ নেই), Artisan command page (নিরাপত্তা), ZKTeco ও MisLoan sync (server-এর কাজ)।

---

## ৬. UI/UX design

### ৬.১ নীতি

1. **আজকের কাজ আগে:** app খুলেই হাজিরা ও pending approval।
2. **৩ tap-এর মধ্যে** দৈনন্দিন যেকোনো কাজ।
3. **বাংলা আগে**, English বিকল্প। এখন মিশ্র আছে (Home, Tasks), এক ভাষায় আনতে হবে।
4. **যা করতে পারবে না, তা দেখাবে না।**
5. **রং একা নয়:** status-এ সবসময় icon ও লেখা।

### ৬.২ Design token

বর্তমান `design_system` package-এর রং বহাল থাকবে।

| Token | মান | ব্যবহার |
| --- | --- | --- |
| Primary | `#087F3E` | প্রধান button, active tab |
| Primary subtle | `#EAF6EE` | নির্বাচিত item, icon background |
| Secondary | `#155E75` | Link, তথ্য |
| Canvas / Surface | `#F6F8F7` / `#FFFFFF` | পেছন / card |
| Text | `#14261C` / `#526258` | প্রধান / সহায়ক |
| Border | `#D6E0D9` | Card, input |
| Success / Warning | `#166534` / `#92400E` | অনুমোদিত / অপেক্ষমাণ |
| Error / Info | `#B42318` / `#075985` | বাতিল / তথ্য |

- **Font:** Noto Sans Bengali। Title ২৪, section ২০, card title ১৮, body ১৬, সহায়ক ১৪, label ১২
- **Spacing:** ৪, ৮, ১২, ১৬, ২৪, ৩২ · **Radius:** button ১২, card ১৬, sheet ২৪
- **Touch:** ন্যূনতম ৪৮×৪৮, প্রধান button উচ্চতা ৫২
- **Dark mode:** Phase 6

### ৬.৩ Navigation

```text
┌──────────┬────────────┬──────────┬──────────┐
│   হোম    │  অনুমোদন ⑤ │  মডিউল   │   আমি    │
└──────────┴────────────┴──────────┴──────────┘
```

- **হোম:** role অনুযায়ী আলাদা
- **অনুমোদন:** approver-এর জন্য badge সহ; সাধারণ কর্মীর জন্য নাম হবে "আবেদন"
- **মডিউল:** শুধু অনুমোদিত module, search সহ
- **আমি:** profile, signature, notice, setting, logout
- Notification উপরের ডানে ঘণ্টায়। Tablet-এ menu বাঁ পাশে।

### ৬.৪ Login

```text
┌──────────────────────────────┐
│            [Logo]            │
│         মৌসুমী HRM           │
│  ┌────────────┬───────────┐  │
│  │ ● কর্মী    │   শাখা    │  │
│  └────────────┴───────────┘  │
│  ইউজারনেম বা ইমেইল           │
│  [__________________________]│
│  পাসওয়ার্ড               👁  │
│  [__________________________]│
│  [        লগইন করুন         ]│
│  পাসওয়ার্ড ভুলে গেছেন?      │
│  অফিস ম্যাপ দেখুন            │
└──────────────────────────────┘

শাখা tab:
  শাখা নির্বাচন  [🔍 নাম বা কোড]
  PIN            [ ● ● ● ● ]
```

ভুল হলে কোনটি ভুল তা বলা হবে না। বারবার ভুল হলে অপেক্ষার সময় দেখাবে। "পাসওয়ার্ড ভুলে গেছেন" আপাতত admin-এর সাথে যোগাযোগের তথ্য দেখাবে।

### ৬.৫ Home: তিন রকম

```text
কর্মী                    ম্যানেজার                শাখা account
┌─────────────────────┐ ┌─────────────────────┐ ┌─────────────────────┐
│ শুভ সকাল, রহিম   🔔 │ │ করিম · BM        🔔 │ │ সাভার শাখা       🔔 │
│ ┌─────────────────┐ │ │ ┌─────────────────┐ │ │ আজকের হাজিরা        │
│ │ আজকের হাজিরা    │ │ │ │ ৫টি অনুমোদন বাকি│ │ │ উপস্থিত ১২ · অনু ২  │
│ │ চেক-ইন হয়নি     │ │ │ │ ছুটি ৩ · লগ ২   │ │ │ ছুটিতে ১            │
│ │ [ চেক-ইন করুন ] │ │ │ │ [ এখন দেখুন ]   │ │ │                     │
│ └─────────────────┘ │ │ └─────────────────┘ │ │ [স্টক]    [অ্যাসেট] │
│ ছুটি বাকি ১২ দিন    │ │ নিজের হাজিরা [চেক-ইন]│ │ [ছুটি]    [নোটিশ]   │
│ [ছুটি]   [মুভমেন্ট] │ │ আমার দল আজ          │ │                     │
│ [পেস্লিপ] [ফান্ড]   │ │ উপস্থিত ১২ · ছুটি ১ │ │                     │
│ আমার আবেদন (১)      │ │ [মডিউল shortcut]    │ │ [ শাখা লক করুন ]    │
└─────────────────────┘ └─────────────────────┘ └─────────────────────┘
```

HR, Accountant ও ED একই ম্যানেজার layout পাবে, card ভিন্ন। যেমন Accountant-এর জন্য loan ও clearance।

### ৬.৬ Approval

```text
তালিকা                          বিস্তারিত
┌────────────────────────────┐ ┌────────────────────────────┐
│ অনুমোদন                    │ │ ← ছুটির আবেদন              │
│ [সব ৫][ছুটি ৩][লগ ২]       │ │ রহিম উদ্দিন · PIN 1234     │
│ 🔍 নাম বা PIN              │ │ সাভার শাখা       ⏳অপেক্ষায় │
│ ┌────────────────────────┐ │ │ ────────────────────────── │
│ │ রহিম উদ্দিন    ২ দিন আগে│ │ │ ধরন       নৈমিত্তিক        │
│ │ নৈমিত্তিক ছুটি · ২ দিন │ │ │ তারিখ     ৩–৪ জানুয়ারি     │
│ │ ৩–৪ জানু     ⏳অপেক্ষায় │ │ │ বাকি ছুটি ১২ দিন           │
│ └────────────────────────┘ │ │ কারণ      পারিবারিক কাজ    │
│ ┌────────────────────────┐ │ │ 📎 সংযুক্তি (১)            │
│ │ সালমা বেগম      আজ     │ │ │ ধাপ                        │
│ │ লগ বুক · ৳২,৪৫০        │ │ │ ✓ আবেদন      ১ জানু        │
│ │ ডিসেম্বর     ⏳অপেক্ষায় │ │ │ ● আপনার সিদ্ধান্ত          │
│ └────────────────────────┘ │ │ [ ফেরত ]     [ অনুমোদন ]   │
└────────────────────────────┘ └────────────────────────────┘
```

- **অনুমোদন** চাপলে নিচ থেকে নিশ্চিতকরণ sheet: সারাংশ, মন্তব্য, "নিশ্চিত করুন"
- Button-এর নাম কাজ অনুযায়ী: সুপারিশ, পরের ধাপে পাঠান, HR যাচাই, অর্থ প্রদান
- Swipe করে বা একসাথে অনেকগুলো approve নেই, যাতে ভুল না হয়

### ৬.৭ হাজিরা

```text
┌──────────────────────────────┐
│ ← হাজিরা                     │
│        ০৯:০২:১১              │
│   সোমবার, ২৮ ডিসেম্বর        │
│ 📍 সাভার শাখা                │
│    ✓ এলাকার ভেতরে · ১৮ মিটার │
│    GPS নির্ভুলতা ±১২ মিটার    │
│  [       চেক-ইন করুন        ]│
│ আজ:  চেক-ইন — · চেক-আউট —    │
│ এই মাস: উপস্থিত ২০ · বিলম্ব ২ │
└──────────────────────────────┘
```

| অবস্থা | বার্তা ও button |
| --- | --- |
| GPS বন্ধ | "লোকেশন চালু করুন" → [সেটিংস খুলুন] |
| এলাকার বাইরে | "শাখা থেকে ২৪০ মিটার দূরে আছেন" → [আবার দেখুন] |
| দুর্বল GPS | "খোলা জায়গায় গিয়ে আবার চেষ্টা করুন" |
| Device lock | "এই ফোনে আজ অন্য কর্মীর হাজিরা হয়েছে" |
| Network চলে গেলে | "জমা হয়েছে কি না যাচাই করছি" → server থেকে মিলিয়ে দেখাবে |

### ৬.৮ অন্যান্য মূল screen

| Screen | উপরে | মাঝে | নিচে |
| --- | --- | --- | --- |
| ছুটির আবেদন | বাকি ছুটি | ধরন, তারিখ, দিন, কারণ, file | [জমা দিন] |
| Movement শেষ | গন্তব্য, সময় | কাজের ফল, শুরু/শেষ meter, ব্যক্তিগত কিমি | [শেষ করুন] |
| Payslip | মাস, নিট বেতন (👁 ঢাকা) | আয়, কর্তন | [PDF] |
| Loan | বাকি টাকা, পরের কিস্তি | Ledger | [আবেদন] |
| Staff fund | PF, security fund, gratuity | Ledger | [Statement] |
| কর্মী profile | ছবি, নাম, পদ, PIN | Tab: তথ্য, চাকরি, document | Permission অনুযায়ী |
| Appraisal | ধাপ ২/৫ | এক screen-এ এক section, score | [খসড়া] [পরের ধাপ] |
| Penalty lock | কারণ, টাকা | bKash/Nagad তথ্য, transaction ID | [জমা দিন] [লগ আউট] |

বড় table phone-এ card হবে: মূল ৩টি তথ্য সামনে, বাকিটা tap করলে। পুরো table website-এ।

### ৬.৯ প্রতিটি screen-এর অবস্থা

Loading (skeleton) · খালি (কী করতে হবে সহ) · Error (আবার চেষ্টা) · Offline (শেষ update-এর সময়) · Permission নেই · জমা হচ্ছে (button বন্ধ) · সফল (receipt) · অন্য কেউ বদলেছে (reload)

### ৬.১০ Accessibility

২০০% বড় লেখা, TalkBack label, contrast ৪.৫:১, রোদে পড়ার উপযোগী হাজিরা screen, বাংলা যুক্তাক্ষর না কাটা।

---

## ৭. Technical design

```text
Flutter app ──HTTPS + token──► /api/v1 ──► Shared service ──► Database
Website     ──session────────► Web controller ──► ঐ একই service ─┘
```

**সবচেয়ে গুরুত্বপূর্ণ সিদ্ধান্ত:** এখন অনেক নিয়ম web controller-এর ভেতরে, আর mobile service-এ আলাদা copy। G1 ও G2 এভাবেই হয়েছে। প্রতিটি module-এ আগে logic shared service-এ যাবে, তারপর web ও app দুটোই তা ব্যবহার করবে।

| অংশ | সিদ্ধান্ত |
| --- | --- |
| Backend | বর্তমান Laravel 12 ও database |
| Login token | বর্তমান Sanctum, ৩০ দিন |
| App structure | বর্তমান ৪টি package বহাল |
| State ও route | Riverpod + go_router (এখন নেই, যোগ হবে) |
| Generic screen | List, detail, form ও approval-এর reusable screen; ১০০+ screen আলাদা করে লেখা এড়াতে |
| Push | Firebase Cloud Messaging |
| PDF | শুধু ব্যক্তিগত ও দাপ্তরিক কাগজ (payslip, ছুটি, voucher, নিজের statement, appraisal, clearance); server-এ তৈরি |
| টাকা | Decimal string; app কোনো হিসাব করবে না |
| Tasks API | এক endpoint, `allowed_actions` সহ |

### নতুন API group

`/approvals` · `/hr/*` · `/appraisals/*` · `/resignations/*` · `/clearances/*` · `/attendance/team` · `/loans/*` · `/payroll/*` · `/staff-fund/*` · `/assets/*` · `/inventory/*` · `/admin/*` · `/devices` (push token ও session)

### Security

- Release keystore repo-র বাইরে, backup সহ। **হারালে পুরোনো app update করা যাবে না।**
- এখনকার APK debug key-তে sign করা। Key বদলালে ব্যবহারকারীকে **একবার uninstall করে** নতুন app install করতে হবে।
- NID, bank ও signature-এর file এখন public disk-এ যায় কি না module ধরে দেখে private করতে হবে।
- Payslip ও loan screen-এ screenshot বন্ধ করার option।
- Payroll post ও role পরিবর্তনের আগে আবার password।

---

## ৮. কাজের phase

| Phase | কাজ | শেষ হয়েছে বুঝব যেভাবে |
| --- | --- | --- |
| **0. ভিত্তি** | Flutter 3.50 compile fix, Android build, local Laravel + test DB, G1–G7 | APK phone-এ চলে; প্রতিটি G-র test pass |
| **1. দৈনন্দিন কাজ** | নতুন UI ও navigation, role অনুযায়ী home/menu, হাজিরা, ছুটি, movement, log book, penalty, branch mode | কর্মী ও BM সারাদিনের কাজ app-এ করতে পারেন |
| **2. সব approval** | অংশ ৪-এর সব approval, signature upload, push | প্রতিটি chain শুরু থেকে শেষ পর্যন্ত website-এর সমান ফল দেয় |
| **3. HR** | Directory, team attendance, lifecycle, appraisal, resignation, clearance, organization | HR-এর test case pass |
| **4. টাকা** | Loan, payroll, staff fund | একই input-এ web ও app-এর হিসাব হুবহু এক |
| **5. বাকি module** | Asset, inventory, document, administration, map | Coverage তালিকায় কিছু বাদ নেই |
| **6. Release** | Dark mode, accessibility, সব role-এ test, pilot, release | Pilot-এর বড় সমস্যা বন্ধ |

প্রতিটি phase শেষে ব্যবহারযোগ্য APK পাওয়া যাবে।

### সময়

Claude Code দিয়ে code লেখা, test ও build মিলিয়ে সব phase-এ মোটামুটি **৪–৬ ঘণ্টা** কাজ। এটি আনুমানিক; Phase 0 শেষে ঠিক করা হবে। এর বাইরে লাগবে আপনার সিদ্ধান্ত, আসল phone-এ পরীক্ষা, কর্মীদের pilot ও (চাইলে) Play Store review।

[07-DELIVERY-DECISIONS.md](07-DELIVERY-DECISIONS.md)-এর ৯–১২+ মাসের হিসাব কয়েকজনের একটি team ধরে করা।

---

## ৯. Test

প্রতিটি module-এ:

1. **Role test:** যার অনুমতি আছে সে পারে; যার নেই সে সরাসরি API call-এও পারে না
2. **Scope test:** এক শাখার BM অন্য শাখার data পায় না
3. **Web মিল:** একই কাজ web ও app-এ একই database ফল দেয়
4. **দুবার চাপা:** double submit-এ একটিই entry
5. **Phone test:** ছোট screen, ধীর network, GPS বন্ধ, বড় লেখা

Test-এ production data নয়, আলাদা test database ব্যবহার হবে।

---

## ১০. শুরু করতে যা লাগবে

| জিনিস | অবস্থা |
| --- | --- |
| Flutter 3.50.4 | আছে |
| Android SDK / Android Studio | নেই; Google license-এ আপনার সম্মতি লাগবে |
| PHP, Composer, MySQL | এই PC-তে পাওয়া যায়নি |
| Test database | নাম, NID ও bank তথ্য মুছে ফেলা copy, বা নকল data |
| Staging server | থাকলে URL; না থাকলে local |
| Firebase project | Push-এর জন্য, Phase 2-এর আগে |

### আপনার সিদ্ধান্ত

| # | প্রশ্ন | প্রস্তাব |
| --- | --- | --- |
| 1 | App কীভাবে দেবেন? | আগে সরাসরি APK, pilot-এর পর Play Store |
| 2 | Payroll post, PF interest-এর মতো কাজ phone-এ থাকবে? | থাকবে, তবে শুধু অনুমোদিত role-এ ও আবার password দিয়ে |
| 3 | এক branch PIN একাধিক phone-এ চলবে? | চলবে, admin device তালিকা দেখে বন্ধ করতে পারবে |
| 4 | iPhone লাগবে? | এখন শুধু Android; code iOS-এর জন্যও প্রস্তুত থাকবে |

---

## ১১. পরের ধাপ

**Phase 0** দিয়ে শুরু। G1–G5 আগে, কারণ এগুলো permission ও data-র সঠিকতার সাথে জড়িত এবং app-টি production API-র সাথে যুক্ত হওয়ার জন্যই তৈরি।

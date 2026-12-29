# ATTENIX — Single-College Attendance System

Bilingual (**English** and **Tamil**) college attendance Android app and shared Python/Flask backend built from the ATTENIX Build Prompt and UI/UX Design Brief.

## Branding & Assets
- **Launcher Icon**: Abstract folded X with electric violet and mint on midnight navy (`#090B1F`), configured for all Android mipmap densities (`mdpi`–`xxxhdpi`), round icon, and adaptive icon with monochrome layer.
- **Full Brand Logo**: Matching symbol + `ATTENIX` typography with transparent background (`attenix_logo_light.png` and `attenix_logo_dark.png`).

## Repository Layout
```
attenix/
├── mobile/                 # Flutter & Dart Android app
│   ├── lib/
│   │   ├── data/           # Shared controller, fictional seed data, offline sync queue
│   │   ├── l10n/           # Bilingual English / Tamil strings
│   │   ├── models/         # Roles, sessions, rosters, requests, notifications, coverage
│   │   ├── screens/        # Sign-In, Faculty, Take Attendance, Student, Admin, Notifications
│   │   ├── theme/          # ATTENIX design tokens (Light & Dark themes)
│   │   └── widgets/        # DayOrderBadge, PeriodStrip, StatusChip, OfflineBanner, HeroSessionCard
│   └── test/               # Widget smoke test
├── server/                 # Python Flask API & admin console
│   ├── app/
│   │   ├── __init__.py     # App factory (/api/v1/health, auth, submissions, admin UI)
│   │   └── services/
│   │       └── attendance_engine.py  # Pure-Python domain rules engine
│   ├── requirements.txt    # Pinned dependencies
│   ├── .env.example        # Blank secrets template
│   └── render.yaml         # Render deployment blueprint
└── tests/
    └── test_acceptance.py  # Automated tests for all 15 acceptance cases
```

## Android App Highlights
- **6 Roles with Role-Specific Navigation (<= 5 tabs each)**:
  - **Student**: Home, Attendance, Academics, Requests, Profile
  - **Faculty**: Today, Classes, Diary, Reports, Profile
  - **Department Admin (HOD) / Coordinator (DC)**: Overview, Classes, Calendar, Reviews, More
  - **Principal**: Overview, Departments, Calendar, Reports, More
  - **Super Admin (SA)**: System, Accounts, Jobs, Audit, Settings
- **Timetable-Centric Today Screen**: Separate `Day Order IV` badge, interactive 5-period strip (`P I`–`P V`), prominent gradient hero panel for the active session (`III BCA · A + B`, `Machine Learning`, `Seminar Hall`, `85 students`).
- **Take Attendance Flow**: Section tabs (`All 85`, `A 45`, `B 40`), search preserving marks, `Mark all present` with scope & Undo (preserves exceptions), large one-tap `P` / `A` (>=48dp) + menu for `Late` (arrival time picker, 9:30 AM threshold) & `OD`, `Confirm what was taught` details editor, `Details only` for optional periods II–V, review sheet with Late counted once, **5:00 live server editing countdown**, and **Offline sealed queue**.
- **Student Transparency**: Effective % (`86.67%`) vs Physical % (`88.89%`), `"How is this calculated?"` breakdown sheet (`90 resolved, 80 credited, 7 lates -> 2 deductions, 1 carried, 78 effective`), grouped late triples, Subject % & Coverage shown separately (`27/30 = 90.00% · 30 of 38 recorded · 78.95% coverage`).
- **Policy Safeguards**: No biometrics, no GPS, no student self-marking, and shortage thresholds/alerts/predictions remain disabled pending institutional approval.

## Setup & Verification Commands

### Backend Acceptance Tests (stdlib only)
```bash
python3 tests/test_acceptance.py
```

### Backend Flask Server (Linux)
```bash
cd server
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
flask --app "app:create_app()" run
```

### Android App & APK
```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
Debug APK output: `mobile/build/app/outputs/flutter-apk/app-debug.apk`
Install on device:
```bash
adb install -r mobile/build/app/outputs/flutter-apk/app-debug.apk
```

## Notes & Remaining External Dependencies
- The Android app currently runs with a **clearly labelled fictional demo adapter** so every role, workflow, offline queue, and calculation works immediately out of the box without needing a live PostgreSQL instance.
- Production PostgreSQL/Neon database wiring, Backblaze B2 private attachment storage, Firebase Cloud Messaging push delivery, and signed release keystore generation require external credentials.

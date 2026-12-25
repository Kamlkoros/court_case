# Court Case

A Flutter app to look up Sindh District Courts case details and diary entries by case code.

The app fetches case information from the official Sindh District Courts case profile endpoint, then displays:

- Case details (case no/title, case code, court, advocates, sections, status)
- Crime details (FIR no, last/next hearing)
- Diary entries (serial, date, diary text)

## Screenshots

| Home / Search                 | Case Details                                  | Shared Image Output                         |
| ----------------------------- | --------------------------------------------- | ------------------------------------------- |
| ![Home](screenshots/home.png) | ![Case Details](screenshots/case-details.png) | ![Share Image](screenshots/share-image.png) |

## Features

- Search by case code
- Auto-fetch on launch (restores the last searched case code)
- Fetches a fresh session token (`_token`) and session cookie automatically before requesting case data
- Parses and displays case detail, crime detail, and diary entries from the HTML response
- Retry on fetch failure (3 retries before showing an error)
- Share case details as a high-quality generated image (no screenshot required)

## How It Works

1. App sends `GET https://cases.districtcourtssindh.gos.pk/` to obtain a fresh `_token` and session cookies.
2. App sends `POST https://cases.districtcourtssindh.gos.pk/case-profile` with form data:
   - `_token=<fresh token>`
   - `casecode=<user entered case code>`
3. The HTML response is parsed and shown in the app.

## Project Structure

```text
lib/
  main.dart                      # App entry point/theme
  models/case_profile.dart       # CaseProfile, CrimeDetail, DiaryEntry models
  services/court_case_service.dart # Session/token fetch + case POST + HTML parsing
  screens/case_diaries_screen.dart # UI (search, details, share image)
test/
  case_profile_parser_test.dart  # Parser test using sample HTML
screenshots/                     # README screenshots
```

## Requirements

- Flutter SDK (Dart `^3.14.4` as configured in `pubspec.yaml`)
- Android Studio / Xcode (for mobile builds) or a configured Flutter desktop/web setup

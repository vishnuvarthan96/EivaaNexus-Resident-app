# EivaaNexus Resident

The residents' phone app of EivaaNexus, in Flutter, for Android and iPhone. A resident signs in with the mobile number the service desk recorded for the home, reports a problem with photos, and follows it till it is fixed: the desk's questions, quotes for paid work, the sign-off when the work is done, the rating, and the updates.

The app talks only to the residents' functions of EivaaNexus (`/api/m/resident/...`), which live in the same EivaaNexus server and database (schema `mob` for the app's own accounts and sign-ins; the requests stay in `sd`). Staff sign-ins do not reach these functions and a resident's sign-in reaches nothing else.

## What is in it

| Page | What the resident does |
| --- | --- |
| Sign in | Enters the mobile number. No password and no SMS code yet (the code by SMS comes later). If the number is recorded with more than one company, the app asks for the company code. |
| Home | A greeting with the home, "Report a problem", the emergency helpline (one tap to call), what needs the resident (a question, a quote, a sign-off, a rating) and what is going on. |
| Report a problem | Four steps: what kind (complaint, request, question), where and what about, a few words with photos, check and send. There is no step for urgency or a visit time: the service desk sorts every request and fixes the visit with the resident. A step already done can be tapped on the bar at the top, and the check page has a "Change" link for each part. Leaving with something entered asks first. The details take up to 1,000 characters, as the server does. |
| Requests | Open and finished requests; a resident of several homes can look at one home. One request shows where it stands (received, with the team, work, done), the visit date, the desk's question to answer, the quote to agree or refuse (only the owner or co-owner agrees to paid work), the sign-off or "not right" when the work is done, the rating, photos and updates. A request can be withdrawn until it goes to the site. Withdrawing, "not right" and "the problem is back" need a few words (at least three letters), as the server keeps them as the reason. |
| Updates | What happened lately on the resident's requests, grouped by day (today, yesterday, then the date). Opening it marks them as read. |
| My home | The resident, the homes with the hand-over date and the free repair period, the helpline, sign out. |

The helpline number is set in EivaaNexus: Settings and tools, Module settings, Service desk, "Phone number of the helpline for emergencies".

## Build

Needs Flutter 3.50 or newer (Dart 3.14). The address of EivaaNexus is given when building; without it the app uses `https://www.ivatechnos.in/dev1EivaaNexus`.

```
flutter pub get
flutter analyze
flutter test

# Android (on any computer with the Android SDK)
flutter build apk --release --dart-define=EIVAA_URL=https://www.ivatechnos.in/dev1EivaaNexus

# iPhone (on a Mac with Xcode and an Apple developer account)
flutter build ipa --release --dart-define=EIVAA_URL=https://www.ivatechnos.in/dev1EivaaNexus
```

For a look in a browser on your own computer: `flutter run -d chrome --dart-define=EIVAA_URL=<address of EivaaNexus>`. The page then comes from `http://localhost:<port>`, which is another address than EivaaNexus, and a browser lets such a page call a server only when the server welcomes that address. EivaaNexus welcomes pages on the computer itself and on the office network while its setting `Cors:AllowLocal` is on, which it is until it is switched off for real use (EivaaNexus of 15 December 2026 or newer; an older one answers with a cross-origin (CORS) error in the browser's console). Once that setting is off, serve the web build (`flutter build web --no-web-resources-cdn --dart-define=EIVAA_URL=<address>`) from the same address as EivaaNexus or behind a proxy that passes `/api` to it, or have the address added under `Cors:Origins` there.

A number to sign in with on a test database: the app accepts only a mobile number that the service desk recorded for a handed-over home, and a new database holds none. Either hand a home over on the web (Service desk, Homes and residents) with the owner's mobile number, or run `db/test-data/resident_app_test_logins.sql` of the EivaaNexus repository in pgAdmin: it adds three made-up residents with the numbers `5550000001`, `5550000002` and `5550000003`. For a test database only; `resident_app_test_logins_remove.sql` takes them out again.

Before the stores: the app identifier is `com.ivatechnos.eivaanexus_resident` on Android (`android/app/build.gradle.kts`) and on iPhone (Xcode); set the signing keys (never in this repository), and replace the Flutter icons in `android/app/src/main/res/mipmap-*` and `ios/Runner/Assets.xcassets`.

## How it is put together

- `lib/api/api.dart`: the calls. The short sign-in (30 minutes) renews itself with the long one (90 days, kept in the phone's secure storage); calls that find it run out share one renewal. A refusal comes back in the server's own words.
- `lib/state.dart`: the sign-in and the resident's summary, shared by all pages. When the server ends the sign-in, the pages that were open close and the sign-in page says why, in the server's words.
- `lib/screens/`: the pages. `lib/ui/`: colours and shared pieces (place-holders while a page loads, the "please wait" card, notes, the "leave without sending?" question).
- `test/widget_test.dart`: the checks (`flutter test`).

## Later

- Code by SMS at sign-in (the server keeps every attempt and limits failed ones per number and per address).
- Notifications on the phone (needs the company's Firebase project and Apple account; the server already keeps each phone's notification address).
- Tamil.

# Contributing to Grahavani

Thank you for helping! Grahavani is a free Vedic astrology app built with Flutter.
Please read this guide before opening an issue or a pull request.

By taking part you agree to follow our [Code of Conduct](CODE_OF_CONDUCT.md).

## Project principles

Every change should keep these true:

- **Vedic only**: sidereal zodiac, Lahiri ayanamsa, whole-sign houses. No Western
  (tropical) features.
- **Free of cost**: no paid services, no paid APIs, no server the project must pay for.
- **Private by default**: birth details stay on the phone. The AI chat receives only
  the calculated chart and gender, never the name, birth date, time or place.
- **Works offline**: all calculations run on the device. Online features (place search,
  AI chat) must fail quietly and fall back to what works offline.

## Ways to help

- **Report a bug**: open an issue with the steps to reproduce, what you expected,
  what happened, your phone and Android/iOS version, and a screenshot if useful.
  For a wrong calculation, include the birth date, time, place and the value you
  expected, with its source (for example Jagannatha Hora or another trusted Panchang).
  Use made-up or consenting test data, not someone's private details.
- **Suggest a feature**: open an issue first and explain the use, so we can agree on
  the approach before you write code.
- **Improve texts and translations**: wording of predictions, Panchang terms, help text.
- **Fix code**: pick an open issue and comment that you are working on it.

## Setting up

1. Install [Flutter](https://docs.flutter.dev/get-started/install) (stable channel,
   Dart 3.12 or newer).
2. Clone the repository and get the packages:

   ```sh
   flutter pub get
   ```

3. Copy `lib/core/constants/secrets.dart.example` to `lib/core/constants/secrets.dart`.
   Leave the key empty unless you have your own Gemini key for testing.
   **Never commit `secrets.dart` or any API key.** It is listed in `.gitignore`.
4. Firebase is optional for development; see [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).
5. Run the app:

   ```sh
   flutter run
   ```

## Before opening a pull request

Run these and make sure they pass:

```sh
dart format lib test
flutter analyze
flutter test
```

- Add or update tests for what you change. Calculation code (`lib/astro/`) must be
  covered by tests.
- Astronomical results are checked against Swiss Ephemeris. To add reference values,
  extend `tools/gen_reference.py` (needs `pyswisseph`) and regenerate
  `test/fixtures/reference.json`. Swiss Ephemeris is used only as a test oracle and
  must not be added to the app.
- Keep pull requests small and about one thing. Explain *what* changed and *why*,
  and add screenshots for screen changes.
- Do not add packages that need paid services, collect personal data, or add
  tracking/analytics.
- Do not add copyrighted text, images or data you do not have the right to share.

## Code style

- Follow the Dart [style guide](https://dart.dev/effective-dart/style) and the lints
  in `analysis_options.yaml`.
- State management uses Riverpod; navigation uses go_router.
- Write user-facing text in simple, friendly English. Explain astrology terms the
  first time they appear.
- Comments explain *why*, not *what*.

## Commit messages

Use a short summary line in the imperative mood (for example
"Add Sade Sati timeline to Doshas tab"), then a blank line and more detail if needed.

## Licence

Grahavani is licensed under the [Apache License 2.0](LICENSE). By submitting a
contribution you agree that it is licensed under the same licence (see section 5
of the licence).

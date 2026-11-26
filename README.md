# Grahavani

Vedic astrology app built with Flutter: generate a Kundli from date, time and
place of birth, see the astrological calculations, and ask an AI Astrologer
questions about your own chart.

- Vedic only (sidereal zodiac, Lahiri ayanamsa)
- Calculations run on the phone, offline
- Birth details are stored only on the device
- Zero running cost

The full project plan is in [docs/Vedic_Astrology_App_Plan.pdf](docs/Vedic_Astrology_App_Plan.pdf).

## Status

| Phase | Scope | Status |
|---|---|---|
| 1 | Foundation: theme, navigation, onboarding, birth details form, offline city + historical time zone search, saved profiles | Done |
| 2 | Calculation engine: planets, Lagna, nakshatras, D1/D9, Vimshottari Dasha | Done |
| 3 | Kundli screens: North/South charts, planet table, dasha timeline, birth Panchang, Avakhada | Done |
| 4 | AI Astrologer chat (Gemini free tier via Firebase AI Logic), voice input | Done (needs Firebase setup, see docs/FIREBASE_SETUP.md) |
| 5 | Doshas, daily horoscope, rule-based interpretations, profile extras | Next |
| 6 | Play Store launch | Planned |

## Run

```bash
flutter pub get
flutter run
flutter test
```

## Project structure

```
lib/
  core/        theme, router, constants, formatters
  data/        models, local storage (hive_ce), city search, time zones, providers
  astro/       pure-Dart calculation engine (no Flutter): ephemeris reader, ayanamsa,
               ascendant, nakshatra/dasha/dignity/navamsa, KundliBuilder
  features/    onboarding, profile_form, home, kundli, chat, profiles, more
  services/    voice input (speech_to_text); ai/ = AI Astrologer (chart summary, prompt,
               Gemini via Firebase AI Logic)
  widgets/     shared widgets
assets/data/cities.tsv      offline city list
assets/data/ephemeris.bin   compact planet table, 1850-2150 (see below)
tools/                      Python scripts that generate the assets and test fixtures
firebase/firestore.rules    Firestore rules for AI reply reports
docs/FIREBASE_SETUP.md      how to connect the AI Astrologer (free Spark plan)
test/                       unit and widget tests
```

## Calculation engine

Sun, Moon and planet longitudes come from a compact Chebyshev table
(`assets/data/ephemeris.bin`, 3.2 MB) generated from NASA/JPL DE440s (public
domain) by `tools/gen_ephemeris.py`. It covers births from 1850 to 2150, is
evaluated on the phone with no network, and matches JPL to under 1 arcsecond
(Venus within 0.3 arcsecond except for one rare blip in the source data).
Rahu/Ketu use the mean lunar node. Positions are sidereal with the Lahiri
ayanamsa, referred to the mean equinox of date (the Swiss Ephemeris sidereal
convention). The ascendant uses true sidereal time and obliquity.

Tests compare the engine with Swiss Ephemeris (`tools/gen_reference.py` writes
`test/fixtures/reference.json`; used on the developer machine only, never
shipped in the app): planets within 3-4 arcseconds, ascendant within 6, plus 12
full charts including Vimshottari dasha dates from an independent implementation.

To regenerate the data: `pip install numpy skyfield pyswisseph tzdata`, download
`de440s.bsp` from NASA NAIF, then run the scripts in `tools/`.

## AI Astrologer

The chat sends Gemini only a summary of the calculated chart (planets, houses,
dasha periods, today's transits) plus recent messages - never the name, gender,
birth date, time or place. Replies stream into the chat; each person gets a
daily number of free questions (Remote Config `ai_daily_free_messages`, default
10). The model is set by Remote Config `ai_model` (default `gemini-3.8-flash`).
Users can report any AI reply; reports go to Firestore `ai_reports`. Without
Firebase configured, the chat shows a "not connected" notice and the rest of the
app works normally. Setup: [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).

## Credits

Planet data: NASA/JPL DE440s. City data: [GeoNames](https://www.geonames.org/), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Disclaimer

Astrology readings are for guidance and entertainment. They are not a
substitute for professional medical, legal or financial advice.

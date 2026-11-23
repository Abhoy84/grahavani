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
| 2 | Calculation engine: planets, Lagna, nakshatras, D1/D9, Vimshottari Dasha | Next |
| 3 | Kundli screens: North/South charts, planet table, dasha timeline, Panchang | Planned |
| 4 | AI Astrologer chat (Gemini free tier via Firebase AI Logic), voice input | Planned |
| 5 | Doshas, daily horoscope, profile extras | Planned |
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
  features/    onboarding, profile_form, home, kundli, chat, profiles, more
  services/    voice (speech_to_text), AI (to be rewritten in Phase 4)
  widgets/     shared widgets
assets/data/cities.tsv   offline city list
test/                    unit and widget tests
```

## Credits

City data: [GeoNames](https://www.geonames.org/), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Disclaimer

Astrology readings are for guidance and entertainment. They are not a
substitute for professional medical, legal or financial advice.

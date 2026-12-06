# Grahavani

Vedic astrology app built with Flutter: generate a Kundli from date, time and
place of birth, see the astrological calculations, and ask an AI Astrologer
questions about your own chart.

- Vedic only (sidereal zodiac, Lahiri ayanamsa)
- Calculations run on the phone, offline
- Birth details are stored only on the device (the AI chat receives only the calculated chart and gender, never the name, birth date, time or place)
- Zero running cost

The full project plan is in [docs/Vedic_Astrology_App_Plan.pdf](docs/Vedic_Astrology_App_Plan.pdf).

## Screenshots

| Home: daily forecast | Kundli chart | Vaani (AI) |
|---|---|---|
| <img src="docs/screenshots/home-forecast.jpg" width="250" alt="Home screen with today's forecast"> | <img src="docs/screenshots/kundli-chart.jpg" width="250" alt="North Indian birth chart"> | <img src="docs/screenshots/jyotish-guru.jpg" width="250" alt="Vaani AI astrologer chat"> |

| Panchang | Birth details | More |
|---|---|---|
| <img src="docs/screenshots/panchang.jpg" width="250" alt="Daily Panchang"> | <img src="docs/screenshots/birth-details.jpg" width="250" alt="Birth details form"> | <img src="docs/screenshots/more.jpg" width="250" alt="More: tools and settings"> |

## Status

| Phase | Scope | Status |
|---|---|---|
| 1 | Foundation: theme, navigation, onboarding, birth details form, offline city + historical time zone search, saved profiles | Done |
| 2 | Calculation engine: planets, Lagna, nakshatras, all 16 divisional charts (D1-D60), Vimshottari Dasha | Done |
| 3 | Kundli screens: North/South charts, planet table, dasha timeline, birth Panchang, Avakhada | Done |
| 4 | AI Astrologer chat (Gemini free tier via Firebase AI Logic), voice input | Done (needs Firebase setup, see docs/FIREBASE_SETUP.md) |
| 5 | Call Vaani: live voice call with animated avatar, Gemini Live natural voice (Achernar, barge-in, auto-language) and device-based basic voice | Done |
| 6 | Doshas, daily horoscope, rule-based interpretations, profile extras | Next |
| 7 | Play Store launch | Planned |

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
  features/    onboarding, profile_form, home, kundli, chat, profiles, more, call
  services/    voice input (speech_to_text); ai/ = AI Astrologer (chart summary, prompt,
               Gemini via Firebase AI Logic); call/ = live voice call (Gemini Live WebSocket,
               device mic/speaker, echo gate, session resumption)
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

Divisional charts: all 16 of the Shodashvarga (D1, D2, D3, D4, D7, D9, D10, D12, D16, D20,
D24, D27, D30, D40, D45, D60) with the Parashara rules (D2 Sun/Moon hora, D30 unequal
Trimsamsa), plus the Moon chart. Exalted/debilitated marks follow the sign in each chart.
Charts from D16 up note how exact the birth time must be (D60 changes every ~2 minutes).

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

## Call Vaani (voice)

The video-camera button on the Vaani tab opens a call screen with Vaani, an
animated, illustrated woman Vedic astrologer (drawn in code, always labelled AI).
Her name comes from Vak, the sacred speech of the Vedas, and echoes Grahavani,
"voice of the planets". In More > Settings, "Vaani's look in calls" can switch
her to a realistic woman (`assets/vaani/`, see its README): a calm video loop, with real
mouth shapes that follow the loudness of her voice and the movement of her head while
she speaks. The illustration is the default. Both voices are free and use the same Divya Kunji (Gemini API key). On the first call the person chooses one;
the call menu switches at any time.

### Natural voice (recommended)

- **Gemini Live** (WebSocket, `BidiGenerateContent`): the microphone streams 16 kHz
  PCM and Vaani answers with a soft female voice (Achernar by default; Gentle,
  Warm and Light voices in the call menu), streamed at 24 kHz, and is told to speak
  softly and gently.
- **Any language, automatically:** she hears the language the person speaks
  (Hindi, Bengali, English, Hinglish...) and answers in it; no language picker.
- **Interrupt by talking:** the server notices the person speaking and stops her;
  playback is dropped at once. The echo-cancelling call microphone plus a loudness
  gate keep her from interrupting herself on the speaker.
- **Lips** follow the loudness of the audio actually playing.
- **Live models** are tried best first (stable, newest, then previews); the
  conversation is resumed on a new connection when the server rotates it.
- **Fallback:** out of free quota, a rejected key or a lost connection switches the
  call to the basic voice with a short notice. Questions and answers (from the live
  transcripts) are saved in the chat.
- Privacy: the person's **voice audio** goes to Google in this mode (the chart, not
  the birth details, is in Vaani's instructions). On the free tier Google may use it
  to improve its products; the choice screen says so.

### Basic voice

- **Listening:** the phone's speech recognition (`speech_to_text`), in English,
  Hindi or Bengali (chosen on the call screen and remembered).
- **Answering:** the same Gemini chat, chart and history, with a "spoken" flag that
  asks for 2-5 short plain sentences. Questions and answers are saved in the chat.
- **Speaking:** the phone's own voice (`flutter_tts`), sentence by sentence while the
  answer is still being written; the voice language follows each sentence's script.
- **Lips:** word events from the voice engine move the mouth; a gentle rhythm takes
  over on engines that report no words. With "reduce motion" on, Vaani stays still.
- Tap Vaani to interrupt; the mic button mutes; two silences in a row pause the call.

Only text is sent to Gemini in this mode, never audio. The original plan is in
[docs/Grahavani_Video_Call_Plan.pdf](docs/Grahavani_Video_Call_Plan.pdf).

Neither voice has been tried on many phones yet: echo cancellation quality varies by
device, so the barge-in threshold may need tuning.

## Accounts (optional)

Everything works as a guest, with no account. Signing in with Google (Firebase
Authentication) is optional and, for now, only identifies the person; nothing is
uploaded. Without Firebase configured, the app stays in guest mode. The plan,
including optional cloud backup and moving the AI behind Firebase AI Logic, is in
[docs/Grahavani_Login_Plan.pdf](docs/Grahavani_Login_Plan.pdf); setup steps are in
[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md#login-google-sign-in).

## Doshas

The Kundli has a **Doshas** tab (with a summary on the Basic tab):

- **Manglik**: Mars in the 1st, 2nd, 4th, 7th, 8th or 12th house from the Lagna, the
  Moon and Venus; strength from how many agree; classical exceptions (own or exalted
  sign, with or aspected by Jupiter, with the Moon, sign-by-house exceptions) lower it
  one step. Same house set as Kundli Milan.
- **Kaal Sarp**: all seven planets on one side of the Rahu-Ketu axis (full) or all but
  one (partial); the twelve types are named by Rahu's house; planets within 3 degrees of
  a node are flagged as borderline.
- **Sade Sati**: the current phase and Dhaiya from today's Saturn, plus dated past and
  future cycles from Saturn's actual sign changes (first entry into each sign, last exit
  from the last one). Verified against Swiss Ephemeris for all 12 Moon signs, 1900-2060
  (62 cycles, within 2 hours).

Texts are calm and say these are traditional readings, not predictions. The AI chat also
receives the natal Manglik and Kaal Sarp results.

## Forecast (Home)

"Your Forecast" on Home has Today, Week, Month and Year tabs, all rule-based from
Vedic transits (Gochar) counted from the birth Moon sign, so they work offline and
give the same reading every time:

- **Today**: the Moon's house from the birth Moon, the day's Tara bala, Chandrashtama
  (Moon in the 8th, never rated above 2), and the Moon's sign change if it happens that day.
- **Week** (Monday-Sunday): a rating for each day, best and gentle days, Sun/Mars/Mercury/Venus.
- **Month**: Sun, Mars, Mercury, Venus; sign changes, new and full moons, dasha changes.
- **Year**: Jupiter, Saturn, Rahu/Ketu; sign changes, Sade Sati start/end, dasha changes.

Favourable houses follow Phaladeepika. Sign changes and new/full moons are checked
against Swiss Ephemeris (131 sign changes, 50 lunations; worst 2 minutes). "Ask Vaani
about this" puts a question about the chosen period in the chat box; the person
still presses Send.

## Finding the birth place

1. **Offline list** (GeoNames, about 70,000 towns with 5,000+ people) - instant, no internet.
2. **Online, automatically** - when there is internet, villages and small towns from
   OpenStreetMap via Photon (photon.komoot.io), free and without a key, are added to the
   same list. Only the typed name is sent, after a 0.6 s pause in typing and for 3+
   letters; answers are remembered and late answers for old text are ignored (fair use).
   A place in both lists shows once (offline entry). Without internet the offline list
   is used with a small "You're offline" note. Results show the block/district so places
   with the same name can be told apart.
3. **"Use my current location"** - for people born where they are now. Approximate
   location permission only; the place name and time zone are worked out on the phone,
   so the location is not sent anywhere.
4. **Manual entry** of latitude, longitude and time zone.

For online and GPS places the time zone is that of the nearest known city in the same
country (a village just inside Bangladesh gets Dhaka time, not Kolkata time). The birth
form shows it so it can be checked. A paid Google-results scraper (SerpApi) was
considered and rejected: cost, key security, and it gives no time zone.

## Credits

Planet data: NASA/JPL DE440s. Online place search: (c) OpenStreetMap contributors (ODbL), via Photon by Komoot. City data: [GeoNames](https://www.geonames.org/), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and our
[Code of Conduct](CODE_OF_CONDUCT.md).

## License

Grahavani is licensed under the [Apache License 2.0](LICENSE). See [NOTICE](NOTICE)
for copyright and third-party data credits.

## Disclaimer

Astrology readings are for guidance and entertainment. They are not a
substitute for professional medical, legal or financial advice.

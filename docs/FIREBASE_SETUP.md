# Connecting the AI Astrologer (Firebase setup)

The Kundli, charts and dasha work offline with no setup. The **AI Astrologer chat**
needs a free Firebase project. Until it is connected, the chat tab shows
"The AI Astrologer is not connected yet" and everything else keeps working.

Everything below is free: the Firebase **Spark** plan with the **Gemini Developer
API** free tier. Do **not** add a billing account, or the project moves to the
paid tier.

Time needed: about 30 minutes.

---

## 1. Create the Firebase project

1. Open <https://console.firebase.google.com> and sign in with your Google account.
2. **Create a project**, name it e.g. `grahavani`. Google Analytics is optional (you can turn it off).
3. Check the plan shown at the bottom left is **Spark (no-cost)**.

## 2. Install the command-line tools (once)

Node.js is already installed on this PC. In a terminal:

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
```

## 3. Connect the app to the project

In the project folder (`c:\flutter_work_dir\ai_model`):

```bash
flutterfire configure --project=<your-project-id> --platforms=android
```

This registers the Android app `com.grahavani.app`, downloads
`android/app/google-services.json`, adds the Google services Gradle plugin and
creates `lib/firebase_options.dart`. The app picks up the configuration
automatically; no code change is needed.

## 4. Turn on Firebase AI Logic

1. In the console, open **AI Logic** (under *Build* or *AI*) and click **Get started**.
2. Choose the **Gemini Developer API** (the free one). Confirm.

## 5. Set up App Check (required)

Firebase AI Logic only accepts requests from your genuine app, verified by App Check.

1. Get your app's SHA-256 fingerprint:
   ```bash
   cd android
   ./gradlew signingReport
   ```
   Copy the `SHA-256` of the `debug` variant (later also add your release key and
   the Play App Signing key from Google Play Console).
2. Console → **Project settings → Your apps → Android app → Add fingerprint**, paste it.
3. Console → **App Check → Apps** → register the Android app with **Play Integrity**.
4. **Debug token** (for testing on your own phone or emulator in debug builds):
   - Run the app with `flutter run` and open the AI Chat tab.
   - In the log, find the line
     `Enter this debug secret into the allow list in the Firebase Console ...`
   - Console → **App Check → Apps → (⋮) Manage debug tokens → Add**, paste the secret.
5. Console → **App Check → APIs** → **Firebase AI Logic** → **Enforce**. Also enforce
   **Cloud Firestore** after step 6.

## 6. Create the Firestore database (for "Report" on AI replies)

Google Play requires that users can report AI replies to the developer from inside
the app. Reports go to Firestore (free on Spark). Only the AI's reply text and the
chosen reason are stored - never the user's question or chart.

1. Console → **Firestore Database → Create database**, *production mode*, region
   `asia-south1` (Mumbai) or nearest.
2. **Rules** tab → replace everything with the contents of
   [`firebase/firestore.rules`](../firebase/firestore.rules) → **Publish**.
3. Reports appear in the **Data** tab under `ai_reports`. Check them regularly.

## 7. Remote Config (optional, recommended)

Lets you change the AI model or the daily free limit without an app update.

Console → **Remote Config → Create configuration**, add:

| Parameter | Type | Default in app |
|---|---|---|
| `ai_model` | String | `gemini-3.8-flash` |
| `ai_daily_free_messages` | Number | `10` |

Publish. Phones pick up new values within about 6 hours.

Google retires Gemini models every few months. If chat replies start failing with a
"model not found" error, set `ai_model` to the current free Flash model listed at
<https://firebase.google.com/docs/ai-logic/models>. `gemini-3.5-flash-lite` is a
cheaper alternative with more free requests.

## 8. Try it

```bash
flutter run
```

Open **AI Chat** and ask a question.

---

## Troubleshooting

| What you see | Cause and fix |
|---|---|
| "The AI Astrologer is not connected yet" | `google-services.json` missing - run step 3, then rebuild the app. |
| "Something went wrong" right away, log mentions App Check / 403 | Debug token not added (step 5.4) or App Check not set up. |
| Log mentions a model not found / 404 | The model was retired - change `ai_model` (step 7). |
| "The AI Astrologer is very busy right now" | The project's free daily quota is used up; it resets daily. Lower `ai_daily_free_messages` or switch to `gemini-3.5-flash-lite`. |
| Reports fail to send | Firestore not created or rules not published (step 6). |

## Privacy notes for the Play Store

- Birth details and chats are stored only on the phone.
- Each question sends the calculated chart summary (planet positions, houses, dasha
  periods, today's transits) and recent chat messages to Google's Gemini API. It
  never sends the name, gender, birth date, time or place.
- On the free tier, Google may use prompts and responses to improve its products.
  Say this in your privacy policy and Data Safety form.
- Reports send only the AI's reply text and the reason.

# Plush

Plush helps people recover lost belongings using QR stickers. Owners register items and print stickers. Anyone who finds an item can scan its sticker with a phone camera to open the finder page.

[Open Plush](https://silent-ping.silent-ping-recovery-5529b68.workers.dev/)

## How it works

1. Create an account with a unique username and a password of at least nine characters. Your items, stickers and chats are tied to your account. Use the profile menu to sign out.
2. In **My Items**, add an item. In **QR Stickers**, select it and customize the sticker palette, font and text. Generate stickers from the live HTTPS app for use on other phones.
3. If the item goes missing, mark it as lost. You can add last-seen details and choose whether to publish it to the shared **Lost Items** feed.
4. The finder scans the sticker and submits a JPEG or PNG photo up to 500 KB and a GPS location. Once the report is accepted, the owner and the assigned finder can use the private chat. Both usernames and chosen avatars appear in the conversation.
5. At pickup, the finder can share the one-time code in chat or open their phone's SMS composer. SMS requires a recipient number. Verifying the code completes the handoff, closes the chat and clears the pickup details.

Use the globe button to switch between English, Tamil, Telugu, Kannada, Malayalam, Hindi and Spanish. The selection applies across **Home**, **My Items**, **QR Stickers** and **Scan QR**. Plush also supports light and dark themes.

## Run locally

Install Flutter and Node.js 26. Run these commands from `flutter_app`:

```sh
flutter pub get
flutter build web --no-web-resources-cdn --dart-define=LOCAL_BACKEND=true
node server.mjs
```

Open [localhost:8080](http://localhost:8080). The local server uses a single shared workspace in `flutter_app/data.local/silent-ping.sqlite`. Use the deployed app to test separate accounts and scan a sticker from another phone. On Windows, you can run `./start-local.ps1` from `flutter_app` after building to start the server in the background.

## Cloudflare deployment

The Cloudflare Worker serves the Flutter web build and the API from the same origin. The build script is `flutter_app/build-cloudflare.sh`. For a manual build and deploy, run the following from `flutter_app` with Wrangler authenticated to your Cloudflare account:

```sh
flutter pub get
flutter build web --no-web-resources-cdn --output=build/cloudflare --dart-define=LOCAL_BACKEND=true --dart-define=PUBLIC_BACKEND=true
npx wrangler@latest deploy
```

For a new Worker, configure `SILENT_PING_OWNER_KEY` with `npx wrangler@latest secret put SILENT_PING_OWNER_KEY`. Use a long, unique value and keep it in Cloudflare Secrets. The Worker uses it to sign account sessions. Regular users sign up with their own username and password.

Production data lives in SQLite-backed Durable Objects through the `WORKSPACE` binding in `flutter_app/wrangler.jsonc`. The account registry stores usernames and salted password hashes. Items, finder reports and chats are stored in account workspaces. A separate index tracks items owners have published to the shared feed.

## Tests

Run from `flutter_app`:

```sh
flutter test
node --test test/server.test.mjs test/finder-access.test.mjs test/account-isolation.test.mjs
```

To check a deployed build, switch languages with the globe button and visit each tab. For a handoff test, use two separate browser sessions. Sign in as the owner in one, open the item's QR link as a finder in the other, and verify that chat opens only after photo and GPS submission and closes when the pickup code is verified.

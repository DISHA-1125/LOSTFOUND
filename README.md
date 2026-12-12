# Silent Ping

To run the Flutter app with its local SQLite backend, use Flutter and Node.js 26 from the `flutter_app` directory.

```sh
flutter pub get
flutter build web --no-web-resources-cdn --dart-define=LOCAL_BACKEND=true
node server.mjs
```

Open [localhost:8080](http://localhost:8080). The server uses one shared local workspace and saves it in `flutter_app/data.local/silent-ping.sqlite`. A new database starts with the existing browser data or the demo workspace. Item QR links use the address you open in the browser. For testing on this computer, paste an item link or handoff code into the Scan tab.

On Windows, run `./start-local.ps1` from `flutter_app` after building to start the server in the background.

## Cloudflare deployment

Run these commands from `flutter_app` with Wrangler signed in to the target account.

```sh
flutter build web --no-web-resources-cdn --output=build/cloudflare --dart-define=LOCAL_BACKEND=true --dart-define=PUBLIC_BACKEND=true
npx wrangler@latest deploy
npx wrangler@latest secret put SILENT_PING_OWNER_KEY
```

At the secret prompt, enter a unique owner key of at least 24 characters. Sign in at the deployed URL and generate stickers there so their QR codes use the public HTTPS address. The cloud workspace starts empty and is stored in its own Durable Object. A finder can open a sticker without the owner key. Their browser session determines which conversation it can read.

## React + TypeScript + Vite

This template provides a minimal setup to get React working in Vite with HMR and some Oxlint rules.

Currently, two official plugins are available:

- [@vitejs/plugin-react](https://github.com/vitejs/vite-plugin-react/blob/main/packages/plugin-react) uses [Oxc](https://oxc.rs)
- [@vitejs/plugin-react-swc](https://github.com/vitejs/vite-plugin-react/blob/main/packages/plugin-react-swc) uses [SWC](https://swc.rs/)

## React Compiler

The React Compiler is not enabled on this template because of its impact on dev & build performances. To add it, see [this documentation](https://react.dev/learn/react-compiler/installation).

## Expanding the Oxlint configuration

If you are developing a production application, we recommend enabling type-aware lint rules by installing `tsrs` and editing `.oxlintrc.json`:

```json
{
  "$schema": "./node_modules/oxlint/configuration_schema.json",
  "plugins": ["react", "typescript", "oxc"],
  "options": {
    "typeAware": true
  },
  "rules": {
    "react/rules-of-hooks": "error",
    "react/only-export-components": ["warn", { "allowConstantExport": true }]
  }
}
```

See the [Oxlint rules documentation](https://oxc.rs/docs/guide/usage/linter/rules) for the full list of rules and categories.

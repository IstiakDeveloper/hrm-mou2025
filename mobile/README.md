# Mousumi HRM Android app

The app talks to the website through `/api/v1`. Every module runs the website's own controllers, permissions and validation, so web and app always agree.

## Structure

```text
mobile/
  apps/mousumi_hrm/        The app: login, home, approvals, attendance, profile, locks
    lib/app/               App root, session gate, shared inbox counter
    lib/features/          One folder per feature
  packages/
    design_system/         Colours, type, cards, chips, banners
    api_client/            HTTP client, errors, GatewayClient for website actions
    auth_session/          Token storage and session state
    app_core/              Build-time environment and service locator
    resource_kit/          Shared list, detail, form and action screens
    hrm_modules/           Each module described as data (paths, fields, permissions)
```

To add or change a screen, edit its spec in `packages/hrm_modules/lib/src/`. `test/contract_test.dart` checks every path, method and permission against the real route list. Refresh that list after changing web routes:

```bash
php artisan route:list --json > mobile/packages/hrm_modules/test/routes.json
```

Reports, Training, Store and server command pages are intentionally not in the app.

## Run locally

```bash
php artisan migrate && php artisan db:seed --class=MobileDemoSeeder   # fictional data only
php artisan serve
cd mobile/apps/mousumi_hrm
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1    # emulator
```

Demo users are `demo_admin`, `demo_hr`, `demo_bm`, `demo_staff` and others in `MobileDemoSeeder`. The password is `password`; branch PIN is `1234`. The seeder refuses to run in production.

## Release

Installed apps from 3.1.0 on offer a new version by themselves once it is deployed.

1. Raise `version` in `apps/mousumi_hrm/pubspec.yaml`, both the version and the number after `+`.
2. Copy `android/key.properties.example` to `android/key.properties` and point it at the release keystore. Keep both outside git.
3. Build:

```bash
cd mobile/apps/mousumi_hrm
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define=FLAVOR=production --dart-define=APP_VERSION=<version>
source ~/develop/win/env.sh && bash windows/installer/build.sh
```

4. Publish each file from the project root. This copies it to `public/downloads`, signs it and updates `resources/app-releases.json`:

```bash
php mobile/tools/publish_release.php android <apk> --note="What changed"
php mobile/tools/publish_release.php windows <setup.exe> --note="What changed"
```

Add `--minimum=x.y.z` only when older versions no longer work; those users must then update before they can continue.

5. Run `tests/Feature/Mobile/AppReleaseTest.php`, commit and deploy.

The release keystore and `update-signing.key` live in `~/mousumi-signing`. Back both up: without them installed apps cannot be updated. Never commit them.

Production uses `https://hrm.mousumibd.org/api/v1`. Release builds refuse plain HTTP.

## Deploy order

Deploy the backend first (a push to `main` deploys and migrates automatically), then hand out the APK. Against an older backend, login works but module screens answer 404.

Installs signed with the old debug key must be uninstalled once before installing this APK.

## Tests

```bash
cd mobile/packages/<name> && flutter analyze && flutter test
php vendor/bin/pest -c phpunit.mysql.xml tests/Feature/Mobile        # needs a hrm_test MySQL database
```

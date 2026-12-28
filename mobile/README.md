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

## Release APK

1. Copy `android/key.properties.example` to `android/key.properties` and point it at the release keystore. Keep both outside git. Losing the keystore means existing installs can no longer be updated.
2. Build:

```bash
flutter build apk --release --dart-define=FLAVOR=production --dart-define=APP_VERSION=2.0.0
```

Production uses `https://hrm.mousumibd.org/api/v1`. Release builds refuse plain HTTP.

## Deploy order

Deploy the backend first (a push to `main` deploys and migrates automatically), then hand out the APK. Against an older backend, login works but module screens answer 404.

Installs signed with the old debug key must be uninstalled once before installing this APK.

## Tests

```bash
cd mobile/packages/<name> && flutter analyze && flutter test
php vendor/bin/pest -c phpunit.mysql.xml tests/Feature/Mobile        # needs a hrm_test MySQL database
```

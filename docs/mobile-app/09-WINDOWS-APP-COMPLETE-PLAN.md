# Windows app: every website feature, reports inside their modules

## Goal

Anything a person can do on the website can be done in the Windows app, with the same permission. Reports sit inside the module they belong to, as on the website.

## Approach

| Part | How |
|---|---|
| Daily work (lists, forms, approvals) | Existing native screens |
| Reports | The website's own report page, opened inside the app window |
| Features without a native screen (imports, evaluation scoring, templates, loan edits) | The website page, opened the same way |
| Everything else in a module | "Full module" opens the module with the website's own menu |

Reports are not rewritten. Filters, official formats, Excel, PDF and print stay the website's, so the figures cannot differ.

## Steps

1. **Sign-in hand-over.** `POST /api/v1/auth/web-link` gives a signed-in app a link that works once and expires in 60 seconds. Opening it starts a website session for the same user. The session ends when the app's token is removed.
2. **Menu from the server.** `GET /api/v1/desktop-menu` lists reports and extra pages per module from the report config files, filtered by permission. A report added on the website appears without a new app version.
3. **Page without the website's menu.** Pages opened by the app hide the website header and sidebar.
4. **App.** A Reports group in each module, search across reports, and an in-app page with back, forward, refresh.
5. **Checks.** Permission tests for the menu and the link; every report opened as an administrator; branch and staff accounts see only their own.
6. **Release.** New installer on the website.

## Limits

- GPS check-in and fingerprint lock stay on the phone.
- The phone app keeps its current scope, without reports.
- Pages opened from the website need Microsoft Edge WebView2, which Windows 11 includes.

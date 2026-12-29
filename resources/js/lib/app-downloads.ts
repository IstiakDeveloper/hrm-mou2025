/** Files in public/downloads. The version in the address skips old cached copies. */
export const ANDROID_APP_VERSION = '2.3.0';
export const WINDOWS_APP_VERSION = '3.0.0';

/** Built with `flutter build apk --release`; see mobile/README.md. */
export const ANDROID_APP_URL = `/downloads/Mousumi-HRM.apk?v=${ANDROID_APP_VERSION}`;
export const ANDROID_APP_SIZE = '38 MB';

/** Built by mobile/apps/mousumi_hrm/windows/installer/build.sh. */
export const WINDOWS_APP_URL = `/downloads/Mousumi-HRM-Setup.exe?v=${WINDOWS_APP_VERSION}`;
export const WINDOWS_APP_SIZE = '12 MB';

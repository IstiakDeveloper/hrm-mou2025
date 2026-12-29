/** Files in public/downloads, listed by mobile/tools/publish_release.php. */
import releases from '../../app-releases.json';

const megabytes = (bytes: number) => `${Math.round(bytes / 1048576)} MB`;

/** The version in the address skips old cached copies. */
export const ANDROID_APP_URL = `${releases.android.path}?v=${releases.android.version}`;
export const ANDROID_APP_SIZE = megabytes(releases.android.size);

export const WINDOWS_APP_URL = `${releases.windows.path}?v=${releases.windows.version}`;
export const WINDOWS_APP_SIZE = megabytes(releases.windows.size);

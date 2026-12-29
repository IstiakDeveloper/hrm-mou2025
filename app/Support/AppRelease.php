<?php

namespace App\Support;

/**
 * Newest published phone and Windows app, from resources/app-releases.json.
 * mobile/tools/publish_release.php writes that file.
 */
final class AppRelease
{
    /** Matches the private key kept outside git and the copy inside the app. */
    public const PUBLIC_KEY = 'Rv1cGNrEU8Tau0+t7ljKxG5C1jEjte3MXs2B/VZiXk4=';

    /** @return array{version: string, minimum: string, path: string, size: int, sha256: string, signature: string, notes: list<string>}|null */
    public static function latest(string $platform): ?array
    {
        $releases = json_decode((string) file_get_contents(resource_path('app-releases.json')), true);

        return $releases[$platform] ?? null;
    }

    /** The exact text that is signed. The app builds the same one. */
    public static function signedText(string $platform, string $version, int $size, string $sha256): string
    {
        return implode("\n", ['mousumi-hrm-update', $platform, $version, $size, $sha256]);
    }
}

<?php

/**
 * Publishes a built app: copies it to public/downloads, signs it and updates
 * resources/app-releases.json. Installed apps offer it once this is deployed.
 *
 *   php mobile/tools/publish_release.php <android|windows> <built file> [--minimum=x.y.z] --note="What changed" ...
 *
 * --minimum makes every older version update before it can be used.
 * The private key is read from MOUSUMI_UPDATE_KEY or ~/mousumi-signing/update-signing.key.
 */

require __DIR__.'/../../app/Support/AppRelease.php';

use App\Support\AppRelease;

function stop(string $message): never
{
    fwrite(STDERR, $message.PHP_EOL);
    exit(1);
}

$root = dirname(__DIR__, 2);
$args = array_slice($argv, 1);
$options = array_filter($args, fn (string $arg) => str_starts_with($arg, '--'));
[$platform, $file] = array_values(array_diff($args, $options)) + ['', ''];
$names = ['android' => 'Mousumi-HRM.apk', 'windows' => 'Mousumi-HRM-Setup.exe'];
isset($names[$platform]) && is_file($file) || stop('Usage: publish_release.php <android|windows> <built file> [--minimum=x.y.z] --note="..."');

preg_match('/^version: *(\d+\.\d+\.\d+)\+/m', file_get_contents($root.'/mobile/apps/mousumi_hrm/pubspec.yaml'), $match) || stop('No version in pubspec.yaml.');
$version = $match[1];

$json = $root.'/resources/app-releases.json';
$releases = is_file($json) ? json_decode(file_get_contents($json), true, flags: JSON_THROW_ON_ERROR) : [];
$minimum = $releases[$platform]['minimum'] ?? '0.0.0';
$notes = [];
foreach ($options as $option) {
    [$name, $value] = explode('=', $option, 2) + ['', ''];
    match ($name) {
        '--minimum' => $minimum = $value,
        '--note' => $notes[] = $value,
        default => stop("Unknown option $name."),
    };
}
preg_match('/^\d+\.\d+\.\d+$/', $minimum) && version_compare($minimum, $version, '<=') || stop('--minimum must be a version no newer than this one.');
$notes !== [] || stop('Add at least one --note; users read it before updating.');

$keyFile = getenv('MOUSUMI_UPDATE_KEY') ?: (getenv('USERPROFILE') ?: getenv('HOME')).'/mousumi-signing/update-signing.key';
is_file($keyFile) || stop("Signing key not found: $keyFile");
$pair = sodium_crypto_sign_seed_keypair(base64_decode(trim(file_get_contents($keyFile)), true));
base64_encode(sodium_crypto_sign_publickey($pair)) === AppRelease::PUBLIC_KEY || stop('This key does not match the one inside the apps.');

$target = $root.'/public/downloads/'.$names[$platform];
realpath($file) === realpath($target) || copy($file, $target) || stop('Could not copy the file.');
$size = filesize($target);
$sha256 = hash_file('sha256', $target);

$releases[$platform] = [
    'version' => $version,
    'minimum' => $minimum,
    'path' => '/downloads/'.$names[$platform],
    'size' => $size,
    'sha256' => $sha256,
    'signature' => base64_encode(sodium_crypto_sign_detached(AppRelease::signedText($platform, $version, $size, $sha256), sodium_crypto_sign_secretkey($pair))),
    'notes' => $notes,
];
ksort($releases);
file_put_contents($json, json_encode($releases, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE)."\n");
echo "$platform $version published, ".round($size / 1048576)." MB\n";

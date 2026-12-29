<?php

use App\Support\AppRelease;

it('tells any app about the newest version without signing in', function (string $platform) {
    $release = $this->getJson('/api/v1/app-release/'.$platform)->assertOk()->json('data');

    expect($release)->toHaveKeys(['version', 'minimum', 'path', 'size', 'sha256', 'signature', 'notes'])
        ->and(version_compare($release['minimum'], $release['version'], '<='))->toBeTrue();
})->with(['android', 'windows']);

it('publishes files that match their signature', function (string $platform) {
    $release = AppRelease::latest($platform);
    $file = public_path($release['path']);
    $text = AppRelease::signedText($platform, $release['version'], $release['size'], $release['sha256']);

    expect(filesize($file))->toBe($release['size'])
        ->and(hash_file('sha256', $file))->toBe($release['sha256'])
        ->and(sodium_crypto_sign_verify_detached(base64_decode($release['signature']), $text, base64_decode(AppRelease::PUBLIC_KEY)))->toBeTrue();
})->with(['android', 'windows']);

it('knows no other platform', function () {
    $this->getJson('/api/v1/app-release/ios')->assertNotFound();
});

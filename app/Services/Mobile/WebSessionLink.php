<?php

namespace App\Services\Mobile;

use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Str;
use Laravel\Sanctum\PersonalAccessToken;

/**
 * Hands a signed-in app over to a website session, so the app can show website pages.
 *
 * The link works once and only for a minute. Only a hash of its code is stored.
 */
class WebSessionLink
{
    public const SESSION_TOKEN = 'app_token_id';

    public const SESSION_EMBEDDED = 'app_embedded';

    private const SECONDS = 60;

    public function create(User $user, PersonalAccessToken $token, string $path, bool $embedded): string
    {
        $code = Str::random(64);
        Cache::put($this->key($code), [
            'user_id' => $user->getKey(),
            'token_id' => $token->getKey(),
            'path' => $path,
            'embedded' => $embedded,
        ], self::SECONDS);

        return route('app-session.open', ['code' => $code]);
    }

    /** @return array{user: User, token_id: int, path: string, embedded: bool}|null */
    public function redeem(string $code): ?array
    {
        $key = $this->key($code);
        $data = Cache::get($key);
        // add() succeeds for one request only, even when two arrive together.
        if (! is_array($data) || ! Cache::add($key.':used', true, self::SECONDS * 2)) {
            return null;
        }
        Cache::forget($key);

        $token = PersonalAccessToken::query()->find($data['token_id']);
        $user = User::query()->find($data['user_id']);
        if (! self::usable($token) || ! $user || ! $token->tokenable?->is($user) || ! $user->isAccountActive()) {
            return null;
        }

        return ['user' => $user, 'token_id' => (int) $token->getKey(), 'path' => $data['path'], 'embedded' => (bool) $data['embedded']];
    }

    public static function usable(?PersonalAccessToken $token): bool
    {
        return $token !== null && ($token->expires_at === null || $token->expires_at->isFuture());
    }

    /** A page on this website, never another address or the sign-in pages. */
    public static function safePath(string $path): ?string
    {
        if (! preg_match('#^/(?!/)[A-Za-z0-9/_\-.?=&%\[\]]*$#', $path) || str_contains($path, '..')) {
            return null;
        }

        return preg_match('#^/(api|login|logout|app-session|iclock|horizon|sanctum)([/?]|$)#i', rawurldecode($path)) ? null : $path;
    }

    private function key(string $code): string
    {
        return 'app-session:'.hash('sha256', $code);
    }
}

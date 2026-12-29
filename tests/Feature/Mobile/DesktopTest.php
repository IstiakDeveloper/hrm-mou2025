<?php

use App\Models\User;
use App\Services\Mobile\WebSessionLink;
use Database\Seeders\MobileDemoSeeder;
use Illuminate\Support\Facades\Storage;

beforeEach(function () {
    Storage::fake('public');
    $this->seed(MobileDemoSeeder::class);
});

/** A real token, because the website session is tied to it. */
function appToken(string $key): array
{
    $user = User::query()->where('username', 'demo_'.$key)->firstOrFail();

    return [$user, $user->createToken('desktop-test', ['mobile'])];
}

function webLink($test, string $token, array $input = ['path' => '/sections']): string
{
    // The app's API calls carry a token and no website cookie.
    app('session')->flush();
    app('auth')->forgetGuards();

    return $test->withToken($token)->postJson('/api/v1/auth/web-link', $input)->assertOk()->json('url');
}

function openLink($test, string $url)
{
    app('auth')->forgetGuards();

    return $test->withoutToken()->get($url);
}

function menuPaths($test, string $key, string $part = 'reports'): array
{
    [, $token] = appToken($key);
    app('auth')->forgetGuards();

    return collect($test->withToken($token->plainTextToken)->getJson('/api/v1/desktop-menu')->assertOk()->json('data'))->flatMap(fn ($section) => array_column($section[$part], 'path'))->all();
}

it('signs the website in once and only as the same person', function () {
    [$user, $token] = appToken('hr');
    $url = webLink($this, $token->plainTextToken, ['path' => '/hr/reports/staff-by-designation']);

    openLink($this, $url)->assertRedirect('/hr/reports/staff-by-designation');
    $this->assertAuthenticatedAs($user, 'web');
    openLink($this, $url)->assertStatus(410);
});

it('refuses expired links, removed tokens and closed accounts', function () {
    [, $token] = appToken('staff');
    $url = webLink($this, $token->plainTextToken);
    $this->travel(2)->minutes();
    openLink($this, $url)->assertStatus(410);
    $this->travelBack();

    $url = webLink($this, $token->plainTextToken);
    $token->accessToken->delete();
    openLink($this, $url)->assertStatus(410);

    [$user, $token] = appToken('staff');
    $url = webLink($this, $token->plainTextToken);
    $user->forceFill(['active_status' => false])->save();
    openLink($this, $url)->assertStatus(410);
    $this->assertGuest('web');
});

it('needs a signed-in app', function () {
    $this->postJson('/api/v1/auth/web-link', ['path' => '/sections'])->assertUnauthorized();
    $this->getJson('/api/v1/desktop-menu')->assertUnauthorized();
});

it('ends the website session when the app signs out', function () {
    [, $token] = appToken('hr');
    openLink($this, webLink($this, $token->plainTextToken));
    app('auth')->forgetGuards();
    $this->get('/hr/reports/staff-by-designation')->assertOk();

    $token->accessToken->delete();
    app('auth')->forgetGuards();
    $this->get('/hr/reports/staff-by-designation')->assertRedirect(route('login'));
    $this->assertGuest('web');
});

it('only opens pages of this website', function (string $path) {
    expect(WebSessionLink::safePath($path))->toBeNull();
})->with(['https://evil.example', '//evil.example', '/\\evil.example', 'sections', '/login', '/%6cogin', '/logout', '/api/v1/bootstrap', '/a/../login', "/a\nb", '/app-session/x']);

it('hides the website menu only for pages opened by the app', function () {
    [, $token] = appToken('hr');
    openLink($this, webLink($this, $token->plainTextToken));
    $this->get('/hr/reports/staff-by-designation')->assertInertia(fn ($page) => $page->where('appEmbedded', true));
    openLink($this, webLink($this, $token->plainTextToken, ['path' => '/sections', 'embedded' => false]));
    $this->get('/hr/reports/staff-by-designation')->assertInertia(fn ($page) => $page->where('appEmbedded', false));
});

it('lists every configured report and each one opens', function () {
    $paths = menuPaths($this, 'admin');
    $expected = 0;
    foreach (['hr_reports', 'payroll_reports', 'pf_reports', 'gratuity_reports', 'employee_loan_reports', 'fixed_asset_reports', 'staff_fund_reports'] as $config) {
        $expected += count(config($config.'.reports'));
    }
    expect(count($paths))->toBeGreaterThanOrEqual($expected + 9);

    [$admin] = appToken('admin');
    $broken = [];
    foreach ([...$paths, ...menuPaths($this, 'admin', 'tools')] as $path) {
        app('auth')->forgetGuards();
        $response = $this->actingAs($admin, 'web')->get($path);
        if ($response->isRedirect()) {
            $response = $this->get($response->headers->get('Location'));
        }
        if ($response->status() !== 200) {
            $broken[$path] = $response->status().' '.substr((string) $response->exception?->getMessage(), 0, 160);
        }
    }
    expect($broken)->toBe([]);
});

it('offers a person only pages that will open for them', function (string $key) {
    $user = User::query()->where('username', 'demo_'.$key)->firstOrFail();
    $refused = [];
    foreach ([...menuPaths($this, $key), ...menuPaths($this, $key, 'tools')] as $path) {
        app('auth')->forgetGuards();
        $response = $this->actingAs($user, 'web')->get($path);
        if ($response->status() >= 400 || str_contains((string) $response->headers->get('Location'), 'error')) {
            $refused[] = $path.' '.$response->status().' '.$response->headers->get('Location');
        }
    }
    expect($refused)->toBe([]);
})->with(['staff', 'bm', 'rm', 'hr', 'accounts', 'ed', 'visitor']);

it('gives ordinary staff no office reports', function () {
    expect(collect(menuPaths($this, 'staff'))->filter(fn ($path) => preg_match('#^/(payroll|hr|provident-fund|gratuity|staff-fund|employee-loan|fixed-asset|inventory)/#', $path))->values()->all())->toBe([]);
});

it('keeps report rows inside the office of a branch manager', function () {
    foreach (['staff', 'south_staff'] as $key) {
        $employee = User::query()->where('username', 'demo_'.$key)->firstOrFail()->employee_id;
        (new App\Models\Movement)->forceFill(['employee_id' => $employee, 'movement_type' => 'official', 'from_datetime' => now()->subHour(), 'to_datetime' => now(), 'purpose' => 'Visit', 'status' => 'completed'])->saveQuietly();
        (new App\Models\Attendance)->forceFill(['employee_id' => $employee, 'date' => now()->toDateString(), 'status' => 'present'])->saveQuietly();
    }
    $own = fn (string $key) => User::query()->where('username', 'demo_'.$key)->firstOrFail()->employee_id;
    $rows = function (string $who, string $path, string $prop, string $column = 'employee_id') {
        app('auth')->forgetGuards();
        $user = User::query()->where('username', 'demo_'.$who)->firstOrFail();
        $props = $this->actingAs($user, 'web')->get($path)->assertOk()->viewData('page')['props'];

        return collect($props[$prop]['data'])->pluck($column);
    };

    foreach (['/movements/report' => 'movements', '/reports/movement' => 'movements', '/reports/attendance' => 'attendances'] as $path => $prop) {
        $seen = $rows('bm', $path, $prop);
        expect($seen)->toContain($own('staff'))->not->toContain($own('south_staff'));
        expect($rows('hr', $path, $prop))->toContain($own('staff'), $own('south_staff'));
    }
    expect($rows('bm', '/reports/employee?search=Demo', 'employees', 'id'))->not->toContain($own('south_staff'));
});

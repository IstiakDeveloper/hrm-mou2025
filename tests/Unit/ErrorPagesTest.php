<?php

use Illuminate\Support\Facades\Route;
use Inertia\Testing\AssertableInertia as Assert;

beforeEach(function () {
    $this->withoutMiddleware([
        \App\Http\Middleware\SyncOverdueMovementPenalties::class,
        \App\Http\Middleware\ActivateScheduledHrActions::class,
        \App\Http\Middleware\EnsureMovementFinePaid::class,
    ]);
});

it('renders custom inertia error page for 404 with reason', function () {
    $response = $this->get('/non-existent-route-check-404');

    $response->assertStatus(404)
        ->assertInertia(fn (Assert $page) => $page
            ->component('Errors/ErrorPage')
            ->where('status', 404)
            ->where('title', 'Page Not Found')
            ->has('reason')
            ->has('suggestion')
        );
});

it('renders custom inertia error page for 403 with abort message as reason', function () {
    Route::get('/_test-403-error', fn () => abort(403, 'Missing admin.access permission.'));

    $response = $this->get('/_test-403-error');

    $response->assertStatus(403)
        ->assertInertia(fn (Assert $page) => $page
            ->component('Errors/ErrorPage')
            ->where('status', 403)
            ->where('reason', 'Missing admin.access permission.')
        );
});

it('renders custom inertia error page for 500 with error ref id', function () {
    Route::get('/_test-500-error', function () {
        throw new RuntimeException('Simulated database failure');
    });

    $response = $this->get('/_test-500-error');

    $response->assertStatus(500)
        ->assertInertia(fn (Assert $page) => $page
            ->component('Errors/ErrorPage')
            ->where('status', 500)
            ->where('title', 'Server Error')
            ->has('error_id')
            ->has('reason')
        );
});

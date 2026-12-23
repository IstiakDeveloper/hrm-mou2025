<?php

namespace Tests\Unit;

use App\Http\Middleware\EnsureUserIsActive;
use App\Models\Branch;
use App\Models\Employee;
use App\Models\User;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;
use Tests\TestCase;

class InactiveUserSessionTerminationTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        Schema::dropIfExists('personal_access_tokens');
        Schema::dropIfExists('sessions');
        Schema::dropIfExists('activity_log');
        Schema::dropIfExists('employee_assignment_histories');
        Schema::dropIfExists('users');
        Schema::dropIfExists('employees');
        Schema::dropIfExists('branches');

        Schema::create('branches', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('branch_code')->nullable();
            $table->boolean('is_active')->default(true);
            $table->softDeletes();
            $table->timestamps();
        });

        Schema::create('employees', function (Blueprint $table) {
            $table->id();
            $table->string('employee_id')->nullable();
            $table->string('pin')->nullable();
            $table->string('name_en')->nullable();
            $table->string('email')->nullable();
            $table->string('status')->default('active');
            $table->timestamps();
        });

        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('username')->nullable();
            $table->string('email')->unique();
            $table->string('password');
            $table->unsignedBigInteger('employee_id')->nullable();
            $table->unsignedBigInteger('branch_id')->nullable();
            $table->boolean('active_status')->default(true);
            $table->string('account_type')->default('staff');
            $table->rememberToken();
            $table->timestamps();
        });

        Schema::create('sessions', function (Blueprint $table) {
            $table->string('id')->primary();
            $table->foreignId('user_id')->nullable()->index();
            $table->string('ip_address', 45)->nullable();
            $table->text('user_agent')->nullable();
            $table->longText('payload');
            $table->integer('last_activity')->index();
        });

        Schema::create('personal_access_tokens', function (Blueprint $table) {
            $table->id();
            $table->morphs('tokenable');
            $table->string('name');
            $table->string('token', 64)->unique();
            $table->text('abilities')->nullable();
            $table->timestamp('last_used_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->timestamps();
        });

        Schema::create('activity_log', function (Blueprint $table) {
            $table->id();
            $table->string('log_name')->nullable();
            $table->text('description');
            $table->nullableMorphs('subject', 'subject');
            $table->string('event')->nullable();
            $table->nullableMorphs('causer', 'causer');
            $table->text('properties')->nullable();
            $table->uuid('batch_uuid')->nullable();
            $table->timestamps();
        });

        Schema::create('employee_assignment_histories', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('employee_id');
            $table->date('effective_from')->nullable();
            $table->unsignedBigInteger('branch_id')->nullable();
            $table->unsignedBigInteger('department_id')->nullable();
            $table->unsignedBigInteger('designation_id')->nullable();
            $table->unsignedBigInteger('program_id')->nullable();
            $table->unsignedBigInteger('project_id')->nullable();
            $table->unsignedBigInteger('employee_type_id')->nullable();
            $table->unsignedBigInteger('payscale_id')->nullable();
            $table->unsignedBigInteger('salary_grade_id')->nullable();
            $table->unsignedBigInteger('salary_step_id')->nullable();
            $table->decimal('basic_salary', 12, 2)->nullable();
            $table->decimal('fixed_salary', 12, 2)->nullable();
            $table->decimal('probation_salary', 12, 2)->nullable();
            $table->timestamp('custom_salary_assigned_at')->nullable();
            $table->string('status')->nullable();
            $table->string('source_type')->nullable();
            $table->unsignedBigInteger('source_id')->nullable();
            $table->unsignedBigInteger('created_by')->nullable();
            $table->text('notes')->nullable();
            $table->timestamps();
        });
    }

    public function test_is_account_active_reflects_user_employee_and_branch_status(): void
    {
        $employee = Employee::create([
            'employee_id' => 'EMP-1',
            'pin' => '1001',
            'name_en' => 'Test Employee',
            'email' => 'emp1@example.com',
            'status' => 'active',
        ]);

        $user = User::create([
            'name' => 'Test Employee',
            'username' => '1001',
            'email' => 'emp1@example.com',
            'password' => 'secret',
            'employee_id' => $employee->id,
            'active_status' => true,
            'account_type' => 'staff',
        ]);

        $this->assertTrue($user->isAccountActive());

        // Closing employee makes account inactive even before user row is refreshed
        DB::table('employees')->where('id', $employee->id)->update(['status' => 'closed']);
        $this->assertFalse($user->fresh()->isAccountActive());

        // Reactivating employee restores active check when user is active
        DB::table('employees')->where('id', $employee->id)->update(['status' => 'active']);
        $this->assertTrue($user->fresh()->isAccountActive());

        // Deactivating user makes account inactive
        $user->update(['active_status' => false]);
        $this->assertFalse($user->fresh()->isAccountActive());

        // Inactive branch deactivates branch account
        $branch = Branch::create(['name' => 'Branch A', 'branch_code' => 'BR-A', 'is_active' => false]);
        $branchUser = User::create([
            'name' => 'Branch A',
            'username' => 'branch_a',
            'email' => 'branch_a@example.com',
            'password' => 'secret',
            'branch_id' => $branch->id,
            'active_status' => true,
            'account_type' => 'branch',
        ]);
        $this->assertFalse($branchUser->isAccountActive());
    }

    public function test_deactivating_user_revokes_sessions_remember_token_and_api_tokens(): void
    {
        $user = User::create([
            'name' => 'Active User',
            'username' => 'u1',
            'email' => 'u1@example.com',
            'password' => 'secret',
            'active_status' => true,
            'remember_token' => 'remember-me-token',
        ]);

        DB::table('sessions')->insert([
            'id' => 'sess-1',
            'user_id' => $user->id,
            'payload' => 'payload',
            'last_activity' => time(),
        ]);

        $user->createToken('pwa-device');

        $this->assertSame(1, DB::table('sessions')->where('user_id', $user->id)->count());
        $this->assertSame(1, PersonalAccessToken::query()->where('tokenable_id', $user->id)->count());

        $user->update(['active_status' => false]);

        $this->assertNull($user->fresh()->remember_token);
        $this->assertSame(0, DB::table('sessions')->where('user_id', $user->id)->count());
        $this->assertSame(0, PersonalAccessToken::query()->where('tokenable_id', $user->id)->count());
    }

    public function test_closing_employee_deactivates_user_and_revokes_sessions_and_tokens(): void
    {
        $employee = Employee::create([
            'employee_id' => 'EMP-2',
            'pin' => '1002',
            'name_en' => 'Closing Employee',
            'email' => 'emp2@example.com',
            'status' => 'active',
        ]);

        $user = User::create([
            'name' => 'Closing Employee',
            'username' => '1002',
            'email' => 'emp2@example.com',
            'password' => 'secret',
            'employee_id' => $employee->id,
            'active_status' => true,
            'remember_token' => 'remember-emp2',
        ]);

        DB::table('sessions')->insert([
            'id' => 'sess-2',
            'user_id' => $user->id,
            'payload' => 'payload',
            'last_activity' => time(),
        ]);

        $user->createToken('mobile-device');

        $employee->update(['status' => 'inactive']);

        $freshUser = $user->fresh();
        $this->assertFalse($freshUser->active_status);
        $this->assertNull($freshUser->remember_token);
        $this->assertSame(0, DB::table('sessions')->where('user_id', $user->id)->count());
        $this->assertSame(0, PersonalAccessToken::query()->where('tokenable_id', $user->id)->count());
    }

    public function test_middleware_logs_out_inactive_user_on_web_and_inertia_requests(): void
    {
        $user = User::create([
            'name' => 'Deactivated Web User',
            'username' => 'uweb',
            'email' => 'uweb@example.com',
            'password' => 'secret',
            'active_status' => false,
        ]);

        Auth::login($user);
        $this->assertTrue(Auth::check());

        $middleware = new EnsureUserIsActive();

        // Standard web request -> redirect to login & logged out
        $webRequest = Request::create('/dashboard', 'GET');
        $webRequest->setLaravelSession(app('session.store'));
        $webResponse = $middleware->handle($webRequest, fn () => new Response('OK', 200));

        $this->assertFalse(Auth::check());
        $this->assertSame(302, $webResponse->getStatusCode());

        // Inertia XHR request -> 409 X-Inertia-Location to login & logged out
        Auth::login($user);
        $inertiaRequest = Request::create('/dashboard', 'GET', [], [], [], [
            'HTTP_X_INERTIA' => 'true',
        ]);
        $inertiaRequest->setLaravelSession(app('session.store'));
        $this->app->instance('request', $inertiaRequest);
        $inertiaResponse = $middleware->handle($inertiaRequest, fn () => new Response('OK', 200));

        $this->assertFalse(Auth::check());
        $this->assertSame(409, $inertiaResponse->getStatusCode());
        $this->assertNotNull($inertiaResponse->headers->get('X-Inertia-Location'));
    }

    public function test_middleware_rejects_and_deletes_token_for_inactive_api_v1_user(): void
    {
        $employee = Employee::create([
            'employee_id' => 'EMP-3',
            'pin' => '1003',
            'name_en' => 'Closed API Employee',
            'email' => 'emp3@example.com',
            'status' => 'closed',
        ]);

        $user = User::create([
            'name' => 'Closed API Employee',
            'username' => '1003',
            'email' => 'emp3@example.com',
            'password' => 'secret',
            'employee_id' => $employee->id,
            'active_status' => true,
        ]);

        $newToken = $user->createToken('pwa-api');
        $user->withAccessToken($newToken->accessToken);

        $request = Request::create('/api/v1/bootstrap', 'GET');
        $request->setUserResolver(fn () => $user);

        $middleware = new EnsureUserIsActive();
        $response = $middleware->handle($request, fn () => new Response('OK', 200));

        $this->assertSame(401, $response->getStatusCode());
        $this->assertSame(0, PersonalAccessToken::query()->where('tokenable_id', $user->id)->count());
    }
}

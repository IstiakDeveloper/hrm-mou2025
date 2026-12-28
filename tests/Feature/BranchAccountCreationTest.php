<?php

namespace Tests\Feature;

use App\Http\Controllers\Branch\BranchController;
use App\Models\Branch;
use App\Services\BranchAccountService;
use App\Services\MisLoanOrganizationSyncService;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class BranchAccountCreationTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        Schema::dropAllTables();

        Schema::create('roles', function (Blueprint $table) {
            $table->id();
            $table->string('name')->unique();
            $table->string('description')->nullable();
            $table->json('permissions')->nullable();
            $table->json('blocked_sections')->nullable();
            $table->boolean('block_payroll_module')->default(false);
            $table->timestamps();
        });

        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('username')->nullable()->unique();
            $table->string('email')->unique();
            $table->string('password');
            $table->unsignedBigInteger('branch_id')->nullable();
            $table->unsignedBigInteger('employee_id')->nullable();
            $table->string('account_type', 20)->default('staff');
            $table->boolean('active_status')->default(true);
            $table->unsignedBigInteger('role_id')->nullable();
            $table->rememberToken();
            $table->timestamps();
        });

        Schema::create('role_user', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('role_id');
            $table->unsignedBigInteger('user_id');
            $table->timestamps();
        });

        Schema::create('branches', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('regional_office_id')->nullable();
            $table->string('name');
            $table->text('address')->nullable();
            $table->string('contact_number')->nullable();
            $table->string('email')->nullable();
            $table->string('branch_code')->unique();
            $table->unsignedBigInteger('head_employee_id')->nullable();
            $table->unsignedBigInteger('branch_head_designation_id')->nullable();
            $table->boolean('is_head_office')->default(false);
            $table->boolean('is_active')->default(true);
            $table->string('login_pin')->nullable();
            $table->unsignedBigInteger('branch_user_id')->nullable();
            $table->boolean('geofence_enabled')->default(false);
            $table->float('geofence_latitude')->nullable();
            $table->float('geofence_longitude')->nullable();
            $table->integer('geofence_radius_meters')->nullable();
            $table->integer('geofence_max_accuracy_meters')->nullable();
            $table->softDeletes();
            $table->timestamps();
        });
    }

    public function test_branch_store_auto_creates_branch_user_with_branch_code_as_default_pin(): void
    {
        $this->mock(MisLoanOrganizationSyncService::class, function ($mock): void {
            $mock->shouldReceive('pushOrganization')->once()->with('branch_created');
        });

        $controller = app(BranchController::class);
        $request = Request::create('/branches', 'POST', [
            'name' => 'Dhaka Main Branch',
            'branch_code' => '1045',
            'is_active' => true,
        ]);

        $response = $controller->store($request);

        $this->assertEquals(302, $response->getStatusCode());

        $branch = Branch::query()->where('branch_code', '1045')->firstOrFail();
        $branch->load('branchUser');

        $this->assertTrue($branch->hasLoginPin());
        $this->assertTrue($branch->verifyLoginPin('1045'));
        $this->assertNotNull($branch->branch_user_id);
        $this->assertNotNull($branch->branchUser);
        $this->assertSame('branch', $branch->branchUser->account_type);
        $this->assertSame('branch_1045', $branch->branchUser->username);
        $this->assertTrue((bool) $branch->branchUser->active_status);
    }

    public function test_backfill_migration_creates_missing_branch_accounts_and_preserves_existing_pin(): void
    {
        $branchWithoutAccount = Branch::create([
            'name' => 'Legacy Branch A',
            'branch_code' => '2001',
            'is_active' => true,
        ]);

        $branchWithCustomPin = Branch::create([
            'name' => 'Legacy Branch B',
            'branch_code' => '2002',
            'is_active' => true,
            'login_pin' => Hash::make('9876'),
        ]);

        $migration = require database_path('migrations/2026_12_28_140000_create_missing_branch_accounts.php');
        $migration->up();

        $branchWithoutAccount->refresh()->load('branchUser');
        $branchWithCustomPin->refresh()->load('branchUser');

        $this->assertNotNull($branchWithoutAccount->branchUser);
        $this->assertSame('branch_2001', $branchWithoutAccount->branchUser->username);
        $this->assertTrue($branchWithoutAccount->verifyLoginPin('2001'));

        $this->assertNotNull($branchWithCustomPin->branchUser);
        $this->assertSame('branch_2002', $branchWithCustomPin->branchUser->username);
        $this->assertTrue($branchWithCustomPin->verifyLoginPin('9876'));
        $this->assertFalse($branchWithCustomPin->verifyLoginPin('2002'));
    }

    public function test_ensure_for_branch_sets_default_pin_when_missing(): void
    {
        $branch = Branch::create([
            'name' => 'Service Branch',
            'branch_code' => '3055',
            'is_active' => true,
        ]);

        $user = app(BranchAccountService::class)->ensureForBranch($branch);
        $branch->refresh();

        $this->assertTrue($branch->verifyLoginPin('3055'));
        $this->assertSame($user->id, $branch->branch_user_id);
        $this->assertSame('branch_3055', $user->username);
    }
}

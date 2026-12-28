<?php

namespace Database\Seeders;

use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\LeaveApprovalTier;
use App\Models\LeaveBalance;
use App\Models\LeaveType;
use App\Models\RegionalOffice;
use App\Models\Role;
use App\Models\User;
use App\Models\Zone;
use App\Support\PermissionRegistry;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use RuntimeException;

/**
 * Fictional organisation for local development and mobile API tests.
 * Every name, PIN and phone number is invented. Refuses to run in production.
 *
 * Staff password: "password". Branch PIN: "1234".
 */
class MobileDemoSeeder extends Seeder
{
    public const PASSWORD = 'password';

    public const BRANCH_PIN = '1234';

    /** @var array<string, Employee> */
    private array $people = [];

    public function run(): void
    {
        if (app()->isProduction()) {
            throw new RuntimeException('MobileDemoSeeder must never run in production.');
        }

        PermissionRegistry::syncDefaultRoles();

        DB::transaction(function (): void {
            $this->organisation();
            $this->leave();
            $this->content();
        });
    }

    private function organisation(): void
    {
        $zone = Zone::query()->updateOrCreate(['code' => 'D1'], ['name' => 'Demo Zone', 'is_active' => true]);
        $region = RegionalOffice::query()->updateOrCreate(['code' => 'D11'], ['zone_id' => $zone->id, 'name' => 'Demo Region', 'is_active' => true]);
        $otherRegion = RegionalOffice::query()->updateOrCreate(['code' => 'D12'], ['zone_id' => $zone->id, 'name' => 'Demo Region Two', 'is_active' => true]);

        $geo = ['geofence_latitude' => 24.8103, 'geofence_longitude' => 88.9414, 'geofence_radius_meters' => 200, 'geofence_max_accuracy_meters' => 100, 'geofence_enabled' => true];
        $head = $this->branch('9000', 'Demo Head Office', null, true, $geo);
        $north = $this->branch('9001', 'Demo North Branch', $region->id, false, $geo);
        $south = $this->branch('9002', 'Demo South Branch', $otherRegion->id, false, $geo);

        $microfinance = Department::query()->firstOrCreate(['name' => 'Microfinance']);
        $hr = Department::query()->firstOrCreate(['name' => 'Human Resources']);
        $finance = Department::query()->firstOrCreate(['name' => 'Finance and Accounts']);

        // key => [name, name_bn, pin, designation, role, branch, department]
        $rows = [
            'admin' => ['Demo Admin', 'ডেমো অ্যাডমিন', '9101', 'Manager (IT)', 'Super Admin', $head, $hr],
            'ed' => ['Demo Executive', 'ডেমো নির্বাহী', '9102', 'Executive Director', 'Executive Director', $head, $hr],
            'director' => ['Demo Director', 'ডেমো পরিচালক', '9103', 'Director (Microfinance)', 'Director (Microfinance)', $head, $microfinance],
            'ad' => ['Demo Assistant Director', 'ডেমো সহকারী পরিচালক', '9104', 'Assistant Director (Microfinance)', 'Assistant Director (Microfinance)', $head, $microfinance],
            'hr' => ['Demo HR Admin', 'ডেমো এইচআর', '9105', 'Senior Officer (HR)', 'HR Admin', $head, $hr],
            'accounts' => ['Demo Accountant', 'ডেমো হিসাবরক্ষক', '9106', 'Senior Officer (Accounts)', 'Accountant', $head, $finance],
            'zm' => ['Demo Zonal', 'ডেমো জোনাল', '9107', 'Zonal Manager', 'Zonal Manager', $north, $microfinance],
            'rm' => ['Demo Regional', 'ডেমো আঞ্চলিক', '9108', 'Regional Manager', 'Regional Manager', $north, $microfinance],
            'bm' => ['Demo Branch Manager', 'ডেমো শাখা ব্যবস্থাপক', '9109', 'Branch Manager', 'Branch Manager', $north, $microfinance],
            'staff' => ['Demo Field Officer', 'ডেমো মাঠকর্মী', '9110', 'Field Officer', 'Employee', $north, $microfinance],
            'south_bm' => ['Demo South Manager', 'ডেমো দক্ষিণ ব্যবস্থাপক', '9111', 'Branch Manager', 'Branch Manager', $south, $microfinance],
            'south_staff' => ['Demo South Officer', 'ডেমো দক্ষিণ কর্মী', '9112', 'Field Officer', 'Employee', $south, $microfinance],
            'dept_head' => ['Demo Finance Head', 'ডেমো অর্থ প্রধান', '9113', 'Senior Officer (Finance)', 'Department Head', $head, $finance],
            'visitor' => ['Demo Visitor', 'ডেমো পরিদর্শক', '9114', 'Field Officer', 'Visitor', $head, $hr],
        ];

        foreach ($rows as $key => [$name, $bangla, $pin, $title, $role, $branch, $department]) {
            $this->people[$key] = $this->person($key, $name, $bangla, $pin, $title, $role, $branch, $department);
        }

        $zone->forceFill(['zone_manager_employee_id' => $this->people['zm']->id])->save();
        $region->forceFill(['regional_manager_employee_id' => $this->people['rm']->id])->save();
        $north->forceFill(['head_employee_id' => $this->people['bm']->id])->save();
        $south->forceFill(['head_employee_id' => $this->people['south_bm']->id])->save();
        $finance->forceFill(['head_employee_id' => $this->people['dept_head']->id])->save();
        $this->people['staff']->forceFill(['reporting_to' => $this->people['bm']->id])->save();
    }

    /** @param array<string, mixed> $geofence */
    private function branch(string $code, string $name, ?int $regionId, bool $headOffice, array $geofence): Branch
    {
        return Branch::query()->updateOrCreate(['branch_code' => $code], [
            'name' => $name,
            'regional_office_id' => $regionId,
            'is_head_office' => $headOffice,
            'is_active' => true,
            'allow_multi_day_movement' => $headOffice,
            'login_pin' => Hash::make(self::BRANCH_PIN),
            ...$geofence,
        ]);
    }

    private function person(string $key, string $name, string $bangla, string $pin, string $title, string $roleName, Branch $branch, Department $department): Employee
    {
        $designation = Designation::query()->firstOrCreate(['name' => $title]);
        $signature = 'signatures/demo-'.$key.'.png';
        Storage::disk('public')->put($signature, base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='));

        $employee = Employee::query()->where('pin', $pin)->first() ?? new Employee;
        $employee->forceFill([
            'employee_id' => 'DEMO-'.$pin,
            'pin' => $pin,
            'name_en' => $name,
            'name_bn' => $bangla,
            'email' => $key.'@demo.test',
            'mobile_personal' => '0170000'.$pin,
            'gender' => 'male',
            'joining_date' => '2018-01-01',
            'confirmation_date' => '2018-07-01',
            'department_id' => $department->id,
            'designation_id' => $designation->id,
            'current_branch_id' => $branch->id,
            'signature' => $signature,
            'status' => 'active',
        ])->save();

        $role = Role::query()->where('name', $roleName)->firstOrFail();
        $user = User::query()->where('username', 'demo_'.$key)->first() ?? new User;
        $user->forceFill([
            'name' => $name,
            'username' => 'demo_'.$key,
            'email' => $key.'@demo.test',
            'password' => Hash::make(self::PASSWORD),
            'role_id' => $role->id,
            'employee_id' => $employee->id,
            'branch_id' => $branch->id,
            'account_type' => 'staff',
            'active_status' => true,
            'signature' => $signature,
        ])->save();
        $user->roles()->sync([$role->id]);

        return $employee->fresh();
    }

    private function leave(): void
    {
        $casual = LeaveType::query()->updateOrCreate(['name' => 'Casual Leave'], ['days_allowed' => 14, 'is_paid' => true]);
        $medical = LeaveType::query()->updateOrCreate(['name' => 'Medical Leave'], ['days_allowed' => 14, 'is_paid' => true]);

        foreach ($this->people as $employee) {
            foreach ([$casual, $medical] as $type) {
                foreach ([(int) now()->year, (int) now()->year + 1] as $year) {
                    LeaveBalance::query()->firstOrCreate(
                        ['employee_id' => $employee->id, 'leave_type_id' => $type->id, 'year' => $year],
                        ['allocated_days' => 14, 'used_days' => 0, 'remaining_days' => 14],
                    );
                }
            }
        }

        foreach ([[3, 'Branch Manager'], [7, 'Regional Manager'], [365, 'Zonal Manager']] as [$days, $title]) {
            LeaveApprovalTier::query()->updateOrCreate(
                ['context' => 'branch', 'max_leave_days' => $days],
                ['approver_type' => 'designation', 'designation_id' => Designation::query()->where('name', $title)->value('id'), 'is_active' => true],
            );
        }
        LeaveApprovalTier::query()->updateOrCreate(
            ['context' => 'head_office', 'max_leave_days' => 365],
            ['approver_type' => 'executive_director', 'designation_id' => null, 'is_active' => true],
        );
    }

    private function content(): void
    {
        $adminId = User::query()->where('username', 'demo_admin')->value('id');

        if (Schema::hasTable('inventory_products')) {
            foreach ([['A4 Paper', 'INV-A4', 'ream'], ['Ball Pen', 'INV-PEN', 'pcs'], ['Ledger Book', 'INV-LDG', 'pcs']] as [$name, $code, $unit]) {
                DB::table('inventory_products')->updateOrInsert(['code' => $code], ['name' => $name, 'unit' => $unit, 'is_active' => true, 'created_at' => now(), 'updated_at' => now()]);
            }
        }

        $categoryId = DB::table('document_categories')->where('slug', 'forms-templates')->value('id')
            ?? DB::table('document_categories')->insertGetId(['name' => 'Forms & Templates', 'slug' => 'forms-templates', 'created_by' => $adminId, 'created_at' => now(), 'updated_at' => now()]);
        Storage::disk('public')->put('documents/demo-policy.txt', "Demo leave policy\n");
        DB::table('documents')->updateOrInsert(['title' => 'Demo Leave Policy'], [
            'category_id' => $categoryId, 'file_name' => 'demo-policy.txt', 'file_path' => 'documents/demo-policy.txt', 'file_type' => 'txt',
            'file_size_bytes' => 18, 'mime_type' => 'text/plain', 'is_pinned' => true, 'uploaded_by' => $adminId, 'created_at' => now(), 'updated_at' => now(),
        ]);

        DB::table('holidays')->updateOrInsert(['title' => 'Demo Holiday', 'date' => now()->addMonth()->toDateString()], ['created_at' => now(), 'updated_at' => now()]);
    }
}

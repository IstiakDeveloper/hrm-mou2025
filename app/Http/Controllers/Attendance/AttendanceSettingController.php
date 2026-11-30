<?php

namespace App\Http\Controllers\Attendance;

use App\Http\Controllers\Controller;
use App\Models\AttendanceDevice;
use App\Models\AttendanceDeviceCommand;
use App\Models\AttendanceDeviceUser;
use App\Models\AttendanceSetting;
use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\GuardShiftSetting;
use App\Models\MovementAttendanceRule;
use App\Models\OfficeOpenDate;
use App\Models\Project;
use App\Models\ZktecoSyncSetting;
use App\Services\AdmsDeviceCommandService;
use App\Services\MovementAttendancePolicy;
use App\Services\MultiBranchAttendanceService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Inertia\Inertia;

class AttendanceSettingController extends Controller
{
    /**
     * HTML time inputs send "HH:mm"; DB stores "HH:mm:ss". Validation uses H:i:s.
     */
    private function normalizeTimeToHis(?string $value): ?string
    {
        if ($value === null || $value === '') {
            return null;
        }

        if (preg_match('/^([01]\d|2[0-3]):[0-5]\d:[0-5]\d$/', $value)) {
            return $value;
        }

        if (preg_match('/^([01]\d|2[0-3]):[0-5]\d$/', $value)) {
            return $value.':00';
        }

        return $value;
    }

    /**
     * DB time → "HH:mm" for <input type="time" />
     */
    private function formatTimeForInput(mixed $value): string
    {
        if (! is_string($value) || $value === '') {
            return '09:00';
        }

        $parts = explode(':', $value);
        if (count($parts) < 2) {
            return '09:00';
        }

        $h = str_pad((string) (int) $parts[0], 2, '0', STR_PAD_LEFT);
        $m = str_pad((string) (int) $parts[1], 2, '0', STR_PAD_LEFT);

        return "{$h}:{$m}";
    }

    /**
     * @return list<int>
     */
    private function normalizeWeekendDays(mixed $raw): array
    {
        if (is_array($raw)) {
            return array_values(array_unique(array_map('intval', $raw)));
        }

        if (is_string($raw)) {
            $decoded = json_decode($raw, true);

            return is_array($decoded)
                ? array_values(array_unique(array_map('intval', $decoded)))
                : [];
        }

        return [];
    }

    /**
     * Display a listing of attendance settings.
     */
    public function index()
    {
        $settings = AttendanceSetting::with('branch')
            ->orderBy('id')
            ->get();

        $branches = Branch::all();

        return Inertia::render('attendance/settings/index', [
            'settings' => $settings,
            'branches' => $branches,
            'isBulkAttendanceEnabled' => AttendanceSetting::isBulkAttendanceEnabled(),
            'guardShift' => GuardShiftSetting::current()->present(),
            'designations' => Designation::query()->orderBy('name')->get(['id', 'name']),
            'attlogKeepDays' => ZktecoSyncSetting::attlogKeepDays(),
            'devicePushes' => $this->devicePushRows(),
            'officeOpenDates' => $this->officeOpenDateRows(),
            'multiBranchPermissions' => $this->multiBranchPermissionsData(),
            'movementAutoAttendance' => $this->movementAutoAttendanceData(),
        ]);
    }

    /**
     * @return list<array{id: int, date: string, note: ?string}>
     */
    private function officeOpenDateRows(): array
    {
        if (! Schema::hasTable('office_open_dates')) {
            return [];
        }

        return OfficeOpenDate::query()
            ->orderByDesc('date')
            ->get(['id', 'date', 'note'])
            ->map(fn (OfficeOpenDate $row) => [
                'id' => $row->id,
                'date' => $row->date->format('Y-m-d'),
                'note' => $row->note,
            ])
            ->values()
            ->all();
    }

    /**
     * Mark one calendar date as a working day without changing Friday/Saturday weekends.
     */
    public function storeOfficeOpenDate(Request $request)
    {
        $data = $request->validate([
            'date' => 'required|date|unique:office_open_dates,date',
            'note' => 'nullable|string|max:255',
        ]);

        OfficeOpenDate::create([
            'date' => $data['date'],
            'note' => $data['note'] ?? null,
        ]);
        OfficeOpenDate::forgetCache();

        return redirect()->route('attendance.settings.index')
            ->with('success', 'That date is now a working day. Other Fridays and Saturdays stay weekends.');
    }

    public function destroyOfficeOpenDate(OfficeOpenDate $officeOpenDate)
    {
        $officeOpenDate->delete();
        OfficeOpenDate::forgetCache();

        return redirect()->route('attendance.settings.index')
            ->with('success', 'Office open date removed. That day follows the weekend again.');
    }

    /**
     * Save / update multi-branch attendance approval for a project.
     */
    public function saveProjectBranches(Request $request, MultiBranchAttendanceService $service)
    {
        $data = $request->validate([
            'project_id' => 'required|exists:projects,id',
            'branch_ids' => 'required|array|min:1',
            'branch_ids.*' => 'integer|exists:branches,id',
        ]);

        $project = Project::findOrFail($data['project_id']);
        $service->syncProjectBranches((int) $data['project_id'], $data['branch_ids']);

        $count = count($data['branch_ids']);

        return redirect()->route('attendance.settings.index')
            ->with('success', "{$project->name} project staff are now approved for attendance across {$count} branches.");
    }

    /**
     * Remove multi-branch attendance permissions for a project.
     */
    public function destroyProjectBranches(Project $project, MultiBranchAttendanceService $service)
    {
        $service->removeProjectBranches($project->id);

        return redirect()->route('attendance.settings.index')
            ->with('success', "Multi-branch attendance permissions removed for {$project->name}.");
    }

    /**
     * Save / update multi-branch attendance approval for a specific employee.
     */
    public function saveEmployeeBranches(Request $request, MultiBranchAttendanceService $service)
    {
        $data = $request->validate([
            'employee_id' => 'required|exists:employees,id',
            'branch_ids' => 'required|array|min:1',
            'branch_ids.*' => 'integer|exists:branches,id',
        ]);

        $employee = Employee::findOrFail($data['employee_id']);
        $service->syncEmployeeBranches((int) $data['employee_id'], $data['branch_ids']);

        $count = count($data['branch_ids']);
        $name = trim((string) ($employee->name_en ?: $employee->name_bn ?: $employee->employee_id));

        return redirect()->route('attendance.settings.index')
            ->with('success', "{$name} is now approved for attendance across {$count} additional branches.");
    }

    /**
     * Remove multi-branch attendance permissions for an employee.
     */
    public function destroyEmployeeBranches(Employee $employee, MultiBranchAttendanceService $service)
    {
        $service->removeEmployeeBranches($employee->id);
        $name = trim((string) ($employee->name_en ?: $employee->name_bn ?: $employee->employee_id));

        return redirect()->route('attendance.settings.index')
            ->with('success', "Extra branch attendance permissions removed for {$name}.");
    }

    public function updateMovementAttendance(Request $request, Employee $employee)
    {
        $mode = $request->validate(['mode' => 'required|in:default,enabled,disabled'])['mode'];
        $override = $mode === 'default' ? null : $mode === 'enabled';
        DB::transaction(function () use ($employee, $override, $request) {
            $employee = Employee::whereKey($employee->id)->lockForUpdate()->firstOrFail();
            $previous = $employee->movement_attendance_override;
            if ($previous === $override) {
                return;
            }
            $employee->movement_attendance_override = $override;
            $employee->saveQuietly();
            activity('attendance')->causedBy($request->user())->performedOn($employee)
                ->withProperties(['previous' => $previous, 'override' => $override])
                ->log('Updated movement auto attendance assignment');
        });

        return back()->with('success', 'Movement auto attendance assignment saved.');
    }

    public function saveMovementAttendanceRules(Request $request)
    {
        $data = $request->validate([
            'scope_type' => 'required|in:branch,project,department',
            'scope_ids' => 'required|array|min:1',
            'scope_ids.*' => 'required|integer|min:1',
            'is_enabled' => 'required|boolean',
        ]);

        $scopeType = $data['scope_type'];
        $scopeIds = array_values(array_unique(array_map('intval', $data['scope_ids'])));
        $isEnabled = (bool) $data['is_enabled'];

        $table = match ($scopeType) {
            MovementAttendanceRule::SCOPE_BRANCH => 'branches',
            MovementAttendanceRule::SCOPE_PROJECT => 'projects',
            MovementAttendanceRule::SCOPE_DEPARTMENT => 'departments',
        };

        $validIds = DB::table($table)->whereIn('id', $scopeIds)->pluck('id')->map(fn ($id) => (int) $id)->all();
        if (count($validIds) !== count($scopeIds)) {
            return back()->withErrors(['scope_ids' => 'One or more selected items could not be found.']);
        }

        $userId = $request->user()?->id;

        DB::transaction(function () use ($scopeType, $validIds, $isEnabled, $userId, $request) {
            foreach ($validIds as $scopeId) {
                $existing = MovementAttendanceRule::query()
                    ->where('scope_type', $scopeType)
                    ->where('scope_id', $scopeId)
                    ->lockForUpdate()
                    ->first();

                if ($existing) {
                    $previous = $existing->is_enabled;
                    $existing->is_enabled = $isEnabled;
                    $existing->updated_by = $userId;
                    $existing->save();
                } else {
                    $previous = null;
                    $existing = MovementAttendanceRule::create([
                        'scope_type' => $scopeType,
                        'scope_id' => $scopeId,
                        'is_enabled' => $isEnabled,
                        'created_by' => $userId,
                        'updated_by' => $userId,
                    ]);
                }

                activity('attendance')->causedBy($request->user())->performedOn($existing)
                    ->withProperties([
                        'scope_type' => $scopeType,
                        'scope_id' => $scopeId,
                        'previous' => $previous,
                        'is_enabled' => $isEnabled,
                    ])
                    ->log('Saved movement auto attendance rule');
            }
        });

        $count = count($validIds);

        return back()->with('success', "Movement auto attendance rule saved for {$count} {$scopeType}(s).");
    }

    public function destroyMovementAttendanceRule(Request $request, MovementAttendanceRule $rule)
    {
        $meta = [
            'scope_type' => $rule->scope_type,
            'scope_id' => $rule->scope_id,
            'is_enabled' => $rule->is_enabled,
        ];

        $rule->delete();

        activity('attendance')->causedBy($request->user())
            ->withProperties($meta)
            ->log('Removed movement auto attendance rule');

        return back()->with('success', 'Movement auto attendance rule removed.');
    }

    /**
     * @return array<string, mixed>
     */
    private function movementAutoAttendanceData(): array
    {
        $activeEmployees = MovementAttendancePolicy::employees()
            ->where('status', 'active')
            ->get();

        $headOfficeCount = 0;
        $rmZmCount = 0;
        $branchCounts = [];
        $projectCounts = [];
        $departmentCounts = [];

        foreach ($activeEmployees as $emp) {
            if ($emp->current_branch_id) {
                $branchCounts[(int) $emp->current_branch_id] = ($branchCounts[(int) $emp->current_branch_id] ?? 0) + 1;
            }
            if ($emp->project_id) {
                $projectCounts[(int) $emp->project_id] = ($projectCounts[(int) $emp->project_id] ?? 0) + 1;
            }
            if ($emp->department_id) {
                $departmentCounts[(int) $emp->department_id] = ($departmentCounts[(int) $emp->department_id] ?? 0) + 1;
            }

            $reason = MovementAttendancePolicy::defaultReason($emp);
            if ($reason === 'Head Office') {
                $headOfficeCount++;
            } elseif (in_array($reason, ['Regional Manager', 'Zonal Manager'], true)) {
                $rmZmCount++;
            }
        }

        $branches = Branch::query()
            ->where('is_active', true)
            ->orderByDesc('is_head_office')
            ->orderBy('name')
            ->get(['id', 'name', 'branch_code', 'is_head_office'])
            ->map(fn (Branch $b) => [
                'id' => $b->id,
                'name' => $b->name,
                'code' => $b->branch_code,
                'is_head_office' => (bool) $b->is_head_office,
                'staff_count' => $branchCounts[$b->id] ?? 0,
            ])
            ->values()
            ->all();

        $projects = Project::query()
            ->where('is_active', true)
            ->orderBy('name')
            ->get(['id', 'name', 'code'])
            ->map(fn (Project $p) => [
                'id' => $p->id,
                'name' => $p->name,
                'code' => $p->code,
                'staff_count' => $projectCounts[$p->id] ?? 0,
            ])
            ->values()
            ->all();

        $departments = Department::query()
            ->orderBy('name')
            ->get(['id', 'name'])
            ->map(fn (Department $d) => [
                'id' => $d->id,
                'name' => $d->name,
                'staff_count' => $departmentCounts[$d->id] ?? 0,
            ])
            ->values()
            ->all();

        $branchMap = collect($branches)->keyBy('id');
        $projectMap = collect($projects)->keyBy('id');
        $departmentMap = collect($departments)->keyBy('id');

        $rules = [];

        if (Schema::hasTable('movement_attendance_rules')) {
            foreach (MovementAttendanceRule::query()->orderBy('scope_type')->orderBy('id')->get() as $rule) {
                $target = match ($rule->scope_type) {
                    MovementAttendanceRule::SCOPE_BRANCH => $branchMap->get($rule->scope_id) ?? Branch::withTrashed()->find($rule->scope_id),
                    MovementAttendanceRule::SCOPE_PROJECT => $projectMap->get($rule->scope_id) ?? Project::find($rule->scope_id),
                    MovementAttendanceRule::SCOPE_DEPARTMENT => $departmentMap->get($rule->scope_id) ?? Department::find($rule->scope_id),
                    default => null,
                };

                if (! $target) {
                    continue;
                }

                $name = is_array($target) ? $target['name'] : $target->name;
                $code = is_array($target) ? ($target['code'] ?? null) : ($target->branch_code ?? $target->code ?? null);
                $isHo = is_array($target) ? (bool) ($target['is_head_office'] ?? false) : (bool) ($target->is_head_office ?? false);
                $staffCount = is_array($target)
                    ? ($target['staff_count'] ?? 0)
                    : match ($rule->scope_type) {
                        MovementAttendanceRule::SCOPE_BRANCH => $branchCounts[$rule->scope_id] ?? 0,
                        MovementAttendanceRule::SCOPE_PROJECT => $projectCounts[$rule->scope_id] ?? 0,
                        MovementAttendanceRule::SCOPE_DEPARTMENT => $departmentCounts[$rule->scope_id] ?? 0,
                        default => 0,
                    };

                $rules[] = [
                    'id' => $rule->id,
                    'key' => "{$rule->scope_type}-{$rule->scope_id}",
                    'scope_type' => $rule->scope_type,
                    'scope_id' => $rule->scope_id,
                    'name' => $name,
                    'code' => $code,
                    'is_enabled' => (bool) $rule->is_enabled,
                    'affected_count' => $staffCount,
                    'default_note' => $rule->scope_type === MovementAttendanceRule::SCOPE_BRANCH && $isHo
                        ? 'Head Office (Default: Enabled)'
                        : ucfirst($rule->scope_type).' rule',
                ];
            }
        }

        foreach ($activeEmployees as $emp) {
            if ($emp->movement_attendance_override === null) {
                continue;
            }

            $defaultReason = MovementAttendancePolicy::defaultReason($emp);
            $rules[] = [
                'id' => $emp->id,
                'key' => "employee-{$emp->id}",
                'scope_type' => 'employee',
                'scope_id' => $emp->id,
                'name' => trim((string) ($emp->name_en ?: $emp->name_bn ?: $emp->employee_id)),
                'code' => $emp->pin ?: $emp->employee_id,
                'designation' => $emp->designation?->name,
                'branch_name' => $emp->branch?->name,
                'is_enabled' => (bool) $emp->movement_attendance_override,
                'affected_count' => 1,
                'default_note' => $defaultReason ? "Default: Enabled ({$defaultReason})" : 'Default: Disabled (Branch staff)',
            ];
        }

        return [
            'defaults' => [
                'head_office_count' => $headOfficeCount,
                'rm_zm_count' => $rmZmCount,
                'total_default_enabled' => $headOfficeCount + $rmZmCount,
                'total_active_employees' => $activeEmployees->count(),
            ],
            'rules' => $rules,
            'branches' => $branches,
            'projects' => $projects,
            'departments' => $departments,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function multiBranchPermissionsData(): array
    {
        $service = app(MultiBranchAttendanceService::class);

        return [
            'projects' => $service->getProjectPermissionsSummary(),
            'employees' => $service->getEmployeePermissionsSummary(),
            'allProjects' => Project::query()->where('is_active', true)->orderBy('name')->get(['id', 'name', 'code'])->all(),
            'allEmployees' => MovementAttendancePolicy::employees()
                ->where('status', 'active')
                ->orderBy('name_en')
                ->get()
                ->map(fn ($e) => [
                    'id' => $e->id,
                    'employee_code' => $e->employee_id,
                    'designation' => $e->designation?->name,
                    'name_bn' => $e->name_bn,
                    'default_reason' => MovementAttendancePolicy::defaultReason($e),
                    'override' => $e->movement_attendance_override,
                    'pin' => $e->pin,
                    'name' => trim((string) ($e->name_en ?: $e->name_bn ?: $e->employee_id)),
                    'branch_name' => $e->branch?->name,
                    'branch_id' => $e->current_branch_id,
                    'project_id' => $e->project_id,
                ])->values()->all(),
        ];
    }

    /**
     * How many days of punch logs the machines keep. Does not touch users.
     */
    public function updateDeviceLogKeep(Request $request)
    {
        $data = $request->validate([
            'attlog_keep_days' => 'required|integer|min:1|max:90',
        ]);

        $days = (int) $data['attlog_keep_days'];
        $setting = ZktecoSyncSetting::current();
        $setting->attlog_keep_days = $days;
        $setting->save();

        if (Schema::hasColumn('attendance_devices', 'adms_attlog_keep_days')) {
            AttendanceDevice::query()->update(['adms_attlog_keep_days' => $days]);
        }

        return redirect()->route('attendance.settings.index')
            ->with('success', "Devices will drop punch logs older than {$days} days. Names, fingerprints, and faces stay on the machine.");
    }

    /**
     * Ask one device who is already enrolled, then add only the missing IDs.
     */
    public function pushMissingDeviceUsers(Request $request, AttendanceDevice $device, AdmsDeviceCommandService $commands)
    {
        $data = $request->validate([
            'employee_ids' => 'required|array|min:1',
            'employee_ids.*' => 'integer',
        ]);

        if (! $device->acceptsAdms()) {
            return redirect()->route('attendance.settings.index')
                ->with('error', 'Turn on live ADMS for this device before pushing employees.');
        }

        if (! Schema::hasTable('attendance_device_commands')) {
            return redirect()->route('attendance.settings.index')
                ->with('error', 'Device push is not ready yet. Run the latest migration.');
        }

        $queued = $commands->queueSelected($device, $data['employee_ids']);

        if ($queued === 0) {
            return redirect()->route('attendance.settings.index')
                ->with('error', 'No one was queued. They are already on the device, or they have no device number.');
        }

        $waiting = $device->adms_link === 'connected'
            ? 'The device will add them on its next check-in.'
            : 'The device is not connected right now, so this waits until the machine calls the server.';

        return redirect()->route('attendance.settings.index')
            ->with('success', "{$queued} selected employees are queued. Only their ID and name are sent. People already on the device are skipped. {$waiting}");
    }

    /**
     * Toggle bulk attendance feature on or off (Super Admin Only).
     */
    public function toggleBulkAttendance(Request $request)
    {
        $user = \Illuminate\Support\Facades\Auth::user();
        abort_unless($user && $user->isSuperAdmin(), 403, 'Super Admin access required.');

        $enabled = (bool) $request->input('enable_bulk_attendance', false);

        $updated = AttendanceSetting::query()->update(['enable_bulk_attendance' => $enabled]);
        if ($updated === 0) {
            AttendanceSetting::create([
                'branch_id' => Branch::first()?->id ?? 1,
                'work_start_time' => '09:00:00',
                'work_end_time' => '17:00:00',
                'late_threshold_minutes' => 15,
                'half_day_hours' => 4,
                'weekend_days' => [5, 6],
                'enable_bulk_attendance' => $enabled,
            ]);
        }

        if ($request->wantsJson()) {
            return response()->json([
                'success' => true,
                'enable_bulk_attendance' => $enabled,
                'message' => 'Bulk attendance generator button has been '.($enabled ? 'enabled' : 'disabled').'.',
            ]);
        }

        return redirect()->back()->with('success', 'Bulk attendance generator button has been '.($enabled ? 'enabled' : 'disabled').'.');
    }

    /**
     * Toggle multi-day movement feature for a branch (Super Admin or Attendance Admin).
     */
    public function toggleMultiDayMovement(Request $request)
    {
        $user = \Illuminate\Support\Facades\Auth::user();
        abort_unless($user && ($user->isSuperAdmin() || $user->hasPermission('attendance.admin')), 403, 'Unauthorized.');

        if ($request->boolean('all')) {
            $enabled = (bool) $request->boolean('enabled');
            Branch::query()->update(['allow_multi_day_movement' => $enabled]);
            AttendanceSetting::query()->update(['allow_multi_day_movement' => $enabled]);

            if ($request->wantsJson()) {
                return response()->json([
                    'success' => true,
                    'all' => true,
                    'enabled' => $enabled,
                    'message' => 'Multi-day movement has been '.($enabled ? 'enabled' : 'disabled').' for all branches.',
                ]);
            }

            return redirect()->back()->with('success', 'Multi-day movement has been '.($enabled ? 'enabled' : 'disabled').' for all branches.');
        }

        $request->validate([
            'branch_id' => 'required|exists:branches,id',
            'enabled' => 'required|boolean',
        ]);

        $branch = Branch::findOrFail($request->branch_id);
        $enabled = (bool) $request->boolean('enabled');
        $branch->update(['allow_multi_day_movement' => $enabled]);

        AttendanceSetting::where('branch_id', $branch->id)->update([
            'allow_multi_day_movement' => $enabled,
        ]);

        if ($request->wantsJson()) {
            return response()->json([
                'success' => true,
                'branch_id' => $branch->id,
                'allow_multi_day_movement' => $enabled,
                'message' => 'Multi-day movement has been '.($enabled ? 'enabled' : 'disabled')." for {$branch->name}.",
            ]);
        }

        return redirect()->back()->with('success', 'Multi-day movement has been '.($enabled ? 'enabled' : 'disabled')." for {$branch->name}.");
    }

    /**
     * Company-wide day/night windows for rotating security guards.
     */
    public function updateGuardShift(Request $request)
    {
        $request->merge([
            'day_start' => $this->normalizeTimeToHis($request->input('day_start')) ?? '',
            'day_end' => $this->normalizeTimeToHis($request->input('day_end')) ?? '',
            'night_start' => $this->normalizeTimeToHis($request->input('night_start')) ?? '',
            'night_end' => $this->normalizeTimeToHis($request->input('night_end')) ?? '',
            'designation_ids' => array_values(array_unique(array_map(
                'intval',
                (array) $request->input('designation_ids', [])
            ))),
        ]);

        $data = $request->validate([
            'is_enabled' => 'required|boolean',
            'work_on_weekend' => 'required|boolean',
            'day_start' => 'required|date_format:H:i:s',
            'day_end' => 'required|date_format:H:i:s',
            'night_start' => 'required|date_format:H:i:s',
            'night_end' => 'required|date_format:H:i:s',
            'grace_minutes' => 'required|integer|min:0|max:180',
            'designation_ids' => 'array',
            'designation_ids.*' => 'integer|exists:designations,id',
        ]);

        $setting = GuardShiftSetting::query()->orderBy('id')->first() ?? new GuardShiftSetting;
        $setting->fill($data);
        $setting->save();
        GuardShiftSetting::forgetCurrent();

        return redirect()->route('attendance.settings.index')
            ->with('success', 'Security guard shift settings saved.');
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function devicePushRows(): array
    {
        $devices = AttendanceDevice::query()->with('branch:id,name')->orderBy('name')->get();
        $hasUsers = Schema::hasTable('attendance_device_users');
        $hasCommands = Schema::hasTable('attendance_device_commands');
        $commands = app(AdmsDeviceCommandService::class);
        $rows = [];

        foreach ($devices as $device) {
            $known = $hasUsers
                ? AttendanceDeviceUser::query()->where('attendance_device_id', $device->id)->count()
                : 0;
            $pending = $hasCommands
                ? AttendanceDeviceCommand::query()
                    ->where('attendance_device_id', $device->id)
                    ->whereIn('status', ['pending', 'sent'])
                    ->count()
                : 0;

            $rows[] = [
                'id' => $device->id,
                'name' => $device->name,
                'branch_name' => $device->branch?->name,
                'adms_enabled' => $device->acceptsAdms(),
                'adms_link' => $device->adms_link,
                'last_adms_at' => $device->last_adms_at?->toIso8601String(),
                'known_users' => $known,
                'pending_commands' => $pending,
                'missing_users' => $known > 0 ? $commands->missingCount($device) : null,
                'employees' => $hasUsers ? $commands->candidateRows($device) : [],
            ];
        }

        return $rows;
    }

    /**
     * Show form to create new attendance settings.
     */
    public function create()
    {
        $branches = Branch::whereDoesntHave('attendanceSettings')->get();

        return Inertia::render('attendance/settings/create', [
            'branches' => $branches,
        ]);
    }

    /**
     * Store a newly created attendance settings.
     */
    public function store(Request $request)
    {
        $request->merge([
            'work_start_time' => $this->normalizeTimeToHis($request->input('work_start_time')) ?? '',
            'work_end_time' => $this->normalizeTimeToHis($request->input('work_end_time')) ?? '',
        ]);

        $data = $request->validate([
            'branch_id' => 'required|exists:branches,id|unique:attendance_settings,branch_id',
            'work_start_time' => 'required|date_format:H:i:s',
            'work_end_time' => 'required|date_format:H:i:s',
            'late_threshold_minutes' => 'required|integer|min:0',
            'half_day_hours' => 'required|integer|min:1',
            'weekend_days' => 'required|array|min:1',
            'weekend_days.*' => 'integer|min:0|max:6',
            'allow_multi_day_movement' => 'sometimes|boolean',
        ]);

        $data['weekend_days'] = array_values(array_unique(array_map('intval', $data['weekend_days'])));

        $setting = AttendanceSetting::create($data);

        if ($request->has('allow_multi_day_movement')) {
            Branch::where('id', $data['branch_id'])->update([
                'allow_multi_day_movement' => (bool) $request->boolean('allow_multi_day_movement'),
            ]);
        }

        return redirect()->route('attendance.settings.index')
            ->with('success', 'Attendance settings created successfully.');
    }

    /**
     * Show form to edit attendance settings.
     */
    public function edit(AttendanceSetting $setting)
    {
        $branches = Branch::all();

        $payload = $setting->toArray();
        $payload['work_start_time'] = $this->formatTimeForInput($setting->work_start_time);
        $payload['work_end_time'] = $this->formatTimeForInput($setting->work_end_time);
        $payload['weekend_days'] = $this->normalizeWeekendDays($setting->weekend_days);
        $payload['allow_multi_day_movement'] = (bool) ($setting->allow_multi_day_movement ?? false);

        return Inertia::render('attendance/settings/edit', [
            'setting' => $payload,
            'branches' => $branches,
        ]);
    }

    /**
     * Update the specified attendance settings.
     */
    public function update(Request $request, AttendanceSetting $setting)
    {
        $request->merge([
            'work_start_time' => $this->normalizeTimeToHis($request->input('work_start_time')) ?? '',
            'work_end_time' => $this->normalizeTimeToHis($request->input('work_end_time')) ?? '',
        ]);

        $data = $request->validate([
            'branch_id' => 'required|exists:branches,id|unique:attendance_settings,branch_id,'.$setting->getKey(),
            'work_start_time' => 'required|date_format:H:i:s',
            'work_end_time' => 'required|date_format:H:i:s',
            'late_threshold_minutes' => 'required|integer|min:0',
            'half_day_hours' => 'required|integer|min:1',
            'weekend_days' => 'required|array|min:1',
            'weekend_days.*' => 'integer|min:0|max:6',
            'allow_multi_day_movement' => 'sometimes|boolean',
        ]);

        $data['weekend_days'] = array_values(array_unique(array_map('intval', $data['weekend_days'])));

        $setting->update($data);

        if ($request->has('allow_multi_day_movement')) {
            Branch::where('id', $data['branch_id'])->update([
                'allow_multi_day_movement' => (bool) $request->boolean('allow_multi_day_movement'),
            ]);
        }

        return redirect()->route('attendance.settings.index')
            ->with('success', 'Attendance settings updated successfully.');
    }

    /**
     * Delete the specified attendance settings.
     */
    public function destroy(AttendanceSetting $setting)
    {
        $setting->delete();

        return redirect()->route('attendance.settings.index')
            ->with('success', 'Attendance settings deleted successfully.');
    }
}

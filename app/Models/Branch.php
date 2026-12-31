<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\SoftDeletes;

class Branch extends Model
{
    use HasFactory;
    use SoftDeletes;

    protected $fillable = [
        'regional_office_id',
        'name',
        'address',
        'contact_number',
        'email',
        'branch_code',
        'head_employee_id',
        'branch_head_designation_id',
        'is_head_office',
        'is_active',
        'login_pin',
        'branch_user_id',
        'allow_multi_day_movement',
        'geofence_latitude',
        'geofence_longitude',
        'geofence_radius_meters',
        'geofence_max_accuracy_meters',
        'geofence_enabled',
    ];

    protected $hidden = [
        'login_pin',
    ];

    protected $casts = [
        'is_head_office' => 'boolean',
        'allow_multi_day_movement' => 'boolean',
        'is_active' => 'boolean',
        'geofence_latitude' => 'float',
        'geofence_longitude' => 'float',
        'geofence_radius_meters' => 'integer',
        'geofence_max_accuracy_meters' => 'integer',
        'geofence_enabled' => 'boolean',
    ];

    public function regionalOffice(): BelongsTo
    {
        return $this->belongsTo(RegionalOffice::class);
    }

    public function headEmployee(): BelongsTo
    {
        return $this->belongsTo(Employee::class, 'head_employee_id');
    }

    public function branchHeadDesignation(): BelongsTo
    {
        return $this->belongsTo(Designation::class, 'branch_head_designation_id');
    }

    public function resolveBranchHeadEmployee(): ?Employee
    {
        if ($this->branch_head_designation_id) {
            $byDesignation = Employee::query()
                ->where('status', 'active')
                ->where('current_branch_id', $this->id)
                ->where('designation_id', $this->branch_head_designation_id)
                ->orderBy('id', 'desc')
                ->first();

            if ($byDesignation) {
                return $byDesignation;
            }
        }

        if ($this->head_employee_id) {
            $head = Employee::query()
                ->where('status', 'active')
                ->where('current_branch_id', $this->id)
                ->find($this->head_employee_id);

            if ($head) {
                return $head;
            }
        }

        // Fallback to any active Branch Manager / Acting Branch Manager in this branch
        return Employee::query()
            ->where('status', 'active')
            ->where('current_branch_id', $this->id)
            ->whereHas('designation', function ($q) {
                $q->where(function ($inner) {
                    $inner->where('name', 'like', '%Branch Manager%')
                        ->orWhere('name', 'like', '%Acting BM%')
                        ->orWhere('name', 'like', 'SBM%')
                        ->orWhere('name', 'BM')
                        ->orWhere('name', 'like', 'BM-%');
                })
                    ->where('name', 'not like', '%Assistant%')
                    ->where('name', 'not like', '%Zonal%')
                    ->where('name', 'not like', '%Regional%');
            })
            ->orderByRaw("CASE WHEN EXISTS (SELECT 1 FROM designations d WHERE d.id = employees.designation_id AND LOWER(d.name) LIKE '%acting%') THEN 1 ELSE 0 END")
            ->orderBy('id', 'desc')
            ->first();
    }

    public function isEmployeeBranchHead(Employee $employee): bool
    {
        if ((int) $employee->current_branch_id !== (int) $this->id) {
            return false;
        }

        if ($this->head_employee_id && (int) $employee->id === (int) $this->head_employee_id) {
            return true;
        }

        if ($this->branch_head_designation_id && (int) $employee->designation_id === (int) $this->branch_head_designation_id) {
            return true;
        }

        $resolved = $this->resolveBranchHeadEmployee();

        return $resolved !== null && (int) $resolved->id === (int) $employee->id;
    }

    public function employees()
    {
        return $this->hasMany(Employee::class, 'current_branch_id');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where($query->getModel()->getTable().'.is_active', true);
    }

    public function hasActiveEmployees(): bool
    {
        return $this->employees()->where('status', 'active')->exists();
    }

    public function activeEmployeesCount(): int
    {
        return (int) $this->employees()->where('status', 'active')->count();
    }

    public function departments()
    {
        return $this->hasMany(Department::class);
    }

    public function attendanceDevices()
    {
        return $this->hasMany(AttendanceDevice::class);
    }

    public function attendanceSettings()
    {
        return $this->hasOne(AttendanceSetting::class);
    }

    public function users()
    {
        return $this->hasMany(User::class);
    }

    public function projectAttendance()
    {
        return $this->belongsToMany(Project::class, 'project_attendance_branches');
    }

    public function employeeAttendance()
    {
        return $this->belongsToMany(Employee::class, 'employee_attendance_branches');
    }

    public function branchUser()
    {
        return $this->belongsTo(User::class, 'branch_user_id');
    }

    public function hasLoginPin(): bool
    {
        return filled($this->login_pin);
    }

    public function verifyLoginPin(string $pin): bool
    {
        if (! $this->login_pin) {
            return false;
        }

        return \Illuminate\Support\Facades\Hash::check($pin, $this->login_pin);
    }
}

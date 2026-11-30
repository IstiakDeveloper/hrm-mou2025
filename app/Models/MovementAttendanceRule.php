<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class MovementAttendanceRule extends Model
{
    public const SCOPE_BRANCH = 'branch';

    public const SCOPE_PROJECT = 'project';

    public const SCOPE_DEPARTMENT = 'department';

    public const SCOPES = [
        self::SCOPE_BRANCH,
        self::SCOPE_PROJECT,
        self::SCOPE_DEPARTMENT,
    ];

    protected $fillable = [
        'scope_type',
        'scope_id',
        'is_enabled',
        'created_by',
        'updated_by',
    ];

    protected $casts = [
        'scope_id' => 'integer',
        'is_enabled' => 'boolean',
    ];
}

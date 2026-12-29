<?php

namespace App\Http\Controllers\API\V1;

use App\Http\Controllers\Controller;
use App\Services\Mobile\MobileApprovalInboxService;
use App\Services\Mobile\MobileTasksService;
use App\Services\Mobile\PendingHolderService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TasksController extends Controller
{
    public function __construct(private readonly MobileTasksService $tasks) {}

    public function approvals(Request $request, MobileApprovalInboxService $inbox): JsonResponse
    {
        $rows = $inbox->for($request->user());

        return response()->json(['data' => $rows, 'counts' => array_count_values(array_column($rows, 'module')), 'total' => count($rows)]);
    }

    /** Who each listed record is waiting for. */
    public function holders(Request $request, PendingHolderService $holders): JsonResponse
    {
        $input = $request->validate(['type' => 'required|string|max:80', 'ids' => 'required|string|max:800|regex:/^\d+(,\d+)*$/']);

        return response()->json(['data' => (object) $holders->for($request->user(), $input['type'], array_map('intval', explode(',', $input['ids'])))]);
    }

    public function __invoke(Request $request): JsonResponse
    {
        return response()->json($this->tasks->inbox($request->user()));
    }
}

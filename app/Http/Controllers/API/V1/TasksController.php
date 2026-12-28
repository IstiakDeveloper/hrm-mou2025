<?php

namespace App\Http\Controllers\API\V1;

use App\Http\Controllers\Controller;
use App\Services\Mobile\MobileApprovalInboxService;
use App\Services\Mobile\MobileTasksService;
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

    public function __invoke(Request $request): JsonResponse
    {
        return response()->json($this->tasks->inbox($request->user()));
    }
}

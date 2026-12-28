<?php

namespace App\Http\Controllers\API\V1;

use App\Http\Controllers\Controller;
use App\Models\Movement;
use App\Services\Mobile\MobileMovementService;
use App\Services\Mobile\WebActionGateway;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class MovementController extends Controller
{
    public function __construct(private readonly MobileMovementService $movements) {}

    public function mine(Request $request): JsonResponse
    {
        return response()->json($this->movements->listMine($request->user(), $request->query('status')));
    }

    public function team(Request $request): JsonResponse
    {
        return response()->json($this->movements->listTeam($request->user(), $request->query('status', 'active')));
    }

    public function show(Request $request, Movement $movement): JsonResponse
    {
        return response()->json(['movement' => $this->movements->show($request->user(), $movement)]);
    }

    public function store(Request $request): JsonResponse
    {
        return response()->json($this->movements->create($request->user(), $request), 201);
    }

    public function complete(Request $request, Movement $movement, WebActionGateway $gateway): Response
    {
        $input = $request->all();
        // Older app versions send no meter reading, so no log book can be written for them.
        $input['create_log_book'] = $request->filled('end_meter_reading');
        $input['forgot_return_time'] = $request->filled('actual_return_datetime');

        return $this->viaWeb($gateway->call($request, 'POST', "movements/{$movement->id}/complete", $input), $request, $movement);
    }

    public function cancel(Request $request, Movement $movement, WebActionGateway $gateway): Response
    {
        return $this->viaWeb($gateway->call($request, 'POST', "movements/{$movement->id}/cancel"), $request, $movement);
    }

    private function viaWeb(Response $response, Request $request, Movement $movement): Response
    {
        if (! $response->isSuccessful()) {
            return $response;
        }

        return response()->json([
            'message' => json_decode((string) $response->getContent(), true)['message'] ?? null,
            'movement' => $this->movements->show($request->user(), $movement->fresh()),
        ]);
    }

    public function penaltyStatus(Request $request): JsonResponse
    {
        return response()->json($this->movements->penaltyStatus($request->user()));
    }

    public function penaltySubmit(Request $request): JsonResponse
    {
        return response()->json($this->movements->submitPenalty($request->user(), $request));
    }
}

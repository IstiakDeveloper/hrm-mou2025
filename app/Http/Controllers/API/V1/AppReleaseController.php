<?php

namespace App\Http\Controllers\API\V1;

use App\Http\Controllers\Controller;
use App\Support\AppRelease;
use Illuminate\Http\JsonResponse;

/** Open to everyone, so an app that can no longer sign in can still update. */
class AppReleaseController extends Controller
{
    public function __invoke(string $platform): JsonResponse
    {
        return response()->json(['data' => AppRelease::latest($platform)])->header('Cache-Control', 'no-store');
    }
}

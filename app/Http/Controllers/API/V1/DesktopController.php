<?php

namespace App\Http\Controllers\API\V1;

use App\Http\Controllers\Controller;
use App\Services\Mobile\DesktopMenuService;
use App\Services\Mobile\WebSessionLink;
use App\Support\ApiError;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;

/** Website pages inside the Windows app. */
class DesktopController extends Controller
{
    public function menu(Request $request, DesktopMenuService $menu): JsonResponse
    {
        return response()->json(['data' => $menu->for($request->user())]);
    }

    public function link(Request $request, WebSessionLink $links): JsonResponse
    {
        $input = $request->validate(['path' => 'required|string|max:500', 'embedded' => 'sometimes|boolean']);
        $path = WebSessionLink::safePath($input['path']);
        if ($path === null) {
            return ApiError::make('not_found', 'This page cannot be opened from the app.', 404);
        }

        $token = $request->user()->currentAccessToken();
        if (! $token instanceof PersonalAccessToken) {
            return ApiError::make('unauthenticated', 'Please sign in again.', 401);
        }

        return response()->json(['url' => $links->create($request->user(), $token, $path, $request->boolean('embedded', true))])
            ->header('Cache-Control', 'no-store');
    }
}

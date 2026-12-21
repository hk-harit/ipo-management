<?php

use App\Http\Controllers\Api\V1\AccountController;
use App\Http\Controllers\Api\V1\ApplicantController;
use App\Http\Controllers\Api\V1\ApplicationController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\DashboardController;
use App\Http\Controllers\Api\V1\IpoController;
use App\Http\Controllers\Api\V1\KhataController;
use App\Http\Controllers\Api\V1\MoneyController;
use App\Http\Controllers\Api\V1\SellDeskController;
use App\Http\Controllers\Api\V1\SourceController;
use App\Http\Middleware\ApiTenant;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Mobile app API (v1)
|--------------------------------------------------------------------------
| Token login (Sanctum). Every route below the login sees only the signed-in
| admin's own books, the same as the admin panel.
*/
Route::prefix('v1')->group(function () {
    Route::post('login', [AuthController::class, 'login'])->middleware('throttle:10,1');

    Route::middleware(['auth:sanctum', ApiTenant::class])->group(function () {
        Route::get('me', [AuthController::class, 'me']);
        Route::post('logout', [AuthController::class, 'logout']);

        Route::get('dashboard', [DashboardController::class, 'index']);

        Route::get('accounts', [AccountController::class, 'index']);
        Route::post('accounts', [AccountController::class, 'store']);
        Route::get('accounts/{account}', [AccountController::class, 'show']);
        Route::put('accounts/{account}', [AccountController::class, 'update']);

        Route::get('ipos', [IpoController::class, 'index']);
        Route::get('ipos/{ipo}', [IpoController::class, 'show']);
        Route::post('ipos/{ipo}/allotment', [IpoController::class, 'saveAllotment']);
        Route::post('ipos/{ipo}/allotment/paste', [IpoController::class, 'pasteAllotment']);

        Route::get('applications', [ApplicationController::class, 'index']);
        Route::post('applications', [ApplicationController::class, 'store']);
        Route::get('applications/{application}', [ApplicationController::class, 'show']);
        Route::put('applications/{application}', [ApplicationController::class, 'update']);
        Route::post('applications/refund', [ApplicationController::class, 'refund']);

        Route::get('sell-desk', [SellDeskController::class, 'index']);
        Route::post('sell-desk/request', [SellDeskController::class, 'requestSell']);
        Route::post('sell-desk/undo', [SellDeskController::class, 'undo']);
        Route::post('sell-desk/sold', [SellDeskController::class, 'sold']);

        Route::get('sources', [SourceController::class, 'index']);
        Route::post('sources', [SourceController::class, 'store']);
        Route::get('sources/{source}', [SourceController::class, 'show']);
        Route::put('sources/{source}', [SourceController::class, 'update']);
        Route::post('sources/{source}/funds', [SourceController::class, 'fund']);
        Route::post('sources/{source}/pay', [SourceController::class, 'pay']);
        Route::get('sources/{source}/statement', [SourceController::class, 'statement']);

        Route::get('transfers', [MoneyController::class, 'transfers']);
        Route::post('transfers', [MoneyController::class, 'storeTransfer']);
        Route::get('expenses', [MoneyController::class, 'expenses']);
        Route::post('expenses', [MoneyController::class, 'storeExpense']);
        Route::post('expenses/{expense}/settle', [MoneyController::class, 'settle']);

        Route::get('khata', [KhataController::class, 'index']);
        Route::post('khata', [KhataController::class, 'store']);
        Route::get('khata/{book}', [KhataController::class, 'show']);
        Route::put('khata/{book}', [KhataController::class, 'update']);
        Route::delete('khata/{book}', [KhataController::class, 'destroy']);
        Route::post('khata/{book}/entries', [KhataController::class, 'storeEntry']);
        Route::put('khata-entries/{entry}', [KhataController::class, 'updateEntry']);
        Route::delete('khata-entries/{entry}', [KhataController::class, 'destroyEntry']);

        Route::get('applicants', [ApplicantController::class, 'index']);
        Route::post('applicants', [ApplicantController::class, 'store']);
        Route::put('applicants/{applicant}', [ApplicantController::class, 'update']);
    });
});

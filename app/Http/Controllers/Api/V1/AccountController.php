<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Account;
use App\Services\DashboardSummary;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class AccountController extends Controller
{
    public function index(): JsonResponse
    {
        $figures = (new DashboardSummary)->accountFigures();

        $rows = Account::query()->orderBy('is_sub_account')->orderBy('name')->get()
            ->map(fn (Account $a) => $this->payload($a, $figures->get($a->id)))
            ->values();

        return response()->json(['accounts' => $rows]);
    }

    public function show(Account $account): JsonResponse
    {
        $figures = (new DashboardSummary)->accountFigures();

        $ledger = $account->buildLedger()->map(fn (array $e) => [
            'date' => $e['date']?->toDateString(),
            'description' => $e['description'],
            'debit' => round($e['debit'], 2),
            'credit' => round($e['credit'], 2),
            'balance' => round($e['balance'], 2),
        ])->reverse()->values();

        return response()->json([
            'account' => $this->payload($account, $figures->get($account->id)),
            'ledger' => $ledger,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $account = Account::create($this->validated($request));

        return response()->json(['account' => $this->payload($account, null)], 201);
    }

    public function update(Request $request, Account $account): JsonResponse
    {
        $account->update($this->validated($request, true));

        return response()->json(['account' => $this->payload($account->refresh(), null)]);
    }

    private function validated(Request $request, bool $updating = false): array
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'holder_name' => ['nullable', 'string', 'max:255'],
            'type' => ['required', Rule::in(['bank', 'cash'])],
            'bank_name' => ['nullable', 'string', 'max:255'],
            'account_number' => ['nullable', 'string', 'max:255'],
            'opening_balance' => ['nullable', 'numeric'],
            'parent_id' => ['nullable', 'integer', Rule::exists('accounts', 'id')],
            'notes' => ['nullable', 'string'],
            'is_active' => ['nullable', 'boolean'],
        ]);

        $data['opening_balance'] ??= 0;
        $data['is_sub_account'] = ! empty($data['parent_id']);

        return $data;
    }

    private function payload(Account $a, ?array $f): array
    {
        return [
            'id' => $a->id,
            'name' => $a->name,
            'holder_name' => $a->holder_name,
            'type' => $a->type,
            'bank_name' => $a->bank_name,
            'account_number' => $a->account_number,
            'is_sub_account' => (bool) $a->is_sub_account,
            'parent_id' => $a->parent_id,
            'is_active' => (bool) $a->is_active,
            'opening_balance' => (float) $a->opening_balance,
            'notes' => $a->notes,
            'balance' => $f['balance'] ?? null,
            'blocked' => $f['blocked'] ?? null,
            'refund_pending' => $f['refund_pending'] ?? null,
            'invested' => $f['invested'] ?? null,
        ];
    }
}

<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\AccountTransfer;
use App\Models\Expense;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class MoneyController extends Controller
{
    public function transfers(): JsonResponse
    {
        $rows = AccountTransfer::query()->with(['fromAccount:id,name', 'toAccount:id,name'])
            ->orderByDesc('transfer_date')->orderByDesc('id')->limit(200)->get()
            ->map(fn ($t) => [
                'id' => $t->id, 'date' => $t->transfer_date?->toDateString(), 'amount' => (float) $t->amount,
                'from' => $t->fromAccount?->name, 'to' => $t->toAccount?->name, 'notes' => $t->notes,
            ]);

        return response()->json(['transfers' => $rows]);
    }

    public function storeTransfer(Request $request): JsonResponse
    {
        $data = $request->validate([
            'from_account_id' => ['required', 'integer', Rule::exists('accounts', 'id'), 'different:to_account_id'],
            'to_account_id' => ['required', 'integer', Rule::exists('accounts', 'id')],
            'amount' => ['required', 'numeric', 'min:0.01'],
            'transfer_date' => ['nullable', 'date'],
            'notes' => ['nullable', 'string'],
        ]);

        $t = AccountTransfer::create($data + ['transfer_date' => $data['transfer_date'] ?? now()->toDateString()]);

        return response()->json(['id' => $t->id], 201);
    }

    public function expenses(Request $request): JsonResponse
    {
        $rows = Expense::query()->with('account:id,name')
            ->when($request->filled('type'), fn ($q) => $q->where('type', $request->query('type')))
            ->when($request->filled('status'), fn ($q) => $q->where('status', $request->query('status')))
            ->orderByDesc('expense_date')->orderByDesc('id')->limit(300)->get()
            ->map(fn (Expense $e) => $this->payload($e));

        $month = Expense::query()->where('type', 'expense')->whereBetween('expense_date', [now()->startOfMonth(), now()->endOfMonth()])->sum('amount');
        $pending = Expense::query()->pendingUdhar()->sum('amount');

        return response()->json(['expenses' => $rows, 'this_month' => (float) $month, 'udhar_pending' => (float) $pending]);
    }

    public function storeExpense(Request $request): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', Rule::in(['expense', 'udhar_given', 'udhar_received', 'salary'])],
            'account_id' => ['required', 'integer', Rule::exists('accounts', 'id')],
            'amount' => ['required', 'numeric', 'min:0.01'],
            'category' => ['nullable', 'string', 'max:255'],
            'person_name' => ['nullable', 'string', 'max:255'],
            'expense_date' => ['nullable', 'date'],
            'due_date' => ['nullable', 'date'],
            'notes' => ['nullable', 'string'],
        ]);

        $e = Expense::create($data + [
            'expense_date' => $data['expense_date'] ?? now()->toDateString(),
            'status' => $data['type'] === 'udhar_given' ? 'pending' : 'settled',
        ]);

        return response()->json(['expense' => $this->payload($e->load('account:id,name'))], 201);
    }

    public function settle(Expense $expense): JsonResponse
    {
        abort_unless($expense->type === 'udhar_given', 422, 'Only a loan given can be settled.');
        $expense->update(['status' => 'settled']);

        return response()->json(['expense' => $this->payload($expense->load('account:id,name'))]);
    }

    private function payload(Expense $e): array
    {
        return [
            'id' => $e->id, 'type' => $e->type, 'category' => $e->category, 'person_name' => $e->person_name,
            'status' => $e->status, 'amount' => (float) $e->amount, 'date' => $e->expense_date?->toDateString(),
            'due_date' => $e->due_date?->toDateString(), 'account' => $e->account?->name, 'notes' => $e->notes,
            'description' => $e->display_description,
        ];
    }
}

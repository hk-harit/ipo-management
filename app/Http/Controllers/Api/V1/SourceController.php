<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\FundTransaction;
use App\Models\Ipo;
use App\Models\IpoApplication;
use App\Models\ProfitPayout;
use App\Models\Source;
use App\Services\SourceShare;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class SourceController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(['sources' => Source::query()->orderBy('name')->get()->map(fn (Source $s) => $this->payload($s))->values()]);
    }

    public function show(Source $source): JsonResponse
    {
        $ledger = $source->buildLedger()->map(fn (array $e) => [
            'date' => $e['date']?->toDateString(),
            'description' => $e['description'],
            'given' => $e['given'],
            'returned' => $e['returned'],
            'balance' => round($e['balance'], 2),
            'notes' => $e['notes'],
        ])->reverse()->values();

        return response()->json([
            'source' => $this->payload($source),
            'ledger' => $ledger,
            'ipos' => $source->ipoWiseSummary()->map(fn ($r) => collect($r)->except('applicant_names')->all())->values(),
            'accounts' => $source->fundedAccounts()->values(),
            'payouts' => $source->profitPayouts()->with('account:id,name')->orderByDesc('payout_date')->get()->map(fn ($p) => [
                'id' => $p->id, 'date' => $p->payout_date?->toDateString(), 'amount' => (float) $p->amount,
                'account' => $p->account?->name, 'notes' => $p->notes,
            ])->values(),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $source = Source::create($this->validated($request));

        return response()->json(['source' => $this->payload($source)], 201);
    }

    public function update(Request $request, Source $source): JsonResponse
    {
        $source->update($this->validated($request));

        return response()->json(['source' => $this->payload($source->refresh())]);
    }

    /** Money handed in by the source (`given`) or paid back to them (`returned`). */
    public function fund(Request $request, Source $source): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', Rule::in(['given', 'returned'])],
            'account_id' => ['required', 'integer', Rule::exists('accounts', 'id')],
            'amount' => ['required', 'numeric', 'min:0.01'],
            'transaction_date' => ['nullable', 'date'],
            'notes' => ['nullable', 'string'],
        ]);

        $source->fundTransactions()->create($data + ['transaction_date' => $data['transaction_date'] ?? now()->toDateString()]);

        return response()->json(['source' => $this->payload($source->refresh())], 201);
    }

    /** Pay a source: their money comes back as "returned", their profit as a profit payout. */
    public function pay(Request $request, Source $source): JsonResponse
    {
        $data = $request->validate([
            'account_id' => ['required', 'integer', Rule::exists('accounts', 'id')],
            'principal' => ['nullable', 'numeric', 'min:0'],
            'profit' => ['nullable', 'numeric', 'min:0'],
            'date' => ['nullable', 'date'],
            'notes' => ['nullable', 'string'],
        ]);

        $principal = round((float) ($data['principal'] ?? 0), 2);
        $profit = round((float) ($data['profit'] ?? 0), 2);
        $date = $data['date'] ?? now()->toDateString();

        abort_if($principal + $profit <= 0, 422, 'Nothing to pay.');

        DB::transaction(function () use ($source, $data, $principal, $profit, $date) {
            if ($principal > 0) {
                FundTransaction::create(['source_id' => $source->id, 'account_id' => $data['account_id'], 'type' => 'returned',
                    'amount' => $principal, 'transaction_date' => $date, 'notes' => $data['notes'] ?? 'Paid back']);
            }
            if ($profit > 0) {
                ProfitPayout::create(['source_id' => $source->id, 'account_id' => $data['account_id'], 'amount' => $profit,
                    'payout_date' => $date, 'notes' => $data['notes'] ?? 'Profit share paid']);
            }
        });

        return response()->json(['source' => $this->payload($source->refresh())]);
    }

    /** The WhatsApp-ready statement text for one source (optionally for one IPO). */
    public function statement(Request $request, Source $source): JsonResponse
    {
        $ipo = $request->filled('ipo_id') ? Ipo::find((int) $request->query('ipo_id')) : null;
        $applications = IpoApplication::query()->where('source_id', $source->id)->with(['ipo', 'applicant'])->get();

        $d = SourceShare::build($source, $applications, $ipo, $ipo?->lot_amount);

        return response()->json(['text' => $d['text'], 'phone' => $d['phone']]);
    }

    private function validated(Request $request): array
    {
        return $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'relation' => ['nullable', 'string', 'max:255'],
            'mobile' => ['nullable', 'string', 'max:30'],
            'profit_share_percent' => ['required', 'numeric', 'min:0', 'max:100'],
            'notes' => ['nullable', 'string'],
            'is_active' => ['nullable', 'boolean'],
        ]);
    }

    private function payload(Source $s): array
    {
        return [
            'id' => $s->id,
            'name' => $s->name,
            'relation' => $s->relation,
            'mobile' => $s->mobile,
            'profit_share_percent' => (float) $s->profit_share_percent,
            'is_active' => (bool) $s->is_active,
            'notes' => $s->notes,
            'total_given' => $s->total_given,
            'total_returned' => $s->total_returned,
            'balance_due' => $s->balance_due,
            'profit_earned' => $s->total_profit_share_due,
            'profit_paid' => $s->profit_share_paid,
            'profit_pending' => $s->profit_share_pending,
            'total_payable' => $s->total_payable,
            'blocked_in_ipos' => $s->blocked_in_ipos,
            'total_applied' => $s->total_applied,
        ];
    }
}

<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\IpoApplication;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class ApplicationController extends Controller
{
    private const WITH = ['ipo:id,name,lot_size', 'applicant:id,name,pan_number', 'account:id,name', 'subAccount:id,name', 'fundingAccount:id,name', 'source:id,name,profit_share_percent', 'sales'];

    public function index(Request $request): JsonResponse
    {
        $page = IpoApplication::query()->with(self::WITH)
            ->when($request->filled('status'), fn ($q) => $q->whereIn('status', explode(',', $request->query('status'))))
            ->when($request->filled('ipo_id'), fn ($q) => $q->where('ipo_id', (int) $request->query('ipo_id')))
            ->when($request->filled('account_id'), fn ($q) => $q->where(fn ($w) => $w->where('account_id', (int) $request->query('account_id'))->orWhere('sub_account_id', (int) $request->query('account_id'))))
            ->when($request->filled('source_id'), fn ($q) => $q->where('source_id', (int) $request->query('source_id')))
            ->when($request->filled('q'), fn ($q) => $q->whereHas('applicant', fn ($a) => $a->where('name', 'like', '%'.$request->query('q').'%')->orWhere('pan_number', 'like', '%'.$request->query('q').'%')))
            ->orderByDesc('applied_date')->orderByDesc('id')
            ->paginate(40);

        return response()->json([
            'applications' => $page->getCollection()->map(fn ($a) => static::payload($a))->values(),
            'page' => $page->currentPage(),
            'last_page' => $page->lastPage(),
            'total' => $page->total(),
        ]);
    }

    public function show(IpoApplication $application): JsonResponse
    {
        $application->load(self::WITH);

        return response()->json(['application' => static::payload($application) + [
            'sales' => $application->sales->map(fn ($s) => [
                'id' => $s->id, 'sale_date' => $s->sale_date?->toDateString(), 'shares_sold' => (int) $s->shares_sold,
                'price_per_share' => (float) $s->price_per_share, 'gross_amount' => (float) $s->gross_amount,
                'charges' => (float) $s->charges, 'net_amount' => (float) $s->net_amount,
            ])->values(),
        ]]);
    }

    /** Apply for an IPO — for one applicant, or several at once with `applicant_ids`. */
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'ipo_id' => ['required', 'integer', Rule::exists('ipos', 'id')],
            'applicant_id' => ['required_without:applicant_ids', 'nullable', 'integer', Rule::exists('applicants', 'id')],
            'applicant_ids' => ['nullable', 'array'],
            'applicant_ids.*' => ['integer', Rule::exists('applicants', 'id')],
            'account_id' => ['required', 'integer', Rule::exists('accounts', 'id')],
            'sub_account_id' => ['nullable', 'integer', Rule::exists('accounts', 'id')],
            'funding_type' => ['nullable', Rule::in(['direct', 'transferred'])],
            'funding_account_id' => ['nullable', 'integer', Rule::exists('accounts', 'id')],
            'source_id' => ['nullable', 'integer', Rule::exists('sources', 'id')],
            'amount' => ['required', 'numeric', 'min:1'],
            'applied_date' => ['nullable', 'date'],
            'notes' => ['nullable', 'string'],
        ]);

        $ids = $data['applicant_ids'] ?? [$data['applicant_id']];
        unset($data['applicant_ids']);

        $created = DB::transaction(function () use ($ids, $data) {
            return collect($ids)->map(fn ($applicantId) => IpoApplication::create($data + [
                'applicant_id' => $applicantId,
                'status' => 'applied',
                'funding_type' => $data['funding_type'] ?? 'direct',
                'applied_date' => $data['applied_date'] ?? now()->toDateString(),
            ]));
        });

        return response()->json(['created' => $created->count(), 'ids' => $created->pluck('id')], 201);
    }

    public function update(Request $request, IpoApplication $application): JsonResponse
    {
        $data = $request->validate([
            'amount' => ['sometimes', 'numeric', 'min:1'],
            'account_id' => ['sometimes', 'integer', Rule::exists('accounts', 'id')],
            'source_id' => ['sometimes', 'nullable', 'integer', Rule::exists('sources', 'id')],
            'shares_allotted' => ['sometimes', 'nullable', 'integer', 'min:0'],
            'applicant_commission_percent' => ['sometimes', 'nullable', 'numeric', 'min:0', 'max:100'],
            'source_share_percent_override' => ['sometimes', 'nullable', 'numeric', 'min:0', 'max:100'],
            'notes' => ['sometimes', 'nullable', 'string'],
        ]);

        $application->update($data);

        return response()->json(['application' => static::payload($application->refresh()->load(self::WITH))]);
    }

    /** Unblock / refund: the bank returned the money. One or many applications. */
    public function refund(Request $request): JsonResponse
    {
        $data = $request->validate([
            'ids' => ['required', 'array', 'min:1'],
            'ids.*' => ['integer'],
            'return_amount' => ['nullable', 'numeric', 'min:0'],
            'return_date' => ['nullable', 'date'],
        ]);

        $count = 0;
        $total = 0.0;

        DB::transaction(function () use ($data, &$count, &$total) {
            foreach (IpoApplication::query()->whereIn('id', $data['ids'])->whereIn('status', IpoApplication::BLOCKED)->get() as $app) {
                $amount = (float) ($data['return_amount'] ?? $app->amount);
                $app->update([
                    'status' => 'refunded',
                    'return_amount' => $amount,
                    'return_date' => $data['return_date'] ?? now()->toDateString(),
                    'shares_allotted' => null,
                ]);
                $count++;
                $total += $amount;
            }
        });

        return response()->json(['refunded' => $count, 'amount' => $total]);
    }

    public static function payload(IpoApplication $a): array
    {
        $account = $a->sub_account_id ? $a->subAccount : $a->account;

        return [
            'id' => $a->id,
            'ipo' => $a->ipo ? ['id' => $a->ipo->id, 'name' => $a->ipo->name] : null,
            'applicant' => $a->applicant ? ['id' => $a->applicant->id, 'name' => $a->applicant->name, 'pan' => $a->applicant->pan_number] : null,
            'account' => $account ? ['id' => $account->id, 'name' => $account->name] : null,
            'funding_account' => $a->fundingAccount ? ['id' => $a->fundingAccount->id, 'name' => $a->fundingAccount->name] : null,
            'source' => $a->source ? ['id' => $a->source->id, 'name' => $a->source->name, 'percent' => $a->effective_source_share_percent] : null,
            'amount' => (float) $a->amount,
            'status' => $a->status,
            'applied_date' => $a->applied_date?->toDateString(),
            'shares_allotted' => $a->shares_allotted !== null ? (int) $a->shares_allotted : null,
            'shares_sold' => $a->shares_sold !== null ? (int) $a->shares_sold : null,
            'shares_remaining' => $a->shares_remaining,
            'return_amount' => $a->return_amount !== null ? (float) $a->return_amount : null,
            'return_date' => $a->return_date?->toDateString(),
            'total_received' => $a->total_received,
            'profit' => $a->profit,
            'source_share' => $a->source_profit_share,
            'your_share' => $a->your_profit_share,
            'sell_requested_at' => $a->sell_requested_at?->toIso8601String(),
            'notes' => $a->notes,
        ];
    }
}

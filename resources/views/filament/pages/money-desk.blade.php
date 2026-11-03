<x-filament-panels::page>
    @php
        $money = fn (float $v) => \App\Services\SourceShare::inr($v);
        $totals = $this->totals();
        $collect = $this->collectList();
        $sources = $this->sourceList();
        $banks = $this->bankOptions();
        $payAccount = $this->payFrom !== '' ? $banks->firstWhere('id', (int) $this->payFrom) : null;
    @endphp

    <div class="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div class="rounded-xl border border-gray-200 p-4 dark:border-white/10">
            <div class="text-xs uppercase text-gray-500 dark:text-gray-400">To collect now</div>
            <div class="text-2xl font-bold text-success-600 dark:text-success-400">{{ $money($totals['to_collect']) }}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">in {{ $totals['accounts'] }} {{ $totals['accounts'] === 1 ? 'account' : 'accounts' }}</div>
        </div>
        <div class="rounded-xl border border-gray-200 p-4 dark:border-white/10">
            <div class="text-xs uppercase text-gray-500 dark:text-gray-400">Still blocked in IPOs</div>
            <div class="text-2xl font-bold text-warning-600 dark:text-warning-400">{{ $money($totals['still_blocked']) }}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">refund or result still to come</div>
        </div>
        <div class="rounded-xl border border-gray-200 p-4 dark:border-white/10">
            <div class="text-xs uppercase text-gray-500 dark:text-gray-400">To pay the sources</div>
            <div class="text-2xl font-bold text-danger-600 dark:text-danger-400">{{ $money($totals['to_pay_sources']) }}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">money back + profit share</div>
        </div>
    </div>

    {{-- 1. Collect: one line = one transfer --}}
    <x-filament::section heading="1. Take the money back">
        <div class="mb-4">
            <label for="md-dest" class="block text-xs font-medium text-gray-600 dark:text-gray-300">Extra money (profit) goes to</label>
            <select id="md-dest" wire:model.live="destination"
                    class="rounded-lg border-gray-300 bg-white text-sm shadow-sm dark:border-white/10 dark:bg-white/5 dark:text-white">
                @foreach ($banks as $bank)
                    <option value="{{ $bank->id }}">{{ $bank->name }}</option>
                @endforeach
            </select>
        </div>

        @forelse ($collect as $row)
            @foreach ($row['lines'] as $line)
                @php
                    $bank = $banks->firstWhere('id', $line['bank_id']);
                    $where = trim($line['bank'].($bank?->bank_name ? ' ('.$bank->bank_name.')' : '').($bank?->account_number ? ', A/c '.$bank->account_number : ''));
                    $message = 'Please put '.$money($line['amount']).' in '.$where.'. Thank you.';
                @endphp
                <div class="mb-2 flex flex-wrap items-center gap-x-4 gap-y-2 rounded-lg border border-gray-200 p-3 dark:border-white/10"
                     wire:key="line-{{ $row['id'] }}-{{ $line['bank_id'] }}">
                    <div class="min-w-[9rem] flex-1">
                        <div class="text-base font-bold text-gray-950 dark:text-white">{{ $row['name'] }}</div>
                        @if ($loop->first && $row['holder'])
                            <div class="text-xs text-gray-500 dark:text-gray-400">ask {{ $row['holder'] }}</div>
                        @endif
                        @if ($loop->first && $row['blocked'] > 0)
                            <div class="text-xs text-warning-600 dark:text-warning-400">{{ $money($row['blocked']) }} still blocked in IPOs</div>
                        @endif
                    </div>
                    <div class="text-xl font-bold text-success-600 dark:text-success-400">{{ $money($line['amount']) }}</div>
                    <div class="text-sm text-gray-700 dark:text-gray-200">→ <strong>{{ $line['bank'] }}</strong></div>
                    <div class="ml-auto flex items-center gap-2">
                        <a href="https://wa.me/?text={{ rawurlencode($message) }}" target="_blank" rel="noopener"
                           style="background:#16a34a; color:#ffffff;" class="rounded-lg px-3 py-1.5 text-sm font-semibold shadow-sm">WhatsApp</a>
                        <button type="button" wire:click="collectedLine({{ $row['id'] }}, {{ $line['bank_id'] }})"
                                wire:confirm="{{ $money($line['amount']) }} received in {{ $line['bank'] }} from {{ $row['name'] }}?"
                                class="rounded-lg border border-success-600 px-3 py-1.5 text-sm font-semibold text-success-700 hover:bg-success-50 dark:text-success-400 dark:hover:bg-success-500/10">
                            ✔ Received
                        </button>
                    </div>
                </div>
            @endforeach
        @empty
            <div class="py-6 text-center text-gray-500 dark:text-gray-400">No account is holding free money. 🎉</div>
        @endforelse
    </x-filament::section>

    {{-- 2. Pay the sources: one line per source --}}
    <x-filament::section heading="2. Pay the sources back">
        <div class="mb-4">
            <label for="md-pay" class="block text-xs font-medium text-gray-600 dark:text-gray-300">Pay from this account</label>
            <select id="md-pay" wire:model.live="payFrom"
                    class="rounded-lg border-gray-300 bg-white text-sm shadow-sm dark:border-white/10 dark:bg-white/5 dark:text-white">
                @foreach ($banks as $bank)
                    <option value="{{ $bank->id }}">{{ $bank->name }}</option>
                @endforeach
            </select>
        </div>

        @forelse ($sources as $row)
            <div class="mb-2 flex flex-wrap items-center gap-x-4 gap-y-2 rounded-lg border border-gray-200 p-3 dark:border-white/10" wire:key="source-{{ $row['id'] }}">
                <div class="min-w-[9rem] flex-1 text-base font-bold text-gray-950 dark:text-white">{{ $row['name'] }}</div>
                <div class="text-xl font-bold text-danger-600 dark:text-danger-400">{{ $money($row['total']) }}</div>
                <button type="button" wire:click="paySource({{ $row['id'] }})"
                        wire:confirm="Record {{ $money($row['total']) }} paid to {{ $row['name'] }} from {{ $payAccount?->name }}?"
                        style="background:#16a34a; color:#ffffff;" class="ml-auto rounded-lg px-3 py-1.5 text-sm font-semibold shadow-sm">
                    ✔ Paid
                </button>
            </div>
        @empty
            <div class="py-6 text-center text-gray-500 dark:text-gray-400">Every source is paid. 🎉</div>
        @endforelse
    </x-filament::section>
</x-filament-panels::page>

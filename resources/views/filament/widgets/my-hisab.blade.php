@php
    $h = $this->getHisab();
    $inr = fn (float $v, int $d = 0) => ($v < 0 ? '−' : '').'₹'.number_format(abs($v), $d);
    $good = '#10b981';
    $bad = '#ef4444';
    $card = 'border:1px solid rgba(148,163,184,.25);border-radius:16px;padding:18px;background:rgba(148,163,184,.06);';
    $row = 'display:flex;justify-content:space-between;gap:12px;padding:8px 0;border-bottom:1px solid rgba(148,163,184,.18);';
    $verdict = fn (float $v) => $v >= 0 ? ['More', $good] : ['Less', $bad];
    [$nowWord, $nowColor] = $verdict($h['now_without_ipo']);
    [$allWord, $allColor] = $verdict($h['after_ipo']);
@endphp

<x-filament-widgets::widget>
    <div style="{{ $card }}">
        <div style="font-size:18px;font-weight:800;margin-bottom:4px;">My Hisab</div>
        <div style="font-size:13px;opacity:.7;margin-bottom:16px;">Sources gave me money. This shows how much of it I have right now, and whether I am up or down.</div>

        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:14px;">

            {{-- 1 --}}
            <div style="{{ $card }}">
                <div style="font-size:12px;font-weight:700;opacity:.7;text-transform:uppercase;">1. Sources gave me</div>
                <div style="font-size:30px;font-weight:800;margin:8px 0 4px;">{{ $inr($h['sources']) }}</div>
                <div style="font-size:12.5px;opacity:.7;">This much I have to give back to Pravin masa, Utsav bhai and Dharmesh masa.</div>
            </div>

            {{-- 2 --}}
            <div style="{{ $card }}">
                <div style="font-size:12px;font-weight:700;opacity:.7;text-transform:uppercase;margin-bottom:6px;">2. I have now</div>
                <div style="{{ $row }}"><span>In bank and cash</span><strong>{{ $inr($h['cash']) }}</strong></div>
                <div style="{{ $row }}"><span>Blocked in IPOs <span style="opacity:.6;font-size:12px;">(waiting)</span></span><strong>{{ $inr($h['ipo_blocked']) }}</strong></div>
                @if ($h['in_demat'] > 0)
                    <div style="{{ $row }}"><span>Shares not sold yet</span><strong>{{ $inr($h['in_demat']) }}</strong></div>
                @endif
                <div style="{{ $row }}"><span>Udhar to get back</span><strong>{{ $inr($h['udhar']) }}</strong></div>
                <div style="display:flex;justify-content:space-between;gap:12px;padding-top:10px;font-size:16px;"><span style="font-weight:800;">Total with me</span><strong style="font-weight:800;">{{ $inr($h['with_me']) }}</strong></div>
            </div>

            {{-- 3 --}}
            <div style="{{ $card }}">
                <div style="font-size:12px;font-weight:700;opacity:.7;text-transform:uppercase;margin-bottom:6px;">3. Up or down</div>

                <div style="margin-bottom:14px;">
                    <div style="font-size:12.5px;opacity:.75;">Right now (bank + udhar, without IPO money)</div>
                    <div style="font-size:24px;font-weight:800;color:{{ $nowColor }};">{{ $inr(abs($h['now_without_ipo'])) }} {{ $nowWord }}</div>
                </div>

                <div>
                    <div style="font-size:12.5px;opacity:.75;">When all IPO money is back</div>
                    <div style="font-size:24px;font-weight:800;color:{{ $allColor }};">{{ $inr(abs($h['after_ipo'])) }} {{ $allWord }}</div>
                </div>

                @if ($h['profit_owed'] > 0)
                    <div style="font-size:12.5px;opacity:.75;margin-top:12px;">Profit still to pay is counted: {{ $inr($h['profit_owed']) }}</div>
                @endif
                <div style="font-size:12px;opacity:.6;margin-top:10px;">"Less" means I have less than the money sources gave me.</div>
            </div>
        </div>
    </div>
</x-filament-widgets::widget>

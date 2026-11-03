<?php

namespace App\Filament\Resources\ExpenseResource\Widgets;

use App\Models\Expense;
use Filament\Widgets\StatsOverviewWidget as BaseWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class ExpenseOverviewStats extends BaseWidget
{
    protected function getStats(): array
    {
        // A cycle runs from one salary to the next: it starts on the latest salary date.
        $salaryDates = Expense::where('type', 'salary')
            ->whereDate('expense_date', '<=', now())
            ->orderByDesc('expense_date')
            ->pluck('expense_date')
            ->map(fn ($d) => $d->toDateString())
            ->unique()
            ->values();

        $cycleStart = $salaryDates->get(0) ?? now()->startOfMonth()->toDateString();
        $lastCycleStart = $salaryDates->get(1);

        $thisMonthExpense = (float) Expense::where('type', 'expense')
            ->whereDate('expense_date', '>=', $cycleStart)
            ->sum('amount');

        $lastMonthExpense = $lastCycleStart
            ? (float) Expense::where('type', 'expense')
                ->whereDate('expense_date', '>=', $lastCycleStart)
                ->whereDate('expense_date', '<', $cycleStart)
                ->sum('amount')
            : 0.0;

        $pendingUdhar = (float) Expense::where('type', 'udhar_given')
            ->where('status', 'pending')
            ->sum('amount');

        $pendingPeopleCount = Expense::where('type', 'udhar_given')
            ->where('status', 'pending')
            ->distinct('person_name')
            ->count('person_name');

        $udharReceived = (float) Expense::where('type', 'udhar_received')
            ->sum('amount');

        $totalAllTime = (float) Expense::where('type', 'expense')->sum('amount');

        $diff = $thisMonthExpense - $lastMonthExpense;
        $trendDesc = $lastMonthExpense > 0
            ? ($diff > 0 ? '+₹'.number_format($diff, 2).' vs last cycle' : '-₹'.number_format(abs($diff), 2).' vs last cycle')
            : 'Since '.\Illuminate\Support\Carbon::parse($cycleStart)->format('d M');

        return [
            Stat::make('This Salary Cycle', '₹'.number_format($thisMonthExpense, 2))
                ->description($trendDesc)
                ->color($diff > 0 ? 'danger' : 'success')
                ->icon('heroicon-o-calendar-days'),

            Stat::make('Loan Given (Pending)', '₹'.number_format($pendingUdhar, 2))
                ->description($pendingPeopleCount > 0 ? "Pending from {$pendingPeopleCount} person(s)" : 'No pending loans')
                ->color($pendingUdhar > 0 ? 'warning' : 'success')
                ->icon('heroicon-o-arrow-up-right'),

            Stat::make('Loans Recovered', '₹'.number_format($udharReceived, 2))
                ->description('Total money received back')
                ->color('info')
                ->icon('heroicon-o-arrow-down-left'),

            Stat::make('All-Time Expenses', '₹'.number_format($totalAllTime, 2))
                ->description('Total regular expenses')
                ->color('gray')
                ->icon('heroicon-o-banknotes'),
        ];
    }
}

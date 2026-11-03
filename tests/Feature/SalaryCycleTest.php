<?php

namespace Tests\Feature;

use App\Filament\Resources\ExpenseResource\Widgets\ExpenseOverviewStats;
use App\Models\Account;
use App\Models\Expense;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Livewire\Livewire;
use Tests\TestCase;

/** Salary credits the account, and the expense total runs from one salary to the next. */
class SalaryCycleTest extends TestCase
{
    use RefreshDatabase;

    private Account $sbi;

    protected function setUp(): void
    {
        parent::setUp();

        $this->actingAs(User::factory()->create(['role' => 'admin']));
        $this->sbi = Account::create(['name' => 'Om SBI', 'type' => 'bank', 'opening_balance' => 0]);
    }

    private function entry(string $type, float $amount, string $date): void
    {
        Expense::create(['account_id' => $this->sbi->id, 'type' => $type, 'category' => $type === 'expense' ? 'Food' : null, 'amount' => $amount, 'expense_date' => $date]);
    }

    public function test_a_salary_adds_money_to_the_account_and_an_expense_takes_it_out(): void
    {
        $this->entry('salary', 25000, '2026-10-18');
        $this->entry('expense', 1050, '2026-10-19');

        $this->assertEqualsWithDelta(23950.0, $this->sbi->fresh()->current_balance, 0.001);
        $this->assertSame('Salary received', $this->sbi->expenses()->where('type', 'salary')->first()->display_description);
    }

    public function test_the_stat_counts_expenses_from_the_latest_salary_only(): void
    {
        $this->entry('expense', 700, '2026-09-20');
        $this->entry('salary', 25000, '2026-10-18');
        $this->entry('expense', 1050, '2026-10-19');
        $this->entry('expense', 450, '2026-11-01');

        Livewire::test(ExpenseOverviewStats::class)
            ->assertSee('This Salary Cycle')
            ->assertSee('1,500.00');
    }
}

<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Applicant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ApplicantController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $rows = Applicant::query()
            ->when($request->filled('q'), fn ($q) => $q->where(fn ($w) => $w->where('name', 'like', '%'.$request->query('q').'%')->orWhere('pan_number', 'like', '%'.$request->query('q').'%')))
            ->withCount('ipoApplications')->orderBy('name')->get()
            ->map(fn (Applicant $a) => $this->payload($a));

        return response()->json(['applicants' => $rows]);
    }

    public function store(Request $request): JsonResponse
    {
        return response()->json(['applicant' => $this->payload(Applicant::create($this->validated($request)))], 201);
    }

    public function update(Request $request, Applicant $applicant): JsonResponse
    {
        $applicant->update($this->validated($request));

        return response()->json(['applicant' => $this->payload($applicant->refresh())]);
    }

    private function validated(Request $request): array
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'relation' => ['nullable', 'string', 'max:255'],
            'pan_number' => ['nullable', 'string', 'size:10'],
            'demat_account' => ['nullable', 'string', 'max:255'],
            'notes' => ['nullable', 'string'],
            'is_active' => ['nullable', 'boolean'],
        ]);

        if (isset($data['pan_number'])) {
            $data['pan_number'] = strtoupper($data['pan_number']);
        }

        return $data;
    }

    private function payload(Applicant $a): array
    {
        return [
            'id' => $a->id, 'name' => $a->name, 'relation' => $a->relation, 'pan_number' => $a->pan_number,
            'demat_account' => $a->demat_account, 'is_active' => (bool) $a->is_active,
            'applications' => $a->ipo_applications_count ?? null,
        ];
    }
}

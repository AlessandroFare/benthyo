import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api-client";

export type OperatorClaimRow = {
  id: string;
  operator_id: string;
  role_title: string;
  full_name: string | null;
  email: string | null;
  phone: string | null;
  evidence: string | null;
  created_at: string;
  operator: { id: string; name: string; slug: string } | null;
  claimant: { username: string; full_name: string | null } | null;
};

export function useOperatorClaimQueue() {
  return useQuery({
    queryKey: ["operator-claims", "queue"],
    queryFn: () => api.get<OperatorClaimRow[]>("/operator-claims/queue"),
  });
}

export function useResolveOperatorClaim() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      action,
      note,
    }: {
      id: string;
      action: "approve" | "reject";
      note?: string;
    }) => api.post(`/operator-claims/${id}/resolve`, { action, note }),
    onSuccess: () => qc.invalidateQueries({ queryKey: ["operator-claims"] }),
  });
}

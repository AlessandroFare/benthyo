import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/lib/auth';

export interface CreditRow {
  id: string;
  code: string;
  label: string;
  kind: 'package' | 'voucher';
  dives_total: number;
  dives_used: number;
  expires_at: string | null;
  created_at: string;
  claimed_by: string | null;
}

export interface CreateCreditInput {
  label: string;
  kind: 'package' | 'voucher';
  dives: number;
  expires_at?: string | null;
}

/** The centre's packages and vouchers, read through the same RPC the app uses. */
export function useCredits() {
  return useQuery({
    queryKey: ['credits'],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('list_credits');
      if (error) throw error;
      return (data ?? []) as CreditRow[];
    },
  });
}

export function useCreateCredit() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (input: CreateCreditInput) => {
      const { data, error } = await supabase.rpc('create_credit', {
        p_label: input.label,
        p_kind: input.kind,
        p_dives: input.dives,
        p_expires_at: input.expires_at || null,
      });
      if (error) throw error;
      const result = data as { error?: string; code?: string; label?: string };
      if (result?.error) throw new Error(result.error);
      return result;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['credits'] });
    },
  });
}
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api-client";
import type { Customer, CustomerDetail, Paginated } from "@/lib/types";
import { useOperator } from "./useOperator";

type ApiPaginated<T> = {
  data: T[];
  total: number;
  page: number;
  limit: number;
};

function toPaginated<T>(result: ApiPaginated<T>): Paginated<T> {
  return {
    data: result.data,
    total: result.total,
    page: result.page,
    page_size: result.limit,
  };
}

export function useCustomers(page = 1, search = "") {
  const { data: operator } = useOperator();
  return useQuery({
    queryKey: ["customers", operator?.id, page, search],
    queryFn: async (): Promise<Paginated<Customer>> => {
      const result = await api.get<ApiPaginated<Customer>>("/operators/me/customers", {
        page,
        limit: 20,
        q: search || undefined,
      });
      return toPaginated(result);
    },
    enabled: Boolean(operator?.id),
  });
}

export function useCustomer(id: string | undefined) {
  const { data: operator } = useOperator();
  return useQuery({
    queryKey: ["customers", "detail", operator?.id, id],
    queryFn: () =>
      api.get<CustomerDetail>(`/operators/me/customers/${id}`),
    enabled: Boolean(operator?.id && id),
  });
}

/** The centre confirms a dive happened on its trip, in one click. */
export function useVerifyDive(customerId: string | undefined) {
  const queryClient = useQueryClient();
  const { data: operator } = useOperator();
  return useMutation({
    mutationFn: (diveLogId: string) =>
      api.post(`/dive-logs/${diveLogId}/verify`),
    onSuccess: () => {
      queryClient.invalidateQueries({
        queryKey: ["customers", "detail", operator?.id, customerId],
      });
    },
  });
}

export type LogCustomerDiveInput = {
  dive_date: string;
  max_depth_m: number;
  duration_min: number;
  dive_site_id?: string;
  notes?: string;
};

/** The centre writes the dive into the customer's logbook, in its own name. */
export function useLogCustomerDive(customerId: string | undefined) {
  const queryClient = useQueryClient();
  const { data: operator } = useOperator();
  return useMutation({
    mutationFn: (input: LogCustomerDiveInput) =>
      api.post(`/operators/me/customers/${customerId}/dives`, input),
    onSuccess: () => {
      queryClient.invalidateQueries({
        queryKey: ["customers", "detail", operator?.id, customerId],
      });
    },
  });
}

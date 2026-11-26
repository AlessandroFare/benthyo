import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api-client";
import type { Paginated, SpeciesDetail, SpeciesRanked } from "@/lib/types";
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

export function useSpecies(page = 1, search = "") {
  const { data: operator } = useOperator();
  return useQuery({
    queryKey: ["species", operator?.id, page, search],
    queryFn: async (): Promise<Paginated<SpeciesRanked>> => {
      const result = await api.get<ApiPaginated<SpeciesRanked>>("/operators/me/species", {
        page,
        limit: 20,
        q: search || undefined,
      });
      return toPaginated(result);
    },
    enabled: Boolean(operator?.id),
  });
}

export function useSpeciesDetail(id: string | undefined) {
  return useQuery({
    queryKey: ["species", "detail", id],
    queryFn: () => api.get<SpeciesDetail>(`/operators/me/species/${id}`),
    enabled: Boolean(id),
  });
}

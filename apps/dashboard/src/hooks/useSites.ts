import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api-client";
import type { OperatorSite } from "@/lib/types";
import { useOperator } from "./useOperator";

export function useSites() {
  const { data: operator } = useOperator();
  return useQuery({
    queryKey: ["sites", operator?.id],
    queryFn: () =>
      api.get<OperatorSite[]>(`/operators/${operator!.id}/sites`),
    enabled: Boolean(operator?.id),
  });
}

export interface CatalogSite {
  id: string;
  name: string;
  region: string | null;
  country_code: string | null;
  difficulty?: string | null;
  depth_max?: number | null;
}

/**
 * Search the public dive-site catalogue. The dashboard used to ask the operator
 * to paste a UUID; nobody knows a site's UUID, so "Add site" was unusable for a
 * new centre. This reads the same catalogue the app does.
 */
export function useSiteSearch(query: string) {
  const q = query.trim();
  return useQuery({
    queryKey: ["site-search", q],
    queryFn: async (): Promise<CatalogSite[]> => {
      const result = await api.get<{ data: CatalogSite[] }>("/dive-sites/search", {
        q,
        limit: 8,
      });
      return result.data;
    },
    enabled: q.length >= 2,
    staleTime: 60_000,
  });
}

export function useAddSite() {
  const queryClient = useQueryClient();
  const { data: operator } = useOperator();
  return useMutation({
    mutationFn: (diveSiteId: string) =>
      api.post<OperatorSite>(`/operators/${operator!.id}/sites`, {
        dive_site_id: diveSiteId,
        is_primary: false,
      }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["sites"] });
      queryClient.invalidateQueries({ queryKey: ["dashboard"] });
    },
  });
}

export function useRemoveSite() {
  const queryClient = useQueryClient();
  const { data: operator } = useOperator();
  return useMutation({
    mutationFn: (diveSiteId: string) =>
      api.delete<void>(`/operators/${operator!.id}/sites/${diveSiteId}`),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["sites"] });
      queryClient.invalidateQueries({ queryKey: ["dashboard"] });
    },
  });
}

export interface SiteBriefing {
  site_id: string;
  language: string;
  available_languages: string[];
  entry_lat: number | null;
  entry_lng: number | null;
  exit_lat: number | null;
  exit_lng: number | null;
  mooring_lat: number | null;
  mooring_lng: number | null;
  entry_notes: string | null;
  exit_notes: string | null;
  mooring_notes: string | null;
  hazards: string | null;
  updated_at: string | null;
}

export interface BriefingInput {
  language: string;
  entry_notes?: string;
  exit_notes?: string;
  mooring_notes?: string;
  hazards?: string;
}

export interface BriefingPointsInput {
  entry_lat?: number | null;
  entry_lng?: number | null;
  exit_lat?: number | null;
  exit_lng?: number | null;
  mooring_lat?: number | null;
  mooring_lng?: number | null;
}

export function useSiteBriefing(siteId: string | null, language: string) {
  return useQuery({
    queryKey: ["site-briefing", siteId, language],
    queryFn: () =>
      api.get<SiteBriefing>(`/dive-sites/${siteId}/briefing?language=${language}`),
    enabled: Boolean(siteId),
  });
}

export function useSaveBriefing() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ siteId, input }: { siteId: string; input: BriefingInput }) =>
      api.put(`/dive-sites/${siteId}/briefing`, input),
    onSuccess: (_data, variables) => {
      queryClient.invalidateQueries({
        queryKey: ["site-briefing", variables.siteId],
      });
    },
  });
}

export function useSaveBriefingPoints() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ siteId, points }: { siteId: string; points: BriefingPointsInput }) =>
      api.put(`/dive-sites/${siteId}/briefing-points`, points),
    onSuccess: (_data, variables) => {
      queryClient.invalidateQueries({
        queryKey: ["site-briefing", variables.siteId],
      });
    },
  });
}

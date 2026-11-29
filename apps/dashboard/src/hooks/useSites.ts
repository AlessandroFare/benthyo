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

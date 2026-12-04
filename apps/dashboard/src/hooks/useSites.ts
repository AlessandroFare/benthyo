import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api-client";
import { supabase } from "@/lib/auth";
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

export interface SiteSuggestion {
  id: string;
  name: string;
  region: string | null;
  country_code: string;
  status: "open" | "approved" | "rejected";
  created_at: string;
  review_note: string | null;
  created_site_id: string | null;
}

export interface SiteSuggestionInput {
  name: string;
  country_code: string;
  region: string;
  description: string;
  lat: number;
  lng: number;
  depth_min: number;
  depth_max: number;
  difficulty: string;
  site_type: string;
  access_type: string;
  notes: string;
}

/**
 * A proposed site waits in `site_submissions` until a moderator reviews it —
 * the same table and RLS the mobile "Suggest a site" form writes to (076/083).
 * Nothing here reaches the public catalogue on its own.
 */
export function useMySiteSuggestions(submitterId: string | undefined) {
  return useQuery({
    queryKey: ["my-site-suggestions", submitterId],
    enabled: Boolean(submitterId),
    queryFn: async (): Promise<SiteSuggestion[]> => {
      const { data, error } = await supabase
        .from("site_submissions")
        .select(
          "id, name, region, country_code, status, created_at, review_note, created_site_id",
        )
        .eq("submitter_id", submitterId as string)
        .order("created_at", { ascending: false })
        .limit(20);
      if (error) throw new Error(error.message);
      return (data ?? []) as SiteSuggestion[];
    },
  });
}

export function useSubmitSiteSuggestion(submitterId: string | undefined) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (input: SiteSuggestionInput) => {
      if (!submitterId) throw new Error("Sign in again to suggest a site.");
      const { error } = await supabase.from("site_submissions").insert({
        submitter_id: submitterId,
        name: input.name,
        country_code: input.country_code.toUpperCase(),
        region: input.region || null,
        description: input.description || null,
        location: `POINT(${input.lng} ${input.lat})`,
        depth_min: input.depth_min,
        depth_max: input.depth_max,
        difficulty: input.difficulty,
        site_type: input.site_type,
        access_type: input.access_type,
        notes: input.notes || null,
      });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["my-site-suggestions"] });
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

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api-client";

export type SiteSubmissionRow = {
  id: string;
  name: string;
  country_code: string;
  region: string | null;
  description: string | null;
  depth_min: number;
  depth_max: number;
  difficulty: string;
  site_type: string;
  access_type: string;
  notes: string | null;
  photo_url: string | null;
  created_at: string;
  lat: number | null;
  lng: number | null;
  submitter: { username: string; full_name: string | null } | null;
};

export function useSiteSubmissionQueue() {
  return useQuery({
    queryKey: ["site-submissions", "queue"],
    queryFn: () => api.get<SiteSubmissionRow[]>("/site-submissions/queue"),
  });
}

export function useResolveSiteSubmission() {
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
    }) => api.post(`/site-submissions/${id}/resolve`, { action, note }),
    onSuccess: () => qc.invalidateQueries({ queryKey: ["site-submissions"] }),
  });
}

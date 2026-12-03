import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/lib/auth";

/**
 * Whether the signed-in user is a moderator (`users.taxonomy_expert`). The same
 * flag gates the claim/correction/site-submission queues on the API, so the
 * dashboard can show those pages to a moderator who does not yet own a centre.
 */
export function useIsModerator(userId: string | undefined) {
  return useQuery({
    queryKey: ["is-moderator", userId],
    enabled: Boolean(userId),
    staleTime: 5 * 60_000,
    queryFn: async (): Promise<boolean> => {
      const { data } = await supabase
        .from("users")
        .select("taxonomy_expert")
        .eq("id", userId as string)
        .maybeSingle();
      return Boolean((data as { taxonomy_expert?: boolean } | null)?.taxonomy_expert);
    },
  });
}

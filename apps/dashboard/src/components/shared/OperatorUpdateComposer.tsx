import { useRef, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { ImagePlus, Send, X } from "lucide-react";
import { supabase } from "@/lib/auth";
import { useOperator } from "@/hooks/useOperator";
import { useToast } from "@/components/shared/Toast";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Textarea } from "@/components/ui/textarea";

/**
 * A centre posts as itself, from its own page. The post lands on the operator
 * page in the app and in the feed, with an optional photo. Storage upload is
 * the same public `dive-media` bucket the app reads.
 */
export function OperatorUpdateComposer() {
  const { data: operator } = useOperator();
  const { toast } = useToast();
  const queryClient = useQueryClient();
  const fileRef = useRef<HTMLInputElement>(null);
  const [body, setBody] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);

  const pick = (picked: File | null) => {
    setFile(picked);
    if (preview) URL.revokeObjectURL(preview);
    setPreview(picked ? URL.createObjectURL(picked) : null);
  };

  const post = useMutation({
    mutationFn: async () => {
      if (!operator) throw new Error("No operator loaded");
      const me = (await supabase.auth.getUser()).data.user;
      if (!me) throw new Error("Not signed in");

      let photoUrl: string | null = null;
      if (file) {
        const extension = file.name.split(".").pop()?.toLowerCase() || "jpg";
        // Storage policy: write only under your own uid, so the post photo can
        // never land in another user's folder.
        const path = `${me.id}/updates/${crypto.randomUUID()}.${extension}`;
        const upload = await supabase.storage
          .from("dive-media")
          .upload(path, file, { contentType: file.type, upsert: false });
        if (upload.error) throw new Error(upload.error.message);
        photoUrl = supabase.storage.from("dive-media").getPublicUrl(path).data.publicUrl;
      }

      const { error } = await supabase.from("social_feed_posts").insert({
        user_id: me.id,
        operator_id: operator.id,
        body: body.trim(),
        photo_url: photoUrl,
      });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      setBody("");
      pick(null);
      if (fileRef.current) fileRef.current.value = "";
      queryClient.invalidateQueries({ queryKey: ["operator-feed"] });
      queryClient.invalidateQueries({ queryKey: ["feed"] });
      toast({ title: "Posted", description: "It is on your centre page in the app." });
    },
    onError: (error: Error) =>
      toast({ title: "Could not post", description: error.message, variant: "error" }),
  });

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle>Post an update</CardTitle>
        <CardDescription>
          A trip report, a last seat, a photo from today. Divers follow your centre to see it.
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-3">
        <Textarea
          rows={3}
          value={body}
          maxLength={1000}
          onChange={(event) => setBody(event.target.value)}
          placeholder="What happened on the boat today?"
        />
        {preview && (
          <div className="relative w-fit">
            <img
              src={preview}
              alt="Selected for the post"
              className="h-32 rounded border border-border object-cover"
            />
            <button
              type="button"
              aria-label="Remove photo"
              className="absolute -right-2 -top-2 rounded-full border border-border bg-background p-1"
              onClick={() => {
                pick(null);
                if (fileRef.current) fileRef.current.value = "";
              }}
            >
              <X className="h-3 w-3" />
            </button>
          </div>
        )}
        <div className="flex flex-wrap items-center gap-2">
          <input
            ref={fileRef}
            type="file"
            accept="image/*"
            className="hidden"
            onChange={(event) => pick(event.target.files?.[0] ?? null)}
          />
          <Button variant="outline" size="sm" onClick={() => fileRef.current?.click()}>
            <ImagePlus className="mr-1 h-3.5 w-3.5" />
            Photo
          </Button>
          <Button
            size="sm"
            className="ml-auto"
            disabled={post.isPending || body.trim().length < 2}
            onClick={() => post.mutate()}
          >
            <Send className="mr-1 h-3.5 w-3.5" />
            {post.isPending ? "Posting…" : "Post"}
          </Button>
        </div>
      </CardContent>
    </Card>
  );
}

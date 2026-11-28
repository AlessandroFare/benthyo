import { useEffect } from "react";
import {
  useMutation,
  useQuery,
  useQueryClient,
} from "@tanstack/react-query";
import { supabase } from "@/lib/auth";
import { useOperator } from "./useOperator";

export interface ChatThread {
  id: string;
  diverId: string;
  diverName: string;
  lastMessageAt: string | null;
  preview: string | null;
}

export interface ChatMessage {
  id: string;
  sender_id: string;
  body: string;
  created_at: string;
}

type ConversationRow = {
  id: string;
  participant_a: string;
  last_message_at: string | null;
};

type UserRow = {
  id: string;
  full_name: string | null;
  username: string | null;
};

type MessagePreviewRow = {
  conversation_id: string;
  body: string;
};

async function currentUserId(): Promise<string> {
  const { data } = await supabase.auth.getUser();
  const id = data.user?.id;
  if (!id) throw new Error("Not signed in");
  return id;
}

export function useCurrentUserId() {
  return useQuery({
    queryKey: ["current-user-id"],
    queryFn: currentUserId,
    staleTime: Infinity,
  });
}

/** Threads this dive centre has with its divers, newest first. */
export function useOperatorConversations() {
  const { data: operator } = useOperator();
  return useQuery({
    queryKey: ["operator-chat", operator?.id],
    enabled: Boolean(operator?.id),
    refetchInterval: 30_000,
    queryFn: async (): Promise<ChatThread[]> => {
      const { data: convData, error } = await supabase
        .from("buddy_conversations")
        .select("id, participant_a, last_message_at")
        .eq("operator_id", operator!.id)
        .order("last_message_at", { ascending: false, nullsFirst: false });
      if (error) throw error;

      const convs = (convData ?? []) as ConversationRow[];
      if (convs.length === 0) return [];

      const diverIds = [...new Set(convs.map((c) => c.participant_a))];
      const { data: userData, error: usersError } = await supabase
        .from("users")
        .select("id, full_name, username")
        .in("id", diverIds);
      if (usersError) throw usersError;

      const names = new Map<string, string>();
      for (const user of (userData ?? []) as UserRow[]) {
        names.set(
          user.id,
          user.full_name?.trim() || (user.username ? `@${user.username}` : "Diver"),
        );
      }

      const { data: messageData, error: messagesError } = await supabase
        .from("buddy_messages")
        .select("conversation_id, body")
        .in(
          "conversation_id",
          convs.map((c) => c.id),
        )
        .order("created_at", { ascending: false })
        .limit(300);
      if (messagesError) throw messagesError;

      const previews = new Map<string, string>();
      for (const message of (messageData ?? []) as MessagePreviewRow[]) {
        if (!previews.has(message.conversation_id)) {
          previews.set(message.conversation_id, message.body);
        }
      }

      return convs.map((conversation) => ({
        id: conversation.id,
        diverId: conversation.participant_a,
        diverName: names.get(conversation.participant_a) ?? "Diver",
        lastMessageAt: conversation.last_message_at,
        preview: previews.get(conversation.id) ?? null,
      }));
    },
  });
}

/** One thread, live: an incoming diver message invalidates the query. */
export function useOperatorMessages(conversationId: string | null) {
  const queryClient = useQueryClient();

  useEffect(() => {
    if (!conversationId) return;
    const channel = supabase
      .channel(`operator-chat-${conversationId}`)
      .on(
        "postgres_changes",
        {
          event: "INSERT",
          schema: "public",
          table: "buddy_messages",
          filter: `conversation_id=eq.${conversationId}`,
        },
        () => {
          void queryClient.invalidateQueries({
            queryKey: ["operator-chat-messages", conversationId],
          });
        },
      )
      .subscribe();
    return () => {
      void supabase.removeChannel(channel);
    };
  }, [conversationId, queryClient]);

  return useQuery({
    queryKey: ["operator-chat-messages", conversationId],
    enabled: Boolean(conversationId),
    queryFn: async (): Promise<ChatMessage[]> => {
      const { data, error } = await supabase
        .from("buddy_messages")
        .select("id, sender_id, body, created_at")
        .eq("conversation_id", conversationId!)
        .order("created_at");
      if (error) throw error;
      return (data ?? []) as ChatMessage[];
    },
  });
}

export function useSendOperatorMessage(conversationId: string | null) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (body: string) => {
      const senderId = await currentUserId();
      if (!conversationId) throw new Error("No conversation");
      const { error } = await supabase.from("buddy_messages").insert({
        conversation_id: conversationId,
        sender_id: senderId,
        body,
      });
      if (error) throw error;
    },
    onSuccess: () => {
      void queryClient.invalidateQueries({
        queryKey: ["operator-chat-messages", conversationId],
      });
      void queryClient.invalidateQueries({ queryKey: ["operator-chat"] });
    },
  });
}

/** Returns the thread with a diver, creating it if this is the first message. */
export function useEnsureOperatorConversation() {
  const queryClient = useQueryClient();
  const { data: operator } = useOperator();
  return useMutation({
    mutationFn: async (diverId: string): Promise<string> => {
      if (!operator?.id) throw new Error("No operator");
      const { data: existing, error } = await supabase
        .from("buddy_conversations")
        .select("id")
        .eq("operator_id", operator.id)
        .eq("participant_a", diverId)
        .maybeSingle();
      if (error) throw error;
      if (existing) return (existing as { id: string }).id;

      const { data: created, error: insertError } = await supabase
        .from("buddy_conversations")
        .insert({ operator_id: operator.id, participant_a: diverId })
        .select("id")
        .single();
      if (insertError) throw insertError;
      return (created as { id: string }).id;
    },
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["operator-chat"] });
    },
  });
}
import { useEffect, useRef, useState } from "react";
import { useSearchParams } from "react-router-dom";
import { MessageSquare, Send } from "lucide-react";
import {
  useCurrentUserId,
  useEnsureOperatorConversation,
  useOperatorConversations,
  useOperatorMessages,
  useSendOperatorMessage,
  type ChatMessage,
} from "@/hooks/useOperatorChat";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { EmptyState } from "@/components/shared/EmptyState";
import { PageSkeleton } from "@/components/shared/LoadingSkeleton";
import { useToast } from "@/components/shared/Toast";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils";

export function MessagesPage() {
  const [params, setParams] = useSearchParams();
  const { toast } = useToast();
  const { data: threads, isLoading, isError, refetch } =
    useOperatorConversations();
  const [activeId, setActiveId] = useState<string | null>(null);
  const ensure = useEnsureOperatorConversation();
  const handledCustomer = useRef<string | null>(null);

  const customerId = params.get("customer");
  const threadParam = params.get("thread");

  useEffect(() => {
    if (threadParam) setActiveId(threadParam);
  }, [threadParam]);

  // Coming from a customer page: open (or create) that diver's thread once.
  useEffect(() => {
    if (!customerId || handledCustomer.current === customerId) return;
    handledCustomer.current = customerId;
    void ensure
      .mutateAsync(customerId)
      .then((id) => {
        setActiveId(id);
        const next = new URLSearchParams(params);
        next.delete("customer");
        next.set("thread", id);
        setParams(next, { replace: true });
      })
      .catch((error: unknown) => {
        toast({
          title: "Could not open the chat",
          description:
            error instanceof Error ? error.message : "Please try again.",
          variant: "error",
        });
      });
  }, [customerId, ensure, params, setParams, toast]);

  if (isLoading) {
    return <PageSkeleton />;
  }

  const items = threads ?? [];

  return (
    <AnimatedPage>
      <AnimatedItem>
        <div className="grid gap-4 lg:grid-cols-[320px_1fr]">
          <Card className="min-h-[420px]">
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <MessageSquare className="h-5 w-5" />
                Messages
              </CardTitle>
            </CardHeader>
            <CardContent className="p-0">
              {isError ? (
                <EmptyState
                  icon={MessageSquare}
                  title="Failed to load chats"
                  description="There was a problem loading your conversations."
                  actionLabel="Retry"
                  onAction={() => refetch()}
                  className="py-8"
                />
              ) : items.length === 0 ? (
                <EmptyState
                  icon={MessageSquare}
                  title="No conversations"
                  description="Message a customer from their page to start a chat."
                  className="py-8"
                />
              ) : (
                <ul className="divide-y divide-border">
                  {items.map((thread) => (
                    <li key={thread.id}>
                      <button
                        type="button"
                        onClick={() => setActiveId(thread.id)}
                        className={cn(
                          "flex w-full flex-col items-start gap-1 px-4 py-3 text-left transition-colors hover:bg-water/40",
                          activeId === thread.id && "bg-water/60",
                        )}
                      >
                        <span className="text-sm font-medium">
                          {thread.diverName}
                        </span>
                        <span className="w-full truncate text-xs text-muted-foreground">
                          {thread.preview ?? "No messages yet"}
                        </span>
                      </button>
                    </li>
                  ))}
                </ul>
              )}
            </CardContent>
          </Card>

          <Card className="flex min-h-[420px] flex-col">
            {activeId ? (
              <Thread conversationId={activeId} />
            ) : (
              <CardContent className="flex flex-1 items-center justify-center">
                <EmptyState
                  icon={MessageSquare}
                  title="Pick a conversation"
                  description="Choose a diver on the left, or start one from their customer page."
                />
              </CardContent>
            )}
          </Card>
        </div>
      </AnimatedItem>
    </AnimatedPage>
  );
}

function Thread({ conversationId }: { conversationId: string }) {
  const { data: messages, isLoading } = useOperatorMessages(conversationId);
  const { data: me } = useCurrentUserId();
  const send = useSendOperatorMessage(conversationId);
  const { toast } = useToast();
  const [body, setBody] = useState("");
  const endRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    endRef.current?.scrollIntoView({ block: "end" });
  }, [messages?.length]);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    const text = body.trim();
    if (!text || send.isPending) return;
    try {
      await send.mutateAsync(text);
      setBody("");
    } catch (error) {
      toast({
        title: "Could not send",
        description:
          error instanceof Error ? error.message : "Please try again.",
        variant: "error",
      });
    }
  }

  return (
    <>
      <CardContent className="flex-1 overflow-y-auto p-4">
        {isLoading ? (
          <p className="text-sm text-muted-foreground">Loading…</p>
        ) : (messages ?? []).length === 0 ? (
          <p className="text-sm text-muted-foreground">
            No messages yet. Say hello.
          </p>
        ) : (
          <div className="flex flex-col gap-2">
            {(messages ?? []).map((message: ChatMessage) => {
              const mine = message.sender_id === me;
              return (
                <div
                  key={message.id}
                  className={cn(
                    "max-w-[80%] rounded-sm px-3 py-2 text-sm",
                    mine
                      ? "ml-auto bg-primary text-primary-foreground"
                      : "bg-water/70 text-foreground",
                  )}
                >
                  <p className="whitespace-pre-wrap break-words">
                    {message.body}
                  </p>
                  <p
                    className={cn(
                      "mt-1 text-[10px]",
                      mine
                        ? "text-primary-foreground/70"
                        : "text-muted-foreground",
                    )}
                  >
                    {new Date(message.created_at).toLocaleString()}
                  </p>
                </div>
              );
            })}
            <div ref={endRef} />
          </div>
        )}
      </CardContent>
      <form
        onSubmit={submit}
        className="flex items-center gap-2 border-t border-border p-3"
      >
        <Input
          value={body}
          onChange={(event) => setBody(event.target.value)}
          placeholder="Write a reply…"
          aria-label="Reply to the diver"
          maxLength={2000}
        />
        <Button
          type="submit"
          size="icon"
          disabled={send.isPending || !body.trim()}
        >
          <Send className="h-4 w-4" />
        </Button>
      </form>
    </>
  );
}
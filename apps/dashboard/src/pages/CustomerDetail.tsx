import { Link, useNavigate, useParams } from "react-router-dom";
import { ArrowLeft, Fish, MapPin, MessageSquare, ShieldCheck, Users } from "lucide-react";
import { useCustomer, useLogCustomerDive, useVerifyDive } from "@/hooks/useCustomers";
import { useEnsureOperatorConversation } from "@/hooks/useOperatorChat";
import { useToast } from "@/components/shared/Toast";
import { EmptyState } from "@/components/shared/EmptyState";
import { PageSkeleton } from "@/components/shared/LoadingSkeleton";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { formatDate, formatNumber, todayLocalISO } from "@/lib/utils";
import { useSites } from "@/hooks/useSites";
import { useState } from "react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";

export function CustomerDetailPage() {
  const { id } = useParams<{ id: string }>();
  const { data: customer, isLoading, isError, refetch } = useCustomer(id);
  const navigate = useNavigate();
  const ensure = useEnsureOperatorConversation();
  const { toast } = useToast();
  const verifyDive = useVerifyDive(id);
  const logDive = useLogCustomerDive(id);
  const { data: sites } = useSites();
  const [logOpen, setLogOpen] = useState(false);
  const [diveDate, setDiveDate] = useState(() => todayLocalISO());
  const [siteId, setSiteId] = useState("");
  const [depth, setDepth] = useState("20");
  const [duration, setDuration] = useState("45");
  const [notes, setNotes] = useState("");

  if (isLoading) {
    return <PageSkeleton />;
  }

  if (isError || !customer) {
    return (
      <div className="space-y-4">
        <Button variant="ghost" size="sm" asChild>
          <Link to="/customers">
            <ArrowLeft className="mr-2 h-4 w-4" />
            Back to Customers
          </Link>
        </Button>
        <EmptyState
          icon={Users}
          title="Customer not found"
          description="This customer may have been removed or you don't have access."
          actionLabel="Retry"
          onAction={() => refetch()}
        />
      </div>
    );
  }

  const customerId = customer.id;

  async function openChat() {
    try {
      const conversationId = await ensure.mutateAsync(customerId);
      navigate(`/messages?thread=${conversationId}`);
    } catch (error) {
      toast({
        title: "Could not open the chat",
        description:
          error instanceof Error ? error.message : "Please try again.",
        variant: "error",
      });
    }
  }

  return (
    <AnimatedPage>
      <AnimatedItem>
      <Button variant="ghost" size="sm" asChild>
        <Link to="/customers">
          <ArrowLeft className="mr-2 h-4 w-4" />
          Back to Customers
        </Link>
      </Button>
      </AnimatedItem>

      <AnimatedItem>
      <div className="grid gap-6 lg:grid-cols-3">
        <Card className="lg:col-span-1">
          <CardHeader>
            <CardTitle>
              {customer.first_name} {customer.last_name}
            </CardTitle>
            <CardDescription>{customer.email}</CardDescription>
            <div className="pt-2">
              <Button
                size="sm"
                onClick={() => void openChat()}
                disabled={ensure.isPending}
              >
                <MessageSquare className="mr-2 h-4 w-4" />
                Message
              </Button>
            </div>
          </CardHeader>
          <CardContent className="space-y-4">
            <div>
              <p className="text-sm text-muted-foreground">Certification</p>
              <p className="font-medium">
                {customer.certification_level === "none"
                  ? "Not certified"
                  : customer.certification_level ?? "Not specified"}
              </p>
            </div>
            <div>
              <p className="text-sm text-muted-foreground">Total Dives</p>
              <p className="font-medium">{formatNumber(customer.total_dives)}</p>
            </div>
            <div>
              <p className="text-sm text-muted-foreground">Last Dive</p>
              <p className="font-medium">{formatDate(customer.last_dive_at)}</p>
            </div>
            {customer.no_show_count > 0 && (
              <div>
                <p className="text-sm text-muted-foreground">No-shows with you</p>
                <p className="font-medium text-amber-600">{customer.no_show_count}</p>
              </div>
            )}
            {customer.tags.length > 0 && (
              <div>
                <p className="mb-2 text-sm text-muted-foreground">Tags</p>
                <div className="flex flex-wrap gap-1">
                  {customer.tags.map((tag) => (
                    <Badge key={tag} variant="secondary">
                      {tag}
                    </Badge>
                  ))}
                </div>
              </div>
            )}
          </CardContent>
        </Card>

        <Card className="lg:col-span-2">
          <CardHeader>
            <CardTitle className="flex items-center gap-2">
              <MapPin className="h-5 w-5" />
              Recent Dives
              <Button
                size="sm"
                variant="outline"
                className="ml-auto"
                onClick={() => setLogOpen(true)}
              >
                Add a dive
              </Button>
            </CardTitle>
          </CardHeader>
          <CardContent>
            {customer.recent_dives.length === 0 ? (
              <EmptyState
                icon={MapPin}
                title="No dives logged"
                description="This customer hasn't logged any dives yet."
                className="py-8"
              />
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Site</TableHead>
                    <TableHead>Date</TableHead>
                    <TableHead>Max Depth</TableHead>
                    <TableHead>Duration</TableHead>
                    <TableHead className="text-right">Verified</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {customer.recent_dives.map((dive) => (
                    <TableRow key={dive.id}>
                      <TableCell className="font-medium">
                        {dive.dive_site_name}
                      </TableCell>
                      <TableCell>{formatDate(dive.dive_date)}</TableCell>
                      <TableCell>{dive.max_depth_m}m</TableCell>
                      <TableCell>{dive.duration_min} min</TableCell>
                      <TableCell className="text-right">
                        {dive.verified_at ? (
                          <Badge variant="success">
                            <ShieldCheck className="mr-1 h-3 w-3" />
                            Verified
                          </Badge>
                        ) : dive.verifiable ? (
                          <Button
                            size="sm"
                            variant="outline"
                            disabled={verifyDive.isPending}
                            onClick={() =>
                              verifyDive.mutate(dive.id, {
                                onSuccess: () =>
                                  toast({
                                    title: "Dive verified",
                                    description:
                                      "The diver sees your centre's stamp on this dive.",
                                  }),
                                onError: (error: Error) =>
                                  toast({
                                    title: "Could not verify",
                                    description: error.message,
                                    variant: "error",
                                  }),
                              })
                            }
                          >
                            Verify
                          </Button>
                        ) : (
                          <span className="text-[12px] text-muted-foreground">
                            Not this centre
                          </span>
                        )}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </CardContent>
        </Card>
      </div>
      </AnimatedItem>

      <AnimatedItem>
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Fish className="h-5 w-5" />
            Species Seen
          </CardTitle>
          <CardDescription>
            Life list entries from this customer
          </CardDescription>
        </CardHeader>
        <CardContent>
          {customer.species_seen.length === 0 ? (
            <EmptyState
              icon={Fish}
              title="No species sightings"
              description="Species sightings will appear here as the customer logs dives."
              className="py-8"
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Species</TableHead>
                  <TableHead>Sightings</TableHead>
                  <TableHead>Last Seen</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {customer.species_seen.map((species) => (
                  <TableRow key={species.id}>
                    <TableCell className="font-medium">{species.name}</TableCell>
                    <TableCell>{formatNumber(species.sighting_count)}</TableCell>
                    <TableCell className="text-muted-foreground">
                      {formatDate(species.last_seen_at)}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}
        </CardContent>
      </Card>
      </AnimatedItem>

      <Dialog open={logOpen} onOpenChange={setLogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Add a dive to their logbook</DialogTitle>
            <DialogDescription>
              It is entered in your centre's name and arrives already verified, so the diver
              does not have to retype the day.
            </DialogDescription>
          </DialogHeader>
          <div className="grid gap-3">
            <div className="grid gap-2">
              <Label htmlFor="dive-date">Date</Label>
              <Input
                id="dive-date"
                type="date"
                value={diveDate}
                onChange={(event) => setDiveDate(event.target.value)}
              />
            </div>
            <div className="grid gap-2">
              <Label>Site</Label>
              <Select value={siteId} onValueChange={setSiteId}>
                <SelectTrigger>
                  <SelectValue placeholder="Pick one of your sites (optional)" />
                </SelectTrigger>
                <SelectContent>
                  {(sites ?? []).map((site) => (
                    <SelectItem key={site.dive_site_id} value={site.dive_site_id}>
                      {site.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="grid gap-2">
                <Label htmlFor="dive-depth">Max depth (m)</Label>
                <Input
                  id="dive-depth"
                  type="number"
                  min={1}
                  value={depth}
                  onChange={(event) => setDepth(event.target.value)}
                />
              </div>
              <div className="grid gap-2">
                <Label htmlFor="dive-duration">Duration (min)</Label>
                <Input
                  id="dive-duration"
                  type="number"
                  min={1}
                  value={duration}
                  onChange={(event) => setDuration(event.target.value)}
                />
              </div>
            </div>
            <div className="grid gap-2">
              <Label htmlFor="dive-notes">Notes</Label>
              <Textarea
                id="dive-notes"
                rows={2}
                value={notes}
                onChange={(event) => setNotes(event.target.value)}
                placeholder="Anything the diver should keep"
              />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setLogOpen(false)}>
              Cancel
            </Button>
            <Button
              disabled={logDive.isPending || !diveDate}
              onClick={() =>
                logDive.mutate(
                  {
                    dive_date: diveDate,
                    max_depth_m: Number(depth),
                    duration_min: Number(duration),
                    dive_site_id: siteId || undefined,
                    notes: notes.trim() || undefined,
                  },
                  {
                    onSuccess: () => {
                      setLogOpen(false);
                      setNotes("");
                      toast({
                        title: "Dive added",
                        description: "It is in their logbook, verified by you.",
                      });
                    },
                    onError: (error: Error) =>
                      toast({
                        title: "Could not add the dive",
                        description: error.message,
                        variant: "error",
                      }),
                  },
                )
              }
            >
              {logDive.isPending ? "Saving…" : "Add the dive"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </AnimatedPage>
  );
}

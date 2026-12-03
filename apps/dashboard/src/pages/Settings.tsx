import { useEffect, useState } from "react";
import { CreditCard, FileSignature, QrCode, Settings, UserPlus, Users } from "lucide-react";
import {
  useCreatePaymentLink,
  useOperatorWaiver,
  usePaymentLinks,
  useUpsertWaiver,
} from "@/hooks/useCompliance";
import {
  useInviteTeamMember,
  useSettings,
  useUpdateOperator,
} from "@/hooks/useSettings";
import { EmptyState } from "@/components/shared/EmptyState";
import { useToast } from "@/components/shared/Toast";
import { PageSkeleton } from "@/components/shared/LoadingSkeleton";
import { QrPoster } from "@/components/shared/QrPoster";
import { OperatorPayments } from "@/components/shared/OperatorPayments";
import { AnimatedPage } from "@/components/shared/AnimatedPage";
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
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Separator } from "@/components/ui/separator";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Textarea } from "@/components/ui/textarea";
import { formatDate } from "@/lib/utils";
import type { TeamMember } from "@/lib/types";

const tierLabels: Record<string, string> = {
  free: "Free",
  starter: "Starter",
  pro: "Pro",
  enterprise: "Enterprise",
};

// invited_at/accepted_at are null for the operator's own seeded row, so
// gating on accepted_at alone would show the owner themself as "Pending".
const isActiveMember = (member: TeamMember) =>
  member.role === "owner" || Boolean(member.accepted_at);

const statusVariants: Record<string, "success" | "warning" | "destructive" | "secondary"> = {
  active: "success",
  trialing: "secondary",
  past_due: "warning",
  cancelled: "destructive",
};

export function SettingsPage() {
  const { data, isLoading, isError, refetch } = useSettings();
  const { toast } = useToast();
  const updateOperator = useUpdateOperator();
  const inviteMember = useInviteTeamMember();
  const waiverQuery = useOperatorWaiver();
  const upsertWaiver = useUpsertWaiver();
  const paymentLinks = usePaymentLinks();
  const createPaymentLink = useCreatePaymentLink();

  const [waiverTitle, setWaiverTitle] = useState("Liability waiver");
  const [waiverBody, setWaiverBody] = useState("");
  const [payAmount, setPayAmount] = useState("5000");
  const [payDesc, setPayDesc] = useState("Dive deposit");
  const [payUrl, setPayUrl] = useState("");

  const [inviteOpen, setInviteOpen] = useState(false);
  const [inviteUserId, setInviteUserId] = useState("");
  const [inviteRole, setInviteRole] = useState<TeamMember["role"]>("staff");

  const [name, setName] = useState("");
  const [website, setWebsite] = useState("");
  const [region, setRegion] = useState("");

  useEffect(() => {
    if (data) {
      setName(data.operator.name);
      setWebsite(data.operator.website ?? "");
      setRegion(data.operator.region ?? "");
    }
  }, [data]);

  useEffect(() => {
    if (waiverQuery.data?.waiver) {
      setWaiverTitle(waiverQuery.data.waiver.title);
      setWaiverBody(waiverQuery.data.waiver.body);
    }
  }, [waiverQuery.data]);

  if (isLoading) {
    return <PageSkeleton />;
  }

  if (isError || !data) {
    return (
      <EmptyState
        icon={Settings}
        title="Settings unavailable"
        description="Could not load your operator settings."
        actionLabel="Retry"
        onAction={() => refetch()}
      />
    );
  }

  async function handleSaveProfile() {
    try {
      await updateOperator.mutateAsync({
        name,
        website: website || null,
        region,
      });
      toast({ title: "Profile saved", variant: "success" });
    } catch (err) {
      toast({
        title: "Could not save your profile",
        description: (err as Error).message,
        variant: "error",
      });
    }
  }

  async function handleInvite() {
    if (!inviteUserId.trim()) return;
    try {
      await inviteMember.mutateAsync({
        user_id: inviteUserId.trim(),
        role: inviteRole,
      });
      toast({ title: "Invitation sent", variant: "success" });
      setInviteUserId("");
      setInviteOpen(false);
    } catch (err) {
      // Keep the dialog open so the operator can fix the ID and retry.
      toast({
        title: "Could not invite that user",
        description: (err as Error).message,
        variant: "error",
      });
    }
  }

  return (
    <AnimatedPage>
      <Tabs defaultValue="profile">
        <TabsList>
          <TabsTrigger value="profile">Operator profile</TabsTrigger>
          <TabsTrigger value="team">Team</TabsTrigger>
          <TabsTrigger value="subscription">Subscription</TabsTrigger>
          <TabsTrigger value="payments">Payments</TabsTrigger>
          <TabsTrigger value="compliance">Compliance</TabsTrigger>
        </TabsList>

        <TabsContent value="profile" className="mt-6">
          <Card>
            <CardHeader>
              <CardTitle>Operator profile</CardTitle>
              <CardDescription>
                Update your dive center information
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-2">
                  <Label htmlFor="name">Business Name</Label>
                  <Input
                    id="name"
                    value={name}
                    onChange={(e) => setName(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="email">Email</Label>
                  <Input
                    id="email"
                    value={data.operator.email ?? ""}
                    disabled
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="website">Website</Label>
                  <Input
                    id="website"
                    value={website}
                    onChange={(e) => setWebsite(e.target.value)}
                    placeholder="https://"
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="region">Region</Label>
                  <Input
                    id="region"
                    value={region}
                    onChange={(e) => setRegion(e.target.value)}
                  />
                </div>
              </div>
              <div className="space-y-2">
                <Label htmlFor="country">Country</Label>
                <Input id="country" value={data.operator.country_code ?? ""} disabled />
              </div>
              <Button
                variant="signal"
                onClick={handleSaveProfile}
                disabled={updateOperator.isPending}
              >
                {updateOperator.isPending ? "Saving..." : "Save changes"}
              </Button>
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="team" className="mt-6">
          <Card>
            <CardHeader className="flex flex-row items-center justify-between">
              <div>
                <CardTitle>Team members</CardTitle>
                <CardDescription>
                  Manage who has access to this dashboard
                </CardDescription>
              </div>
              <Dialog open={inviteOpen} onOpenChange={setInviteOpen}>
                <DialogTrigger asChild>
                  <Button variant="outline" className="gap-2">
                    <UserPlus className="h-4 w-4" />
                    Invite
                  </Button>
                </DialogTrigger>
                <DialogContent>
                  <DialogHeader>
                    <DialogTitle>Invite team member</DialogTitle>
                    <DialogDescription>
                      Add an existing Benthyo user by their account ID.
                    </DialogDescription>
                  </DialogHeader>
                  <div className="space-y-4">
                    <div className="space-y-2">
                      <Label htmlFor="invite-user-id">User ID</Label>
                      <Input
                        id="invite-user-id"
                        value={inviteUserId}
                        onChange={(e) => setInviteUserId(e.target.value)}
                        placeholder="00000000-0000-0000-0000-000000000000"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label htmlFor="invite-role">Role</Label>
                      <Select
                        value={inviteRole}
                        onValueChange={(v) =>
                          setInviteRole(v as TeamMember["role"])
                        }
                      >
                        <SelectTrigger id="invite-role">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent>
                          <SelectItem value="admin">Admin</SelectItem>
                          <SelectItem value="staff">Staff</SelectItem>
                        </SelectContent>
                      </Select>
                    </div>
                  </div>
                  <DialogFooter>
                    <Button
                      variant="signal"
                      onClick={handleInvite}
                      disabled={inviteMember.isPending || !inviteUserId.trim()}
                    >
                      {inviteMember.isPending ? "Sending..." : "Send invite"}
                    </Button>
                  </DialogFooter>
                </DialogContent>
              </Dialog>
            </CardHeader>
            <CardContent>
              {data.team.length === 0 ? (
                <EmptyState
                  icon={Users}
                  title="No Team members"
                  description="Invite staff to help manage your dive operation."
                  actionLabel="Invite member"
                  onAction={() => setInviteOpen(true)}
                />
              ) : (
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Name</TableHead>
                      <TableHead>Email</TableHead>
                      <TableHead>Role</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead>Invited</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {data.team.map((member) => (
                      <TableRow key={member.id}>
                        <TableCell className="font-medium">
                          {member.full_name ?? "—"}
                        </TableCell>
                        <TableCell>{member.email}</TableCell>
                        <TableCell>
                          <Badge variant="outline" className="capitalize">
                            {member.role}
                          </Badge>
                        </TableCell>
                        <TableCell>
                          <Badge
                            variant={
                              isActiveMember(member) ? "success" : "warning"
                            }
                          >
                            {isActiveMember(member) ? "Active" : "Pending"}
                          </Badge>
                        </TableCell>
                        <TableCell className="text-muted-foreground">
                          {formatDate(member.invited_at)}
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="subscription" className="mt-6">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <CreditCard className="h-5 w-5" />
                Subscription
              </CardTitle>
              <CardDescription>
                Your current plan and billing status
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-6">
              <div className="flex items-end gap-4">
                <div>
                  <p className="label-chart text-muted-foreground">Current plan</p>
                  <p className="mt-1 font-display text-[28px] leading-none">
                    {tierLabels[data.subscription.tier] ?? data.subscription.tier}
                  </p>
                </div>
                <Badge
                  variant={
                    statusVariants[data.subscription.status] ?? "secondary"
                  }
                  className="capitalize"
                >
                  {data.subscription.status.replace("_", " ")}
                </Badge>
              </div>

              {data.subscription.current_period_end && (
                <p className="text-sm text-muted-foreground">
                  Current period ends{" "}
                  {formatDate(data.subscription.current_period_end)}
                </p>
              )}

              <Separator />

              <div className="grid gap-4 sm:grid-cols-2">
                <div className="border border-border bg-background p-4">
                  <p className="label-chart text-muted-foreground">Sites limit</p>
                  <p className="mt-1 font-display text-xl leading-none">
                    {data.subscription.sites_limit}
                  </p>
                </div>
                <div className="border border-border bg-background p-4">
                  <p className="label-chart text-muted-foreground">Team limit</p>
                  <p className="mt-1 font-display text-xl leading-none">
                    {data.subscription.team_limit}
                  </p>
                </div>
              </div>

            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="payments" className="mt-6">
          <OperatorPayments />
        </TabsContent>

        <TabsContent value="compliance" className="mt-6 space-y-6">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <FileSignature className="h-5 w-5" />
                Digital waiver
              </CardTitle>
              <CardDescription>
                Guests sign at{" "}
                <code>/waiver/{data.operator.slug}</code> on mobile
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="space-y-2">
                <Label htmlFor="waiver-title">Title</Label>
                <Input
                  id="waiver-title"
                  value={waiverTitle}
                  onChange={(e) => setWaiverTitle(e.target.value)}
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="waiver-body">Body</Label>
                <Textarea
                  id="waiver-body"
                  rows={8}
                  value={waiverBody}
                  onChange={(e) => setWaiverBody(e.target.value)}
                />
              </div>
              <Button
                variant="signal"
                onClick={() =>
                  upsertWaiver.mutate({ title: waiverTitle, body: waiverBody })
                }
                disabled={upsertWaiver.isPending || waiverBody.length < 20}
              >
                Publish waiver
              </Button>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <QrCode className="h-5 w-5" />
                Counter poster
              </CardTitle>
              <CardDescription>
                Print this and leave it at the desk: guests scan it and sign the
                waiver on their phone.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <QrPoster slug={data.operator.slug} name={data.operator.name} />
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <CreditCard className="h-5 w-5" />
                Payment links
              </CardTitle>
              <CardDescription>
                Paste a Stripe Payment Link URL and track deposits sent to divers
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-2">
                  <Label htmlFor="pay-amount">Amount (cents)</Label>
                  <Input
                    id="pay-amount"
                    value={payAmount}
                    onChange={(e) => setPayAmount(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="pay-description">Description</Label>
                  <Input
                    id="pay-description"
                    value={payDesc}
                    onChange={(e) => setPayDesc(e.target.value)}
                  />
                </div>
              </div>
              <div className="space-y-2">
                <Label htmlFor="pay-url">Stripe payment URL</Label>
                <Input
                  id="pay-url"
                  placeholder="https://buy.stripe.com/..."
                  value={payUrl}
                  onChange={(e) => setPayUrl(e.target.value)}
                />
              </div>
              <Button
                variant="signal"
                onClick={() =>
                  createPaymentLink.mutate({
                    amount_cents: Number.parseInt(payAmount, 10),
                    description: payDesc,
                    payment_url: payUrl,
                  })
                }
                disabled={createPaymentLink.isPending || payUrl.length < 10}
              >
                Save payment link
              </Button>
              {paymentLinks.data && paymentLinks.data.length > 0 && (
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Description</TableHead>
                      <TableHead>Amount</TableHead>
                      <TableHead>Link</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {paymentLinks.data.map((link) => (
                      <TableRow key={link.id}>
                        <TableCell>{link.description}</TableCell>
                        <TableCell>
                          {(link.amount_cents / 100).toFixed(2)} {link.currency}
                        </TableCell>
                        <TableCell>
                          <a
                            href={link.payment_url}
                            target="_blank"
                            rel="noreferrer"
                            className="text-primary underline underline-offset-4 hover:text-foreground"
                          >
                            Open
                          </a>
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              )}
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>
    </AnimatedPage>
  );
}

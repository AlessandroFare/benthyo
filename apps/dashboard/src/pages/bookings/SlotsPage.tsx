import { useMemo, useState } from 'react';
import { Calendar, Copy, UserCheck, Users } from 'lucide-react';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '../../components/ui/card';
import { Button } from '../../components/ui/button';
import { Input } from '../../components/ui/input';
import { Textarea } from '../../components/ui/textarea';
import { Badge } from '../../components/ui/badge';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from '../../components/ui/dialog';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '../../components/ui/select';
import { EmptyState } from '../../components/shared/EmptyState';
import { PageSkeleton } from '../../components/shared/LoadingSkeleton';
import { AnimatedPage, AnimatedItem } from '../../components/shared/AnimatedPage';
import { useToast } from '../../components/shared/Toast';
import { useSites } from '../../hooks/useSites';
import {
  type BookingSlot,
  useCreateSlot,
  useDuplicateSlot,
  useOperatorSlots,
  useSlotReadiness,
  useSlotWaitlist,
  useToggleSlot,
} from '../../hooks/useSlots';
import { formatDate, todayLocalISO } from '../../lib/utils';

const NONE = '__none__';

function time(value: string | null | undefined) {
  if (!value) return '';
  // `meeting_time`/`return_time` are plain time columns ("08:15:00"); a
  // timestamp like `depart_at` is sent by the form as a naive wall clock and
  // stored UTC, so read the clock from the string instead of converting it to
  // the viewer's zone (that turned 08:30 into 09:30).
  const iso = value.match(/T(\d{2}):(\d{2})/);
  if (iso) return `${iso[1]}:${iso[2]}`;
  return value.slice(0, 5);
}

export function SlotsPage() {
  const { toast } = useToast();
  const { data: slots, isLoading, isError, refetch } = useOperatorSlots();
  const { data: sites } = useSites();
  const createSlot = useCreateSlot();
  const toggleSlot = useToggleSlot();
  const duplicateSlot = useDuplicateSlot();

  const [showForm, setShowForm] = useState(false);
  const [siteId, setSiteId] = useState(NONE);
  const [siteLabel, setSiteLabel] = useState('');
  const [date, setDate] = useState(() => todayLocalISO());
  const [departTime, setDepartTime] = useState('08:30');
  const [meetingPoint, setMeetingPoint] = useState('');
  const [meetingTime, setMeetingTime] = useState('08:00');
  const [returnTime, setReturnTime] = useState('13:30');
  const [price, setPrice] = useState('50');
  const [capacity, setCapacity] = useState('8');
  const [checklist, setChecklist] = useState('Certification card\nLogbook\nTowel and change of clothes');
  const [description, setDescription] = useState('');

  const [waitlistSlot, setWaitlistSlot] = useState<BookingSlot | null>(null);
  const [readinessSlot, setReadinessSlot] = useState<BookingSlot | null>(null);

  const waitlist = useSlotWaitlist(waitlistSlot?.id ?? null);
  const readiness = useSlotReadiness(readinessSlot?.id ?? null);

  const checklistItems = useMemo(
    () => checklist.split('\n').map((s) => s.trim()).filter(Boolean),
    [checklist],
  );

  if (isLoading) return <PageSkeleton />;
  if (isError) {
    return (
      <EmptyState
        icon={Calendar}
        title="Couldn't load booking slots"
        description="There was a problem fetching your published slots."
        actionLabel="Retry"
        onAction={() => refetch()}
      />
    );
  }

  const publish = () => {
    createSlot.mutate(
      {
        dive_site_id: siteId === NONE ? null : siteId,
        site_label: siteId === NONE ? siteLabel || null : null,
        trip_date: date,
        depart_at: departTime ? `${date}T${departTime}:00` : null,
        price_cents: Math.round(Number.parseFloat(price || '0') * 100),
        max_capacity: Number.parseInt(capacity || '8', 10),
        meeting_point: meetingPoint || null,
        meeting_time: meetingTime || null,
        return_time: returnTime || null,
        checklist: checklistItems,
        description: description || null,
      },
      {
        onSuccess: () => {
          setShowForm(false);
          toast({
            title: 'Departure published',
            description: 'Divers can book it now, and your followers get a notice.',
          });
        },
        onError: (error: Error) =>
          toast({ title: 'Could not publish', description: error.message, variant: 'error' }),
      },
    );
  };

  return (
    <AnimatedPage>
      <AnimatedItem className="flex items-center justify-between gap-3">
        <div>
          <p className="label-chart text-muted-foreground">Published departures</p>
          <p className="mt-1 text-[13px] text-muted-foreground">
            The roster, the meeting point and the waitlist live here.
          </p>
        </div>
        <Button variant={showForm ? 'outline' : 'signal'} onClick={() => setShowForm(!showForm)}>
          {showForm ? 'Cancel' : 'New departure'}
        </Button>
      </AnimatedItem>

      {showForm && (
        <AnimatedItem>
          <Card>
            <CardHeader>
              <CardTitle>Publish a departure</CardTitle>
              <CardDescription>
                Everything here reaches the diver: their booking, the email, the meeting point and
                the checklist.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-3">
                <div className="space-y-2 sm:col-span-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-site">
                    Dive site
                  </label>
                  <Select value={siteId} onValueChange={setSiteId}>
                    <SelectTrigger id="slot-site">
                      <SelectValue placeholder="Choose a site" />
                    </SelectTrigger>
                    <SelectContent>
                      <SelectItem value={NONE}>Not in the catalog</SelectItem>
                      {(sites ?? []).map((site) => (
                        <SelectItem key={site.dive_site_id} value={site.dive_site_id}>
                          {site.name}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                {siteId === NONE && (
                  <div className="space-y-2">
                    <label className="label-chart text-muted-foreground" htmlFor="slot-label">
                      Site name
                    </label>
                    <Input
                      id="slot-label"
                      value={siteLabel}
                      onChange={(e) => setSiteLabel(e.target.value)}
                      placeholder="Secca del Bue"
                    />
                  </div>
                )}
              </div>

              <div className="grid gap-4 sm:grid-cols-4">
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-date">
                    Date
                  </label>
                  <Input id="slot-date" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
                </div>
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-depart">
                    Departs
                  </label>
                  <Input
                    id="slot-depart"
                    type="time"
                    value={departTime}
                    onChange={(e) => setDepartTime(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-meet">
                    Meet at
                  </label>
                  <Input
                    id="slot-meet"
                    type="time"
                    value={meetingTime}
                    onChange={(e) => setMeetingTime(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-return">
                    Back by
                  </label>
                  <Input
                    id="slot-return"
                    type="time"
                    value={returnTime}
                    onChange={(e) => setReturnTime(e.target.value)}
                  />
                </div>
              </div>

              <div className="space-y-2">
                <label className="label-chart text-muted-foreground" htmlFor="slot-point">
                  Meeting point
                </label>
                <Input
                  id="slot-point"
                  value={meetingPoint}
                  onChange={(e) => setMeetingPoint(e.target.value)}
                  placeholder="Centre jetty, Via del Porto 4"
                />
              </div>

              <div className="grid gap-4 sm:grid-cols-3">
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-price">
                    Price (EUR)
                  </label>
                  <Input
                    id="slot-price"
                    type="number"
                    min="0"
                    step="5"
                    value={price}
                    onChange={(e) => setPrice(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-capacity">
                    Max divers
                  </label>
                  <Input
                    id="slot-capacity"
                    type="number"
                    min="1"
                    max="100"
                    value={capacity}
                    onChange={(e) => setCapacity(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-note">
                    Note for divers
                  </label>
                  <Input
                    id="slot-note"
                    value={description}
                    onChange={(e) => setDescription(e.target.value)}
                    placeholder="Two tanks, 30 m max"
                  />
                </div>
              </div>

              <div className="space-y-2">
                <label className="label-chart text-muted-foreground" htmlFor="slot-checklist">
                  Bring (one per line)
                </label>
                <Textarea
                  id="slot-checklist"
                  rows={3}
                  value={checklist}
                  onChange={(e) => setChecklist(e.target.value)}
                />
              </div>

              <Button onClick={publish} disabled={createSlot.isPending}>
                {createSlot.isPending ? 'Publishing…' : 'Publish departure'}
              </Button>
            </CardContent>
          </Card>
        </AnimatedItem>
      )}

      <AnimatedItem>
        {!slots?.length ? (
          <EmptyState
            icon={Calendar}
            title="No departures yet"
            description="Publish the next boat and it appears in the app."
          />
        ) : (
          <div className="grid gap-3">
            {slots.map((slot) => (
              <Card key={slot.id} className="transition-colors hover:bg-water/30">
                <CardContent className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between">
                  <div className="min-w-0">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-medium">
                        {slot.dive_site?.name ?? slot.site_label ?? 'General slot'}
                      </span>
                      {!slot.is_active && <Badge variant="outline">Paused</Badge>}
                      {slot.booked_count >= slot.max_capacity && slot.is_active && (
                        <Badge variant="warning">Full</Badge>
                      )}
                    </div>
                    <div className="text-[13px] text-muted-foreground">
                      {formatDate(slot.trip_date)}
                      {slot.depart_at ? ` · departs ${time(slot.depart_at)}` : ''}
                      {slot.boat ? ` · ${slot.boat.name}` : ''}
                    </div>
                    {(slot.meeting_point || slot.meeting_time) && (
                      <div className="text-[12px] text-muted-foreground">
                        Meet {time(slot.meeting_time) || '—'}
                        {slot.meeting_point ? ` · ${slot.meeting_point}` : ''}
                        {slot.return_time ? ` · back by ${time(slot.return_time)}` : ''}
                      </div>
                    )}
                    <div className="mt-1 text-[11px] tabular text-muted-foreground">
                      {slot.booked_count}/{slot.max_capacity} booked ·{' '}
                      {slot.waitlist_count > 0 ? `${slot.waitlist_count} waiting · ` : ''}
                      {slot.price_cents > 0
                        ? `\u20AC${(slot.price_cents / 100).toFixed(2)}`
                        : 'Free'}
                    </div>
                  </div>
                  <div className="flex flex-wrap gap-2">
                    <Button variant="outline" size="sm" onClick={() => setWaitlistSlot(slot)}>
                      <Users className="mr-1 h-3.5 w-3.5" />
                      Waitlist{slot.waitlist_count > 0 ? ` (${slot.waitlist_count})` : ''}
                    </Button>
                    <Button variant="outline" size="sm" onClick={() => setReadinessSlot(slot)}>
                      <UserCheck className="mr-1 h-3.5 w-3.5" />
                      Check divers
                    </Button>
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() =>
                        duplicateSlot.mutate(
                          { id: slot.id },
                          {
                            onSuccess: (created) =>
                              toast({
                                title: 'Departure copied',
                                description: `New date: ${formatDate(created.trip_date)}.`,
                              }),
                            onError: (error: Error) =>
                              toast({ title: 'Could not copy', description: error.message, variant: 'error' }),
                          },
                        )
                      }
                      disabled={duplicateSlot.isPending}
                    >
                      <Copy className="mr-1 h-3.5 w-3.5" />
                      Copy
                    </Button>
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() =>
                        toggleSlot.mutate({ id: slot.id, is_active: !slot.is_active })
                      }
                    >
                      {slot.is_active ? 'Pause' : 'Activate'}
                    </Button>
                  </div>
                </CardContent>
              </Card>
            ))}
          </div>
        )}
      </AnimatedItem>

      <Dialog open={Boolean(waitlistSlot)} onOpenChange={(open) => !open && setWaitlistSlot(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Waitlist</DialogTitle>
            <DialogDescription>
              First in line gets the seat automatically when someone cancels.
            </DialogDescription>
          </DialogHeader>
          {waitlist.isLoading ? (
            <p className="text-[13px] text-muted-foreground">Loading…</p>
          ) : !waitlist.data?.length ? (
            <p className="text-[13px] text-muted-foreground">
              Nobody is waiting on this departure.
            </p>
          ) : (
            <ol className="space-y-2">
              {waitlist.data.map((entry, index) => (
                <li
                  key={entry.id}
                  className="flex items-center justify-between border-b border-border pb-2 text-[13px] last:border-0"
                >
                  <span>
                    <span className="tabular text-muted-foreground">{index + 1}.</span>{' '}
                    {entry.user?.full_name ?? entry.user?.username ?? 'Diver'}
                  </span>
                  <span className="text-[11px] uppercase tracking-[0.08em] text-muted-foreground">
                    {entry.user?.certification_level ?? '—'} · {entry.user?.total_dives ?? 0} dives
                  </span>
                </li>
              ))}
            </ol>
          )}
        </DialogContent>
      </Dialog>

      <Dialog
        open={Boolean(readinessSlot)}
        onOpenChange={(open) => !open && setReadinessSlot(null)}
      >
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Before the boat leaves</DialogTitle>
            <DialogDescription>
              Certification against the site, and how long since the last logged dive.
            </DialogDescription>
          </DialogHeader>
          {readiness.isLoading ? (
            <p className="text-[13px] text-muted-foreground">Loading…</p>
          ) : !readiness.data?.length ? (
            <p className="text-[13px] text-muted-foreground">No divers booked yet.</p>
          ) : (
            <ul className="space-y-2">
              {readiness.data.map((diver) => (
                <li key={diver.user_id} className="border-b border-border pb-2 last:border-0">
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[13px] font-medium">
                      {diver.full_name ?? diver.username}
                    </span>
                    <div className="flex gap-1">
                      <Badge variant={diver.cert_ok ? 'success' : 'warning'}>
                        {diver.cert_ok ? 'Certified' : `Needs ${diver.required_level}`}
                      </Badge>
                      {diver.rusty && <Badge variant="warning">Rusty</Badge>}
                    </div>
                  </div>
                  <div className="text-[11px] text-muted-foreground">
                    {diver.certification_level} · {diver.total_dives} dives ·{' '}
                    {diver.days_since_last_dive == null
                      ? 'no logged dives'
                      : `last dive ${diver.days_since_last_dive} days ago`}
                  </div>
                </li>
              ))}
            </ul>
          )}
        </DialogContent>
      </Dialog>
    </AnimatedPage>
  );
}
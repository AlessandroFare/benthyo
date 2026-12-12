import { useEffect, useMemo, useState } from 'react';
import QRCode from 'qrcode';
import { Calendar, CloudRain, Copy, QrCode, Send, Trash2, UserCheck, Users } from 'lucide-react';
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
import { ReadinessBanner, ReadinessLevelBadge } from '../../components/shared/ReadinessBanner';
import { PageSkeleton } from '../../components/shared/LoadingSkeleton';
import { AnimatedPage, AnimatedItem } from '../../components/shared/AnimatedPage';
import { useToast } from '../../components/shared/Toast';
import { useSites } from '../../hooks/useSites';
import {
  type BookingSlot,
  useCreateSlot,
  useDeleteAlbumPhoto,
  useDuplicateSlot,
  useOperatorSlots,
  useSlotReadiness,
  useSlotWaitlist,
  useToggleSlot,
  useTripAlbum,
  useRemindSlot,
  useWarnSlotWeather,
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
  const [albumSlot, setAlbumSlot] = useState<BookingSlot | null>(null);

  const waitlist = useSlotWaitlist(waitlistSlot?.id ?? null);
  const readiness = useSlotReadiness(readinessSlot?.id ?? null);
  const remindSlot = useRemindSlot();
  const warnWeather = useWarnSlotWeather();
  const album = useTripAlbum(albumSlot?.id ?? null);
  const deleteAlbumPhoto = useDeleteAlbumPhoto();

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
    const priceEuros = Number.parseFloat(price || '0');
    const capacityValue = Number.parseInt(capacity || '8', 10);
    if (!Number.isFinite(priceEuros) || priceEuros < 0) {
      toast({ title: 'Price must be a number (0 or more)', variant: 'error' });
      return;
    }
    if (!Number.isFinite(capacityValue) || capacityValue < 1) {
      toast({ title: 'Capacity must be at least 1', variant: 'error' });
      return;
    }
    createSlot.mutate(
      {
        dive_site_id: siteId === NONE ? null : siteId,
        site_label: siteId === NONE ? siteLabel || null : null,
        trip_date: date,
        depart_at: departTime ? `${date}T${departTime}:00` : null,
        price_cents: Math.round(priceEuros * 100),
        max_capacity: capacityValue,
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
        <Button variant={showForm ? 'outline' : 'signal'} className="min-h-[40px]" onClick={() => setShowForm(!showForm)}>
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
                    <SelectTrigger id="slot-site" className="min-h-[40px]">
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
                    <Input className="min-h-[40px]"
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
                  <Input className="min-h-[40px]" id="slot-date" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
                </div>
                <div className="space-y-2">
                  <label className="label-chart text-muted-foreground" htmlFor="slot-depart">
                    Departs
                  </label>
                  <Input className="min-h-[40px]"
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
                  <Input className="min-h-[40px]"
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
                  <Input className="min-h-[40px]"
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
                <Input className="min-h-[40px]"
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
                  <Input className="min-h-[40px]"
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
                  <Input className="min-h-[40px]"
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
                  <Input className="min-h-[40px]"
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

              <Button className="min-h-[40px]" onClick={publish} disabled={createSlot.isPending}>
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
            actionLabel="New departure"
            onAction={() => setShowForm(true)}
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
                    <div className="mt-1 font-mono text-[11px] tabular-nums text-muted-foreground">
                      {slot.booked_count}/{slot.max_capacity} booked ·{' '}
                      {slot.waitlist_count > 0 ? `${slot.waitlist_count} waiting · ` : ''}
                      {slot.price_cents > 0
                        ? `\u20AC${(slot.price_cents / 100).toFixed(2)}`
                        : 'Free'}
                    </div>
                  </div>
                  <div className="flex flex-wrap gap-2">
                    <Button variant="outline" size="sm" className="min-h-[40px]" onClick={() => setAlbumSlot(slot)}>
                      <QrCode className="mr-1 h-3.5 w-3.5" />
                      Album
                    </Button>
                    <Button variant="outline" size="sm" className="min-h-[40px]" onClick={() => setWaitlistSlot(slot)}>
                      <Users className="mr-1 h-3.5 w-3.5" />
                      Waitlist{slot.waitlist_count > 0 ? ` (${slot.waitlist_count})` : ''}
                    </Button>
                    <Button variant="outline" size="sm" className="min-h-[40px]" onClick={() => setReadinessSlot(slot)}>
                      <UserCheck className="mr-1 h-3.5 w-3.5" />
                      Check divers
                    </Button>
                    <Button
                      variant="outline"
                      size="sm" className="min-h-[40px]"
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
                      size="sm" className="min-h-[40px]"
                      disabled={toggleSlot.isPending}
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
              Certification against the site, documents on file, and how long since the last
              logged dive.
            </DialogDescription>
          </DialogHeader>
          {readiness.isLoading ? (
            <p className="text-[13px] text-muted-foreground">Loading…</p>
          ) : !readiness.data?.length ? (
            <p className="text-[13px] text-muted-foreground">No divers booked yet.</p>
          ) : (
            <>
              <ReadinessBanner readiness={readiness.data} />
              <ul className="space-y-2">
              {readiness.data.map((diver) => (
                <li key={diver.user_id} className="border-b border-border pb-2 last:border-0">
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[13px] font-medium">
                      {diver.full_name ?? diver.username}
                    </span>
                    <div className="flex flex-wrap justify-end gap-1">
                      <ReadinessLevelBadge diver={diver} />
                      {diver.participant_kind !== 'diver' && (
                        <Badge variant="outline">
                          {diver.participant_kind === 'discover' ? 'Baptism' : 'Companion'}
                        </Badge>
                      )}
                      <Badge variant={diver.cert_ok ? 'success' : 'warning'}>
                        {diver.cert_ok ? 'Certified' : `Needs ${diver.required_level}`}
                      </Badge>
                      {diver.rusty && <Badge variant="warning">Rusty</Badge>}
                      {diver.nitrox_required && (
                        <Badge variant={diver.nitrox_ok ? 'success' : 'warning'}>
                          {diver.nitrox_ok ? 'Nitrox' : 'No nitrox cert'}
                        </Badge>
                      )}
                      {!diver.insurance_ok && <Badge variant="warning">No insurance</Badge>}
                      {!diver.medical_ok && <Badge variant="warning">No medical</Badge>}
                    </div>
                  </div>
                  <div className="text-[11px] text-muted-foreground">
                    {diver.certification_level} · {diver.total_dives} dives ·{' '}
                    {diver.days_since_last_dive == null
                      ? 'no logged dives'
                      : `last dive ${diver.days_since_last_dive} days ago`}
                  </div>
                  {diver.diver_phone ? (
                    <a
                      className="inline-flex min-h-[40px] items-center rounded-sm text-[11px] text-primary underline underline-offset-2 hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2"
                      href={`https://wa.me/${diver.diver_phone.replace(/[^\d]/g, '')}`}
                      target="_blank"
                      rel="noreferrer"
                    >
                      WhatsApp {diver.diver_phone}
                    </a>
                  ) : null}
                </li>
              ))}
              </ul>
            </>
          )}
          <div className="flex flex-wrap gap-2 border-t border-border pt-3">
            <Button
              variant="outline"
              size="sm" className="min-h-[40px]"
              disabled={remindSlot.isPending || !readinessSlot}
              onClick={() =>
                readinessSlot &&
                remindSlot.mutate(readinessSlot.id, {
                  onSuccess: (r) =>
                    toast({
                      title: 'Reminder sent',
                      description: `${r.sent} divers were notified in the app.`,
                    }),
                  onError: (error: Error) =>
                    toast({ title: 'Could not remind', description: error.message, variant: 'error' }),
                })
              }
            >
              <Send className="mr-1 h-3.5 w-3.5" />
              Remind everyone
            </Button>
            <Button
              variant="outline"
              size="sm" className="min-h-[40px]"
              disabled={warnWeather.isPending || !readinessSlot}
              onClick={() =>
                readinessSlot &&
                warnWeather.mutate(
                  { slotId: readinessSlot.id },
                  {
                    onSuccess: (r) =>
                      toast({
                        title: 'Warning sent',
                        description: `${r.sent} divers were notified.`,
                      }),
                    onError: (error: Error) =>
                      toast({ title: 'Could not send', description: error.message, variant: 'error' }),
                  },
                )
              }
            >
              <CloudRain className="mr-1 h-3.5 w-3.5" />
              Weather warning
            </Button>
          </div>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(albumSlot)} onOpenChange={(open) => !open && setAlbumSlot(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Trip album</DialogTitle>
            <DialogDescription>
              Leave this on screen at the centre, or print it: everyone on the boat scans it
              and their photos land in one album.
            </DialogDescription>
          </DialogHeader>
          {albumSlot && (
            <div className="space-y-4">
              <AlbumShare
                slotId={albumSlot.id}
                siteName={albumSlot.dive_site?.name ?? albumSlot.site_label ?? 'Departure'}
              />
              {album.isLoading ? (
                <p className="text-[13px] text-muted-foreground">Loading photos…</p>
              ) : !album.data?.photos?.length ? (
                <p className="text-[13px] text-muted-foreground">
                  No photos yet. They appear here as divers add them.
                </p>
              ) : (
                <div className="grid grid-cols-3 gap-2">
                  {album.data.photos.map((photo) => (
                    <div
                      key={photo.id}
                      className="group relative aspect-square overflow-hidden rounded border border-border"
                    >
                      <a
                        href={photo.url}
                        target="_blank"
                        rel="noreferrer"
                        className="block h-full rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset"
                      >
                        <img
                          src={photo.url}
                          alt={photo.caption ?? 'Trip photo'}
                          className="h-full w-full object-cover"
                        />
                      </a>
                      <button
                        type="button"
                        aria-label="Remove photo"
                        disabled={deleteAlbumPhoto.isPending}
                        className="absolute right-1 top-1 flex min-h-[40px] min-w-[40px] items-center justify-center rounded bg-black/60 p-1 text-white opacity-0 transition group-hover:opacity-100 group-focus-within:opacity-100 focus-visible:opacity-100 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2"
                        onClick={() => deleteAlbumPhoto.mutate({ id: photo.id })}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
        </DialogContent>
      </Dialog>
    </AnimatedPage>
  );
}

/**
 * Where the codes point when the host is not configured: the installable app,
 * not the dashboard. `/album/:slotId` is a Flutter route behind the app's hash.
 */
const PUBLIC_WEB_URL =
  (import.meta.env.VITE_PUBLIC_WEB_URL as string | undefined) ??
  'https://benthyo-app.pages.dev';

function AlbumShare({ slotId, siteName }: { slotId: string; siteName: string }) {
  const url = `${PUBLIC_WEB_URL}/#/album/${slotId}`;
  const [qr, setQr] = useState<string | null>(null);

  useEffect(() => {
    let alive = true;
    QRCode.toDataURL(url, {
      margin: 1,
      width: 480,
      color: { dark: '#00161D', light: '#F1FBFF' },
    })
      .then((data) => alive && setQr(data))
      .catch(() => alive && setQr(null));
    return () => {
      alive = false;
    };
  }, [url]);

  return (
    <div className="mx-auto w-full max-w-xs border border-border bg-[#00161D] p-5 text-center text-[#EAF6F7]">
      <p className="font-display text-[10px] tracking-[0.3em] text-[#67E0D2]">TRIP ALBUM</p>
      <p className="mt-1 text-sm text-[#A9C7CA]">{siteName}</p>
      <div className="mx-auto mt-3 w-44 bg-[#F1FBFF] p-2">
        {qr ? (
          <img src={qr} alt={`Trip album QR code: ${url}`} className="w-full" />
        ) : (
          <div className="aspect-square w-full animate-pulse bg-[#E6F8FF]" />
        )}
      </div>
      <p className="mt-3 text-[11px] leading-snug text-[#A9C7CA]">
        Scan to open the album and add your photos.
      </p>
      <p className="mt-1 break-all text-[10px] text-[#FF7A55]">{url}</p>
    </div>
  );
}
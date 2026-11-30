import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '@/lib/api-client';
import { supabase } from '@/lib/auth';

export interface BookingSlot {
  id: string;
  trip_date: string;
  depart_at: string | null;
  dive_site: { id: string; name: string; slug: string } | null;
  site_label: string | null;
  boat: { id: string; name: string } | null;
  price_cents: number;
  currency: string;
  max_capacity: number;
  booked_count: number;
  waitlist_count: number;
  is_active: boolean;
  description: string | null;
  meeting_point: string | null;
  meeting_time: string | null;
  return_time: string | null;
  checklist: string[] | null;
}

export interface SlotWaitlistEntry {
  id: string;
  created_at: string;
  user: {
    id: string;
    username: string;
    full_name: string | null;
    certification_level: string;
    total_dives: number;
  } | null;
}

export interface SlotReadiness {
  user_id: string;
  username: string;
  full_name: string | null;
  certification_level: string;
  total_dives: number;
  last_dive_date: string | null;
  days_since_last_dive: number | null;
  required_level: string;
  cert_ok: boolean;
  rusty: boolean;
  participant_kind: string;
  nitrox_required: boolean;
  nitrox_ok: boolean;
  insurance_expires_on: string | null;
  insurance_ok: boolean;
  medical_expires_on: string | null;
  medical_ok: boolean;
  diver_phone: string | null;
}

/** Send the departure reminder to every diver booked on this slot. */
export function useRemindSlot() {
  return useMutation({
    mutationFn: (slotId: string) =>
      api.post<{ sent: number }>(`/operators/me/slots/${slotId}/remind`),
  });
}

/** Warn everyone booked about the sea conditions. */
export function useWarnSlotWeather() {
  return useMutation({
    mutationFn: ({ slotId, message }: { slotId: string; message?: string }) =>
      api.post<{ sent: number }>(
        `/operators/me/slots/${slotId}/weather-warning`,
        { message: message ?? null },
      ),
  });
}

export interface CreateSlotInput {
  dive_site_id?: string | null;
  site_label?: string | null;
  trip_date: string;
  depart_at?: string | null;
  price_cents: number;
  max_capacity: number;
  meeting_point?: string | null;
  meeting_time?: string | null;
  return_time?: string | null;
  checklist?: string[];
  description?: string | null;
}

export function useOperatorSlots() {
  return useQuery({
    queryKey: ['operator-slots'],
    queryFn: () => api.get<BookingSlot[]>('/operators/me/slots'),
  });
}

export function useCreateSlot() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (input: CreateSlotInput) =>
      api.post<BookingSlot>('/operators/me/slots', input),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['operator-slots'] });
    },
  });
}

export function useToggleSlot() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ id, is_active }: { id: string; is_active: boolean }) =>
      api.patch<BookingSlot>(`/operators/me/slots/${id}`, { is_active }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['operator-slots'] });
    },
  });
}

export function useDuplicateSlot() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ id, trip_date }: { id: string; trip_date?: string }) =>
      api.post<{ slot_id: string; trip_date: string }>(
        `/operators/me/slots/${id}/duplicate`,
        trip_date ? { trip_date } : {},
      ),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['operator-slots'] });
    },
  });
}

export function useSlotWaitlist(slotId: string | null) {
  return useQuery({
    queryKey: ['slot-waitlist', slotId],
    queryFn: () =>
      api.get<SlotWaitlistEntry[]>(`/operators/me/slots/${slotId}/waitlist`),
    enabled: Boolean(slotId),
  });
}

export function useSlotReadiness(slotId: string | null) {
  return useQuery({
    queryKey: ['slot-readiness', slotId],
    queryFn: () =>
      api.get<SlotReadiness[]>(`/operators/me/slots/${slotId}/readiness`),
    enabled: Boolean(slotId),
  });
}

export interface TripAlbumPhoto {
  id: string;
  url: string;
  caption: string | null;
  uploader: string | null;
  created_at: string;
}

export interface TripAlbum {
  slot_id: string;
  site_name: string;
  trip_date: string | null;
  operator_name: string | null;
  operator_slug: string | null;
  photos: TripAlbumPhoto[];
}

/** The departure album the guide shares as a QR: same RPC the app reads. */
export function useTripAlbum(slotId: string | null) {
  return useQuery({
    queryKey: ['trip-album', slotId],
    enabled: Boolean(slotId),
    queryFn: async () => {
      const { data, error } = await supabase.rpc('trip_album', {
        p_slot_id: slotId,
      });
      if (error) throw error;
      return (data ?? null) as TripAlbum | null;
    },
  });
}

export function useDeleteAlbumPhoto() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ id }: { id: string }) => {
      const { error } = await supabase
        .from('trip_album_photos')
        .delete()
        .eq('id', id);
      if (error) throw error;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['trip-album'] });
    },
  });
}
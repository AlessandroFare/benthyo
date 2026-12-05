/**
 * Marketing/demo seed: three demo accounts with international (Indonesian)
 * content and real photos, for screenshots and launch material.
 *
 * Idempotent: accounts are looked up by username (password reset to the
 * demo password), content rows use fixed UUIDs with ON CONFLICT DO NOTHING.
 * Run: node scripts/marketing-seed.mjs
 */
import { readFileSync } from 'fs';
import { connect } from './pg-connect.mjs';

const env = {};
for (const line of readFileSync(new URL('../.env', import.meta.url), 'utf8').split(/\r?\n/)) {
  const m = line.match(/^\s*([A-Za-z0-9_]+)\s*=\s*(.*)$/);
  if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
}
const SUPABASE_URL = env.SUPABASE_URL;
const SERVICE_KEY = env.SUPABASE_SERVICE_ROLE_KEY;
if (!SUPABASE_URL || !SERVICE_KEY) {
  console.error('marketing-seed: SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY missing in .env');
  process.exit(1);
}

const DEMO_PASSWORD = 'BenthyoDemo2026!';
const SPECIES_IMG =
  'https://qegekqgpfrqxcayivsgu.supabase.co/storage/v1/object/public/species-media/';
const img = (name) => `${SPECIES_IMG}${name}`;

// Fixed content UUIDs (idempotency).
const DIVE = (n) => `11111111-1111-4111-8111-${String(n).padStart(12, '0')}`;
const SIGHTING = (n) => `22222222-2222-4222-8222-${String(n).padStart(12, '0')}`;
const POST = (n) => `33333333-3333-4333-8333-${String(n).padStart(12, '0')}`;

// Indonesian dive sites (real catalogue rows).
const SITE = {
  liberty: '97238bfc-4c23-4467-9655-c6ee017648a1',
  tulambenWall: 'ae85d10c-91c5-43ab-8eb8-8cacf3da9097',
  amedGhostBay: '1ccc6bc3-3980-4015-b793-a3dfd77f6721',
  mantaPoint: 'be3d8310-5c64-46e6-860f-5a2a9103a39d',
  nusaPenida: 'f65621ac-a8a0-4912-b2cb-029fa6b01353',
  giliTepekong: '83d16db0-eb17-4738-bfd6-032f84977ae8',
  lembehHouse: '58e00214-9481-4758-878a-3672e15a6a8c',
  littleLembeh: 'a5baa126-140b-4328-ab49-be0024eec0e4',
  bunaken: 'b3bbb385-7629-48fd-a634-29a522207d6b',
  komodo: '54cfc54e-3a5f-4801-b635-5547166c6a14',
  maratua: '2b2a99aa-9baa-49ac-9831-c2b5fe6283b8',
};

// Species (real catalogue rows with photos).
const SP = {
  manta: 'eb9d98ea-2a06-4754-90f8-f9ae476ceb6a',
  mola: 'c114818f-2ac6-4d47-9a04-55476e0c4a08',
  pygmy: '70d0c909-7136-4395-8b34-6dfd9eb0afd9',
  mandarin: 'd247722e-2748-4371-b76c-e5bb8d765787',
  rhinopias: '27f83be5-cf95-4a1c-a522-b2c753f0e133',
  whaleShark: '7be0dfcf-592d-4ed1-9dd0-924cb6ccfea6',
  napoleon: 'c645e0fd-320e-4437-8be2-61badfb08724',
  fantail: '2b89d276-edda-4ca1-8174-936145d5e813',
  clown: 'b9f62a53-c237-4e3c-93e8-316beb24d11d',
  flamboyant: '4edae1d7-c2fa-405d-80ba-495f2dca6165',
  giantGrouper: 'cedd7782-7094-4240-903a-16db5a3870d6',
  areolateGrouper: '868dfe1b-e26b-48ed-a2dd-f5689c046bde',
};
const IMG = {
  manta: img('eb9d98ea-2a06-4754-90f8-f9ae476ceb6a-c82070.jpg'),
  mola: img('c114818f-2ac6-4d47-9a04-55476e0c4a08-e29f1d.jpg'),
  pygmy: img('70d0c909-7136-4395-8b34-6dfd9eb0afd9-a05958.jpg'),
  mandarin: img('d247722e-2748-4371-b76c-e5bb8d765787-dc866c.jpg'),
  rhinopias: img('27f83be5-cf95-4a1c-a522-b2c753f0e133-edc1fa.jpg'),
  whaleShark: img('7be0dfcf-592d-4ed1-9dd0-924cb6ccfea6-3c560c.jpg'),
  napoleon: img('c645e0fd-320e-4437-8be2-61badfb08724-5f11d3.jpg'),
  fantail: img('2b89d276-edda-4ca1-8174-936145d5e813-edcefc.jpg'),
  clown: img('b9f62a53-c237-4e3c-93e8-316beb24d11d-1f778c.jpg'),
  flamboyant: img('4edae1d7-c2fa-405d-80ba-495f2dca6165-522317.jpg'),
  giantGrouper: img('cedd7782-7094-4240-903a-16db5a3870d6-b16106.jpg'),
  areolateGrouper: img('868dfe1b-e26b-48ed-a2dd-f5689c046bde-13fd78.jpg'),
};

async function adminUser(email) {
  const base = SUPABASE_URL.replace(/\/+$/, '');
  const headers = {
    apikey: SERVICE_KEY,
    Authorization: `Bearer ${SERVICE_KEY}`,
    'Content-Type': 'application/json',
  };
  const res = await fetch(`${base}/auth/v1/admin/users`, {
    method: 'POST',
    headers,
    body: JSON.stringify({ email, password: DEMO_PASSWORD, email_confirm: true }),
  });
  const body = await res.json().catch(() => ({}));
  if (body?.id) return body.id;
  // Already registered (or any other refusal): look the user up by email.
  const list = await fetch(`${base}/auth/v1/admin/users?per_page=200`, { headers });
  const found = ((await list.json().catch(() => ({}))).users ?? []).find(
    (u) => u.email === email,
  );
  if (found) return found.id;
  throw new Error(
    `admin create ${email} failed: ${res.status} ${JSON.stringify(body).slice(0, 300)}`,
  );
}

async function resetPassword(id) {
  await fetch(`${SUPABASE_URL}/auth/v1/admin/users/${id}`, {
    method: 'PUT',
    headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ password: DEMO_PASSWORD, email_confirm: true }),
  });
}

const db = await connect();
try {
  const q = (sql, params = []) => db.query(sql, params);

  // ---- Accounts -------------------------------------------------------------
  const accounts = [
    {
      email: 'showcase@benthyo.com', username: 'maya.chen', fullName: 'Maya Chen',
      bio: 'Reef photographer based in Singapore. Lembeh muck, Raja Ampat walls, and anything with fins.',
      avatar: IMG.manta, certLevel: 'AOW', priorDives: 42, priorMinutes: 2380,
    },
    {
      email: 'buddy@benthyo.com', username: 'tom.reyes', fullName: 'Tom Reyes',
      bio: 'Sidemount diver, Komodo current junkie. Always up for one more night dive.',
      avatar: IMG.mandarin, certLevel: 'OW', priorDives: 30, priorMinutes: 1650,
    },
    {
      email: 'centre@benthyo.com', username: 'lembeh.divers', fullName: 'Lembeh Divers',
      bio: 'Dive resort on the Lembeh Strait. Muck specialists since 2012.',
      avatar: IMG.rhinopias, certLevel: 'AOW', priorDives: 0, priorMinutes: 0,
    },
  ];
  const ids = {};
  for (const a of accounts) {
    const existing = await q('select id from public.users where username = $1', [a.username]);
    let id = existing.rows[0]?.id;
    if (!id) id = await adminUser(a.email, a.username);
    await resetPassword(id);
    // The signup trigger may have created the row with a user_* handle.
    const upd = await q(
      `update public.users set username=$2, full_name=$3, bio=$4, avatar_url=$5,
         certification_level=$6, certification_agency='PADI', nitrox_certified=true,
         public_logbook=true, prior_dive_count=$7, prior_bottom_time_minutes=$8
       where id=$1 returning id`,
      [id, a.username, a.fullName, a.bio, a.avatar, a.certLevel, a.priorDives, a.priorMinutes],
    );
    if (upd.rowCount === 0) {
      await q(
        `insert into public.users (id, username, full_name, bio, avatar_url,
           certification_level, certification_agency, nitrox_certified, public_logbook,
           prior_dive_count, prior_bottom_time_minutes, total_dives)
         values ($1,$2,$3,$4,$5,$6,'PADI',true,true,$7,$8,0)`,
        [id, a.username, a.fullName, a.bio, a.avatar, a.certLevel, a.priorDives, a.priorMinutes],
      );
    }
    ids[a.username] = id;
    console.log(`user ${a.username} -> ${id}`);
  }
  const MAYA = ids['maya.chen'];
  const TOM = ids['tom.reyes'];
  const CENTRE = ids['lembeh.divers'];

  // ---- Dive logs ------------------------------------------------------------
  // [n, user, site, date, entry, depth, avg, dur, gas, buddy, rating, notes, photos[], current]
  const dives = [
    [1, MAYA, SITE.liberty, '2026-09-18', '08:30', 24, 16, 52, 'air', 'Tom Reyes', 5,
      'USAT Liberty at first light, almost no one else on the wreck. Coral growth everywhere, swim-throughs clear.',
      [IMG.giantGrouper, IMG.fantail], 'none'],
    [2, TOM, SITE.liberty, '2026-09-18', '08:35', 23, 15, 50, 'air', 'Maya Chen', 5,
      'Buddy\'s first Liberty dive. The bow section at 24 m is unreal.',
      [IMG.giantGrouper], 'none'],
    [3, MAYA, SITE.tulambenWall, '2026-09-18', '14:00', 18, 12, 48, 'air', 'Tom Reyes', 4,
      'Afternoon on the drop-off. Pygmy seahorses on the gorgonians if you go slow enough.',
      [IMG.clown], 'light'],
    [4, MAYA, SITE.amedGhostBay, '2026-09-20', '18:45', 14, 10, 55, 'air', 'Tom Reyes', 5,
      'Sunset into night dive. Mandarinfish mating just before dark, worth every minute of patience.',
      [IMG.mandarin], 'none'],
    [5, MAYA, SITE.mantaPoint, '2026-10-02', '09:00', 14, 9, 44, 'nitrox32', 'Local guide', 5,
      'Three mantas at the cleaning station for the full dive. Kneel, wait, breathe slow.',
      [IMG.manta], 'light'],
    [6, TOM, SITE.mantaPoint, '2026-10-02', '09:05', 15, 9, 42, 'nitrox32', 'Maya Chen', 5,
      'First manta encounter. It circled the group for twenty minutes.',
      [IMG.manta], 'light'],
    [7, MAYA, SITE.giliTepekong, '2026-10-04', '07:30', 21, 14, 41, 'air', 'Local guide', 5,
      'Mola day. Water cold enough to feel it through the hood, and then he rose right in front of us.',
      [IMG.mola], 'moderate'],
    [8, MAYA, SITE.lembehHouse, '2026-10-21', '10:00', 12, 8, 63, 'nitrox32', 'Tom Reyes', 5,
      'House reef muck: flamboyant cuttlefish walking the slope like it owns the place.',
      [IMG.flamboyant], 'none'],
    [9, MAYA, SITE.littleLembeh, '2026-10-22', '11:00', 15, 10, 58, 'nitrox32', 'Tom Reyes', 5,
      'Rhinopias on the black sand. Every guide earns their tip on a dive like this.',
      [IMG.rhinopias, IMG.pygmy], 'none'],
    [10, MAYA, SITE.bunaken, '2026-10-24', '09:30', 22, 15, 47, 'air', 'Local guide', 4,
      'Wall with a resident Napoleon wrasse that follows the group from site to site.',
      [IMG.napoleon], 'light'],
    [11, MAYA, SITE.komodo, '2026-11-08', '08:00', 17, 12, 50, 'nitrox32', 'Local guide', 5,
      'Komodo current, soft coral bending in the surge. Turtles riding it like a moving walkway.',
      [IMG.areolateGrouper, IMG.fantail], 'strong'],
    [12, MAYA, SITE.maratua, '2026-11-15', '07:45', 19, 13, 53, 'nitrox32', 'Local guide', 4,
      'Channel dive at Maratua. No whale shark today, but the schooling trevally made up for it.',
      [IMG.whaleShark], 'moderate'],
  ];
  for (const d of dives) {
    const [n, user, site, date, entry, depth, avg, dur, gas, buddy, rating, notes, photos, current] = d;
    await q(
      `insert into dive_logs (id, user_id, dive_site_id, dive_date, entry_time, exit_time,
         max_depth_m, avg_depth_m, duration_min, water_temp_surface_c, water_temp_bottom_c,
         visibility_m, current_strength, tank_start_bar, tank_end_bar, tank_size_l, gas_mix,
         buddy_name, notes, rating, synced_at, created_at, updated_at, dive_type, media_urls, log_kind)
       values ($1,$2,$3,$4,$5, $5::timestamptz + make_interval(mins => $6),
         $7,$8,$6, 29, 27, 20, $9, 200, 70, 12, $10, $11, $12, $13,
         $5::timestamptz + interval '2 hours', $5::timestamptz + interval '2 hours',
         $5::timestamptz + interval '2 hours', 'scuba', $14, 'recreational')
       on conflict (id) do nothing`,
      [DIVE(n), user, site, date, `${date}T${entry}:00+08:00`, dur, depth, avg,
       current, gas, buddy, notes, rating, photos],
    );
  }
  console.log(`dive_logs seeded: ${dives.length}`);

  // ---- Sightings ------------------------------------------------------------
  // [n, user, site, species, diveN, obsOffsetMin, depth, count, notes, photos[]]
  const sightings = [
    [1, MAYA, SITE.liberty, SP.giantGrouper, 1, 20, 22, 1, 'Resident giant grouper under the bow superstructure.', [IMG.giantGrouper]],
    [2, MAYA, SITE.amedGhostBay, SP.mandarin, 4, 25, 9, 4, 'Pair courting at dusk over the reef flat.', [IMG.mandarin]],
    [3, MAYA, SITE.mantaPoint, SP.manta, 5, 10, 12, 3, 'Three mantas at the cleaning station, two with remoras.', [IMG.manta]],
    [4, MAYA, SITE.giliTepekong, SP.mola, 7, 18, 20, 1, 'Ocean sunfish rising from the cold layer, cleaned by butterflies.', [IMG.mola]],
    [5, MAYA, SITE.lembehHouse, SP.flamboyant, 8, 30, 11, 1, 'Flamboyant cuttlefish walking the sand slope, full colour display.', [IMG.flamboyant]],
    [6, MAYA, SITE.littleLembeh, SP.rhinopias, 9, 35, 14, 1, 'Weedy scorpionfish perfectly camouflaged on black sand.', [IMG.rhinopias]],
    [7, MAYA, SITE.littleLembeh, SP.pygmy, 9, 44, 13, 2, 'Bargibanti pygmy seahorses on a gorgonian fan.', [IMG.pygmy]],
    [8, MAYA, SITE.bunaken, SP.napoleon, 10, 15, 18, 1, 'Humphead wrasse following the group along the wall.', [IMG.napoleon]],
    [9, MAYA, SITE.maratua, SP.whaleShark, 12, 50, 16, 1, 'Whale shark, distant pass — noted from the channel ridge.', [IMG.whaleShark]],
  ];
  for (const s of sightings) {
    const [n, user, site, species, diveN, offset, depth, count, notes, photos] = s;
    await q(
      `insert into sightings (id, user_id, dive_site_id, species_id, dive_log_id, observed_at,
         depth_m, count, photo_urls, confidence_level, notes, source)
       values ($1,$2,$3,$4,$5,
         (select entry_time + make_interval(mins => $6) from dive_logs where id = $7),
         $8, $9, $10, 'likely', $11, 'user')
       on conflict (id) do nothing`,
      [SIGHTING(n), user, site, species, DIVE(diveN), offset, DIVE(diveN), depth, count, JSON.stringify(photos), notes],
    );
  }
  console.log(`sightings seeded: ${sightings.length}`);

  // ---- Feed -----------------------------------------------------------------
  await q(
    `insert into social_feed_posts (id, user_id, dive_log_id, dive_site_id, body, photo_url, created_at)
     values ($1,$2,$3,$4,$5,$6,'2026-10-21T12:30:00Z')
     on conflict (id) do nothing`,
    [POST(1), MAYA, DIVE(8), SITE.lembehHouse,
     'Flamboyant cuttlefish on the house reef this morning. It walked straight past us like we were furniture. Lembeh never disappoints.',
     IMG.flamboyant],
  );
  await q(
    `insert into social_feed_posts (id, user_id, dive_log_id, dive_site_id, body, photo_url, created_at)
     values ($1,$2,$3,$4,$5,$6,'2026-10-02T03:15:00Z')
     on conflict (id) do nothing`,
    [POST(2), MAYA, DIVE(5), SITE.mantaPoint,
     'Three mantas, one cleaning station, forty-four minutes I did not want to end. Nusa Penida showing off again.',
     IMG.manta],
  );
  await q(
    `insert into feed_post_likes (post_id, user_id) values ($1,$2) on conflict do nothing`,
    [POST(1), TOM],
  );
  await q(
    `insert into feed_post_comments (id, post_id, user_id, body, created_at)
     values ($1,$2,$3,$4,'2026-10-21T13:05:00Z') on conflict (id) do nothing`,
    ['55555555-5555-4555-8555-000000000001', POST(1), TOM,
     'That colour display! What settings did you shoot it on?'],
  );
  console.log('feed seeded');

  // ---- Messages (Maya <-> Tom) ---------------------------------------------
  const [pa, pb] = MAYA < TOM ? [MAYA, TOM] : [TOM, MAYA];
  const CONV = '66666666-6666-4666-8666-000000000001';
  await q(
    `insert into buddy_conversations (id, participant_a, participant_b, last_message_at)
     values ($1,$2,$3,'2026-11-30T14:20:00Z') on conflict (id) do nothing`,
    [CONV, pa, pb],
  );
  const msgs = [
    [2, MAYA, 'Booked Lembeh for Dec 19-26. House reef muck dives every day, nitrox on the boat plan.', '2026-11-28T09:12:00Z'],
    [3, TOM, 'Yes! Flights to Manado are sorted. Bringing the macro lens this time.', '2026-11-28T09:20:00Z'],
    [4, MAYA, 'Rhinopias season. Fingers crossed for a pygmy on the fan coral.', '2026-11-28T09:31:00Z'],
    [5, TOM, 'Deal. Night dive at Amed on the way back?', '2026-11-29T18:02:00Z'],
    [6, MAYA, 'Already on the list. Mandarinfish at dusk, same spot as last time.', '2026-11-29T18:15:00Z'],
    [7, TOM, 'Perfect. See you at Manado airport.', '2026-11-30T14:20:00Z'],
  ];
  for (const [n, sender, body, ts] of msgs) {
    await q(
      `insert into buddy_messages (id, conversation_id, sender_id, body, created_at)
       values ($1,$2,$3,$4,$5) on conflict (id) do nothing`,
      [`66666666-6666-4666-8666-${String(n).padStart(12, '0')}`, CONV, sender, body, ts],
    );
  }
  console.log('messages seeded');

  // ---- Centre, trip, slot, booking ------------------------------------------
  const OP = '77777777-7777-4777-8777-000000000001';
  await q(
    `insert into operators (id, name, slug, description, website, email, country_code,
       operator_type, subscription_tier, subscription_status, location, metadata)
     values ($1,'Lembeh Divers Resort','op-lembeh-divers',
       'Boutique dive resort on the Lembeh Strait: muck diving, nitrox included, max 8 guests per boat.',
       'https://example.com/lembeh-divers','hello@lembeh-divers.example','ID','dive_center',
       'free','trialing', ST_SetSRID(ST_MakePoint(125.19, 1.44), 4326), '{}'::jsonb)
     on conflict (id) do nothing`,
    [OP],
  );
  const existingMember = await q(
    'select 1 from operator_users where operator_id = $1 and user_id = $2',
    [OP, CENTRE],
  );
  if (existingMember.rowCount === 0) {
    await q(
      `insert into operator_users (operator_id, user_id, role, invited_at, accepted_at)
       values ($1,$2,'owner', now(), now())`,
      [OP, CENTRE],
    );
  }
  const TRIP = '88888888-8888-4888-8888-000000000001';
  await q(
    `insert into trips (id, leader_id, operator_id, name, start_date, end_date, region, notes)
     values ($1,$2,$3,'Lembeh Muck Week','2026-12-19','2026-12-26','North Sulawesi',
       'Seven nights, up to three dives a day on the Lembeh Strait muck sites.')
     on conflict (id) do nothing`,
    [TRIP, CENTRE, OP],
  );
  const SLOT = '99999999-9999-4999-8999-000000000001';
  await q(
    `insert into booking_slots (id, operator_id, dive_site_id, site_label, trip_date, depart_at,
       price_cents, currency, max_capacity, booked_count, is_active, description, created_by,
       meeting_point, requires_nitrox)
     values ($1,$2,$3,'Nudi Retreat — house reef macro morning','2026-12-20','2026-12-20T08:30:00+08:00',
       650000,'IDR',8,2,true,'Guided muck dive on the house reef slope. Pygmy seahorses and flamboyant cuttlefish are regulars.',
       $4,'Lembeh Divers jetty',true)
     on conflict (id) do nothing`,
    [SLOT, OP, SITE.lembehHouse, CENTRE],
  );
  await q(
    `insert into bookings (id, slot_id, user_id, operator_id, status, price_cents, currency,
       diver_name, diver_email, waiver_signed, medical_complete, seats, payment_mode)
     values ($1,$2,$3,$4,'confirmed',1300000,'IDR','Maya Chen','showcase@benthyo.com',true,true,2,'centre')
     on conflict (id) do nothing`,
    ['aaaaaaaa-aaaa-4aaa-8aaa-000000000001', SLOT, MAYA, OP],
  );
  console.log('centre/trip/slot/booking seeded');

  // ---- Counters --------------------------------------------------------------
  // total_dives is a protected column: the guard trigger only lets the
  // service role maintain it, which is also how the real counters are set.
  await q("set role service_role");
  for (const [uid, prior] of [[MAYA, 42], [TOM, 30]]) {
    await q(
      `update public.users set total_dives = $2 + (select count(*) from dive_logs where user_id = $1) where id = $1`,
      [uid, prior],
    );
  }
  await q('reset role');

  console.log('\nDone. Demo accounts (password ' + DEMO_PASSWORD + '):');
  console.log('  showcase@benthyo.com  maya.chen    (main diver)');
  console.log('  buddy@benthyo.com     tom.reyes    (buddy)');
  console.log('  centre@benthyo.com    lembeh.divers (centre owner)');
} finally {
  await db.end();
}

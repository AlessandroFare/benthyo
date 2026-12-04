import { useMemo, useState, type FormEvent, type ReactNode } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Anchor, Building2, Search } from "lucide-react";
import { api, ApiClientError } from "@/lib/api-client";
import { supabase, type AuthUser } from "@/lib/auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";

/**
 * Shown after sign-in when the account is not linked to any dive centre yet
 * (`GET /operators/me` → 404). Two ways in, both already supported:
 *
 *   - Create a centre: POST /operators (creates it and makes you the owner).
 *   - Claim a listed centre: the same claim the mobile app files, written
 *     straight to `operator_claims` under RLS (078) and reviewed by a moderator.
 */

type Mode = "create" | "claim";

interface ListedOperator {
  id: string;
  name: string;
  slug: string;
  country_code: string | null;
}

interface MyClaim {
  id: string;
  status: string;
  created_at: string;
  operator: { name: string; slug: string } | null;
}

function slugify(value: string): string {
  return value
    .normalize("NFKD")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/(^-|-$)/g, "")
    .slice(0, 60);
}

export function OperatorOnboarding({
  user,
  isModerator = false,
}: {
  user: AuthUser | null;
  isModerator?: boolean;
}) {
  const [mode, setMode] = useState<Mode>("create");

  const claims = useQuery({
    queryKey: ["my-operator-claims"],
    queryFn: async (): Promise<MyClaim[]> => {
      const { data, error } = await supabase
        .from("operator_claims")
        .select("id, status, created_at, operator:operators(name, slug)")
        .order("created_at", { ascending: false });
      if (error) throw new Error(error.message);
      return (data ?? []) as unknown as MyClaim[];
    },
  });

  return (
    <div className="mx-auto flex w-full max-w-3xl flex-col gap-6 py-6">
      <div className="text-center">
        <span className="mx-auto flex h-11 w-11 items-center justify-center rounded-full border border-border bg-card text-primary">
          <Anchor className="h-5 w-5" />
        </span>
        <h1 className="mt-3 font-display text-[26px] leading-tight text-foreground">
          Set up your dive centre
        </h1>
        <p className="mx-auto mt-2 max-w-[520px] text-[13px] leading-relaxed text-muted-foreground">
          Your account is not linked to a dive centre yet. Create a new one, or
          claim a centre that is already listed and a moderator will review it.
        </p>
      </div>

      <div className="flex justify-center gap-2">
        <ModeTab active={mode === "create"} onClick={() => setMode("create")} icon={Building2}>
          Create a new centre
        </ModeTab>
        <ModeTab active={mode === "claim"} onClick={() => setMode("claim")} icon={Search}>
          Claim a listed centre
        </ModeTab>
      </div>

      {isModerator && (
        <p className="text-center text-[13px] text-muted-foreground">
          You are a moderator.{" "}
          <a href="/listing-claims" className="text-primary underline underline-offset-4">
            Open Listing claims
          </a>{" "}
          to review centres waiting to be claimed.
        </p>
      )}

      {claims.data && claims.data.length > 0 && (
        <div className="border border-border bg-card p-4">
          <p className="label-chart text-muted-foreground">Your claims</p>
          <ul className="mt-2 space-y-1.5">
            {claims.data.map((c) => (
              <li key={c.id} className="flex items-center justify-between text-[13px]">
                <span className="text-foreground">{c.operator?.name ?? "Centre"}</span>
                <span className="text-muted-foreground">{c.status}</span>
              </li>
            ))}
          </ul>
        </div>
      )}

      {mode === "create" ? <CreateCentre /> : <ClaimCentre user={user} />}
    </div>
  );
}

function ModeTab({
  active,
  onClick,
  icon: Icon,
  children,
}: {
  active: boolean;
  onClick: () => void;
  icon: typeof Building2;
  children: ReactNode;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`inline-flex items-center gap-2 rounded-sm border px-3 py-2 text-[13px] font-semibold transition-colors ${
        active
          ? "border-primary bg-water/40 text-foreground"
          : "border-border bg-card text-muted-foreground hover:text-foreground"
      }`}
    >
      <Icon className="h-4 w-4" />
      {children}
    </button>
  );
}

function CreateCentre() {
  const queryClient = useQueryClient();
  const [name, setName] = useState("");
  const [slug, setSlug] = useState("");
  const [operatorType, setOperatorType] = useState("dive_center");
  const [countryCode, setCountryCode] = useState("");
  const [website, setWebsite] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [address, setAddress] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);

  const effectiveSlug = slug.trim() || slugify(name);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    if (name.trim().length < 2) return setError("Give the centre a name");
    if (!/^[a-z0-9-]+$/.test(effectiveSlug)) {
      return setError("The link can use lowercase letters, numbers and dashes only");
    }
    setSending(true);
    try {
      await api.post("/operators", {
        name: name.trim(),
        slug: effectiveSlug,
        operator_type: operatorType,
        country_code: countryCode.trim() || null,
        website: website.trim() || null,
        email: email.trim() || null,
        phone: phone.trim() || null,
        address: address.trim() || null,
      });
      // The caller is now the owner: reload the operator and enter the app.
      await queryClient.invalidateQueries({ queryKey: ["operators", "me"] });
    } catch (err) {
      const message =
        err instanceof ApiClientError && err.statusCode === 409
          ? "That link is already taken — choose another."
          : err instanceof Error
            ? err.message
            : "Could not create the centre.";
      setError(message);
      setSending(false);
    }
  }

  return (
    <form onSubmit={submit} className="grid gap-3 border border-border bg-card p-5 sm:grid-cols-2">
      <Field label="Centre name" className="sm:col-span-2">
        <Input value={name} onChange={(e) => setName(e.target.value)} placeholder="Blue Water Divers" />
      </Field>
      <Field label="Link" hint="benthyo.com/centres/…">
        <Input value={slug} onChange={(e) => setSlug(e.target.value)} placeholder={slugify(name) || "blue-water-divers"} />
      </Field>
      <Field label="Type">
        <select
          value={operatorType}
          onChange={(e) => setOperatorType(e.target.value)}
          className="h-10 w-full rounded-sm border border-border bg-background px-3 text-[13px] text-foreground"
        >
          <option value="dive_center">Dive centre</option>
          <option value="liveaboard">Liveaboard</option>
          <option value="resort">Resort</option>
        </select>
      </Field>
      <Field label="Country code" hint="ISO, e.g. IT">
        <Input value={countryCode} onChange={(e) => setCountryCode(e.target.value)} maxLength={2} placeholder="IT" />
      </Field>
      <Field label="Website" hint="optional">
        <Input value={website} onChange={(e) => setWebsite(e.target.value)} placeholder="https://…" />
      </Field>
      <Field label="Email" hint="optional">
        <Input value={email} onChange={(e) => setEmail(e.target.value)} type="email" />
      </Field>
      <Field label="Phone" hint="optional">
        <Input value={phone} onChange={(e) => setPhone(e.target.value)} />
      </Field>
      <Field label="Address" hint="optional" className="sm:col-span-2">
        <Input value={address} onChange={(e) => setAddress(e.target.value)} />
      </Field>

      {error && <p className="text-[13px] text-signal sm:col-span-2">{error}</p>}

      <div className="sm:col-span-2">
        <Button type="submit" disabled={sending}>
          {sending ? "Creating…" : "Create dive centre"}
        </Button>
      </div>
    </form>
  );
}

function ClaimCentre({ user }: { user: AuthUser | null }) {
  const queryClient = useQueryClient();
  const [term, setTerm] = useState("");
  const [searching, setSearching] = useState(false);
  const [results, setResults] = useState<ListedOperator[] | null>(null);
  const [selected, setSelected] = useState<ListedOperator | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [sent, setSent] = useState(false);

  async function search(e: FormEvent) {
    e.preventDefault();
    const q = term.trim();
    if (q.length < 2) return;
    setSearching(true);
    setError(null);
    const { data, error: err } = await supabase
      .from("operators")
      .select("id, name, slug, country_code")
      .ilike("name", `%${q}%`)
      .is("deleted_at", null)
      .limit(10);
    setSearching(false);
    if (err) return setError(err.message);
    setResults((data ?? []) as ListedOperator[]);
  }

  if (sent) {
    return (
      <div className="border border-border bg-card p-5 text-center">
        <p className="font-display text-lg text-foreground">Claim sent for review</p>
        <p className="mt-1 text-[13px] text-muted-foreground">
          A moderator checks every claim before access is granted. You will see it
          in the list above once it is decided.
        </p>
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-4">
      <form onSubmit={search} className="flex gap-2">
        <Input
          value={term}
          onChange={(e) => setTerm(e.target.value)}
          placeholder="Search your centre by name"
        />
        <Button type="submit" disabled={searching || term.trim().length < 2}>
          {searching ? "…" : "Search"}
        </Button>
      </form>

      {error && <p className="text-[13px] text-signal">{error}</p>}

      {results && results.length === 0 && (
        <p className="text-[13px] text-muted-foreground">
          No listed centre matches. If yours is not on Benthyo, create it above.
        </p>
      )}

      {results && results.length > 0 && !selected && (
        <ul className="divide-y divide-border border border-border bg-card">
          {results.map((op) => (
            <li key={op.id}>
              <button
                type="button"
                onClick={() => setSelected(op)}
                className="flex w-full items-center justify-between px-4 py-3 text-left text-[13px] hover:bg-water/30"
              >
                <span className="text-foreground">{op.name}</span>
                <span className="text-muted-foreground">{op.country_code ?? ""}</span>
              </button>
            </li>
          ))}
        </ul>
      )}

      {selected && (
        <ClaimForm
          operator={selected}
          user={user}
          onBack={() => setSelected(null)}
          onSent={async () => {
            setSent(true);
            await queryClient.invalidateQueries({ queryKey: ["my-operator-claims"] });
          }}
        />
      )}
    </div>
  );
}

function ClaimForm({
  operator,
  user,
  onBack,
  onSent,
}: {
  operator: ListedOperator;
  user: AuthUser | null;
  onBack: () => void;
  onSent: () => void;
}) {
  const [roleTitle, setRoleTitle] = useState("");
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState(user?.email ?? "");
  const [phone, setPhone] = useState("");
  const [evidence, setEvidence] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);

  const canSend = useMemo(
    () => roleTitle.trim().length >= 2 && evidence.trim().length >= 10,
    [roleTitle, evidence],
  );

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!user?.id) return setError("Sign in again to file a claim.");
    if (!canSend) return setError("Tell us your role and something the reviewer can check.");
    setSending(true);
    setError(null);
    // RLS 078: a claimant may insert their own open claim.
    const { error: err } = await supabase.from("operator_claims").insert({
      operator_id: operator.id,
      claimant_id: user.id,
      role_title: roleTitle.trim(),
      full_name: fullName.trim() || null,
      email: email.trim() || null,
      phone: phone.trim() || null,
      evidence: evidence.trim(),
      status: "open",
    });
    if (err) {
      setSending(false);
      return setError(err.message);
    }
    onSent();
  }

  return (
    <form onSubmit={submit} className="grid gap-3 border border-border bg-card p-5 sm:grid-cols-2">
      <p className="text-[13px] text-muted-foreground sm:col-span-2">
        Ask to manage <span className="text-foreground">{operator.name}</span>. A moderator
        checks every claim before access is granted.
      </p>
      <p className="text-[13px] text-muted-foreground sm:col-span-2">
        Free while Benthyo is in launch: no listing fee, no commission. Divers book and
        pay the centre directly.
      </p>
      <Field label="Your role at the centre" className="sm:col-span-2">
        <Input value={roleTitle} onChange={(e) => setRoleTitle(e.target.value)} placeholder="Owner, manager, instructor…" />
      </Field>
      <Field label="Your full name" hint="optional">
        <Input value={fullName} onChange={(e) => setFullName(e.target.value)} />
      </Field>
      <Field label="Email">
        <Input value={email} onChange={(e) => setEmail(e.target.value)} type="email" />
      </Field>
      <Field label="Phone" hint="optional">
        <Input value={phone} onChange={(e) => setPhone(e.target.value)} />
      </Field>
      <Field
        label="How can we verify this?"
        hint="registration number, a booking, the centre website…"
        className="sm:col-span-2"
      >
        <Textarea value={evidence} onChange={(e) => setEvidence(e.target.value)} rows={3} />
      </Field>

      {error && <p className="text-[13px] text-signal sm:col-span-2">{error}</p>}

      <div className="flex gap-2 sm:col-span-2">
        <Button type="submit" disabled={sending || !canSend}>
          {sending ? "Sending…" : "Send claim"}
        </Button>
        <Button type="button" variant="outline" onClick={onBack}>
          Back
        </Button>
      </div>
    </form>
  );
}

function Field({
  label,
  hint,
  className,
  children,
}: {
  label: string;
  hint?: string;
  className?: string;
  children: ReactNode;
}) {
  return (
    <div className={`flex flex-col gap-1.5 ${className ?? ""}`}>
      <Label className="text-[12px] text-muted-foreground">
        {label}
        {hint ? <span className="ml-1 font-normal text-muted-foreground/70">{hint}</span> : null}
      </Label>
      {children}
    </div>
  );
}


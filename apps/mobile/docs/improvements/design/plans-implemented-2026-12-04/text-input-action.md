# Fix: The keyboard's action key does nothing on long forms

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-input-action
- **Needs new dependency**: none

## Why

Filling a five-field form means tapping each field by hand: the keyboard's action key is "done", which just closes it. With `textInputAction` the key moves to the next field and, on the last single-line field, submits the same method the button calls.

## Where

These forms have two or more single-line fields and no `textInputAction` anywhere (grep finds none):

- `lib/features/operators/operator_claim_screen.dart` — fields at `:105` role, `:116` name, `:122` email, `:128` phone; the evidence field at `:134` is `maxLines: 3` and stays untouched.
- `lib/features/auth/register_screen.dart` — fields at `:178`, `:197`, `:205`, `:218`, all single-line.
- `lib/features/auth/profile_setup_screen.dart` — username at `:97` single-line; bio at `:107` is `maxLines: 3`.
- `lib/features/dive_sites/suggest_site_screen.dart` — single-line fields at `:153`, `:165`, `:173`, `:193`, `:204`; the fields at `:243` and `:252` are multiline.
- `lib/features/sightings/add_sighting_screen.dart` — count at `:275` and depth at `:281` single-line; notes at `:290` is `maxLines: 3`.

Each file already has the submit method used by its button: `_submit()` at `operator_claim_screen.dart:48`, `register_screen.dart:62`, `profile_setup_screen.dart:50`, `suggest_site_screen.dart:94`, `add_sighting_screen.dart:115`.

## The fix

On every **single-line** field, in build order:

```dart
// every single-line field except the last one
textInputAction: TextInputAction.next,

// the last single-line field only
textInputAction: TextInputAction.done,
onFieldSubmitted: (_) => _submit(),
```

Leave every field with `maxLines` greater than 1 exactly as it is: its return key must add a new line.

Examples:

```dart
// operator_claim_screen.dart — target
TextFormField(
  controller: _role,
  textInputAction: TextInputAction.next,
  ...
TextFormField(
  controller: _name,
  textInputAction: TextInputAction.next,
  ...
TextFormField(
  controller: _email,
  keyboardType: TextInputType.emailAddress,
  textInputAction: TextInputAction.next,
  ...
TextFormField(
  controller: _phone,
  keyboardType: TextInputType.phone,
  textInputAction: TextInputAction.done,
  onFieldSubmitted: (_) => _submit(),
  ...
```

```dart
// add_sighting_screen.dart — target
TextField(
  controller: _countController,
  keyboardType: TextInputType.number,
  textInputAction: TextInputAction.next,
  ...
TextField(
  controller: _depthController,
  keyboardType: const TextInputType.numberWithOptions(decimal: true),
  textInputAction: TextInputAction.done,
  onFieldSubmitted: (_) => _submit(),
  ...
```

Do not add a `FocusNode`: `next` moves focus by itself. Do not set `onEditingComplete`.

## Steps

1. For each file, walk the fields in build order and add `next` to all single-line ones but the last.
2. On the last single-line field add `done` + `onFieldSubmitted: (_) => _submit()`.
3. Skip every multiline field.

## Check it

- `dart analyze` exits clean.
- `grep -c "textInputAction" lib/features/operators/operator_claim_screen.dart` → 4.
- `grep -c "textInputAction" lib/features/auth/register_screen.dart` → 4.
- `grep -c "textInputAction" lib/features/dive_sites/suggest_site_screen.dart` → 5.
- `grep -c "onFieldSubmitted" lib/features/sightings/add_sighting_screen.dart` → 1.
- Manual: in the claim form, focus "Your role", type, press the keyboard's next key four times: focus walks role → name → email → phone; on the phone, the key says done and sends the claim.

## Don't touch

- Multiline fields (`maxLines` 3 or more): evidence, bio, suggestion details, notes.
- `onEditingComplete`: it would replace the default focus move.
- Forms with a single field (`medical_form_screen`, `waiver_sign_screen`) and dialogs with two fields: out of scope for this pass.
- No new dependency.

## STOP if

- A field in "Where" no longer exists or moved to another form.
- A field marked single-line actually has `maxLines` above 1 (skip it, report the mismatch).
- A check fails twice.

## When you're done

The keyboard's next and done keys walk through a form and submit it.

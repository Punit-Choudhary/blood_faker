---
name: blood_faker
description: Generate deterministic fake test data (people, emails, addresses, companies, dates, money, text) in Blood with the `blood_faker` package. Use when a Blood task needs seeded fixtures, sample records, or realistic input for a `std.Tape` property test.
---

# blood_faker

Package `blood_faker` 0.3.0, tested with Blood 0.0.28. For exact signatures, run `blood map --sig 'blood_faker.*'`; don't guess names.

Install from a Git URL that has a `v0.3.0` tag. Add `--name blood_faker` if the repository isn't called `blood_faker`:

```sh
blood pkg add <git-url> --tag v0.3.0
```

## Rules

1. Every random generator takes `mut t: std.Tape`. There is no `Faker` object and no global seed.
2. **Fixtures:** `let t = blood_faker.row(seed, i)` for record `i`. Use `blood_faker.seeded(seed)` for a few loose values.
3. **Property tests:** use the tape the test gets, never `blood_faker.seeded`, or failures can't shrink:
   `test "name" (seed: u64, mut t: std.Tape) { ... }`
4. **Whole records:** `t.draw<blood_faker.person.Person>()`. Also `address.Address`, `address.Country`, `company.Company`, `finance.Money` and `finance.Currency`.
5. **Your own types:** put those in a struct with `@derive(std.Draw)`, then `t.draw<YourType>()`.
6. **Unique emails:** `blood_faker.person.unique(mut t, i)` or `blood_faker.internet.unique_email(mut t, first, last, i)`, with the record index.
7. **Dates:** `blood_faker.date.between`, `timestamp` and `birthday` take the range from you and return `std.time` types. There is no "today".
8. **Your own values:** build them from `blood_faker.helpers`: `one_of`, `weighted`, `chance`, `shuffle`, `list`, `pattern`, `slugify`, `uuid`.

9. **Tables:** give each column its own stream with `blood_faker.column(seed, i, "price")`, so adding one leaves the others alone. For a foreign key, `blood_faker.parent(seed, i, "customer", count)` picks the parent's record number; rebuild that record from the parent's own seed.
10. **SQL, CSV or JSON files:** use the `faker` command in the repository's `cli` package. Its `--fields` and `--parent` options are in the README.

```rust
let t = blood_faker.row(42, 0)
let who = t.draw<blood_faker.person.Person>()
let sku = blood_faker.helpers.pattern(mut t, "sku-??-####")
let tags = blood_faker.helpers.list(mut t, 1, 3) { mut t => blood_faker.lorem.word(mut t) }
```

## Watch for

- `Person`, `email` and `username` repeat. Use the `unique` functions if a column must not.
- Changing the order of draws changes every later value from that tape.
- `money(lo, hi)` counts minor units (cents). Print with `m.text()`.
- `lo > hi`, an empty `one_of` list and all-zero weights trap.
- Tests that take a `std.Tape` run in Blood's VM by default. `--engine native` runs their seeds too, but doesn't shrink failures and refuses `--fuzz`.
- `t.show(...)` notes aren't printed by `blood test` in 0.0.28. Use `assert got == want`: a failure prints both values for `str`, numbers and `bool`, but neither for structs such as `Person`. For those, compare a field or `std.text.show(...)` of each side.
- Never use these values as secrets.

## Working on this repository

Run `scripts/verify.sh`. If a test named `golden: ...` fails, saved seeds have changed meaning: treat that as a breaking change. New word lists must be original or public domain, and contact details must stay in reserved ranges.

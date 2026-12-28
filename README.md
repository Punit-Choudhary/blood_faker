# blood_faker

Realistic, repeatable test data for [Blood](https://github.com/anomalyco/blood): people, internet names, addresses, companies, text, numbers and money.

- **Same seed, same data.** There is no global state, clock or system randomness (`caps: []`).
- **Works in property tests.** Generators draw from `std.Tape`, the choice stream behind `blood test`, so failing cases shrink and replay.
- **Can't reach anyone.** Email, domain, IP and phone values come from ranges reserved for examples.
- **No dependencies** beyond Blood's standard library.

Version 0.1.0, written for and tested with Blood 0.0.25 on macOS arm64 and Linux x86-64. Blood is pre-alpha, so other versions may not compile it.

## Install

In a Blood project, run:

```sh
blood pkg add github:Punit-Choudhary/blood_faker@v0.1.0
```

Any Git URL works too, including a local one. If the repository has another name, add `--name blood_faker`:

```sh
blood pkg add file:///path/to/blood_faker --tag v0.1.0
```

## Use a seed

```rust
namespace app

pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    let t = blood_faker.seeded(42)
    let name = blood_faker.person.full_name(mut t)
    let site = blood_faker.internet.url(mut t)
    std.sys.Stdio.write_out("$name $site\n")?

    // One stream per record: record 7 is the same however many you make.
    for i in 0..3 {
        let row = blood_faker.row(42, i)
        let person = row.draw<blood_faker.person.Person>()
        std.sys.Stdio.write_out("${std.json.encode(person)}\n")?
    }
}
```

`blood_faker.seeded` records every choice it makes, at 8 bytes each. For large datasets use `blood_faker.row`, which starts a new stream for each record.

## Use it in a property test

A test that takes a `std.Tape` gets one from `blood test`. Pass it to any generator, or put its types in your own with `@derive(std.Draw)`:

```rust
@derive(std.Draw)
pub struct Signup { pub person: blood_faker.person.Person, pub newsletter: bool }

priv fn initials(p: blood_faker.person.Person) -> str { "${p.first_name[0..1]}${p.last_name[0..1]}" }

test "initials are two letters" (seed: u64, mut t: std.Tape) {
    let s = t.draw<Signup>()
    assert initials(s.person).len() == 2
    let city = blood_faker.address.city(mut t)
    assert !city.is_empty()
}
```

`blood test` tries 8 seeds, `--seeds 0:500` tries more, and `--fuzz 2000` searches for new paths. When a case fails, Blood shrinks it and prints a `--replay` command. Choice 0 is always the simplest, so values shrink toward the first entry in each list (`Ana Abara`, `ana.abara@example.com`).

Write checks as `assert got == want` where you can: a failure then prints both values. In 0.0.25, `blood test` doesn't print notes made with `t.show(...)`.

## Generators

All take `mut t: std.Tape` first, except `slugify`, `luhn_valid` and `Money.text`.

| Namespace | Functions | Types for `t.draw<T>()` |
|---|---|---|
| `blood_faker.person` | `first_name` `last_name` `full_name` `phone` | `Person` |
| `blood_faker.internet` | `username` `username_for` `email` `email_for` `domain` `url` `ipv4` `ipv6` | |
| `blood_faker.address` | `street_name` `street` `city` `postcode` `country` | `Address` `Country` |
| `blood_faker.company` | `name` `industry` `job_title` `tagline` | `Company` |
| `blood_faker.lorem` | `word` `words(n)` `sentence` `paragraph(n)` | |
| `blood_faker.number` | `uint(lo, hi)` `int(lo, hi)` `float(lo, hi)` `digits(n)` | |
| `blood_faker.finance` | `currency` `money(lo, hi)` `Money.text` `account_number` `card_number` `luhn_valid` | `Money` `Currency` |
| `blood_faker.helpers` | `one_of(xs)` `weighted(weights)` `chance(percent)` `shuffle(mut xs)` `list(lo, hi) { ... }` `pattern("??-##")` `slugify` `uuid` | |

The types also derive `std.Json`, `Eq` and `Show`. For exact signatures, run `blood map --sig 'blood_faker.*'` in a project that has the package.

## Command line

The `cli` package prints JSON Lines:

```console
$ blood run blood_faker.cli.main -- --seed 42 --count 2 person
{"first_name":"Sami","last_name":"Rossi","email":"srossi96@example.net","phone":"+1-415-555-0126"}
{"first_name":"Aiko","last_name":"Dimitrov","email":"adimitrov1@example.net","phone":"+1-617-555-0133"}
```

Kinds are `person`, `address`, `company`, `money` and `lorem`. `--start N` begins at record N. To build a binary, run `blood build blood_faker.cli.main -o faker`.

## Limits

- **Not unique.** Emails and names repeat in large datasets. Add the record number where you need a unique value.
- **English and ASCII only.** There are 50 first names and 50 last names, with no locales.
- **Not consistent across fields.** An address's city, postcode and country are drawn separately and won't pass a postal lookup.
- **Not checked against real names.** An invented city, company or person can match a real one by chance.
- **Card numbers** start with `9999`, which no card network uses. They pass a Luhn check, but a validator that knows card brands should refuse them.
- **Not for secrets.** UUIDs and account numbers are predictable.
- **Seeds aren't stable forever.** Golden tests guard the output within 0.1.x on Blood 0.0.25. A change to `std.rand` or to a word list can change it.
- Bad arguments trap: an empty list for `one_of`, all-zero weights, `lo > hi`, or a float range wider than an `f64`.

## Data sources

The word lists were written for this project. The Lorem ipsum words come from Cicero (public domain). Country and currency codes are facts from ISO 3166-1 and ISO 4217. Reserved ranges:

| Value | Range | Source |
|---|---|---|
| Email | `example.com`, `example.org`, `example.net` | RFC 2606 |
| Domain, URL | `.example` | RFC 2606 |
| IPv4 | `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` | RFC 5737 |
| IPv6 | `2001:db8::/32` | RFC 3849 |
| Phone | 555-0100 to 555-0199 | North American Numbering Plan |

## Develop

`workspace.blood` pins Blood 0.0.25. Run everything, including an install into a new project outside this workspace, with:

```sh
scripts/verify.sh
```

MIT licensed. See [LICENSE](LICENSE), and [SKILL.md](SKILL.md) for coding agents.

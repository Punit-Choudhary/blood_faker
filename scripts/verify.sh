#!/bin/sh
# Checks, lints and tests this workspace, then installs the package from a tagged Git repository
# into a new project outside it, and builds and runs the README's code there.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/verify.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)

cd "$root"
blood --version
blood check
blood lint
blood test
blood test --seeds 0:500
blood test --fuzz 2000 > "$tmp/fuzz.txt" || { cat "$tmp/fuzz.txt"; exit 1; }
tail -1 "$tmp/fuzz.txt"
blood run examples.main > /dev/null

echo "== the built command matches the development run"
blood build blood_faker.cli.main -o "$tmp/faker"
for kind in person address company money lorem date; do
    "$tmp/faker" -s 9 -n 200 "$kind" > "$tmp/built"
    blood run blood_faker.cli.main -- -s 9 -n 200 "$kind" > "$tmp/dev"
    [ "$(wc -l < "$tmp/built")" -eq 200 ]
    cmp "$tmp/built" "$tmp/dev"
    "$tmp/faker" -s 9 -n 200 -f csv "$kind" > "$tmp/built"
    blood run blood_faker.cli.main -- -s 9 -n 200 -f csv "$kind" > "$tmp/dev"
    [ "$(wc -l < "$tmp/built")" -eq 201 ]
    cmp "$tmp/built" "$tmp/dev"
done
status=0
"$tmp/faker" -f csv --from 2024-01-02 --to 2024-01-01 date > "$tmp/built" 2> "$tmp/err" || status=$?
[ "$status" -eq 2 ]
[ ! -s "$tmp/built" ]
grep -q 'from 2024-01-02 is after --to 2024-01-01' "$tmp/err"

echo "== install into a separate project"
mkdir "$tmp/blood_faker"
cp -R ./*.blood cli examples README.md LICENSE SKILL.md "$tmp/blood_faker/"
cd "$tmp/blood_faker"
git init -q
git add -A
git -c user.name=verify -c user.email=verify@example.com -c commit.gpgsign=false commit -qm snapshot
git -c tag.gpgsign=false tag v0.2.1
cd "$tmp"
blood new app
cd app
blood pkg add "file://$tmp/blood_faker" --tag v0.2.1
awk '/^```rust$/ { on = 1; next } /^```$/ { on = 0 } on' "$root/README.md" > main.blood
blood check
blood test
blood run | tee "$tmp/run1"
blood run > "$tmp/run2"
cmp "$tmp/run1" "$tmp/run2"
grep -q '^Nadia Fernandes ' "$tmp/run1"
echo "verify: all passed"

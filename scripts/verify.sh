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
for kind in person address company money lorem date timestamp uuid email url ipv4; do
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

echo "== the README's two tables load into SQLite, and every order has its customer"
users=id,full_name,email,city,signup=date:2024-01-01..2024-12-31
orders=id,customer_id=customer.id,customer_email=customer.email,qty=int:1..5,status=pick:paid/shipped
{
    echo "CREATE TABLE users (id bigint PRIMARY KEY, full_name text, email text UNIQUE, city text, signup date);"
    echo "CREATE TABLE orders (id bigint PRIMARY KEY, customer_id bigint REFERENCES users (id), customer_email text, qty int, status text);"
    "$tmp/faker" -s 42 -n 1000 -f sql --table users --fields "$users"
    "$tmp/faker" -s 7 -n 5000 -f sql --table orders --parent customer=42:1000 --fields "$orders"
    echo "SELECT count(*) FROM orders o JOIN users u ON u.id = o.customer_id AND u.email = o.customer_email;"
} > "$tmp/tables.sql"
if command -v sqlite3 > /dev/null; then
    [ "$(sqlite3 -bail "$tmp/db" < "$tmp/tables.sql")" = 5000 ]
else
    echo "skipped: sqlite3 isn't installed"
fi
# Set PSQL to a command that reaches an empty Postgres database to try it there too.
if [ -n "${PSQL:-}" ]; then
    [ "$($PSQL -qtAX -v ON_ERROR_STOP=1 < "$tmp/tables.sql")" = 5000 ]
else
    echo "skipped: PSQL isn't set"
fi

echo "== install into a separate project"
mkdir "$tmp/blood_faker"
cp -R ./*.blood cli examples README.md LICENSE SKILL.md "$tmp/blood_faker/"
cd "$tmp/blood_faker"
git init -q
git add -A
git -c user.name=verify -c user.email=verify@example.com -c commit.gpgsign=false commit -qm snapshot
git -c tag.gpgsign=false tag v0.3.0
cd "$tmp"
blood new app
cd app
blood pkg add "file://$tmp/blood_faker" --tag v0.3.0
awk '/^```rust$/ { on = 1; next } /^```$/ { on = 0 } on' "$root/README.md" > main.blood
blood check
blood test
blood run | tee "$tmp/run1"
blood run > "$tmp/run2"
cmp "$tmp/run1" "$tmp/run2"
grep -q '^Nadia Fernandes ' "$tmp/run1"
echo "verify: all passed"

#!/usr/bin/env bash
# Bisect the Bring Back fs.permission_denied in projection_roundtrip_matrix on the fleet runner.
set -u
T="projection_roundtrip_matrix::a_second_bring_back_takes_the_later_edits"
GOOD=a82be111c162
cp "$0" /tmp/step.sh 2>/dev/null || true
git log -1 --format='runner head %h' ; git rev-parse --is-shallow-repository
if ! git cat-file -e "$GOOD^{commit}" 2>/dev/null; then
  echo "no $GOOD; fetching history"; timeout 600 git fetch -q --unshallow origin feat-cmux-next 2>&1 | tail -2 || timeout 600 git fetch -q origin feat-cmux-next 2>&1 | tail -2
fi
git cat-file -e "$GOOD^{commit}" || { echo "NO HISTORY"; exit 0; }
BAD=$(git rev-parse HEAD^)
cat > /tmp/step <<'S'
#!/usr/bin/env bash
cd cmux-tui
# before #56928 each tests/ file was its own binary; after, one "it" binary
if grep -q 'name = "it"' crates/cmux-tui/Cargo.toml; then TGT=(--test it projection_roundtrip_matrix::a_second_bring_back_takes_the_later_edits); else TGT=(--test projection_roundtrip_matrix a_second_bring_back_takes_the_later_edits); fi
out=$(timeout 1200 cargo test -q -p cmux-tui "${TGT[@]}" -- --nocapture 2>&1)
if echo "$out" | grep -q "test result: ok. 1 passed"; then echo "STEP $(git log -1 --format=%h) good"; exit 0; fi
if echo "$out" | grep -q "permission_denied"; then echo "STEP $(git log -1 --format=%h) bad"; exit 1; fi
echo "STEP $(git log -1 --format=%h) skip"; echo "$out" | grep -E "^error|panicked" | head -3; exit 125
S
chmod +x /tmp/step
git bisect start "$BAD" "$GOOD" >/dev/null
git bisect run /tmp/step 2>&1 | grep -E "^STEP|is the first bad commit|^commit |^    |^error|panicked" | head -80
git bisect log | tail -20
git bisect reset >/dev/null 2>&1

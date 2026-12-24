#!/usr/bin/env bash
# Teste funcional: gera o .zprofile-auto a partir de um projeto de exemplo, numa
# home temporária, carrega no zsh e executa o atalho. Não toca na sua home.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { echo "✗ $*" >&2; exit 1; }
for cmd in zsh yq git; do command -v "$cmd" >/dev/null || fail "instale o $cmd"; done

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

while IFS= read -r file; do
  bash -n "$ROOT/$file" || fail "sintaxe: $file"
done < <(git -C "$ROOT" ls-files '*.sh')
echo "✓ sintaxe"

# Cópia do repositório: a geração grava dentro da pasta do script.
mkdir -p "$T/Projects/zsh-map" "$T/Projects/demo"
git -C "$ROOT" ls-files -z | (cd "$ROOT" && xargs -0 cp --parents -t "$T/Projects/zsh-map/")
cat >"$T/Projects/demo/zshmap.yml" <<'EOF'
project:
  name: demo
  shortcuts:
    - name: demo-ola
      path: .
      commands:
        - echo 'ola do atalho'
      type: docker
      show_output: true
EOF
printf 'projects:\n  dir: "~/Projects"\n' >"$T/.zshmap.yml"
touch "$T/.zshrc"

HOME="$T" bash -c 'source "$1" --functions-only
  validate_duplicate_shortcuts && generate_zprofile_auto' _ "$T/Projects/zsh-map/zsh-map.sh" \
  >"$T/gen.log" 2>&1 </dev/null || { cat "$T/gen.log"; fail "geração"; }
[[ -e "$T/.zprofile-auto" ]] || fail ".zprofile-auto não foi criado"
grep -q "source ~/.zprofile-auto" "$T/.zshrc" || fail ".zshrc sem o source"
echo "✓ geração do .zprofile-auto"

out="$(HOME="$T" zsh -f -c 'source ~/.zprofile-auto && demo-ola' 2>&1)" || { echo "$out"; fail "atalho"; }
[[ "$out" == *"ola do atalho"* ]] || { echo "$out"; fail "o atalho não executou"; }
echo "✓ atalho do projeto executa no zsh"

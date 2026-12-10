#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
ctx=kind-gitless-meetup
export KUBECONFIG="$HOME/.kube/kind-gitless-meetup"
repo=gitless/demo
host=localhost:5001
pull=registry.gitless-registry.svc.cluster.local:5000
work=$(mktemp -d)
pf=''
trap 'if [ -n "$pf" ]; then kill "$pf" 2>/dev/null || true; fi; rm -rf "$work"' EXIT

k() { kubectl --context "$ctx" "$@"; }
f() { flux --context "$ctx" "$@"; }

publish() {
  local version=$1 dir="$work/$1"
  mkdir -p "$dir"
  cp app/kustomization.yaml "$dir/"
  sed "s/DEMO_RELEASE/$version/" app/deployment.yaml > "$dir/deployment.yaml"
  f push artifact "oci://$host/$repo:$version" --path="$dir" \
    --source="$source_url" --revision="$version.ci-demo@sha1:$revision" \
    --insecure-registry >&2
  curl -fsSI \
    -H 'Accept: application/vnd.oci.image.manifest.v1+json' \
    "http://$host/v2/$repo/manifests/$version" |
    awk 'tolower($1) == "docker-content-digest:" {gsub(/\r/, "", $2); print $2}'
}

release() {
  local digest=$1 expected=$2 observed actual
  [[ $digest =~ ^sha256:[a-f0-9]{64}$ ]] || { echo 'Invalid registry digest' >&2; return 1; }

  k apply -f - <<YAML
apiVersion: source.toolkit.fluxcd.io/v1
kind: OCIRepository
metadata:
  name: demo
  namespace: flux-system
spec:
  interval: 1m
  url: oci://$pull/$repo
  insecure: true
  ref:
    digest: $digest
---
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: demo
  namespace: flux-system
spec:
  interval: 1m
  path: ./
  prune: true
  wait: true
  timeout: 2m
  sourceRef:
    kind: OCIRepository
    name: demo
YAML

  f reconcile source oci demo --namespace flux-system --timeout=2m
  f reconcile kustomization demo --namespace flux-system --timeout=3m
  k -n gitless-demo rollout status deployment/demo --timeout=2m
  observed=$(k -n flux-system get kustomization demo -o 'jsonpath={.status.lastAppliedRevision}')
  actual=$(k -n gitless-demo exec deploy/demo -- cat /tmp/version)
  [[ "$observed" == *"$digest" ]] || { echo "Unexpected Flux revision: $observed" >&2; return 1; }
  [[ "$actual" == "$expected" ]] || { echo "Expected $expected, got $actual" >&2; return 1; }
  printf 'Verified %s at %s\n' "$actual" "$digest"
}

for tool in git docker kind kubectl flux curl awk sed; do
  command -v "$tool" >/dev/null || { echo "Missing prerequisite: $tool" >&2; exit 1; }
done
docker info >/dev/null
source_url=$(git config --get remote.origin.url)
case "$source_url" in
  https://github.com/*|git@github.com:*) ;;
  *) echo 'Use a GitHub checkout with a standard origin URL.' >&2; exit 1 ;;
esac
revision=$(git rev-parse HEAD)
if kind get clusters | grep -Fxq gitless-meetup; then
  echo 'A gitless-meetup cluster already exists. Use a fresh demo cluster.' >&2
  exit 1
fi
if curl -fsS --max-time 2 "http://$host/v2/" >/dev/null 2>&1; then
  echo 'Port 5001 already has a registry. Stop it before starting the demo.' >&2
  exit 1
fi
mkdir -p "$HOME/.kube"
kind create cluster --name gitless-meetup --kubeconfig "$KUBECONFIG" --wait 2m
f install --components=source-controller,kustomize-controller
k apply -f cluster/registry.yaml
k -n gitless-registry rollout status deployment/registry --timeout=2m
k create namespace gitless-demo
k -n gitless-registry port-forward --address 127.0.0.1 svc/registry 5001:5000 >"$work/port-forward.log" 2>&1 &
pf=$!
for attempt in 1 2 3 4 5 6 7 8 9 10; do
  kill -0 "$pf" || { cat "$work/port-forward.log" >&2; exit 1; }
  if curl -fsS "http://$host/v2/" >/dev/null 2>&1; then break; fi
  sleep 1
done
curl -fsS "http://$host/v2/" >/dev/null
v1=$(publish v1)
release "$v1" v1
v2=$(publish v2)
[[ "$v1" != "$v2" ]] || { echo 'The two artifacts unexpectedly have the same digest' >&2; exit 1; }
release "$v2" v2
release "$v1" v1
echo 'Deploy, upgrade and digest rollback verified.'

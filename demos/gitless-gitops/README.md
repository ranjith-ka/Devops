# Gitless GitOps: Keep Git, Deploy from OCI

A 20-minute meetup demo: Git holds the reviewed manifests. A CI-style packaging step publishes them as OCI artifacts. Flux pulls a version by digest and continuously reconciles it. Deploy v1, upgrade to v2, then roll back to the original v1 digest.

```text
Git (review) -> package/push (CI role) -> OCI registry -> Flux -> Kubernetes
                                                        ^
                                     desired digest ---+
```

## Run the rehearsal

Prerequisites: a GitHub checkout with an origin remote, Docker engine (Colima works if Docker can reach it), kind, kubectl, and a current Flux CLI supporting OCIRepository v1. Allow public image downloads and keep local port 5001 free.

From this folder:

```bash
bash demo.sh
```

The script creates a disposable kind cluster named `gitless-meetup`. It uses a separate kubeconfig at `~/.kube/kind-gitless-meetup` and leaves your default kubeconfig alone. All Kubernetes and Flux commands explicitly target `kind-gitless-meetup`; it refuses to reuse an existing cluster with that name. The script models a CI publish from your machine. It pushes only to a loopback port-forward to the demo registry. Flux pulls from that same registry over its in-cluster Service. GitHub credentials are not needed by the cluster. The script verifies both Flux's applied digest and the app's reported version at each step.

Expected checkpoints:

```text
Verified v1 at sha256:<digest A>
Verified v2 at sha256:<digest B>
Verified v1 at sha256:<same digest A>
```

Show the resulting source, reconciler, and workload:

```bash
export KUBECONFIG="$HOME/.kube/kind-gitless-meetup"
flux --context kind-gitless-meetup -n flux-system get sources oci
flux --context kind-gitless-meetup -n flux-system get kustomizations
kubectl --context kind-gitless-meetup -n gitless-demo get pods
```

Clean up after rehearsal: `kind delete cluster --name gitless-meetup --kubeconfig "$HOME/.kube/kind-gitless-meetup"`. This deletes only the named demo cluster and its ephemeral artifacts.

## Speaker notes

- **0–4 min: What changed.** The Git review process stays. The cluster's pull source moves from a Git endpoint to an OCI registry. The artifact here contains manifests, not the app's container image.
- **4–14 min: Demo.** Point out the published digest, the Flux revision, and the app version at each step. Roll back by changing desired state to the old digest; don't run `kubectl rollout undo`, which Flux could overwrite.
- **14–20 min: When I'd use it.** Registry-only egress can simplify cluster access. The trade-off is that registry availability, artifact retention, and release metadata now matter for reconciliation and rollback. Digest pinning identifies bytes; it does not prove who built them. In production, use authenticated TLS, verified signatures, protected digest promotion, and retention for rollback artifacts. The open HTTP registry and direct apply are local demo shortcuts.
- **If the network fails:** use the diagram and three expected checkpoints above. Don't present expected output as a live run.

Official references: [Flux OCIRepository](https://fluxcd.io/flux/components/source/ocirepositories/), [Flux Kustomization](https://fluxcd.io/flux/components/kustomize/kustomizations/), and [Flux CLI artifact push](https://fluxcd.io/flux/cmd/flux_push_artifact/).

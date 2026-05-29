#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:-pactfoundation/pact-broker}"

if ! command -v skopeo >/dev/null 2>&1; then
  echo "Error: skopeo is required but not installed." >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required but not installed." >&2
  exit 1
fi

get_tag_type() {
  local image="$1"
  local tag="$2"
  local raw media_type

  if ! raw="$(skopeo inspect --raw "docker://${image}:${tag}" 2>/dev/null)"; then
    echo "unknown"
    return
  fi

  media_type="$(jq -r '.mediaType // ""' <<<"$raw")"

  case "$media_type" in
    application/vnd.docker.distribution.manifest.list.v2+json|application/vnd.oci.image.index.v1+json)
      if ! jq -e '.manifests | type == "array"' >/dev/null <<<"$raw"; then
        echo "unknown"
        return
      fi

      local archs
      archs="$(jq -r '.manifests[].platform.architecture // empty' <<<"$raw" | sort -u)"
      if grep -qx 'amd64' <<<"$archs" && grep -qx 'arm64' <<<"$archs"; then
        echo "both"
      elif grep -qx 'amd64' <<<"$archs"; then
        echo "amd64_only"
      else
        echo "other"
      fi
      ;;
    *)
      local arch
      arch="$(skopeo inspect "docker://${image}:${tag}" 2>/dev/null | jq -r '.Architecture // ""')"
      if [[ "$arch" == "amd64" ]]; then
        echo "amd64_only"
      elif [[ "$arch" == "arm64" ]]; then
        echo "arm64_only"
      else
        echo "other"
      fi
      ;;
  esac
}

echo "Scanning tags for ${IMAGE} (newest to oldest by version sort)..." >&2

if ! tags_json="$(skopeo list-tags "docker://${IMAGE}" 2>/dev/null)"; then
  echo "Error: failed to list tags for ${IMAGE}" >&2
  exit 1
fi

mapfile -t tags < <(jq -r '.Tags[] | select(test("^[0-9]"))' <<<"$tags_json" | sort -Vr)

if [[ ${#tags[@]} -eq 0 ]]; then
  echo "No version-like tags found for ${IMAGE}" >&2
  exit 1
fi

for tag in "${tags[@]}"; do
  result="$(get_tag_type "$IMAGE" "$tag")"

  if [[ "$result" == "both" ]]; then
    echo "$tag"
    continue
  fi

  if [[ "$result" == "amd64_only" ]]; then
    echo "Stopped at first amd64-only tag: $tag" >&2
    break
  fi
done

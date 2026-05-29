# temp

## Find latest multi-arch Pact Broker tags

Use `./scripts/find_multiarch_tags.sh` to list tags that include **both** `amd64` and `arm64`, scanning from newest to oldest.

The script stops when it reaches the first tag that is `amd64`-only.

### Requirements
- `skopeo`
- `jq`

### Usage
```bash
./scripts/find_multiarch_tags.sh
```

Or pass another image:
```bash
./scripts/find_multiarch_tags.sh pactfoundation/pact-broker
```

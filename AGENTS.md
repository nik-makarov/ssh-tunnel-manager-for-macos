# Repository rules

## Language

Write all repository content in English, including documentation, UI text, code
comments, identifiers, file names, configuration examples, tests and commit messages.

## Configuration compatibility

- Every change must keep configuration files from previous releases readable and
  preserve the behavior of existing tunnel settings.
- Extend the JSON format with optional fields. When a field is absent, use the
  behavior of the version that preceded it. Accept unknown fields when decoding.
- Keep existing keys, types and meanings stable. If the representation must
  change, support the old format and migrate it without losing user settings.
- When changing the format, test against a fixture from the previous version.
  Cover missing optional fields, unknown fields and a load/save round trip.

## Dependencies

Keep dependencies to a minimum. Prefer the Swift standard library, macOS
frameworks and tools already used by the project. Add a third-party dependency
only when the existing tools cannot reasonably meet a concrete requirement.
Explain that requirement when introducing the dependency.

## Docker images

Publish Docker images exclusively through repository CI/CD pipelines. Local
builds are permitted for validation. Never publish an image from a local
session, including via `docker push`, `docker buildx --push` or a Makefile target.

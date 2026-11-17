# Repository workflow

Create a commit whenever a reasonably sized feature or coherent change is complete. This is an ongoing user instruction.

- Keep each commit focused on one purpose and include the related documentation or checks needed to make it usable.
- Review the working tree and diff before staging. Stage the intended files explicitly and preserve unrelated work.
- Run checks appropriate to the change before committing. Record meaningful verification limits in the commit body when relevant.
- Use Conventional Commits with a concise, imperative subject, such as `feat: add controller navigation` or `docs: clarify save recovery`.
- Commit completed work as you go and report the resulting commit identifiers. Push when the user authorises it.
- Keep generated caches, build outputs, signing keys and credentials out of commits.

# Contributing

Bug reports and ideas are welcome as issues.

The code is source available, not open source: please read `LICENSE` before
you use any of it. Changes can be proposed as pull requests. For larger ones,
open an issue first.

1. `flutter pub get`, then `npm install` once for the Git hooks.
2. Keep to the structure described in the README. Icons come from
   `store/make_icons.py`.
3. Add a test for new behaviour, and a migration for schema changes.
4. `flutter test` must pass.

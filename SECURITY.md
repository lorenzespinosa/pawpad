# Security

Pawpad has a permission that lets it see and change clicks and key presses, so please report security problems privately.

## Report a problem

Use [Report a vulnerability](https://github.com/lorenzespinosa/pawpad/security/advisories/new) and don't open a public issue. Include:

- the version of Pawpad and of macOS
- what someone could do with the problem
- the steps to see it happen

I'll reply there, and I'll credit you in the release notes if you'd like that.

## Which versions get fixes

Only the [latest release](https://github.com/lorenzespinosa/pawpad/releases/latest).

## Is my download the real one?

Only download Pawpad from this repository. Each file on the release page shows its SHA-256 checksum. To compare it with your copy:

```bash
shasum -a 256 ~/Downloads/Pawpad-*.dmg
```

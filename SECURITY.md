# Security Policy

## Supported versions

| Version | Supported |
| --- | --- |
| 3.1.x | Yes |
| 3.0.x | No |
| < 3.0 | No |

## Reporting a vulnerability

Do not open a public issue for a security problem. Use the private vulnerability reporting form in the repository Security tab, or contact the maintainers directly through GitHub.

Include these details when possible:

- A description of the issue and its impact
- The affected file, version, or commit
- Steps to reproduce the issue
- A proof of concept or sample input
- Any configuration needed to trigger it

You can expect an acknowledgment within 48 hours, an assessment after that, and a coordinated disclosure once a fix is ready.

## Data handling

Omni is offline first:

- Health data is stored on the device in local storage.
- Data leaves the device only when the user exports a file, starts a LAN sync, or connects a cloud backup or AI provider.
- Backup and sync files are user initiated.

## Release guidance

- Sign release builds and keep keystores out of version control.
- Review requested Android permissions before you publish a build.
- Update dependencies with `flutter pub upgrade` and review the changes.

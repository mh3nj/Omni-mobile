# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 2.0.x   | :white_check_mark: |
| < 2.0   | :x:                |

## Reporting a Vulnerability

If you discover a security vulnerability within Omni, please send an email to [INSERT EMAIL]. All security vulnerabilities will be promptly addressed.

**Please do not report security vulnerabilities through public GitHub issues.**

### What to include

When reporting a vulnerability, please include:

- Type of issue (e.g., buffer overflow, SQL injection, cross-site scripting, etc.)
- Full paths of source file(s) related to the manifestation of the issue
- The location of the affected source code (tag/branch/commit or direct URL)
- Any special configuration required to reproduce the issue
- Step-by-step instructions to reproduce the issue
- Proof-of-concept or exploit code (if possible)
- Impact of the issue, including how an attacker might exploit it

### What to expect

- **Acknowledgment**: We will acknowledge receipt of your vulnerability report within 48 hours.
- **Assessment**: We will investigate and validate the reported vulnerability.
- **Resolution**: We will work on a fix and coordinate disclosure with you.
- **Disclosure**: We will publicly disclose the vulnerability after a fix is available.

## Security Best Practices

When using Omni in production:

1. **Keep dependencies updated**: Run `flutter pub upgrade` regularly
2. **Use latest version**: Always use the latest stable release
3. **Review permissions**: Ensure the app only requests necessary permissions
4. **Secure storage**: Use secure storage for sensitive data when possible
5. **Code signing**: Sign release builds for distribution

## Data Privacy

Omni is designed as an **offline-first** application:

- All health data is stored locally on the device
- No data is sent to external servers by default
- Users have full control over their data
- Backup features are user-initiated

## Contact

- **Security Team**: [INSERT EMAIL]
- **GitHub Issues**: For non-security related issues only

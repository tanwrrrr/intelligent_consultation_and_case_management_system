# intelligent_consultation_and_case_management_system

Intelligent Consultation & Case Management System

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Production HTTPS

Provision a certificate for the public hostname and make the full chain and
private key available as `fullchain.pem` and `privkey.pem` under
`/etc/nginx/tls/uniconsult/`. Run `bash scripts/deploy_rds.sh <public-hostname>`
on the server. Nginx serves the portal and API on port 443 and redirects port 80
to HTTPS.

For Android and desktop release builds, pass
`--dart-define=PROD_API_URL=https://<public-hostname>/api` using the same
hostname as the certificate. Release web builds use the page's HTTPS origin.
For development on an Android emulator, pass
`--dart-define=USE_PHYSICAL_DEVICE=false`.

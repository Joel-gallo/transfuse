# Changelog

## 2026-12-29

Transfuse 0.2.0 adds Bruno. Everything else under Added came with 0.1.0.

### Added

- **0.2.0:** Bruno collections can be imported, in the YAML and the older `.bru` format. Environment values are filled in, and a collection with several environments asks which one to use.
- Transfuse 0.1.0, the first version. Send a request with a method, address, headers and body, and read the reply with its status, time and size. JSON replies are laid out and coloured.
- Requests are kept as `.http` files in `~/Transfuse`, without an account.
- Postman collections can be imported, and the app lists anything that needs a look.
- It runs on the Mac, and as a beta on Windows and Linux.

### Fixed

- **0.2.0:** Importing a collection with empty variables no longer drops them without a word. `{{host}}/users` used to become `/users`. The name now stays in the request and is listed as something to fill in. Bruno's Postman export writes its environment variables this way.

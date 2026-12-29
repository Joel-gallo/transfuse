# Changelog

## 2026-12-29

### Added

- Transfuse 0.1.0, the first version. Send a request with a method, address, headers and body, and read the reply with its status, time and size. JSON replies are laid out and coloured.
- Requests are kept as `.http` files in `~/Transfuse`, without an account.
- Postman collections can be imported, and the app lists anything that needs a look.
- It runs on the Mac, and as a beta on Windows and Linux.

### Fixed

- Importing a collection with empty variables no longer drops them without a word. `{{host}}/users` used to become `/users`. The name now stays in the request and is listed as something to fill in. Bruno's Postman export writes its environment variables this way.

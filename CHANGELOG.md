# Changelog

## 2026-12-29

Transfuse 0.2.0 adds Bruno, 0.3.0 adds MCP, and 0.4.0 adds Postman backups and Intel Macs. Everything else under Added came with 0.1.0.

### Added

- **0.4.0:** A whole Postman backup can be imported at once. Pick the zip that Postman emails you from Export Data. Every collection comes across, and environment values are filled in from the environment you choose. Before, you had to export and import each collection by itself.
- **0.4.0:** A download for Intel Macs, as a beta. Before, the Mac app only ran on Apple silicon.
- **0.3.0:** AI tools such as Claude Code and Cursor can use Transfuse through MCP. They can list, read, send and save requests. Values of sign-in headers are hidden from them.
- **0.2.0:** Bruno collections can be imported, in the YAML and the older `.bru` format. Environment values are filled in, and a collection with several environments asks which one to use.
- Transfuse 0.1.0, the first version. Send a request with a method, address, headers and body, and read the reply with its status, time and size. JSON replies are laid out and coloured.
- Requests are kept as `.http` files in `~/Transfuse`, without an account.
- Postman collections can be imported, and the app lists anything that needs a look.
- It runs on the Mac, and as a beta on Windows and Linux.

### Changed

- Transfuse is now open source under the MIT License, including the versions already released. Before, larger companies needed a paid license.

### Fixed

- **0.4.0:** The list of methods now highlights the one under the mouse, works with the arrow keys and Return, and closes when you click an empty part of the window.
- **0.2.0:** Importing a collection with empty variables no longer drops them without a word. `{{host}}/users` used to become `/users`. The name now stays in the request and is listed as something to fill in. Bruno's Postman export writes its environment variables this way.

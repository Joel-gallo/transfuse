# Transfuse

A 1.98 MB API client for Mac, Windows and Linux. It imports your Postman and Bruno collections and OpenAPI files, and needs no account. Written in [Blood](https://blood-lang.org).

[Website](https://transfuseapp.com) · [Docs](https://transfuseapp.com/docs/) · [Changelog](CHANGELOG.md)

> **Transfuse is new.** Version 0.1.0 came out in December 2026, and it's built with Blood, a language that is still in early development. Expect some bugs, and keep a backup of requests you can't lose. Your requests are sent by your system's own `curl`, and WebSockets and encrypted gRPC calls use other parts of your system for the connection. Blood's own encryption isn't used.

[![Watch the 21-second film](docs/film.jpg)](docs/film.mp4)

[Watch the 21-second film](docs/film.mp4)

## Download

Get it from [the website](https://transfuseapp.com/download/), which also says how to install and remove it, or from [Releases](https://github.com/s-kris/transfuse/releases).

- **Mac:** Apple silicon, macOS 15 or later.
- **Windows (beta):** Windows 10 or 11, x64.
- **Linux (beta):** x64, on Ubuntu 24.04, Debian 13 or newer, or another system with glibc 2.38 or newer.

The app isn't signed, so your Mac or Windows stops it the first time. On a Mac, try to open it once, then go to System Settings, Privacy & Security, and choose Open Anyway. On Windows, choose More info, then Run anyway.

![The window, showing a reply from the GitHub API](docs/mac.png)

## What it does

- **Requests:** sends [queries, forms and files](https://transfuseapp.com/docs/requests/), [GraphQL](https://transfuseapp.com/docs/graphql/), [gRPC](https://transfuseapp.com/docs/grpc/) and [WebSockets](https://transfuseapp.com/docs/websockets/), and shows [event streams](https://transfuseapp.com/docs/event-streams/) live.
- **Import:** brings in [Postman](https://transfuseapp.com/docs/import-postman/) and [Bruno](https://transfuseapp.com/docs/import-bruno/) collections, [OpenAPI and Swagger files](https://transfuseapp.com/docs/import-openapi/) and [curl commands](https://transfuseapp.com/docs/curl/).
- **Your files:** keeps each request as a `.http` file in `~/Transfuse`, or in [a folder you share with git](https://transfuseapp.com/docs/settings/#use-another-folder). It can also [share a request or a folder as one file](https://transfuseapp.com/docs/share-requests/), which Postman can open too.
- **Sign-ins:** [bearer token, Basic, Digest, NTLM, AWS signature and OAuth 2.0](https://transfuseapp.com/docs/sign-ins/), with [environments](https://transfuseapp.com/docs/environments/) for local and production.
- **Tests:** [checks](https://transfuseapp.com/docs/checks/) replies without scripts, [uses values from one reply](https://transfuseapp.com/docs/values/) in the next request, and [runs whole folders](https://transfuseapp.com/docs/folders/), also with a CSV or JSON file.
- **Command line:** [`transfuse run`](https://transfuseapp.com/docs/command-line/) works in a terminal, CI or cron.
- **Mock server:** [answers in place of your API](https://transfuseapp.com/docs/mock-server/) with example replies.
- **AI tools:** Claude Code, Cursor and others can [send your saved requests](https://transfuseapp.com/docs/ai-tools/) through MCP.
- **Network:** [cookies, a proxy and client certificates](https://transfuseapp.com/docs/settings/#cookies).

It has no sync and no test scripts. [The limits](https://transfuseapp.com/docs/limits/) are in the docs too.

The docs describe the newest release. [docs/guide.md](docs/guide.md) has the same text for the code you are looking at.

## Privacy

There is no account and no tracking. The app goes online only for requests that you or your AI tools send, for the sign-ins you set up, and for a daily [update check](https://transfuseapp.com/docs/updates/) that you can turn off. The check reports how many requests were sent, and nothing about them.

Your requests are plain text files, and so are the tokens and passwords you type into them.

## Size and memory

Postman 12.42.3 and Transfuse, on the same machine for each system. The sizes are from Transfuse 0.20.0 and the memory is from 0.1.0, from 29 to 31 December 2026.

| | Transfuse | Postman |
|---|---|---|
| **Mac**, installed | 1.98 MB | 502 MB |
| **Mac**, memory when idle | 59 MB | about 400 MB |
| **Windows**, installed | 2.6 MB | 583 MB |
| **Windows**, memory when idle | 82 MB | 361 MB |
| **Linux**, installed | 5.3 MB | 580 MB |
| **Linux**, memory when idle | 162 MB | 556 MB |

- Postman was on its first screen, before any request. It also does far more than Transfuse, and that is part of the difference.
- Most of Transfuse's memory is the window's own pixels, so a larger window uses more.
- The Mac is a real one with a Retina screen. Windows and Linux ran on GitHub's machines, which have no graphics card and draw in software. Both apps use more memory that way.
- On Linux, 2.9 MB of the app is `wgpu-native`, the graphics library that Blood's windows need there.
- Memory is the "Footprint" on the Mac, the private working set on Windows and the proportional set size on Linux.

## Build it yourself

The app's own code is Blood. [How it is made](docs/guide.md#how-it-is-made) lists the parts that are not, and [Build and test](docs/guide.md#build-and-test) has the steps.

## License

Transfuse is open source under the [MIT License](LICENSE.md). Anyone can use, change, share and sell it, including companies of any size. Keep the copyright and license text with any copy.

If you want to send a change, please open an issue first.

## Notices

The downloads contain other people's work, listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Transfuse isn't connected to Postman or to the makers of Blood. Postman is a trademark of Postman, Inc.

// An encrypted connection that speaks HTTP/2, for gRPC on Windows. The app starts itself again for it, see src/pipe.blood.
// Windows does the encryption and checks the certificate. PowerShell, which carries WebSockets, can't ask for HTTP/2.
#define SECURITY_WIN32
#define SCHANNEL_USE_BLACKLISTS
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <winternl.h>
#include <security.h>
#include <schannel.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>

#define ASK (ISC_REQ_SEQUENCE_DETECT | ISC_REQ_REPLAY_DETECT | ISC_REQ_CONFIDENTIALITY | ISC_REQ_EXTENDED_ERROR | ISC_REQ_ALLOCATE_MEMORY | ISC_REQ_STREAM)

static SOCKET line;
static CredHandle cred;
static CtxtHandle ctx;
static SecPkgContext_StreamSizes sizes;
static wchar_t name[256];
// Windows can encrypt and decrypt at the same time, but not while the keys change.
static CRITICAL_SECTION sending;

static int stop(const char *kind, long code) {
    char text[128];
    int n = snprintf(text, sizeof text, "%s (%08lx)\n", kind, (unsigned long)code);
    DWORD done;
    WriteFile(GetStdHandle(STD_ERROR_HANDLE), text, (DWORD)n, &done, NULL);
    return 1;
}

// The words are those that src/pipe.blood looks for.
static int refuse(SECURITY_STATUS s) {
    switch (s) {
        case SEC_E_CERT_EXPIRED: case CERT_E_EXPIRED: return stop("certificate: expired", s);
        case SEC_E_WRONG_PRINCIPAL: case CERT_E_CN_NO_MATCH: return stop("certificate: name mismatch", s);
        case CRYPT_E_REVOKED: return stop("certificate: revoked", s);
        case SEC_E_UNTRUSTED_ROOT: case CERT_E_UNTRUSTEDROOT: case SEC_E_CERT_UNKNOWN: case CERT_E_CHAINING: case TRUST_E_CERT_SIGNATURE: case CERT_E_WRONG_USAGE:
            return stop("certificate: not trusted", s);
        case SEC_E_APPLICATION_PROTOCOL_MISMATCH: return stop("encryption: no http/2", s);
        default: return stop("encryption: failed", s);
    }
}

static bool send_all(const void *from, size_t n) {
    for (const char *p = from; n;) {
        int k = send(line, p, (int)n, 0);
        if (k <= 0) return false;
        p += k;
        n -= (size_t)k;
    }
    return true;
}

// One step of agreeing on the keys. Says how much of `in` is left over.
static SECURITY_STATUS step(bool first, char *in, unsigned long n, unsigned long *left) {
    // Asks for `h2`: the size of all lists, the kind of list, its size, and its one name.
    static unsigned char h2[] = { 9, 0, 0, 0, SecApplicationProtocolNegotiationExt_ALPN, 0, 0, 0, 3, 0, 2, 'h', '2' };
    SecBuffer ins[2] = { { n, SECBUFFER_TOKEN, in }, { 0, SECBUFFER_EMPTY, NULL } };
    if (first) ins[0] = (SecBuffer){ sizeof h2, SECBUFFER_APPLICATION_PROTOCOLS, h2 };
    SecBuffer outs[1] = { { 0, SECBUFFER_TOKEN, NULL } };
    SecBufferDesc from = { SECBUFFER_VERSION, first ? 1 : 2, ins }, to = { SECBUFFER_VERSION, 1, outs };
    DWORD got;
    SECURITY_STATUS s = InitializeSecurityContextW(&cred, first ? NULL : &ctx, name, ASK, 0, 0, &from, 0, first ? &ctx : NULL, &to, &got, NULL);
    if (outs[0].pvBuffer) {
        if (outs[0].cbBuffer && !send_all(outs[0].pvBuffer, outs[0].cbBuffer) && s >= 0) s = SEC_E_INTERNAL_ERROR;
        FreeContextBuffer(outs[0].pvBuffer);
    }
    *left = !first && ins[1].BufferType == SECBUFFER_EXTRA ? ins[1].cbBuffer : 0;
    return s;
}

static DWORD WINAPI up(void *unused) {
    static char block[65536];
    HANDLE in = GetStdHandle(STD_INPUT_HANDLE);
    DWORD room = sizes.cbMaximumMessage < 16384 ? sizes.cbMaximumMessage : 16384, n;
    while (ReadFile(in, block + sizes.cbHeader, room, &n, NULL) && n) {
        SecBuffer b[4] = {
            { sizes.cbHeader, SECBUFFER_STREAM_HEADER, block },
            { n, SECBUFFER_DATA, block + sizes.cbHeader },
            { sizes.cbTrailer, SECBUFFER_STREAM_TRAILER, block + sizes.cbHeader + n },
            { 0, SECBUFFER_EMPTY, NULL },
        };
        SecBufferDesc all = { SECBUFFER_VERSION, 4, b };
        EnterCriticalSection(&sending);
        bool ok = EncryptMessage(&ctx, 0, &all, 0) == SEC_E_OK && send_all(block, b[0].cbBuffer + b[1].cbBuffer + b[2].cbBuffer);
        LeaveCriticalSection(&sending);
        if (!ok) break;
    }
    // Nobody is left to talk to.
    ExitProcess(0);
}

int transfuse_window_pipe(const unsigned char *host, size_t host_n, unsigned port) {
    static char in[65536];
    unsigned long have = 0, left = 0;
    wchar_t number[8];
    WSADATA data;
    int length = MultiByteToWideChar(CP_UTF8, 0, (const char *)host, (int)host_n, name, 255);
    if (length <= 0 || WSAStartup(MAKEWORD(2, 2), &data)) return stop("failed", 0);
    name[length] = 0;
    swprintf(number, 8, L"%u", port);

    ADDRINFOW want = { .ai_socktype = SOCK_STREAM }, *list = NULL;
    if (GetAddrInfoW(name, number, &want, &list)) return stop("not known", WSAGetLastError());
    int why = 0;
    line = INVALID_SOCKET;
    for (ADDRINFOW *a = list; a && line == INVALID_SOCKET; a = a->ai_next) {
        line = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
        if (line == INVALID_SOCKET || !connect(line, a->ai_addr, (int)a->ai_addrlen)) continue;
        why = WSAGetLastError();
        closesocket(line);
        line = INVALID_SOCKET;
    }
    if (line == INVALID_SOCKET) return stop(why == WSAECONNREFUSED ? "refused" : "failed", why);
    BOOL now = TRUE;
    setsockopt(line, IPPROTO_TCP, TCP_NODELAY, (const char *)&now, sizeof now);

    // No list of versions, so Windows takes the best that it has.
    SCH_CREDENTIALS how = { .dwVersion = SCH_CREDENTIALS_VERSION, .dwFlags = SCH_USE_STRONG_CRYPTO | SCH_CRED_AUTO_CRED_VALIDATION | SCH_CRED_NO_DEFAULT_CREDS };
    wchar_t pack[] = UNISP_NAME_W;
    SECURITY_STATUS s = AcquireCredentialsHandleW(NULL, pack, SECPKG_CRED_OUTBOUND, NULL, &how, NULL, NULL, &cred, NULL);
    if (s != SEC_E_OK) return refuse(s);
    s = step(true, NULL, 0, &left);
    while (s == SEC_I_CONTINUE_NEEDED || s == SEC_E_INCOMPLETE_MESSAGE) {
        if (!have || s == SEC_E_INCOMPLETE_MESSAGE) {
            int n = have < sizeof in ? recv(line, in + have, (int)(sizeof in - have), 0) : 0;
            if (n <= 0) return stop("encryption: closed", WSAGetLastError());
            have += (unsigned long)n;
        }
        s = step(false, in, have, &left);
        // The server would like a certificate. This goes on without one.
        if (s == SEC_I_INCOMPLETE_CREDENTIALS) s = step(false, in, have, &left);
        if (s == SEC_E_INCOMPLETE_MESSAGE) continue;
        memmove(in, in + have - left, left);
        have = left;
    }
    if (s != SEC_E_OK) return refuse(s);
    SecPkgContext_ApplicationProtocol spoken;
    if (QueryContextAttributesW(&ctx, SECPKG_ATTR_APPLICATION_PROTOCOL, &spoken) != SEC_E_OK || spoken.ProtoNegoStatus != SecApplicationProtocolNegotiationStatus_Success)
        return stop("encryption: no http/2", 0);
    if (QueryContextAttributesW(&ctx, SECPKG_ATTR_STREAM_SIZES, &sizes) != SEC_E_OK) return stop("encryption: failed", 0);

    InitializeCriticalSection(&sending);
    CreateThread(NULL, 0, up, NULL, 0, NULL);
    HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    while (true) {
        SecBuffer b[4] = { { have, SECBUFFER_DATA, in }, { 0, SECBUFFER_EMPTY, NULL }, { 0, SECBUFFER_EMPTY, NULL }, { 0, SECBUFFER_EMPTY, NULL } };
        SecBufferDesc all = { SECBUFFER_VERSION, 4, b };
        s = have ? DecryptMessage(&ctx, &all, 0, NULL) : SEC_E_INCOMPLETE_MESSAGE;
        if (s == SEC_E_INCOMPLETE_MESSAGE) {
            int n = have < sizeof in ? recv(line, in + have, (int)(sizeof in - have), 0) : 0;
            if (n <= 0) return 0;
            have += (unsigned long)n;
            continue;
        }
        if (s != SEC_E_OK && s != SEC_I_RENEGOTIATE) return 0;
        SecBuffer *more = NULL;
        for (int i = 0; i < 4; i++) {
            DWORD done;
            if (b[i].BufferType == SECBUFFER_DATA && b[i].cbBuffer && !WriteFile(out, b[i].pvBuffer, b[i].cbBuffer, &done, NULL)) return 0;
            if (b[i].BufferType == SECBUFFER_EXTRA) more = &b[i];
        }
        left = more ? more->cbBuffer : 0;
        if (more) memmove(in, more->pvBuffer, left);
        have = left;
        if (s == SEC_I_RENEGOTIATE) {
            // TLS 1.3 sends tickets and new keys this way.
            EnterCriticalSection(&sending);
            s = step(false, in, have, &left);
            LeaveCriticalSection(&sending);
            if (s != SEC_E_OK && s != SEC_I_CONTINUE_NEEDED) return 0;
            memmove(in, in + have - left, left);
            have = left;
        }
    }
}

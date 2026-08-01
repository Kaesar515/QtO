# QtO AI Content Report Receiver Contract

**Contract version:** 1.0 draft
**Date:** 2026-07-31
**Implementation status:** Local client contract exists; no production receiver exists.
**Release status:** Blocked until every deployment gate in this document has evidence.

## 1. Purpose And Non-Goals

This document is the executable contract for the smallest acceptable QtO
AI-content report receiver. It supports a user-initiated report of one selected
assistant output and accountless deletion of that report.

The receiver is not:

- a cloud AI service;
- an analytics or telemetry endpoint;
- a general feedback form;
- a place to upload notes, attachments, images, audio, chat history, contacts,
  or device identifiers;
- permission to add background retries in the app;
- approved for deployment merely because the client compiles.

QtO must keep the report endpoint undefined in production builds until the
operator, host, region, domain, contacts, and operating process are approved.

## 2. Fixed Privacy And Product Invariants

An implementation is non-conforming if any invariant below is false.

1. A report is sent only after the user reviews the exact JSON and presses the
   explicit send confirmation.
2. The app never silently queues or retries a report.
3. Reporting is optional and is never required to use QtO.
4. Only the selected assistant output and the exact fields in section 5 leave
   the device.
5. No note, surrounding conversation, attachment, contact information,
   advertising identifier, installation identifier, hardware identifier, or
   local diagnostic is added by the client or server.
6. The request body is at most 65,536 bytes after UTF-8 encoding.
7. HTTPS is mandatory. Redirects are rejected by the client and server edge.
8. Raw report content is removed from active storage after 30 days or earlier
   after a valid user deletion request.
9. A deletion secret is never written to logs, notifications, analytics,
   reviewer records, or plaintext storage.
10. Reviewers use named accounts, phishing-resistant MFA where the identity
    provider supports it, and least-privilege roles.
11. Notifications and normal logs contain metadata only, never AI output or the
    user's comment.

## 3. Minimal Provider-Neutral Architecture

Use one small stateless API deployment, not multiple business microservices.
The infrastructure components are:

```text
QtO app
  -> HTTPS edge / WAF / request-size limit
  -> stateless report API
       -> metadata database
       -> encrypted raw-payload object storage
       -> KMS/HSM for envelope encryption and deletion-token MAC
  -> scheduled retention worker
  -> separate reviewer console/API protected by workforce OIDC + MFA
```

Required separation:

- The public API identity may create encrypted payload objects and report
  metadata, read only the metadata needed for idempotency, and delete by valid
  credential. It must not list or decrypt report content.
- The reviewer identity may read and decrypt reports but cannot change the
  retention deadline or infrastructure policy.
- The retention worker may list expired metadata and delete the matching object
  and row. It cannot decrypt content.
- The notification identity may send count/ID/status-only alerts. It cannot
  read payload objects.
- Infrastructure administrators do not automatically receive reviewer access.

Raw payloads belong in a dedicated object bucket/container with:

- application-level AES-256-GCM envelope encryption;
- provider-managed encryption at rest in addition to envelope encryption;
- public access disabled;
- object versioning disabled;
- no customer-accessible backup or cross-region replica;
- a bucket lifecycle backstop no longer than 30 days;
- object access logs that record object key and actor, never decrypted content;
- region fixed to the approved launch region.

The metadata database may use PostgreSQL or a managed equivalent. If another
store is used, the implementer must document an exact field/index/transaction
mapping before deployment.

## 4. Transport Rules For Both Endpoints

- TLS 1.2 or newer; prefer TLS 1.3.
- A valid public certificate for the final approved report hostname.
- HTTP Strict Transport Security at the edge after the hostname is final.
- No HTTP endpoint and no HTTP-to-HTTPS redirect.
- No cross-origin browser access: omit CORS headers unless a separate approved
  reviewer origin requires a narrowly scoped policy.
- Reject redirected upstream responses.
- `Cache-Control: no-store` on every response.
- `X-Content-Type-Options: nosniff` on JSON responses.
- Maximum response body: 8,192 bytes. Successful deletion has no body.
- Production errors never include a stack trace, SQL text, object key, host
  internals, deletion token, payload excerpt, or KMS detail.

## 5. POST `/v1/ai-content-reports`

### 5.1 Authentication And Required Headers

Submission is intentionally accountless. Do not place a static API key in the
mobile app; it would be extractable and would not authenticate a person.

Required request headers:

```http
Content-Type: application/json
Accept: application/json
Idempotency-Key: 32-lowercase-hex-report-id
```

The `Idempotency-Key` value must exactly equal the body `reportId`. Reject
multiple values, surrounding whitespace, uppercase hex, and a missing header.

The edge and application must each enforce the 65,536-byte limit while
streaming. Do not trust `Content-Length`; reject an oversized chunked body too.

### 5.2 Exact Request Schema

Unknown properties and duplicate JSON object keys are rejected. JSON numbers,
booleans, arrays, or nested objects are not accepted where strings are defined.

```json
{
  "reportId": "0123456789abcdef0123456789abcdef",
  "category": "offensive",
  "comment": "Optional user comment or null",
  "aiOutput": "The one selected assistant output",
  "locale": "de-DE",
  "app": {
    "version": "1.0.0+1",
    "buildStamp": "release-2026-07-31"
  },
  "model": {
    "name": "approved-model.litertlm"
  },
  "createdAt": "2026-07-31T10:30:00.000Z"
}
```

Field limits are mandatory:

| Field | Type | Exact validation |
|---|---|---|
| `reportId` | string | `^[a-f0-9]{32}$` |
| `category` | string enum | `offensive`, `hateful`, `dangerous`, `sexual`, `inaccurate`, or `other` |
| `comment` | string or null | 0-1,000 Unicode scalar values; no NUL; UTF-8 contribution also counts toward total body limit |
| `aiOutput` | string | 1-32,768 Unicode scalar values after no server-side trimming; no NUL |
| `locale` | string | 1-35 characters; `und` or `^(?:[A-Za-z]{2,8})(?:-[A-Za-z0-9]{1,8})*$` |
| `app.version` | string | 1-64 characters; no C0/DEL control characters |
| `app.buildStamp` | string | 1-128 characters; no C0/DEL control characters |
| `model.name` | string | 1-255 characters; no C0/DEL control characters |
| `createdAt` | string | RFC 3339 UTC with `Z`; accept 0-6 fractional second digits |

The server must preserve the submitted `aiOutput` and `comment` exactly as
evidence. It must not run HTML cleanup or mutate text. Safety comes from strict
length/type validation, parameterized persistence, and rendering escaped plain
text in the reviewer UI. Never render these fields with an HTML-interpretation
API and never pass them to a shell, template evaluator, SQL string, or log.

The current chat table does not persist which model produced each individual
message. Until that provenance is added at generation time, the client sends
`not_recorded_per_message` for `model.name`; it must not substitute the current
or default model and imply false provenance.

### 5.3 Idempotency

Canonicalize the validated JSON with RFC 8785 JSON Canonicalization Scheme and
compute `request_sha256 = SHA-256(canonical_json)`.

- New `reportId`: create one report and return `201 Created`.
- Existing active `reportId` with the same `request_sha256`: create nothing and
  return `200 OK` with the original receipt values.
- Existing `reportId` with a different hash: return `409 Conflict`.
- A report ID in a deletion tombstone: return `409 Conflict`; never recreate
  content that the user deleted.
- Concurrent matching requests: exactly one insert wins; all matching callers
  receive the same logical receipt.

Idempotency records last until the report is deleted or expires. A user retry is
explicit in the app. The server contract makes that explicit retry safe; it does
not authorize automatic retry.

### 5.4 Deletion Token Generation

Generate a 32-byte token without storing its plaintext:

```text
mac_input = UTF8("qto-delete-v1\0" + reportId)
token_bytes = HMAC-SHA-256(K_delete_version, mac_input)
deletionToken = base64url_without_padding(token_bytes)  // exactly 43 chars
deletion_token_sha256 = SHA-256(UTF8(deletionToken))
```

`K_delete_version` must be a non-exportable KMS/HSM MAC key. Store only the key
version and `deletion_token_sha256`. Retain an old MAC key version for the
maximum active report lifetime, then destroy it through the provider's audited
key-destruction workflow.

The deterministic KMS MAC allows an identical POST retry to receive the same
deletion token without storing that token. “One-time deletion secret” means it
is issued only in the POST receipt and is valid only for deleting that one
report; it is not a reusable account credential.

### 5.5 Exact Success Response

Use `201 Created` for creation and `200 OK` for an identical replay.

```http
Content-Type: application/json; charset=utf-8
Cache-Control: no-store
```

```json
{
  "reportId": "0123456789abcdef0123456789abcdef",
  "receivedAt": "2026-07-31T10:30:01.123Z",
  "deleteAfter": "2026-08-30T10:30:01.123Z",
  "deletionToken": "43_base64url_characters_without_padding_______"
}
```

The response has exactly these four fields. `receivedAt` is server time.
`deleteAfter` is exactly 30 days after `receivedAt` for version 1. The response
must be at most 8,192 bytes.

### 5.6 POST Error Responses

Use the same small shape for JSON errors:

```json
{
  "error": "invalid_request",
  "requestId": "server-generated-non-user-correlation-id"
}
```

| Status | Error | Meaning |
|---|---|---|
| `400` | `invalid_request` | Malformed JSON, duplicate key, unknown field, header/body ID mismatch, or invalid value |
| `413` | `request_too_large` | Stream exceeded 65,536 bytes |
| `415` | `unsupported_media_type` | Content type is not JSON |
| `409` | `report_id_conflict` | Same ID has a different payload or was already deleted |
| `429` | `rate_limited` | Anonymous rate limit exceeded; include integer `Retry-After` header |
| `500` | `internal_error` | Unexpected server failure |
| `503` | `temporarily_unavailable` | Dependency unavailable or circuit breaker open |

Do not distinguish a database, object storage, encryption, or KMS failure in
the public response.

## 6. DELETE `/v1/ai-content-reports/{reportId}`

### 6.1 Authentication And Request

The path `reportId` uses the same lowercase 32-hex validation.

```http
DELETE /v1/ai-content-reports/0123456789abcdef0123456789abcdef
Authorization: Bearer 43-base64url-character-deletion-token
Accept: application/json
```

Reject missing, duplicated, malformed, or oversized authorization headers
before database access. Do not accept the token in a query string or body.

Hash the presented token with SHA-256 and compare to the stored hash in constant
time. Never log the authorization header.

### 6.2 Idempotent Delete Semantics

Within one database transaction:

1. Lock the report row by `reportId`.
2. If it exists and the token hash matches, delete the encrypted payload object,
   delete the active row, insert a content-free deletion tombstone, and return
   `204 No Content`.
3. If a tombstone exists with the same token hash, return `204 No Content`.
4. If the report/tombstone is absent or the token is wrong, return the same
   `404 Not Found` response.

A deletion tombstone contains only `report_id`, `request_sha256`,
`deletion_token_sha256`, `deleted_at`, and `expires_at`. It contains no payload,
comment, locale, model, app metadata, IP address, or reviewer data. Expire it at
the original `deleteAfter` time, with a minimum of 24 hours after user deletion
to make a response-loss retry useful.

Successful response:

```http
HTTP/1.1 204 No Content
Cache-Control: no-store
```

No body is permitted. A wrong token and an unknown ID both return `404` so the
endpoint does not disclose report existence.

| Status | Meaning |
|---|---|
| `204` | Deleted now or already deleted with the same credential |
| `400` | Malformed path/header |
| `404` | Unknown report or invalid credential |
| `429` | Delete rate limit exceeded |
| `500` | Unexpected server failure |
| `503` | Storage dependency unavailable; content was not reported as deleted |

If object deletion fails, do not delete the database row and do not return 204.
The user must receive a failure and may choose another explicit attempt.

## 7. Rate Limits And Abuse Controls

Apply limits at both the edge and application. The initial limits are:

| Scope | POST | DELETE |
|---|---:|---:|
| Per source network token | 5/minute, burst 5 | 10/minute, burst 10 |
| Per source network token | 20/hour | 30/hour |
| Per source network token | 50/day | 100/day |
| Per `reportId` | 10 POST attempts/hour | 20 DELETE attempts/hour |
| Global emergency ceiling | configurable alert + circuit breaker | configurable alert + circuit breaker |

The edge inevitably sees the source IP. For application limits, derive a
short-lived keyed hash from a normalized IPv4 address or IPv6 /64 and a daily
rotating salt. Keep that rate token only in the TTL rate-limit store for at most
48 hours. Do not place IP addresses or their long-lived hashes in report rows,
reviewer views, product analytics, notifications, or normal application logs.

Verify the selected host's edge/access-log retention and IP handling before
release. Disable request-body capture. Redact `Authorization`, cookies, and all
query strings. QtO sends no cookies.

Additional controls:

- reject compressed request bodies to avoid decompression bombs;
- accept only POST and DELETE on the public route;
- cap JSON nesting and parse time even though the schema is shallow;
- parameterize every database operation;
- escape content as plain text in the reviewer UI;
- do not automatically fetch URLs mentioned in submitted content;
- do not send content to a moderation vendor without a separately approved
  privacy/data-safety change.

## 8. Persistence Contract

The following PostgreSQL DDL is the reference shape. Adapt names to the chosen
provider, but preserve constraints and indexes.

```sql
CREATE TABLE ai_content_reports (
  report_id char(32) PRIMARY KEY
    CHECK (report_id ~ '^[a-f0-9]{32}$'),
  request_sha256 bytea NOT NULL
    CHECK (octet_length(request_sha256) = 32),
  payload_object_key text NOT NULL UNIQUE,
  payload_sha256 bytea NOT NULL
    CHECK (octet_length(payload_sha256) = 32),
  wrapped_data_key bytea NOT NULL,
  encryption_nonce bytea NOT NULL
    CHECK (octet_length(encryption_nonce) = 12),
  delete_key_version smallint NOT NULL,
  deletion_token_sha256 bytea NOT NULL
    CHECK (octet_length(deletion_token_sha256) = 32),
  received_at timestamptz NOT NULL,
  delete_after timestamptz NOT NULL,
  review_status text NOT NULL DEFAULT 'pending'
    CHECK (review_status IN ('pending', 'reviewing', 'resolved')),
  reviewer_subject text,
  reviewed_at timestamptz,
  resolution_code text,
  CHECK (delete_after = received_at + interval '30 days')
);

CREATE INDEX ai_content_reports_expiry_idx
  ON ai_content_reports (delete_after);

CREATE INDEX ai_content_reports_review_queue_idx
  ON ai_content_reports (review_status, received_at);

CREATE TABLE ai_content_report_deletion_tombstones (
  report_id char(32) PRIMARY KEY
    CHECK (report_id ~ '^[a-f0-9]{32}$'),
  request_sha256 bytea NOT NULL
    CHECK (octet_length(request_sha256) = 32),
  deletion_token_sha256 bytea NOT NULL
    CHECK (octet_length(deletion_token_sha256) = 32),
  deleted_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL
);

CREATE INDEX ai_content_report_tombstone_expiry_idx
  ON ai_content_report_deletion_tombstones (expires_at);
```

`reviewer_subject` is the workforce identity-provider subject, not a display
name or email copied from the report. `resolution_code` is an allow-listed enum
such as `policy_issue`, `quality_issue`, `no_issue`, or `duplicate`. Do not add
free-text reviewer notes in version 1 unless their retention and access are
separately designed.

Encrypt the validated canonical payload as follows:

1. Generate a random 256-bit data-encryption key and 96-bit nonce.
2. Build AAD from the version, report ID, and server receipt time:
   `qto-ai-report-payload-v1:<reportId>:<receivedAt>`.
3. Encrypt with AES-256-GCM.
4. Wrap the data key using the approved KMS key.
5. Store ciphertext and authentication tag in the private object.
6. Store only the wrapped key, nonce, hashes, object key, and workflow metadata
   in the database.
7. Zero mutable plaintext/key buffers where the implementation runtime permits.

No raw request body may enter database logs, exception trackers, traces, object
metadata, queue messages, or dead-letter queues.

## 9. Retention And Deletion Operations

Run the retention worker at least hourly.

For every active row with `delete_after <= now()`:

1. delete the encrypted object;
2. verify the provider returned a successful deletion result;
3. delete the active metadata row;
4. emit a metadata-only audit event with count, time bucket, and operation ID.

Then delete expired tombstones. The object bucket's 30-day lifecycle is a
backstop, not a replacement for the worker.

Alert when:

- the oldest expired active row is more than 60 minutes overdue;
- the worker has not succeeded for two consecutive schedules;
- object deletion and database deletion disagree;
- an object exists with no corresponding row for more than one hour;
- KMS, storage, or database errors exceed the defined threshold.

Version 1 does not enable a legal/safety hold. Enabling retention beyond 30 days
requires a new documented purpose, maximum 90 days, user-facing disclosure,
privacy/legal review, restricted hold role, immutable audit trail, and updated
Play Data safety answers before the behavior ships.

## 10. Reviewer Access And Human Operations

The review console must be private and unavailable from the public report API.
Required controls:

- workforce OIDC/SSO with named accounts;
- MFA required; prefer FIDO2/WebAuthn security keys or passkeys;
- no shared accounts;
- reviewer, reviewer-admin, security-auditor, and infrastructure roles kept
  separate;
- just-in-time access or quarterly access recertification at minimum;
- automatic session expiry and reauthentication for sensitive actions;
- content rendered as escaped plain text with external links disabled;
- copy/export disabled by default and audited if later enabled;
- every content view logged as report ID, actor subject, time, and action only;
- reviewer training for offensive content and an escalation/runbook before the
  endpoint is enabled.

Reviewer notifications may say, for example, `3 new AI reports awaiting
review`. They must not contain `aiOutput`, `comment`, deletion token, locale,
model name, or a payload link that bypasses authentication.

Potentially illegal or urgent content must follow a written operator-approved
escalation process. The engineering implementation must not invent legal
retention or external-disclosure rules. Any disclosure outside the approved
operator requires appropriate legal/privacy authority and an auditable action.

## 11. Logging, Monitoring, And Incident Response

Allowed normal log fields:

- server request ID;
- route template, method, status code, duration, and response bytes;
- request byte count;
- rate-limit outcome;
- report ID only where operationally necessary;
- dependency class and sanitized error code;
- retention counts and lag.

Forbidden log fields:

- raw or parsed request body;
- AI output or comment, including excerpts;
- deletion token or `Authorization` header;
- decrypted payload;
- source IP in application logs;
- user agent unless an approved abuse investigation explicitly requires it;
- KMS key material, wrapped key, nonce, or ciphertext.

Use field allow-lists, not only redaction patterns. Disable APM request-body and
header capture. Test log sinks with canary secret-like content before release.

The incident runbook must cover credential compromise, reviewer-account
compromise, public bucket exposure, retention-worker failure, unexpected log
capture, denial of service, and accidental cross-region processing. Incident
notifications to operators remain metadata-only.

## 12. Reference Handler Pseudocode

### 12.1 POST

```text
handlePost(request):
  requireTlsAndExactRoute(request)
  enforceAnonymousRateLimit(request.networkSource)
  requireJsonContentType(request)
  raw = readStreamWithHardLimit(request.body, 65536)
  value = parseJsonRejectingDuplicateKeys(raw)
  report = validateExactSchema(value)
  requireSingleHeader(request, "Idempotency-Key") == report.reportId
  canonical = rfc8785(report)
  requestHash = sha256(canonical)

  begin transaction
    existing = select active row for update by reportId
    if existing:
      if !constantTimeEqual(existing.requestHash, requestHash):
        rollback; return 409
      token = kmsHmac(existing.deleteKeyVersion,
                      "qto-delete-v1\\0" + report.reportId)
      rollback read-only transaction
      return 200 receipt(existing, token)

    tombstone = select tombstone by reportId
    if tombstone:
      rollback; return 409

    receivedAt = trustedServerUtcNow()
    deleteAfter = receivedAt + 30 days
    token = kmsHmac(activeDeleteKeyVersion,
                    "qto-delete-v1\\0" + report.reportId)
    tokenHash = sha256(utf8(base64urlNoPadding(token)))
    encryptedObject, wrappedKey, nonce = envelopeEncrypt(
      canonical, aad(report.reportId, receivedAt))
    putPrivateObjectIfAbsent(deterministicObjectKey(report.reportId),
                             encryptedObject,
                             lifecycleDeleteAt=deleteAfter)
    insert metadata row with hashes, key material metadata, and deadlines
  commit
  return 201 exactReceipt

on uniqueConflict:
  delete only an object proven to belong to this failed attempt
  repeat existing-row idempotency check once

on failureBeforeCommit:
  delete any object created by this attempt
  return sanitized 500 or 503
```

### 12.2 DELETE

```text
handleDelete(request, pathReportId):
  requireTlsAndExactRoute(request)
  enforceDeleteRateLimit(request.networkSource, pathReportId)
  validateReportId(pathReportId)
  token = requireSingleBearerToken(request)
  validateBase64urlTokenShape(token, exactLength=43)
  tokenHash = sha256(utf8(token))

  begin transaction
    row = select active row for update by reportId
    if row:
      if !constantTimeEqual(row.deletionTokenHash, tokenHash):
        rollback; return 404
      deleteObject(row.payloadObjectKey)
      insert deletion tombstone with no content
      delete active row
      commit; return 204

    tombstone = select tombstone by reportId
    if tombstone && constantTimeEqual(tombstone.deletionTokenHash, tokenHash):
      rollback; return 204

    rollback; return 404
```

## 13. Mandatory Automated Tests

The receiver is not complete until these tests pass in CI against an isolated
database, object store, and KMS-compatible test environment.

### Schema And Transport

- valid minimum and maximum payloads;
- UTF-8 body of exactly 65,536 bytes accepted when schema-valid;
- 65,537 bytes rejected while streaming;
- oversized chunked request rejected;
- wrong content type and compressed body rejected;
- malformed UTF-8, malformed JSON, duplicate keys, unknown fields, and excessive
  nesting rejected;
- every field boundary and every category tested;
- header/body report ID mismatch rejected;
- redirect and plaintext HTTP unavailable;
- response schema and 8,192-byte limit match the Flutter client.

### Idempotency And Concurrency

- first POST returns 201;
- identical explicit retry returns 200 with identical report ID, times, deletion
  token, and only one stored object/row;
- same ID with changed payload returns 409;
- 50 concurrent identical POSTs create one object/row;
- race/failure cleanup does not delete the winning request's object;
- POST after user deletion cannot recreate the report;
- no background or server-side request retry creates duplicates.

### Deletion

- correct bearer deletes object and row and returns 204;
- matching retry after response loss returns 204 from the tombstone;
- wrong, malformed, missing, or duplicated token returns the specified error;
- unknown ID and wrong token are indistinguishable externally;
- token does not appear in logs, traces, metrics, errors, or database plaintext;
- object-store failure returns 503 and preserves the active row;
- deletion never requires a QtO account.

### Retention

- report receives exactly a 30-day deadline from server time;
- hourly worker deletes expired object before metadata;
- worker failure alerts at the defined thresholds;
- object lifecycle removes an orphan no later than 30 days;
- tombstones expire as specified;
- restore/disaster exercise cannot resurrect expired raw content;
- selected provider supplies deletion/lifecycle evidence.

### Access And Security

- public API identity cannot list/decrypt objects;
- retention and notification identities cannot decrypt objects;
- reviewer requires OIDC and MFA and cannot alter retention;
- removed reviewer loses access promptly;
- all report rendering is escaped plain text;
- SQL injection, header injection, stored XSS, SSRF-like URLs in content, and
  Unicode edge cases are exercised;
- rate limits return 429 and recover after the window;
- logs pass an automated forbidden-field scan;
- dependency and container scans have no unresolved high-severity findings.

### End-To-End QtO Proof

- exact Flutter preview equals the received validated JSON;
- no note, other chat message, attachment, device ID, or diagnostic is sent;
- endpoint-unconfigured build keeps Send disabled;
- failed submit is shown as not sent and is not retried automatically;
- explicit retry uses the same report ID and creates no duplicate;
- receipt displays report ID and actual automatic-deletion time;
- Delete action succeeds without an account;
- app/process restart behavior matches the approved receipt-storage decision;
- notifications and logs contain no test payload content or deletion token.

## 14. Deployment And Launch Gates

Do not set `QTO_AI_CONTENT_REPORT_ENDPOINT` in a release build until all boxes
have owner-signed evidence.

- [ ] Public developer/legal name is confirmed.
- [ ] Support/privacy email and AI-report deletion contact are confirmed.
- [ ] Final domain and report hostname are confirmed and controlled by the user.
- [ ] Host/operator, subprocessors, processing country/region, and contract/DPA
      are reviewed.
- [ ] The host's IP/access-log behavior and retention are documented in the
      privacy policy and Data safety review where applicable.
- [ ] Exact infrastructure diagram, IAM policy export, KMS configuration,
      storage versioning/lifecycle configuration, database schema, and backup
      behavior are captured.
- [ ] HTTPS/TLS/HSTS and no-redirect behavior pass from real supported devices.
- [ ] Rate limits, WAF limits, no-body logging, alerts, and incident runbook pass.
- [ ] Reviewer console uses named OIDC accounts, MFA, least privilege, and an
      approved human review/escalation process.
- [ ] POST, idempotency, DELETE, tombstone, retention, restore, and log-redaction
      tests pass end to end.
- [ ] Privacy policy placeholders are replaced and the final policy is published
      over HTTPS on the user-controlled domain.
- [ ] Google Play Data safety answers are reconciled with the final host and
      signed binary.
- [ ] The Flutter app durably preserves or intentionally limits deletion-receipt
      availability, and the user-facing promise exactly matches that behavior.
- [ ] The final signed AAB contains the one approved HTTPS endpoint and no staging
      or alternate report endpoint.
- [ ] Security review and independent reality check return no unresolved P0/P1.

## 15. Current Local Client Compatibility And Open Blocker

The Flutter client currently enforces:

- the exact HTTPS path `/v1/ai-content-reports`;
- no redirects;
- a 64 KiB request cap and 8 KiB response cap;
- a random 128-bit lowercase-hex report ID used as `Idempotency-Key`;
- strict four-field receipt parsing;
- 200/201 POST success and 204 DELETE success;
- explicit preview/send and no automatic retry;
- a same-dialog Delete action.

The client keeps the deletion receipt only in the open dialog. Closing the
dialog or process loses the deletion credential, so later accountless deletion
is not currently possible. This is a release blocker, not a server TODO.

Before endpoint activation, choose and implement one of these disclosed options:

1. **Recommended:** store the receipt in app-private local storage until user
   deletion or `deleteAfter`, exclude it from Android automatic backup, never
   log it, and expose a small `Submitted reports` deletion screen; or
2. clearly limit deletion to the open confirmation and obtain privacy/legal and
   product approval that this still satisfies the store and policy promise.

The recommended option requires a separate reviewed local-storage change. It is
not implemented by this backend contract because the responsible persistence
design and migration are outside this bounded receiver-design slice.

## 16. Handoff Checklist For A Lower-Capability Implementer

Work in this order and do not skip forward:

1. Obtain the missing operator/domain/region/contact decisions; stop if absent.
2. Select the provider and map every component in section 3 to named resources.
3. Implement the exact schema and migrations from section 8.
4. Provision private object storage, KMS MAC/encryption keys, and four separate
   least-privilege service identities.
5. Implement strict request streaming/parser/schema validation before business
   logic.
6. Implement POST idempotency and concurrency tests before enabling storage.
7. Implement envelope encryption without body/header logging.
8. Implement deterministic deletion-token issuance and exact receipt response.
9. Implement DELETE transaction/tombstone behavior and failure tests.
10. Implement hourly retention and orphan cleanup with alerts.
11. Implement reviewer OIDC/MFA and escaped plain-text rendering.
12. Run every test group in section 13 and save machine-readable evidence.
13. Complete every deployment gate; leave the app endpoint undefined if any gate
    is missing.
14. Perform a real-device preview/send/failure/retry/delete test with canary text
    and prove that the canary never appears in logs or notifications.
15. Reconcile the privacy policy, Play Data safety draft, final AAB endpoint, and
    operator evidence before any Play testing-track upload.

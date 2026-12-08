// The outbox is the reason this app is native rather than another web tab.
//
// A seller writes a listing in a room with no signal; the promise is that it posts
// when they are back on. These tests pin the four things that make that promise
// honest, and each of them is a bug I have seen shipped in real apps:
//
//   1. retrying must not create a duplicate listing  → client-supplied id
//   2. one stuck upload must not block another listing → per-entity ordering
//   3. a write the server will never accept must stop retrying and say why
//   4. being in a dead zone is not the user's fault → attempts reset on reconnect

import 'package:test/test.dart';
import 'package:wollonet_mobile/core/outbox/outbox.dart';

void main() {
  late DateTime clock;
  DateTime now() => clock;

  Outbox makeOutbox({int maxAttempts = 6}) {
    clock = DateTime.parse('2026-12-05T12:00:00Z');
    return Outbox(maxAttempts: maxAttempts, clock: now);
  }

  group('identity', () {
    test('every queued write carries a client id', () {
      final box = makeOutbox();
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-1',
        payload: {'title': 'Bole flat'},
      );
      expect(e.clientId, 'c-1');
    });

    test('two writes may not share a client id — that is the idempotency key', () {
      final box = makeOutbox();
      box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-1',
        payload: const {},
      );
      expect(
        () => box.enqueue(
          clientId: 'c-1',
          kind: OutboxKind.createListing,
          entityKey: 'listing:draft-2',
          payload: const {},
        ),
        throwsArgumentError,
        reason: 'an id collision would let the server dedupe two real listings into one',
      );
    });
  });

  group('ordering', () {
    test('a batch never contains two writes for the same entity', () {
      final box = makeOutbox();
      for (var i = 0; i < 3; i++) {
        box.enqueue(
          clientId: 'photo-$i',
          kind: OutboxKind.uploadMedia,
          entityKey: 'listing:draft-1',
          payload: {'n': i},
        );
      }
      final batch = box.nextBatch(limit: 5);
      expect(batch.length, 1, reason: 'media for one listing is sequential');
    });

    test('a stuck upload does not block a different listing', () {
      final box = makeOutbox();
      final stuck = box.enqueue(
        clientId: 'photo-1',
        kind: OutboxKind.uploadMedia,
        entityKey: 'listing:draft-1',
        payload: const {},
      );
      box.applyResult(stuck, SendOutcome.transient, error: 'timeout');

      final other = box.enqueue(
        clientId: 'listing-2',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-2',
        payload: const {},
      );

      final batch = box.nextBatch();
      expect(batch.map((e) => e.clientId), contains(other.clientId));
      expect(batch.length, 2, reason: 'both entities are eligible');
    });
  });

  group('outcomes', () {
    test('accepted writes are done and leave the pending count', () {
      final box = makeOutbox();
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.sendEnquiry,
        entityKey: 'listing:1',
        payload: const {},
      );
      expect(box.pendingCount, 1);
      box.applyResult(e, SendOutcome.accepted);
      expect(e.status, OutboxStatus.done);
      expect(box.pendingCount, 0);
    });

    test('a permanent refusal is not retried, and says why', () {
      final box = makeOutbox();
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-1',
        payload: const {},
      );
      box.applyResult(
        e,
        SendOutcome.permanent,
        error: '422',
        reason: 'The price needs a number, not words.',
      );
      expect(e.status, OutboxStatus.rejected);
      expect(e.reason, contains('price'));
      expect(box.nextBatch(), isEmpty, reason: 'retrying a 422 burns battery and never succeeds');
      expect(box.needAttention.single.clientId, 'c-1');
    });

    test('transient failures stall after maxAttempts, still visible', () {
      final box = makeOutbox(maxAttempts: 3);
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-1',
        payload: const {},
      );
      for (var i = 0; i < 3; i++) {
        box.applyResult(e, SendOutcome.transient, error: 'network');
      }
      expect(e.status, OutboxStatus.stalled);
      expect(e.attempts, 3);
      expect(box.needAttention.single.clientId, 'c-1');
    });
  });

  group('reconnect', () {
    test('a stalled write is reset when connectivity returns', () {
      final box = makeOutbox(maxAttempts: 1);
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-1',
        payload: const {},
      );
      box.applyResult(e, SendOutcome.transient, error: 'offline');
      expect(e.status, OutboxStatus.stalled);

      box.onConnectivityRestored();
      expect(e.status, OutboxStatus.pending);
      expect(e.attempts, 0, reason: 'a dead zone is not the user\'s fault');
      expect(box.nextBatch().single.clientId, 'c-1');
    });

    test('a rejected write is NOT resurrected by reconnecting', () {
      final box = makeOutbox();
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.createListing,
        entityKey: 'listing:draft-1',
        payload: const {},
      );
      box.applyResult(e, SendOutcome.permanent, error: '400', reason: 'missing title');
      box.onConnectivityRestored();
      expect(e.status, OutboxStatus.rejected, reason: 'a validation error is not a network error');
    });
  });

  group('housekeeping', () {
    test('done writes are swept, unfinished ones are not', () {
      final box = makeOutbox();
      final a = box.enqueue(
        clientId: 'a',
        kind: OutboxKind.sendEnquiry,
        entityKey: 'listing:1',
        payload: const {},
      );
      box.enqueue(
        clientId: 'b',
        kind: OutboxKind.sendEnquiry,
        entityKey: 'listing:2',
        payload: const {},
      );
      box.applyResult(a, SendOutcome.accepted);
      box.sweepDone();
      expect(box.entries.map((e) => e.clientId), ['b']);
    });

    test('a write queued while sending is not picked up twice', () {
      final box = makeOutbox();
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.uploadMedia,
        entityKey: 'listing:1',
        payload: const {},
      );
      e.status = OutboxStatus.sending;
      expect(box.nextBatch(), isEmpty);
    });

    test('an accepted write cannot be discarded by accident', () {
      final box = makeOutbox();
      final e = box.enqueue(
        clientId: 'c-1',
        kind: OutboxKind.sendEnquiry,
        entityKey: 'listing:1',
        payload: const {},
      );
      box.applyResult(e, SendOutcome.accepted);
      box.discard('c-1');
      expect(box.entries.length, 1, reason: 'history stays until sweep, so the UI can show "sent"');
    });
  });
}

// The offline outbox — why this product ships a native app at all.
//
// A seller in Dessie may write a listing in a room with no signal, or on a road
// where the bars disappear between towns. The promise is specific and worth
// building for: write it now, it posts when you are back on.
//
// What that requires is not "queue and retry". It is:
//   · every queued write keeps its OWN identity (a client-generated UUID) so a
//     retry after an ambiguous failure does not create a second listing — the
//     server dedupes on it;
//   · ordering is per-entity, not global: a photo upload must not block another
//     listing's text;
//   · a failed write stays visible and explainable, never silently dropped;
//   · a write that the server will never accept (a validation failure) is NOT
//     retried forever — it moves to "needs you" and says what is wrong.
//
// This type is deliberately storage-agnostic: it holds the state machine, and the
// Drift/SQLite layer will persist it. Keeping the rules here means they can be
// tested on CI with `dart test`, with no device and no database.

/// The kind of write queued. Extend as the sell flow grows.
enum OutboxKind { createListing, updateListing, uploadMedia, sendEnquiry }

enum OutboxStatus {
  /// Written locally, not yet attempted (or waiting for a retry window).
  pending,

  /// In flight. If the app dies here, the write is ambiguous and must be retried
  /// with the same client id so the server can dedupe.
  sending,

  /// The server accepted it.
  done,

  /// The server will never accept it (400/422). Retrying is pointless and rude to
  /// the user's battery; it moves to needsAttention with a reason.
  rejected,

  /// Transient failures exhausted. Still retried on the next connectivity event,
  /// but the UI should say it is not going through.
  stalled,
}

class OutboxEntry {
  OutboxEntry({
    required this.clientId,
    required this.kind,
    required this.entityKey,
    required this.payload,
    required this.createdAt,
    this.status = OutboxStatus.pending,
    this.attempts = 0,
    this.lastError,
    this.reason,
  });

  /// Generated on the phone, sent to the server, and used for idempotency. This is
  /// the single most important field in the file.
  final String clientId;

  final OutboxKind kind;

  /// Ordering is per-entity: two media uploads for one listing keep their order,
  /// but do not hold up a different listing.
  final String entityKey;

  final Map<String, Object?> payload;
  final DateTime createdAt;

  OutboxStatus status;
  int attempts;
  String? lastError;

  /// For rejected writes: a sentence the UI can show verbatim.
  String? reason;

  bool get isTerminal =>
      status == OutboxStatus.done || status == OutboxStatus.rejected;
  bool get needsAttention =>
      status == OutboxStatus.rejected || status == OutboxStatus.stalled;
}

/// Result of a send attempt, as reported by the network layer.
enum SendOutcome {
  /// 2xx. The write is done.
  accepted,

  /// Network down, timeout, 5xx, 429. Worth retrying later.
  transient,

  /// 4xx that will not improve by retrying (validation, forbidden, gone).
  permanent,
}

class Outbox {
  Outbox({this.maxAttempts = 6, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        _entries = <OutboxEntry>[];

  final int maxAttempts;
  final DateTime Function() _clock;
  final List<OutboxEntry> _entries;

  List<OutboxEntry> get entries => List.unmodifiable(_entries);

  /// What the "SyncStatus" pill counts: work the user can see is not yet up.
  int get pendingCount => _entries.where((e) => !e.isTerminal).length;

  /// Things the user must act on. Never buried under a generic "offline" label.
  List<OutboxEntry> get needAttention =>
      _entries.where((e) => e.needsAttention).toList();

  /// Queues a write. A duplicate clientId is an error, not a silent overwrite —
  /// the id is the idempotency key and two writes must never share one.
  OutboxEntry enqueue({
    required String clientId,
    required OutboxKind kind,
    required String entityKey,
    required Map<String, Object?> payload,
  }) {
    if (_entries.any((e) => e.clientId == clientId)) {
      throw ArgumentError.value(clientId, 'clientId', 'already queued');
    }
    final entry = OutboxEntry(
      clientId: clientId,
      kind: kind,
      entityKey: entityKey,
      payload: payload,
      createdAt: _clock(),
    );
    _entries.add(entry);
    return entry;
  }

  /// The next entries to attempt, in order, grouped so that one entity's writes
  /// are not interleaved with another's. Returns at most [limit] entries, and
  /// never two entries for the same entity in the same batch.
  List<OutboxEntry> nextBatch({int limit = 5}) {
    final out = <OutboxEntry>[];
    final seenEntities = <String>{};
    for (final e in _entries) {
      if (e.isTerminal) continue;
      if (e.status == OutboxStatus.sending) continue; // in flight elsewhere
      if (e.needsAttention) continue; // needs the user, not the network
      if (seenEntities.contains(e.entityKey)) continue;
      out.add(e);
      seenEntities.add(e.entityKey);
      if (out.length >= limit) break;
    }
    return out;
  }

  /// Applies the result of one send. The state machine lives here so that every
  /// caller — foreground, background task, manual retry — behaves identically.
  void applyResult(OutboxEntry entry, SendOutcome outcome,
      {String? error, String? reason}) {
    switch (outcome) {
      case SendOutcome.accepted:
        entry
          ..status = OutboxStatus.done
          ..lastError = null
          ..reason = null;
      case SendOutcome.permanent:
        // Not retried. It is the user's to fix, so it says why.
        entry
          ..status = OutboxStatus.rejected
          ..lastError = error
          ..reason = reason ??
              'The server refused this. Check the details and try again.';
      case SendOutcome.transient:
        entry
          ..attempts = entry.attempts + 1
          ..lastError = error;
        if (entry.attempts >= maxAttempts) {
          entry.status = OutboxStatus.stalled;
        } else {
          entry.status = OutboxStatus.pending;
        }
    }
  }

  /// Called when the app comes back to the foreground or connectivity returns.
  /// A stalled write gets its attempts reset: being offline is not a failure, and
  /// punishing a user for a dead zone is exactly the wrong lesson to bake in.
  void onConnectivityRestored() {
    for (final e in _entries) {
      if (e.status == OutboxStatus.stalled) {
        e
          ..status = OutboxStatus.pending
          ..attempts = 0;
      }
    }
  }

  /// The user dismisses a rejected write after fixing it.
  void discard(String clientId) {
    final i = _entries.indexWhere((e) => e.clientId == clientId);
    if (i >= 0 && !_entries[i].isTerminal) _entries.removeAt(i);
  }

  /// Completed writes are kept until the next successful sync, then swept, so the
  /// store does not grow forever on a phone with 8 GB of storage.
  void sweepDone() =>
      _entries.removeWhere((e) => e.status == OutboxStatus.done);
}

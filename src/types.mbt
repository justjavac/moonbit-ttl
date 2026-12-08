///|
/// Event kind emitted by a `TTL` cache.
#derive(Debug, Eq, Hash)
pub(all) enum EventKind {
  /// A key was found and has not expired.
  Hit
  /// A key was not found, or was expired before the read completed.
  Miss
  /// A key expired during lazy cleanup.
  Expired
  /// A new key was rejected because the cache was at capacity.
  Drop
  /// A key was added or replaced.
  Set
  /// A key was removed manually, by replacement, by clear, or by expiry.
  Del
}

///|
pub extend EventKind with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend EventKind with Eq::{not_equal, equal}

///|
pub extend EventKind with Hash::{hash, hash_combine}

///|
/// Event payload passed to cache listeners.
#derive(Debug, Eq)
pub(all) struct TTLEvent[T] {
  /// The event kind.
  kind : EventKind
  /// The cache key the event refers to.
  key : String
  /// The value, when the event carries one.
  val : T?
  /// The expiration timestamp, when available.
  expire_ms : Int64?
}

///|
pub extend TTLEvent with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend TTLEvent with Eq::{not_equal, equal}

///|
/// Item returned by `TTL::entries`.
#derive(Debug, Eq)
pub(all) struct CacheEntry[T] {
  /// The cache key.
  key : String
  /// The stored value.
  val : T
  /// The expiration timestamp in milliseconds.
  expire_ms : Int64
}

///|
pub extend CacheEntry with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend CacheEntry with Eq::{not_equal, equal}

///|
/// Item accepted by `TTL::mset`.
#derive(Debug, Eq)
pub(all) struct SetEntry[T] {
  /// The cache key.
  key : String
  /// The value to store.
  val : T
  /// Per-entry TTL in milliseconds; `None` uses the cache default.
  ttl_ms : Int64?
}

///|
pub extend SetEntry with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend SetEntry with Eq::{not_equal, equal}

///|
/// Creates an entry for `TTL::mset`.
pub fn[T] SetEntry::new(key : String, val : T, ttl_ms? : Int64) -> SetEntry[T] {
  { key, val, ttl_ms, }
}

///|
struct Item[T] {
  /// The stored value.
  val : T
  /// The expiration timestamp in milliseconds.
  expire_ms : Int64
}

///|
struct Listener[T] {
  /// Unique id used to remove the listener.
  id : Int32
  /// Callback invoked with each matching event.
  callback : (TTLEvent[T]) -> Unit
}

///|
/// A generic in-memory time-to-live cache.
///
/// The cache is runtime-neutral: callers pass `now_ms` to methods that need a
/// clock. Expired values are removed lazily on reads or explicit cleanup.
pub struct TTL[T] {
  /// Stored entries keyed by cache key.
  store : Map[String, Item[T]]
  /// Listeners grouped by event kind.
  listeners : Map[EventKind, Array[Listener[T]]]
  /// Default TTL in milliseconds used when none is supplied.
  mut default_ttl_ms : Int64
  /// Maximum number of entries.
  mut capacity : Int32
  /// Monotonic counter for listener ids.
  mut next_listener_id : Int32
}

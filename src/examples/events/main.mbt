///|
/// Demonstrates observing cache activity through event listeners.
fn main {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)

  cache.add_listener(@ttl.EventKind::Set, fn(event) {
    println("set: \{event.key}")
  })
  |> ignore
  cache.add_listener(@ttl.EventKind::Hit, fn(event) {
    println("hit: \{event.key}")
  })
  |> ignore
  cache.add_listener(@ttl.EventKind::Expired, fn(event) {
    println("expired: \{event.key}")
  })
  |> ignore

  ignore(cache.set("foo", "bar", now_ms=0L))
  ignore(cache.get("foo", now_ms=5L))
  ignore(cache.get("foo", now_ms=20L))
}

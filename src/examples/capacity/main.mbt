///|
/// Demonstrates capacity limits and lazy cleanup of expired entries.
fn main {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L, capacity=1)

  ignore(cache.set("first", "one", now_ms=0L))
  // The cache is full, so a new key is rejected.
  println("second accepted: \{cache.set("second", "two", now_ms=5L)}")

  // "first" has expired; setting a new key now reclaims its slot.
  println("second accepted later: \{cache.set("second", "two", now_ms=20L)}")
  println("size: \{cache.size()}")
}

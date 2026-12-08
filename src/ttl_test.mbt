///|
test "set get miss and events" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  let events : Array[String] = []
  cache.add_listener(Set, fn(event) {
    events.push("\{event.kind}:\{event.key}:\{event.val.unwrap()}")
  })
  |> ignore
  cache.add_listener(Hit, fn(event) {
    events.push("\{event.kind}:\{event.key}:\{event.val.unwrap()}")
  })
  |> ignore
  cache.add_listener(Miss, fn(event) {
    events.push("\{event.kind}:\{event.key}")
  })
  |> ignore

  assert_true(cache.set("foo", "bar", now_ms=0L))
  assert_eq(cache.size(), 1)
  guard cache.get("foo", now_ms=1L) is Some("bar") else {
    fail("expected foo hit")
  }
  guard cache.get("hello", now_ms=1L) is None else {
    fail("expected hello miss")
  }
  assert_eq(events.join(", "), "Set:foo:bar, Hit:foo:bar, Miss:hello")
}

///|
test "expiry is lazy and emits expired del miss" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  let events : Array[String] = []
  cache.add_listener(Expired, fn(event) {
    events.push("\{event.kind}:\{event.key}:\{event.val.unwrap()}")
  })
  |> ignore
  cache.add_listener(Del, fn(event) {
    events.push("\{event.kind}:\{event.key}:\{event.val.unwrap()}")
  })
  |> ignore
  cache.add_listener(Miss, fn(event) {
    events.push("\{event.kind}:\{event.key}")
  })
  |> ignore

  assert_true(cache.set("foo", "bar", now_ms=100L))
  guard cache.get("foo", now_ms=110L) is None else {
    fail("expected foo to expire")
  }
  assert_eq(cache.size(), 0)
  assert_eq(events.join(", "), "Expired:foo:bar, Del:foo:bar, Miss:foo")
}

///|
test "delete clear and capacity" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L, capacity=1)
  let dropped : Array[String] = []
  cache.add_listener(Drop, fn(event) {
    dropped.push("\{event.key}:\{event.val.unwrap()}")
  })
  |> ignore

  assert_true(cache.set("foo", "bar", now_ms=0L))
  assert_false(cache.set("hello", "world", now_ms=0L))
  assert_eq(cache.size(), 1)
  guard cache.del("foo") is Some("bar") else { fail("expected foo delete") }
  guard cache.del("foo") is None else {
    fail("expected second foo delete to miss")
  }
  assert_true(cache.set("hello", "world", now_ms=0L))
  cache.clear()
  assert_eq(cache.size(), 0)
  assert_eq(dropped.join(", "), "hello:world")
}

///|
test "mset entries purge and listener removal" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  let hits : Array[String] = []
  let id = cache.add_listener(Hit, fn(event) { hits.push(event.key) })

  let accepted = cache.mset(
    [
      @ttl.SetEntry::new("foo", "bar"),
      @ttl.SetEntry::new("ping", "pong", ttl_ms=20L),
    ],
    now_ms=0L,
  )
  assert_eq(accepted, 2)
  assert_eq(cache.entries(now_ms=5L).length(), 2)
  guard cache.get("foo", now_ms=5L) is Some("bar") else {
    fail("expected foo hit")
  }
  assert_true(cache.remove_listener(Hit, id))
  guard cache.get("ping", now_ms=5L) is Some("pong") else {
    fail("expected ping hit")
  }
  assert_eq(cache.purge_expired(now_ms=20L), 2)
  assert_eq(cache.size(), 0)
  assert_eq(hits.join(", "), "foo")
}

///|
test "capacity reclaims expired entries before dropping" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L, capacity=1)
  assert_true(cache.set("old", "v", now_ms=0L))
  // "old" has expired at 10L but is still stored; a new key must be accepted
  // after lazy cleanup reclaims the slot.
  assert_true(cache.set("new", "v", now_ms=20L))
  assert_eq(cache.size(), 1)
  guard cache.get("new", now_ms=21L) is Some("v") else {
    fail("expected new to survive")
  }
  // A genuinely full cache of live entries still drops new keys.
  assert_false(cache.set("third", "v", now_ms=21L))
}

///|
test "default ttl getter and setter" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  assert_eq(cache.default_ttl_ms(), 10L)
  cache.set_default_ttl_ms(25L)
  assert_eq(cache.default_ttl_ms(), 25L)
  assert_true(cache.set("k", "v", now_ms=0L))
  guard cache.get("k", now_ms=24L) is Some("v") else {
    fail("expected hit before new default ttl")
  }
  guard cache.get("k", now_ms=25L) is None else {
    fail("expected expiry at new default ttl")
  }
}

///|
test "has covers missing live and expired keys" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  assert_false(cache.has("missing", now_ms=0L))
  assert_true(cache.set("k", "v", now_ms=0L))
  assert_true(cache.has("k", now_ms=9L))
  assert_false(cache.has("k", now_ms=10L))
  assert_eq(cache.size(), 0)
}

///|
test "size with timestamp purges expired entries" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  assert_true(cache.set("k", "v", now_ms=0L))
  assert_eq(cache.size(), 1)
  assert_eq(cache.size(now_ms=10L), 0)
  assert_eq(cache.size(), 0)
}

///|
test "replacing a live key keeps the newest value" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=100L)
  assert_true(cache.set("k", "v1", now_ms=0L))
  assert_true(cache.set("k", "v2", now_ms=1L))
  guard cache.get("k", now_ms=2L) is Some("v2") else {
    fail("expected replacement value")
  }
}

///|
test "multiple listeners per kind and missing listener removal" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new()
  let hits : Array[String] = []
  cache.add_listener(Hit, fn(event) { hits.push("first:\{event.key}") })
  |> ignore
  cache.add_listener(Hit, fn(event) { hits.push("second:\{event.key}") })
  |> ignore
  assert_false(cache.remove_listener(Miss, 1))
  assert_true(cache.set("k", "v", now_ms=0L))
  ignore(cache.get("k", now_ms=1L))
  assert_eq(hits.join(", "), "first:k, second:k")
}

///|
test "event kind shows Drop" {
  assert_eq(@ttl.EventKind::Drop.to_string(), "Drop")
}

///|
test "replacing an expired key emits expired del then set" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new(default_ttl_ms=10L)
  let events : Array[String] = []
  cache.add_listener(Expired, fn(event) {
    events.push("\{event.kind}:\{event.key}")
  })
  |> ignore
  cache.add_listener(Del, fn(event) {
    events.push("\{event.kind}:\{event.key}")
  })
  |> ignore
  cache.add_listener(Set, fn(event) {
    events.push("\{event.kind}:\{event.key}")
  })
  |> ignore

  assert_true(cache.set("k", "v1", now_ms=0L))
  assert_true(cache.set("k", "v2", now_ms=20L))
  assert_eq(events.join(", "), "Set:k, Expired:k, Del:k, Set:k")
}

///|
test "removing a listener during dispatch does not skip others" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new()
  let log : Array[String] = []
  let mut id_b : Int32 = 0
  cache.add_listener(Hit, fn(_ : @ttl.TTLEvent[String]) {
    log.push("A")
    ignore(cache.remove_listener(Hit, id_b))
  })
  |> ignore
  id_b = cache.add_listener(Hit, fn(_ : @ttl.TTLEvent[String]) { log.push("B") })
  assert_true(cache.set("k", "v", now_ms=0L))
  ignore(cache.get("k", now_ms=1L))
  ignore(cache.get("k", now_ms=2L))
  assert_eq(log.join(", "), "A, B, A")
}

///|
test "adding a listener during dispatch takes effect on the next event" {
  let cache : @ttl.TTL[String] = @ttl.TTL::new()
  let log : Array[String] = []
  cache.add_listener(Hit, fn(_ : @ttl.TTLEvent[String]) {
    log.push("first")
    cache.add_listener(Hit, fn(_ : @ttl.TTLEvent[String]) { log.push("second") })
    |> ignore
  })
  |> ignore
  assert_true(cache.set("k", "v", now_ms=0L))
  ignore(cache.get("k", now_ms=1L))
  ignore(cache.get("k", now_ms=2L))
  assert_eq(log.join(", "), "first, first, second")
}

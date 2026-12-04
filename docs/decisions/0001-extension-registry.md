# 0001 — Extension registry design

## Context

M3 adds the timestamp extension (type `-1`) and a registry for application
extension types. The decoder must turn a timestamp extension into a `Date`
when a registry is present, and unregistered types must still decode to the
raw `.ext` form. The encoder must write extensions using the handler's
payload and the smallest wire form that fits.

## Decision

- `ExtensionRegistry` is a value type mapping `Int8` type codes to an
  `ExtensionHandler` (a decode closure `Data -> T` and an encode closure
  `T -> Data`). `ExtensionRegistry.withTimestamps` pre-registers type `-1`
  to map to `Date`.
- The `Decoder` gains a `registry:` parameter (defaulting to `nil`). With a
  registry, `decodeExtension(_ type:)` returns the handler's value type;
  unregistered types decode to the raw `.ext` form. `decode()` is unchanged
  and always yields `.ext` for extensions.
- The `Encoder` gains `encodeExtension(_ type:value:registry:)`, which calls
  the handler's encode closure and writes the result with the smallest
  extension form that fits the payload length.
- `Timestamp` is a nanosecond-exact value type (`seconds: Int64`,
  `nanoseconds: Int32` in `[0, 1e9)`), with `init(_ date:)` and a `date`
  property. The `Date` mapping uses `timeIntervalSince1970` directly, since
  MessagePack seconds are counted from the Unix epoch.

## Consequences

- `Date` is a `Double`, so the `Date` mapping is exact only to within a ulp
  at large magnitudes; tests assert within-one-ulp rather than exact
  nanoseconds for the `Date` round-trip.
- The conformance harness now encodes timestamps through the real
  `Timestamp`/`Value.timestamp` path instead of a hand-rolled helper, so the
  suite exercises the actual wire-form selection.

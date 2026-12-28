@abstract
extends RefCounted
## Ordered, reliable text channel from a host to its guests. A provider owns
## its sockets/platform handles and assigns unique nonnegative local peer IDs.
## No callbacks or blocking waits on the game thread.
@abstract func open() -> Error

## Return [peer_id, utf8_text] for a received message, [peer_id, null] on loss.
## A peer ID must not be reused within the same hosting session.
@abstract func poll() -> Array

## Discardable updates may be skipped under backpressure. Never reorder them.
@abstract func send_text(peer_id: int, text: String, discardable: bool) -> bool

## Reject one peer without affecting other admissions.
@abstract func drop(peer_id: int) -> void

## Idempotent, including after a partially failed open.
@abstract func close() -> void

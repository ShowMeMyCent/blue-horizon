/// Remembers the most recent [capacity] message ids so retransmitted packets
/// (LoRa retries, MQTT QoS 1 redelivery) are processed only once.
class MessageDeduplicator {
  MessageDeduplicator({this.capacity = 2000});

  final int capacity;
  // Set literals are insertion-ordered, so `first` is the oldest id.
  final _seen = <String>{};

  /// Returns `true` the first time [id] is seen.
  bool register(String id) {
    if (_seen.contains(id)) return false;
    _seen.add(id);
    if (_seen.length > capacity) _seen.remove(_seen.first);
    return true;
  }
}

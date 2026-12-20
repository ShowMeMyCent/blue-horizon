/// Injectable time source so status rules can be tested deterministically.
typedef Clock = DateTime Function();

DateTime systemClock() => DateTime.now().toUtc();

import 'package:flutter/foundation.dart';

/// Immutable user watchlist containing an ordered list of stock symbols.
@immutable
class Watchlist {
  Watchlist({
    required this.id,
    required this.name,
    required List<String> symbols,
  }) : symbols = List<String>.unmodifiable(symbols);

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({String? name, List<String>? symbols}) {
    return Watchlist(
      id: id,
      name: name ?? this.name,
      symbols: symbols ?? this.symbols,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'symbols': symbols,
  };

  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final rawSymbols = json['symbols'] as List<dynamic>? ?? const <dynamic>[];
    return Watchlist(
      id: json['id'] as String,
      name: json['name'] as String,
      symbols: rawSymbols.cast<String>(),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Watchlist &&
            other.id == id &&
            other.name == name &&
            listEquals(other.symbols, symbols));
  }

  @override
  int get hashCode => Object.hash(id, name, Object.hashAll(symbols));
}

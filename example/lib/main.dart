import 'package:flutter/material.dart';

void main() => runApp(const OrderApp());

class OrderApp extends StatelessWidget {
  const OrderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF7A3E1D)),
    darkTheme: ThemeData(
      colorSchemeSeed: const Color(0xFF7A3E1D),
      brightness: Brightness.dark,
    ),
    home: const OrderScreen(),
  );
}

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const _prices = <String, double>{
    'Flat white': 4.5,
    'Iced latte': 5.0,
    'Hot chocolate': 4.0,
  };

  final _cups = <String, int>{
    'Flat white': 1,
    'Iced latte': 0,
    'Hot chocolate': 2,
  };

  Future<void> _showSummary() {
    final snapshot = Map<String, int>.of(_cups);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _OrderSummarySheet(cups: snapshot, prices: _prices),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _cups.values.fold(0, (a, b) => a + b);
    return Scaffold(
      appBar: AppBar(title: const Text('Your order')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          for (final MapEntry(key: name, value: count) in _cups.entries)
            Card(
              elevation: 2,
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                leading: const Icon(Icons.local_cafe_outlined),
                title: Text(name),
                subtitle: Text(
                  count == 0 ? 'Not today' : '$count in the bag',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Remove $name',
                      visualDensity: VisualDensity.compact,
                      onPressed: count == 0
                          ? null
                          : () => setState(() => _cups[name] = count - 1),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    IconButton(
                      tooltip: 'Add $name',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _cups[name] = count + 1),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      // The gap is the larger of the device inset and 16, never both.
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: FilledButton(
          key: const ValueKey('pay'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: total == 0 ? null : _showSummary,
          child: Text(total == 0 ? 'Pick something' : 'Pay for $total'),
        ),
      ),
    );
  }
}

class _OrderSummarySheet extends StatelessWidget {
  const _OrderSummarySheet({required this.cups, required this.prices});

  final Map<String, int> cups;
  final Map<String, double> prices;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = cups.entries.where((entry) => entry.value > 0).toList();
    final totalCount = items.fold(0, (sum, entry) => sum + entry.value);
    final subtotal = items.fold(
      0.0,
      (sum, entry) => sum + (prices[entry.key] ?? 0) * entry.value,
    );

    return SafeArea(
      key: const ValueKey('order_sheet'),
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Order summary', style: textTheme.headlineSmall),
            const SizedBox(height: 12),
            for (final entry in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('${entry.value}× ${entry.key}'),
                    ),
                    Text(
                      '\$${((prices[entry.key] ?? 0) * entry.value).toStringAsFixed(2)}',
                    ),
                  ],
                ),
              ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total ($totalCount items)',
                    style: textTheme.titleMedium,
                  ),
                ),
                Text(
                  '\$${subtotal.toStringAsFixed(2)}',
                  style: textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('confirm_order'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Confirm order'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

void main() => runApp(const OrderApp());

class OrderApp extends StatelessWidget {
  const OrderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF7A3E1D)),
    darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF7A3E1D), brightness: Brightness.dark),
    home: const OrderScreen(),
  );
}

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  final _cups = {'Flat white': 1, 'Iced latte': 0, 'Hot chocolate': 2};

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
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                leading: const Icon(Icons.local_cafe_outlined),
                title: Text(name),
                subtitle: Text(count == 0 ? 'Not today' : '$count in the bag'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Remove $name',
                      onPressed: count == 0 ? null : () => setState(() => _cups[name] = count - 1),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    IconButton(
                      tooltip: 'Add $name',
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
          onPressed: total == 0 ? null : () {},
          child: Text(total == 0 ? 'Pick something' : 'Pay for $total'),
        ),
      ),
    );
  }
}

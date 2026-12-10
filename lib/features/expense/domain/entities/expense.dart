import 'package:equatable/equatable.dart';

class Expense extends Equatable {
  static const categories = [
    'Listrik & Air',
    'Gaji',
    'Sewa',
    'Transportasi',
    'Plastik & Perlengkapan',
    'Lainnya',
  ];

  final String id;
  final String category;
  final double amount;
  final String note;
  final DateTime date;

  const Expense({
    required this.id,
    required this.category,
    required this.amount,
    this.note = '',
    required this.date,
  });

  @override
  List<Object?> get props => [id, category, amount, note, date];
}

import 'package:hive/hive.dart';
import '../../domain/entities/expense.dart';

part 'expense_model.g.dart';

@HiveType(typeId: 9)
class ExpenseModel extends Expense {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final String category;
  @override
  @HiveField(2)
  final double amount;
  @override
  @HiveField(3)
  final String note;
  @HiveField(4)
  final int dateMs;
  @override
  @HiveField(5, defaultValue: '')
  final String cashSessionId;

  ExpenseModel({
    required this.id,
    required this.category,
    required this.amount,
    this.note = '',
    required this.dateMs,
    this.cashSessionId = '',
  }) : super(
          id: id,
          category: category,
          amount: amount,
          note: note,
          date: DateTime.fromMillisecondsSinceEpoch(dateMs),
          cashSessionId: cashSessionId,
        );

  factory ExpenseModel.fromEntity(Expense e) => ExpenseModel(
        id: e.id,
        category: e.category,
        amount: e.amount,
        note: e.note,
        dateMs: e.date.millisecondsSinceEpoch,
        cashSessionId: e.cashSessionId,
      );
}

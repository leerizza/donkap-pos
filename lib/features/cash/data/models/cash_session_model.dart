import 'package:hive/hive.dart';

import '../../domain/cash_session.dart';

part 'cash_session_model.g.dart';

@HiveType(typeId: 13)
class CashEntryModel extends CashEntry {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final bool isIn;
  @override
  @HiveField(2)
  final double amount;
  @override
  @HiveField(3, defaultValue: '')
  final String note;
  @HiveField(4)
  final int atMs;

  CashEntryModel({
    required this.id,
    required this.isIn,
    required this.amount,
    this.note = '',
    required this.atMs,
  }) : super(
            id: id,
            isIn: isIn,
            amount: amount,
            note: note,
            at: DateTime.fromMillisecondsSinceEpoch(atMs));

  factory CashEntryModel.fromEntity(CashEntry e) => CashEntryModel(
      id: e.id,
      isIn: e.isIn,
      amount: e.amount,
      note: e.note,
      atMs: e.at.millisecondsSinceEpoch);
}

@HiveType(typeId: 12)
class CashSessionModel extends CashSession {
  @override
  @HiveField(0)
  final String id;
  @HiveField(1)
  final int openedAtMs;
  @override
  @HiveField(2)
  final double openingBalance;
  @HiveField(3)
  final List<CashEntryModel> entryModels;
  @HiveField(4)
  final int? closedAtMs;
  @override
  @HiveField(5)
  final double? countedCash;
  @override
  @HiveField(6, defaultValue: '')
  final String closingNote;
  @HiveField(7)
  final Map? summaryRaw;

  CashSessionModel({
    required this.id,
    required this.openedAtMs,
    required this.openingBalance,
    this.entryModels = const [],
    this.closedAtMs,
    this.countedCash,
    this.closingNote = '',
    this.summaryRaw,
  }) : super(
          id: id,
          openedAt: DateTime.fromMillisecondsSinceEpoch(openedAtMs),
          openingBalance: openingBalance,
          entries: entryModels,
          closedAt: closedAtMs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(closedAtMs),
          countedCash: countedCash,
          closingNote: closingNote,
          closedSummary:
              summaryRaw == null ? null : CashSummary.fromMap(summaryRaw),
        );

  factory CashSessionModel.fromEntity(CashSession s) => CashSessionModel(
        id: s.id,
        openedAtMs: s.openedAt.millisecondsSinceEpoch,
        openingBalance: s.openingBalance,
        entryModels: s.entries.map(CashEntryModel.fromEntity).toList(),
        closedAtMs: s.closedAt?.millisecondsSinceEpoch,
        countedCash: s.countedCash,
        closingNote: s.closingNote,
        summaryRaw: s.closedSummary?.toMap(),
      );
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';

class DateRangeResult {
  const DateRangeResult({this.berangkat, this.pulang});

  final DateTime? berangkat;
  final DateTime? pulang;
}

/// Bottom sheet kalender ala aplikasi booking hotel (Berangkat – Pulang / Check-in – Check-out)
/// dengan scroll vertikal beberapa bulan dan sorotan rentang tanggal.
Future<DateRangeResult?> showHotelDateRangeSheet(
  BuildContext context, {
  DateTime? initialBerangkat,
  DateTime? initialPulang,
}) {
  return showModalBottomSheet<DateRangeResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.86,
      child: _HotelDateRangeSheet(
        initialBerangkat: initialBerangkat,
        initialPulang: initialPulang,
      ),
    ),
  );
}

class _HotelDateRangeSheet extends StatefulWidget {
  const _HotelDateRangeSheet({
    this.initialBerangkat,
    this.initialPulang,
  });

  final DateTime? initialBerangkat;
  final DateTime? initialPulang;

  @override
  State<_HotelDateRangeSheet> createState() => _HotelDateRangeSheetState();
}

class _HotelDateRangeSheetState extends State<_HotelDateRangeSheet> {
  static const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const _monthsCount = 12;

  late final DateTime _today;
  late final DateTime _baseMonth;
  DateTime? _start;
  DateTime? _end;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _baseMonth = DateTime(now.year, now.month, 1);
    _start = widget.initialBerangkat == null ? null : _dateOnly(widget.initialBerangkat!);
    _end = widget.initialPulang == null ? null : _dateOnly(widget.initialPulang!);
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  void _onTapDate(DateTime day) {
    if (day.isBefore(_today)) return;
    setState(() {
      if (_start == null || (_start != null && _end != null)) {
        // Mulai pilihan rentang baru
        _start = day;
        _end = null;
      } else if (day.isBefore(_start!)) {
        // Ketuk tanggal sebelum berangkat -> pindahkan tanggal berangkat
        _start = day;
      } else {
        // Ketuk tanggal sama atau sesudah berangkat -> set tanggal pulang
        _end = day;
      }
    });
  }

  int? get _durationDays {
    if (_start == null || _end == null) return null;
    return _end!.difference(_start!).inDays + 1;
  }

  int? get _durationNights {
    if (_start == null || _end == null) return null;
    return _end!.difference(_start!).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final pickingEnd = _start != null && _end == null;

    return SafeArea(
      top: false,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.blueLight,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
            child: Row(
              children: [
                const BakoMascot(size: 36, mood: BakoMood.smile),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Pilih tanggal perjalanan', style: AppText.title),
                ),
                if (_start != null || _end != null)
                  TextButton(
                    onPressed: () => setState(() {
                      _start = null;
                      _end = null;
                    }),
                    child: const Text('Reset'),
                  ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 20),
                ),
              ],
            ),
          ),
          // Kartu Berangkat -> Pulang (Check-in / Check-out)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _DateSummaryBox(
                    label: 'Berangkat',
                    value: _start == null ? 'Pilih tanggal' : AppFormatters.tanggalPendek(_start!),
                    active: !pickingEnd,
                    hasValue: _start != null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    children: [
                      const Icon(LucideIcons.arrowRight, size: 18, color: AppColors.muted),
                      if (_durationNights != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.amberPale,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            _durationNights == 0
                                ? '1 hari'
                                : '$_durationNights malam',
                            style: AppText.caption.copyWith(
                              fontSize: 11,
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: _DateSummaryBox(
                    label: 'Pulang',
                    value: _end == null ? 'Pilih tanggal' : AppFormatters.tanggalPendek(_end!),
                    active: pickingEnd,
                    hasValue: _end != null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Bar nama hari (Sen - Min)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: AppColors.cream,
              border: Border.symmetric(
                horizontal: BorderSide(color: AppColors.blueLight),
              ),
            ),
            child: Row(
              children: List.generate(7, (i) {
                final isSunday = i == 6;
                return Expanded(
                  child: Center(
                    child: Text(
                      _weekdays[i],
                      style: AppText.caption.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isSunday ? AppColors.danger : AppColors.muted,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          // Daftar bulan scrollable (ala Traveloka / Airbnb)
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              itemCount: _monthsCount,
              itemBuilder: (_, index) {
                final month = DateTime(_baseMonth.year, _baseMonth.month + index, 1);
                return _MonthGrid(
                  month: month,
                  today: _today,
                  start: _start,
                  end: _end,
                  onTapDate: _onTapDate,
                );
              },
            ),
          ),
          // Tombol simpan di bawah
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.blueLight)),
            ),
            child: PrimaryButton(
              label: _start == null
                  ? 'Tanpa tanggal'
                  : _end == null
                      ? 'Simpan (${AppFormatters.tanggalPendek(_start!)})'
                      : 'Simpan (${_durationDays!} hari)',
              onPressed: () => Navigator.pop(
                context,
                DateRangeResult(berangkat: _start, pulang: _end),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateSummaryBox extends StatelessWidget {
  const _DateSummaryBox({
    required this.label,
    required this.value,
    required this.active,
    required this.hasValue,
  });

  final String label;
  final String value;
  final bool active;
  final bool hasValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: active ? AppColors.bluePale.withValues(alpha: 0.55) : AppColors.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? AppColors.navy : AppColors.blueLight,
          width: active ? 1.6 : 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.caption.copyWith(fontSize: 11.5)),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppText.label.copyWith(
              color: hasValue ? AppColors.navy : AppColors.muted,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.start,
    required this.end,
    required this.onTapDate,
  });

  final DateTime month;
  final DateTime today;
  final DateTime? start;
  final DateTime? end;
  final ValueChanged<DateTime> onTapDate;

  @override
  Widget build(BuildContext context) {
    final title = DateFormat('MMMM yyyy', 'id_ID').format(month);
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    // weekday: Mon=1 .. Sun=7 -> leading blanks = weekday - 1
    final leadingBlanks = month.weekday - 1;
    final totalCells = leadingBlanks + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              title[0].toUpperCase() + title.substring(1),
              style: AppText.subtitle,
            ),
          ),
          for (int row = 0; row < rowCount; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: List.generate(7, (col) {
                  final cellIndex = row * 7 + col;
                  final dayNum = cellIndex - leadingBlanks + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const Expanded(child: SizedBox(height: 42));
                  }

                  final date = DateTime(month.year, month.month, dayNum);
                  final isPast = date.isBefore(today);
                  final isToday = date == today;
                  final isStart = start != null && date == start;
                  final isEnd = end != null && date == end;
                  final isSingleEndpoint = isStart && (end == null || start == end);
                  final isInRange = start != null &&
                      end != null &&
                      date.isAfter(start!) &&
                      date.isBefore(end!);

                  final hasRangeBand =
                      (isInRange || (isStart && !isSingleEndpoint) || (isEnd && !isSingleEndpoint));

                  BorderRadius? bandRadius;
                  if (isStart && !isSingleEndpoint) {
                    bandRadius = const BorderRadius.horizontal(left: Radius.circular(21));
                  } else if (isEnd && !isSingleEndpoint) {
                    bandRadius = const BorderRadius.horizontal(right: Radius.circular(21));
                  }

                  return Expanded(
                    child: GestureDetector(
                      onTap: isPast ? null : () => onTapDate(date),
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        height: 42,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (hasRangeBand)
                              Positioned.fill(
                                top: 3,
                                bottom: 3,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.blueLight,
                                    borderRadius: bandRadius,
                                  ),
                                ),
                              ),
                            Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: (isStart || isEnd) ? AppColors.navy : Colors.transparent,
                                shape: BoxShape.circle,
                                border: isToday && !isStart && !isEnd
                                    ? Border.all(color: AppColors.amber, width: 2)
                                    : null,
                              ),
                              child: Text(
                                '$dayNum',
                                style: AppText.body.copyWith(
                                  fontSize: 14,
                                  fontWeight: (isStart || isEnd || isToday)
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isPast
                                      ? AppColors.muted.withValues(alpha: 0.38)
                                      : (isStart || isEnd)
                                          ? Colors.white
                                          : col == 6
                                              ? AppColors.danger
                                              : AppColors.navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}

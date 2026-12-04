import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/api_date.dart';

/// A date field the user can type into (`DD/MM/YYYY`) or fill from a
/// calendar picker. Calls [onChanged] with a valid date, or null when the
/// text is cleared or not a valid date.
class DateInputField extends StatefulWidget {
  const DateInputField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.firstDate,
    this.lastDate,
    this.helperText,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool enabled;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final String? helperText;

  @override
  State<DateInputField> createState() => _DateInputFieldState();
}

class _DateInputFieldState extends State<DateInputField> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: fmtDmy(widget.value, empty: ''));
  }

  @override
  void didUpdateWidget(covariant DateInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync when the value is changed from outside (picker, auto-fill).
    final current = parseDmy(_ctrl.text);
    if (widget.value != current) {
      if (widget.value == null &&
          _ctrl.text.trim().isNotEmpty &&
          current == null) {
        return; // user is mid-typing an incomplete date
      }
      _ctrl.text = fmtDmy(widget.value, empty: '');
      _error = null;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTyped(String text) {
    final t = text.trim();
    if (t.isEmpty) {
      setState(() => _error = null);
      widget.onChanged(null);
      return;
    }
    final parsed = parseDmy(t);
    final complete = t.length >= 8;
    setState(() {
      _error = parsed == null && complete ? 'Use DD/MM/YYYY' : null;
    });
    if (parsed != null) {
      widget.onChanged(parsed);
    } else if (widget.value != null) {
      widget.onChanged(null);
    }
  }

  Future<void> _pick() async {
    final first = widget.firstDate ?? DateTime(2000);
    final last = widget.lastDate ?? DateTime(DateTime.now().year + 10, 12, 31);
    var initial = widget.value ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      initialEntryMode: DatePickerEntryMode.calendar,
    );
    if (picked == null) return;
    final d = DateTime(picked.year, picked.month, picked.day);
    _ctrl.text = fmtDmy(d, empty: '');
    setState(() => _error = null);
    widget.onChanged(d);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _ctrl,
          enabled: widget.enabled,
          keyboardType: TextInputType.datetime,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9/.\-]')),
            LengthLimitingTextInputFormatter(10),
          ],
          onChanged: _onTyped,
          decoration: InputDecoration(
            hintText: 'DD/MM/YYYY',
            errorText: _error,
            helperText: widget.helperText,
            suffixIcon: IconButton(
              tooltip: 'Pick date',
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              onPressed: widget.enabled ? _pick : null,
            ),
          ),
        ),
      ],
    );
  }
}

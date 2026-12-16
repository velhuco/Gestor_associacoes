import 'package:supabase_flutter/supabase_flutter.dart';

enum AlertKind {
  licence('licence', 'Licença FTP'),
  medical('medical', 'Exame médico');

  const AlertKind(this.db, this.label);
  final String db, label;

  static AlertKind fromDb(String v) => values.firstWhere((k) => k.db == v);
}

/// One row of `v_expiry_alerts`: a licence or medical exam expired or expiring within 30 days.
class AlertItem {
  const AlertItem({required this.athleteId, required this.groupId, required this.athleteName, required this.kind, required this.expiryDate});

  factory AlertItem.fromRow(Map<String, dynamic> r) => AlertItem(
        athleteId: r['athlete_id'] as String,
        groupId: r['group_id'] as String?,
        athleteName: r['athlete_name'] as String,
        kind: AlertKind.fromDb(r['kind'] as String),
        expiryDate: DateTime.parse(r['expiry_date'] as String),
      );

  final String athleteId;
  final String? groupId;
  final String athleteName;
  final AlertKind kind;
  final DateTime expiryDate; // date only

  /// Days from [today] (a Lisbon date) to the expiry; negative when overdue.
  int daysLeft(DateTime today) => DateTime.utc(expiryDate.year, expiryDate.month, expiryDate.day)
      .difference(DateTime.utc(today.year, today.month, today.day))
      .inDays;
}

/// "há 11 dias", "hoje", "20 dias".
String alertDaysLabel(int days) {
  if (days == 0) return 'hoje';
  final n = days.abs();
  final s = n == 1 ? '1 dia' : '$n dias';
  return days < 0 ? 'há $s' : s;
}

class AlertSections {
  const AlertSections(this.expired, this.expiring);
  final List<AlertItem> expired, expiring;
  int get total => expired.length + expiring.length;
}

/// Expired (before [today], the Lisbon date) and expiring, each oldest date first, then by name.
AlertSections groupAlerts(Iterable<AlertItem> items, DateTime today) {
  int byDate(AlertItem a, AlertItem b) {
    final c = a.expiryDate.compareTo(b.expiryDate);
    return c != 0 ? c : a.athleteName.toLowerCase().compareTo(b.athleteName.toLowerCase());
  }

  final expired = [for (final a in items) if (a.daysLeft(today) < 0) a]..sort(byDate);
  final expiring = [for (final a in items) if (a.daysLeft(today) >= 0) a]..sort(byDate);
  return AlertSections(expired, expiring);
}

abstract class AlertsSource {
  Future<List<Map<String, dynamic>>> alerts();
  Future<Set<String>> myGroupIds();
}

class AlertsRepository {
  AlertsRepository(this._src);
  final AlertsSource _src;

  /// Alerts of the coach's own groups; everyone's when the user coaches no group (an admin).
  Future<AlertSections> load(DateTime today) async {
    final fRows = _src.alerts(), fMine = _src.myGroupIds();
    await Future.wait([fRows, fMine]);
    final rows = await fRows, mine = await fMine;
    final items = [for (final r in rows) AlertItem.fromRow(r)];
    return groupAlerts(mine.isEmpty ? items : items.where((a) => mine.contains(a.groupId)), today);
  }
}

class SupabaseAlertsSource implements AlertsSource {
  SupabaseAlertsSource(this._sb);
  final SupabaseClient _sb;

  @override
  Future<List<Map<String, dynamic>>> alerts() =>
      _sb.from('v_expiry_alerts').select('athlete_id, group_id, athlete_name, kind, expiry_date');

  @override
  Future<Set<String>> myGroupIds() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await _sb.from('coach_groups').select('group_id').eq('coach_id', uid);
    return {for (final r in rows) r['group_id'] as String};
  }
}

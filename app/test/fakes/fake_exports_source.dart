import 'dart:async';
import 'dart:typed_data';

import 'package:gestor_atletas/data/exports_repository.dart';

/// In-memory [ExportsSource] for unit and widget tests.
class FakeExportsSource implements ExportsSource {
  FakeExportsSource({this.mode = 'by_group', this.admin = false, this.mine = const {'g1'}});
  String mode;
  bool admin;
  Set<String> mine;
  Exception? fail;
  /// When set, the export waits for it (to see the progress state).
  Completer<void>? gate;
  final requested = <String>[];
  ExportAccount acct = const ExportAccount(name: 'Treinador A', biometricMode: 'strong');

  @override
  Future<String> groupMode() async => mode;

  @override
  Future<bool> isAdmin() async => admin;

  @override
  Future<Set<String>> myGroupIds() async => mine;

  @override
  Future<ExportAccount> account() async => acct;

  @override
  Future<ExportPayload> export(String scope) async {
    requested.add(scope);
    await gate?.future;
    if (fail != null) throw fail!;
    return ExportPayload(
      bytes: Uint8List.fromList([0x50, 0x4b, 0x03, 0x04]),
      contentDisposition: 'attachment; filename="triatlo-viseu-$scope-2026-12-11.xlsx"',
    );
  }
}
